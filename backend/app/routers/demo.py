"""Demo-dataset endpoints: stage bundled example data into the counts flow.

Demo datasets live under ``settings.demo_data_dir`` (a gitignored / mounted path,
so private or embargoed data is never committed). The directory holds a
``manifest.json`` plus the referenced count-matrix and sample-info files:

    {
      "datasets": [
        {
          "id": "smc-m437",
          "name": "SMC fibrotic transition (M437)",
          "description": "PDGF/TGFB +/- Gln time course; mouse aortic SMC",
          "species": "mouse",
          "reactome_ver": "V95",
          "gene_col": "gene",
          "counts_file": "smc_m437_counts.csv",
          "sample_info_file": "smc_m437_sampleinfo.csv"
        }
      ]
    }

``POST /demo/stage`` copies the two files into the caller's upload area and
returns their filenames, so the frontend proceeds through the identical
``/counts/preview`` + ``/counts/sample-info/preview`` + ``/counts/run`` flow as a
manual upload. When the directory or manifest is absent, ``GET /demo`` reports
``available: false`` and the UI hides the button.
"""

import json
import logging
import shutil
from pathlib import Path

from fastapi import APIRouter, Depends, HTTPException

from app.config import settings
from app.dependencies import get_current_user
from app.models.user import User
from app.schemas import (
    DemoDataset,
    DemoListResponse,
    DemoStageRequest,
    DemoStageResponse,
)

logger = logging.getLogger(__name__)
router = APIRouter(prefix="/demo", tags=["demo"])


def _load_manifest() -> list[dict]:
    """Read manifest.json from demo_data_dir; empty list if it doesn't exist."""
    manifest = Path(settings.demo_data_dir) / "manifest.json"
    if not manifest.exists():
        return []
    try:
        data = json.loads(manifest.read_text())
    except (OSError, json.JSONDecodeError) as exc:
        logger.warning("Could not read demo manifest %s: %s", manifest, exc)
        return []
    return data.get("datasets", []) if isinstance(data, dict) else []


def _dataset_meta(entry: dict) -> DemoDataset:
    return DemoDataset(
        id=entry["id"],
        name=entry.get("name", entry["id"]),
        description=entry.get("description", ""),
        species=entry.get("species", "human"),
        reactome_ver=entry.get("reactome_ver", "V95"),
        gene_col=entry.get("gene_col"),
    )


def _resolve_within_demo(filename: str) -> Path:
    """Resolve a manifest-referenced file, refusing anything outside demo_data_dir."""
    base = Path(settings.demo_data_dir).resolve()
    candidate = (base / Path(filename).name).resolve()
    if candidate.parent != base or not candidate.exists():
        raise HTTPException(status_code=404, detail=f"Demo file not found: {filename}")
    return candidate


@router.get("", response_model=DemoListResponse)
async def list_demos(user: User = Depends(get_current_user)):
    """List bundled demo datasets (empty + available=false when none installed)."""
    entries = _load_manifest()
    datasets = [_dataset_meta(e) for e in entries if "id" in e]
    return DemoListResponse(available=bool(datasets), datasets=datasets)


@router.post("/stage", response_model=DemoStageResponse)
async def stage_demo(
    req: DemoStageRequest,
    user: User = Depends(get_current_user),
):
    """Copy a demo dataset's files into the caller's upload area for analysis."""
    entry = next((e for e in _load_manifest() if e.get("id") == req.dataset_id), None)
    if entry is None:
        raise HTTPException(status_code=404, detail=f"Unknown demo dataset: {req.dataset_id}")

    counts_src = _resolve_within_demo(entry["counts_file"])
    sample_info_src = _resolve_within_demo(entry["sample_info_file"])

    upload_dir = Path(settings.upload_dir)
    upload_dir.mkdir(parents=True, exist_ok=True)

    # Base names the counts endpoints will look up via `{user.id}_{name}`.
    counts_name = f"demo_{req.dataset_id}_{counts_src.name}"
    sample_info_name = f"demo_{req.dataset_id}_{sample_info_src.name}"
    shutil.copyfile(counts_src, upload_dir / f"{user.id}_{counts_name}")
    shutil.copyfile(sample_info_src, upload_dir / f"{user.id}_{sample_info_name}")

    return DemoStageResponse(
        dataset=_dataset_meta(entry),
        counts_filename=counts_name,
        sample_info_filename=sample_info_name,
    )
