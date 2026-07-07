"""Fetch NCBI-recomputed RNA-seq counts, gene annotation, and sample metadata for a GEO series.

NCBI uniformly re-processes a large subset of human (and, from 2025, mouse) RNA-seq
series and publishes the resulting raw count matrices plus a genome-global gene
annotation table. Those files are far more consistent than submitter-provided
supplementary files, so we build GEO import on top of them.

Three artifacts per import:
  * raw counts     — Entrez GeneID x GSM-sample matrix, per accession
  * annotation     — GeneID -> Symbol map, genome-global (cached, ~large)
  * sample metadata — titles + characteristics from the series matrix, for grouping

Only the annotation is cached on disk; counts and metadata are small enough to
fetch on demand.
"""

from __future__ import annotations

import gzip
import io
import logging
import re
from pathlib import Path

import httpx
import pandas as pd

logger = logging.getLogger(__name__)

_DOWNLOAD_BASE = "https://www.ncbi.nlm.nih.gov/geo/download/"
_FTP_BASE = "https://ftp.ncbi.nlm.nih.gov/geo/series"

# Genome build / annotation filenames NCBI ships alongside the recomputed counts.
_ANNOT_FILE = {
    "human": "Human.GRCh38.p13.annot.tsv.gz",
    "mouse": "Mouse.GRCm39.annot.tsv.gz",
}
_COUNTS_SUFFIX = {
    "human": "_raw_counts_GRCh38.p13_NCBI.tsv.gz",
    "mouse": "_raw_counts_GRCm39_NCBI.tsv.gz",
}

_ACCESSION_RE = re.compile(r"^GSE\d+$")
_HTTP_TIMEOUT = httpx.Timeout(120.0, connect=30.0)
_USER_AGENT = "SuperPathwayAnalysis/2.0 (GEO import)"


class GeoNotAvailableError(Exception):
    """Raised when NCBI has no recomputed count matrix for the accession/species."""


class GeoFetchError(Exception):
    """Raised on network/parse failure fetching GEO artifacts."""


def normalize_accession(accession: str) -> str:
    """Validate + canonicalize a GEO series accession (e.g. ' gse164471 ' -> 'GSE164471')."""
    acc = (accession or "").strip().upper()
    if not _ACCESSION_RE.match(acc):
        raise GeoFetchError(
            f"Invalid GEO series accession: {accession!r}. Expected a GSE id like 'GSE164471'."
        )
    return acc


def _series_matrix_url(accession: str) -> str:
    """FTP path buckets accessions by all-but-last-three digits: GSE164471 -> GSE164nnn."""
    digits = accession[3:]
    bucket = f"GSE{digits[:-3]}nnn" if len(digits) > 3 else "GSEnnn"
    return f"{_FTP_BASE}/{bucket}/{accession}/matrix/{accession}_series_matrix.txt.gz"


def _counts_url(accession: str, species: str) -> str:
    fname = f"{accession}{_COUNTS_SUFFIX[species]}"
    return (
        f"{_DOWNLOAD_BASE}?type=rnaseq_counts&acc={accession}"
        f"&format=file&file={fname}"
    )


def _annotation_url(species: str) -> str:
    return f"{_DOWNLOAD_BASE}?type=rnaseq_counts&format=file&file={_ANNOT_FILE[species]}"


def _validate_species(species: str) -> str:
    sp = (species or "").strip().lower()
    if sp not in _ANNOT_FILE:
        raise GeoFetchError(f"Unsupported species {species!r}; expected 'human' or 'mouse'.")
    return sp


def _get_bytes(url: str, *, client: httpx.Client) -> bytes:
    try:
        resp = client.get(url)
    except httpx.HTTPError as exc:  # network-level failure
        raise GeoFetchError(f"Network error fetching {url}: {exc}") from exc
    if resp.status_code == 404:
        raise GeoNotAvailableError(url)
    if resp.status_code != 200:
        raise GeoFetchError(f"HTTP {resp.status_code} fetching {url}")
    return resp.content


def _new_client() -> httpx.Client:
    return httpx.Client(
        timeout=_HTTP_TIMEOUT,
        follow_redirects=True,
        headers={"User-Agent": _USER_AGENT},
    )


# ---------------------------------------------------------------------------
# Availability
# ---------------------------------------------------------------------------

def counts_available(accession: str, species: str, *, client: httpx.Client | None = None) -> bool:
    """Whether NCBI has a recomputed count matrix for this accession + species.

    Streams only the first bytes rather than the whole (potentially large) matrix.
    """
    accession = normalize_accession(accession)
    species = _validate_species(species)
    owns_client = client is None
    client = client or _new_client()
    try:
        with client.stream("GET", _counts_url(accession, species)) as resp:
            if resp.status_code == 404:
                return False
            if resp.status_code != 200:
                return False
            for _ in resp.iter_bytes(chunk_size=1024):
                break
            return True
    except httpx.HTTPError:
        return False
    finally:
        if owns_client:
            client.close()


# ---------------------------------------------------------------------------
# Counts
# ---------------------------------------------------------------------------

def fetch_counts(
    accession: str, species: str, *, client: httpx.Client | None = None
) -> pd.DataFrame:
    """Return the raw count matrix as genes (Entrez GeneID index) x GSM-sample columns."""
    accession = normalize_accession(accession)
    species = _validate_species(species)
    owns_client = client is None
    client = client or _new_client()
    try:
        raw = _get_bytes(_counts_url(accession, species), client=client)
    except GeoNotAvailableError as exc:
        raise GeoNotAvailableError(
            f"NCBI has no recomputed RNA-seq counts for {accession} ({species})."
        ) from exc
    finally:
        if owns_client:
            client.close()

    with gzip.GzipFile(fileobj=io.BytesIO(raw)) as gz:
        df = pd.read_csv(gz, sep="\t")
    if df.empty or df.columns[0] != "GeneID":
        raise GeoFetchError(f"Unexpected counts format for {accession} (first col {df.columns[:1]}).")
    df = df.set_index("GeneID")
    df.index = df.index.astype(str)
    # Counts must be integer-like; coerce and drop fully-empty rows.
    df = df.apply(pd.to_numeric, errors="coerce").fillna(0).astype("int64")
    logger.info("Fetched counts for %s: %d genes x %d samples", accession, df.shape[0], df.shape[1])
    return df


# ---------------------------------------------------------------------------
# Annotation (GeneID -> Symbol), cached on disk
# ---------------------------------------------------------------------------

def _annotation_bytes(
    species: str, cache_dir: str | Path, client: httpx.Client | None
) -> bytes:
    """Fetch (and cache) the raw genome-global annotation gzip for a species."""
    cache = Path(cache_dir)
    cache.mkdir(parents=True, exist_ok=True)
    cached = cache / _ANNOT_FILE[species]
    if cached.exists() and cached.stat().st_size > 0:
        return cached.read_bytes()
    owns_client = client is None
    client = client or _new_client()
    try:
        raw = _get_bytes(_annotation_url(species), client=client)
    finally:
        if owns_client:
            client.close()
    cached.write_bytes(raw)
    return raw


def fetch_annotation(
    species: str, *, cache_dir: str | Path, client: httpx.Client | None = None
) -> pd.DataFrame:
    """Return a GeneID(str) -> Symbol map as a DataFrame indexed by GeneID.

    The annotation file is genome-global and large, so it is cached under
    ``cache_dir`` and reused across imports.
    """
    species = _validate_species(species)
    raw = _annotation_bytes(species, cache_dir, client)
    with gzip.GzipFile(fileobj=io.BytesIO(raw)) as gz:
        annot = pd.read_csv(gz, sep="\t", usecols=["GeneID", "Symbol"], dtype=str)
    annot = annot.dropna(subset=["GeneID", "Symbol"])
    annot["GeneID"] = annot["GeneID"].str.strip()
    annot = annot.drop_duplicates(subset="GeneID").set_index("GeneID")
    logger.info("Loaded %d GeneID->Symbol annotations for %s", len(annot), species)
    return annot


# Annotation column to key on for each gene-identifier type.
_ID_KEY_COLUMN = {"entrez": "GeneID", "ensembl": "EnsemblGeneID"}


def load_symbol_map(
    species: str, id_type: str, *, cache_dir: str | Path, client: httpx.Client | None = None
) -> dict[str, str]:
    """Build an ``id -> Symbol`` map for a gene-identifier type.

    ``id_type`` is 'entrez' (keyed on GeneID) or 'ensembl' (keyed on EnsemblGeneID).
    Used to translate an uploaded count matrix's row ids into the symbols the
    enrichment step matches against the GMT.
    """
    species = _validate_species(species)
    key = _ID_KEY_COLUMN.get(id_type)
    if key is None:
        raise GeoFetchError(f"No symbol map for id_type {id_type!r}.")
    raw = _annotation_bytes(species, cache_dir, client)
    with gzip.GzipFile(fileobj=io.BytesIO(raw)) as gz:
        annot = pd.read_csv(gz, sep="\t", usecols=[key, "Symbol"], dtype=str)
    annot = annot.dropna(subset=[key, "Symbol"])
    annot[key] = annot[key].str.strip()
    annot = annot[annot[key] != ""].drop_duplicates(subset=key)
    return dict(zip(annot[key], annot["Symbol"]))


# ---------------------------------------------------------------------------
# Sample metadata (series matrix)
# ---------------------------------------------------------------------------

def _split_matrix_line(line: str) -> list[str]:
    return [cell.strip().strip('"') for cell in line.split("\t")]


def fetch_sample_metadata(
    accession: str, *, client: httpx.Client | None = None
) -> pd.DataFrame:
    """Parse the series matrix into one row per sample.

    Columns: gsm, title, source_name, plus one column per distinct
    ``characteristics`` key (e.g. tissue, age, gender, genotype). These are what
    the caller surfaces so a user can define case vs. control groups.
    """
    accession = normalize_accession(accession)
    owns_client = client is None
    client = client or _new_client()
    try:
        raw = _get_bytes(_series_matrix_url(accession), client=client)
    except GeoNotAvailableError as exc:
        raise GeoFetchError(f"No series matrix found for {accession}.") from exc
    finally:
        if owns_client:
            client.close()

    with gzip.GzipFile(fileobj=io.BytesIO(raw)) as gz:
        text = gz.read().decode("utf-8", "replace")

    gsms: list[str] = []
    titles: list[str] = []
    sources: list[str] = []
    # characteristics lines share the tag !Sample_characteristics_ch1; each cell is "key: value"
    char_rows: list[list[str]] = []

    for line in text.splitlines():
        if line.startswith("!Sample_geo_accession"):
            gsms = _split_matrix_line(line)[1:]
        elif line.startswith("!Sample_title"):
            titles = _split_matrix_line(line)[1:]
        elif line.startswith("!Sample_source_name_ch1"):
            sources = _split_matrix_line(line)[1:]
        elif line.startswith("!Sample_characteristics_ch1"):
            char_rows.append(_split_matrix_line(line)[1:])

    if not gsms:
        raise GeoFetchError(f"Series matrix for {accession} contained no sample accessions.")

    n = len(gsms)
    data: dict[str, list] = {"gsm": gsms}
    data["title"] = _pad(titles, n)
    data["source_name"] = _pad(sources, n)

    # Turn each "key: value" characteristics row into its own column. A series can
    # repeat the same key across rows, so suffix collisions to keep every column.
    seen_keys: dict[str, int] = {}
    for row in char_rows:
        row = _pad(row, n)
        keys = [_char_key(cell) for cell in row]
        # dominant key for this row (ignoring blanks)
        key = next((k for k in keys if k), None) or "characteristic"
        seen_keys[key] = seen_keys.get(key, 0) + 1
        col = key if seen_keys[key] == 1 else f"{key}.{seen_keys[key]}"
        data[col] = [_char_value(cell) for cell in row]

    df = pd.DataFrame(data)
    logger.info("Parsed %d samples for %s (%d characteristic columns)",
                len(df), accession, len(df.columns) - 3)
    return df


def _pad(values: list[str], n: int) -> list[str]:
    if len(values) >= n:
        return values[:n]
    return values + [""] * (n - len(values))


def _char_key(cell: str) -> str:
    if ":" in cell:
        return cell.split(":", 1)[0].strip().lower().replace(" ", "_")
    return ""


def _char_value(cell: str) -> str:
    if ":" in cell:
        return cell.split(":", 1)[1].strip()
    return cell.strip()
