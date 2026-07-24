# Super-Pathway Analysis

A hierarchical pathway enrichment analysis tool for single-cell and bulk RNA-seq data.

Super-Pathway Analysis organizes differentially expressed genes into a 3-tier biological hierarchy (Super-pathway → Sub-pathway → pathway) using the Reactome database, then applies a transparent 3-stage filtering pipeline to surface the most biologically meaningful pathway changes.

> **New to this and just want to run it?** See the **[Lab Getting-Started Guide](LAB_GUIDE.md)** for a plain-language, no-coding walkthrough (install Docker, clone, run).

![App Screenshot](original-build/docs/screenshot.png)

## How does it work?

- **Hierarchical enrichment:** collapses Reactome's pathway tree into 3 interpretable levels (Super-pathway, Sub-pathway, pathway)
- **3-stage filtering pipeline:**
  1. **Quality gate:** minimum pathway size (≥10 genes) and DE gene count (≥2)
  2. **Enrichment cutoff:** Absolute Gene Ratio (AGR ≥ 0.2) and Average Fold Change (AFC ≥ 0.5)
  3. **Prioritization:** keeps pathways above the Nth percentile (default 75th) for both AGR and AFC
- **Bidirectional:** tracks upregulated and downregulated genes separately throughout
- **Three ways to bring data in:** a DE results table, a raw count matrix (DESeq2 run for you), or a public GEO series accession
- **Multi-group and cross-dataset comparison:** analyze several conditions at once, and compare two datasets gene-by-gene with a Gene Concordance Score (GCS)
- **Interactive visualizations:** an Overview "story" page, an AGR-vs-AFC scatter, faceted strip plots, heatmaps, lollipop plots, and a pathway/gene tree browser
- **Exports:** PNG plots and CSV tables
- **Pre-built databases:** Reactome V91 to V95 for human and mouse, ready to use
- **Accounts:** analyses are saved to your login and reload on demand

## Quick start

### Docker (recommended)

```bash
cp .env.example .env
docker compose up --build    # App at http://localhost:7002
```

### Local development

```bash
# Backend
cd backend
pip install -r requirements.txt
uvicorn app.main:app --reload

# Frontend (separate terminal)
cd frontend
npm install
npm run dev
```

### Run an analysis

1. Create an account on the login page (your data and history are saved to it)
2. On **Upload & Analyze**, choose how to bring in data:
   - **DE results table:** a CSV/TSV/Excel file with gene symbols, log2 fold changes, and adjusted p-values
   - **Count matrix:** raw counts plus an optional sample sheet; DESeq2 is run for you
   - **Import from GEO:** paste a public GEO series accession and it pulls the data and runs DESeq2
3. Select species (human or mouse), Reactome version, and the adjusted p-value threshold, then run
4. Explore the results (Overview, Pathway Change, Super/Sub-Pathways, Cross-Compare) and download CSVs and plots

## Input format

The app auto-detects common column names from popular DE tools (DESeq2, Seurat/MAST, edgeR, limma):

| Column | Accepted names |
|--------|---------------|
| Gene | `gene`, `symbol`, `gene_symbol`, `Gene`, `SYMBOL`, `mgi_symbol` |
| Fold change | `log2FC`, `log2FoldChange`, `avg_log2FC`, `logFC`, `FC` |
| Adjusted p-value | `padj`, `p_val_adj`, `FDR`, `adj.P.Val`, `qvalue` |

*FC and foldchange columns are automatically converted to log2 scale.*

## Key metrics

| Metric | Definition |
|--------|-----------|
| **AGR** (Absolute Gene Ratio) | DE genes / total pathway genes: breadth of change |
| **AFC** (Average Fold Change) | Mean \|log2FC\| of DE genes: magnitude of change |
| **GCS** (Gene Concordance Score) | Per-gene agreement between two datasets: (FC_A · FC_B) / (1 + \|FC_A - FC_B\|) |

## Project structure

```
├── frontend/                  # Vue 3 + TypeScript + Vite + Plotly.js
├── backend/                   # FastAPI + Python analysis pipeline
│   └── app/pipeline/          #   DE parsing, enrichment, summary, filtering
├── database/reactome/         # Pre-built Reactome data (V91–V95)
├── docker-compose.yml         # Docker stack (port 7002)
├── original-build/            # Archived: original R Shiny app (port 7000)
└── generate_prebuilt_data.R   # One-time Reactome data generator (R)
```

## Original R Shiny build

The original R Shiny implementation is archived in `original-build/`. See `R_TO_PYTHON_SUMMARY.md` for a detailed translation guide between the R and Python codebases.

```bash
cd original-build
cp .env.example .env
docker-compose up --build    # Shiny app at http://localhost:7000
```

### Numerical differences vs the original Shiny app

If you compare the same DE input in the v2 platform and in the archived R Shiny app, you will see small differences in `n_de_genes_total`, `AGR`, and `AFC` for some pathways. **v2's values are correct; the Shiny version had a hidden double-counting bug.**

DE input files commonly contain a few dozen rows where the same gene symbol appears multiple times with byte-identical statistics (`log2FoldChange`, `padj`, `baseMean`) but different annotation IDs (`ensembl_gene_id`, `entrezgene_id`, `mgi_symbol`). These are produced by upstream left-joins in DE pipelines that map one gene to multiple identifiers; they are **not** independent multi-transcript evidence.

- The original Shiny app counted each duplicate row separately when computing pathway-level enrichment, inflating `n_de_genes_total` and `AFC` for any pathway containing such genes.
- v2 deduplicates rows where the `(gene, log2FC, padj)` triplet is identical, so each gene contributes exactly once. Genuine multi-transcript signal (which differs in at least one of those columns) is preserved.

For a typical input with ~75 duplicated annotations, v2's per-pathway DE counts are 1 to 4 lower than Shiny's, with corresponding small downward corrections to `AGR` and `AFC`. Pathway membership and the underlying Reactome data are identical between versions.

This was verified on 2026-04-29 by re-running the same DE file through both apps and tracing the divergence to its annotation-table root. See `MIGRATION_PLAN.md` for the full investigation. Regression coverage lives in `backend/app/tests/test_pipeline.py::TestParseDeFileDeduplication`.

## Requirements

- Docker (recommended) or Python 3.12+ and Node.js 20+
- For the original R build: R ≥ 4.0.0 with Bioconductor packages

## Authors

**Anita Salamon, PhD** — Computational Biologist
University of Virginia, Robert M. Berne Cardiovascular Research Center

**Vlad Serbulea, PhD** — Research Assistant Professor of Pharmacology
University of Virginia, Department of Pharmacology & Robert M. Berne Cardiovascular Research Center
