"""Load prebuilt Reactome hierarchy and GMT files."""

import logging
from functools import lru_cache
from pathlib import Path

import pandas as pd

from app.config import settings

logger = logging.getLogger(__name__)


def _find_prebuilt_dir(species: str, version: str) -> Path:
    """Locate the prebuilt data directory for a species/version combo."""
    base = Path(settings.reactome_data_path)
    prebuilt = base / version / "prebuilt"
    if not prebuilt.exists():
        raise FileNotFoundError(f"Prebuilt data not found at {prebuilt}")
    return prebuilt


@lru_cache(maxsize=16)
def load_hierarchy(species: str, version: str) -> pd.DataFrame:
    """Load the 3-tier pathway hierarchy CSV.

    Returns DataFrame with columns:
        P1, P1.Name, C1, C1.Name, CAll, CAll.Name
    """
    prebuilt = _find_prebuilt_dir(species, version)
    filename = f"{species}_hierarchy.csv"
    path = prebuilt / filename
    if not path.exists():
        raise FileNotFoundError(f"Hierarchy file not found: {path}")

    df = pd.read_csv(path, dtype=str)
    logger.info("Loaded hierarchy: %d pathways from %s", len(df), path)
    return df


@lru_cache(maxsize=16)
def load_gmt(species: str, version: str) -> dict[str, list[str]]:
    """Load GMT file as a dictionary: pathway_name -> [gene_symbols].

    GMT format: pathway_name<TAB>description<TAB>gene1<TAB>gene2<TAB>...
    """
    prebuilt = _find_prebuilt_dir(species, version)
    filename = f"{species}_gmt.gmt"
    path = prebuilt / filename
    if not path.exists():
        raise FileNotFoundError(f"GMT file not found: {path}")

    gmt: dict[str, list[str]] = {}
    with open(path) as f:
        for line in f:
            parts = line.strip().split("\t")
            if len(parts) < 3:
                continue
            pathway_name = parts[0]
            genes = [g for g in parts[2:] if g]
            if genes:
                gmt[pathway_name] = genes

    logger.info("Loaded GMT: %d pathways from %s", len(gmt), path)
    return gmt


@lru_cache(maxsize=8)
def super_pathway_membership(species: str, version: str) -> dict[str, frozenset]:
    """Map each super-pathway -> the set of member genes (UPPER-cased).

    Built from the GMT (pathway -> genes) joined to the hierarchy (terminal
    pathway -> super-pathway). This membership depends only on Reactome, not on
    either analysis, so two comparisons from different datasets map onto the same
    super-pathway gene sets: the basis for cross-dataset concordance.
    """
    gmt = load_gmt(species, version)
    hierarchy = load_hierarchy(species, version)

    pw_to_super: dict[str, str] = {}
    for _, row in hierarchy.iterrows():
        call = (row.get("CAll.Name") or row.get("CAll_Name") or "").upper()
        p1 = row.get("P1.Name") or row.get("P1_Name") or ""
        if call and p1:
            pw_to_super[call] = p1

    membership: dict[str, set] = {}
    for pathway, genes in gmt.items():
        sp = pw_to_super.get(pathway.upper())
        if not sp:
            continue
        bucket = membership.setdefault(sp, set())
        for g in genes:
            bucket.add(g.upper())

    logger.info("Built super-pathway membership: %d super-pathways for %s %s",
                len(membership), species, version)
    return {sp: frozenset(genes) for sp, genes in membership.items()}


def get_available_versions() -> list[str]:
    """List available Reactome versions."""
    base = Path(settings.reactome_data_path)
    if not base.exists():
        return []
    versions = []
    for p in sorted(base.iterdir()):
        if p.is_dir() and p.name.startswith("V"):
            prebuilt = p / "prebuilt"
            if prebuilt.exists():
                versions.append(p.name)
    return versions
