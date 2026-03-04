# R to Python: What Changed and Where to Find Things

This document is for anyone who knows the original R Shiny codebase and wants to understand how the v2 rewrite works. The science is identical — same 3-stage pipeline, same metrics, same Reactome data. The implementation moved from R to Python (backend) and from Shiny to Vue 3 + TypeScript (frontend).

**The bottom line:** There is no R runtime in v2. Everything that R did — parsing DE files, loading Reactome data, calculating enrichment, computing AGR/AFC/PIS, filtering — is now done in Python with pandas and numpy. The prebuilt Reactome CSV/GMT files in `database/reactome/` are shared between both versions unchanged.

---

## Quick Reference: Where Did My R File Go?

| R File (in `original-build/`) | What It Did | Python Equivalent | Location |
|--------|------------|-------------------|----------|
| `R/reactome_analysis.R` | `load_prebuilt_reactome()`, `run_reactome_analysis()` | `reactome_loader.py`, `runner.py` | `backend/app/pipeline/` |
| `R/load_data.R` | `load_de_results()`, column auto-detection | `de_parser.py` | `backend/app/pipeline/` |
| `R/enrichment.R` | `calculate_pathway_enrichment()` | `enrichment.py` | `backend/app/pipeline/` |
| `R/summarize.R` | `create_pathway_summary()`, `quality_gate()`, `filter_pathways()` | `summary.py`, `filters.py` | `backend/app/pipeline/` |
| `R/hierarchy_builder.R` | `build_pathway_hierarchy()` | Not needed at runtime — v2 reads the prebuilt CSVs directly | `reactome_loader.py` loads them |
| `R/gmt_builder.R` | `create_gmt_list()`, `write_gmt_file()` | Not needed at runtime — v2 reads the prebuilt GMT files directly | `reactome_loader.py` loads them |
| `R/reactome_download.R` | Download raw Reactome files | Not needed — v2 only uses prebuilt data | N/A |
| `R/reactome_parser.R` | Parse raw Reactome TSV, NCBI-to-symbol conversion | Not needed — v2 only uses prebuilt data | N/A |
| `R/visualize.R` | `create_superpathway_heatmap()` (ComplexHeatmap) | Plotly.js charts in Vue components | `frontend/src/` |
| `R/utils.R` | `read_gmt()`, `detect_gene_column()`, `detect_fc_column()` | Built into `reactome_loader.py` and `de_parser.py` | `backend/app/pipeline/` |
| `R/plotting_script.R` | 120+ plotting functions for RStudio | Not ported — v2 uses interactive Plotly.js in the browser | N/A |

### Files that don't exist in v2

- `original-build/R/reactome_download.R`, `reactome_parser.R`, `hierarchy_builder.R`, `gmt_builder.R` — These all deal with building Reactome data from raw files. In v2, we skip all of that and load the prebuilt CSVs/GMTs directly. The one-time `generate_prebuilt_data.R` script (still in R, at repo root) produces those files; v2 just consumes them.
- `original-build/R/plotting_script.R` — The 120+ ggplot2/ComplexHeatmap functions were replaced by interactive Plotly.js charts built in Vue components.

---

## The Pipeline: Side by Side

Both versions run the exact same algorithm. Here's how each step maps:

### Step 1: Parse DE File

**R:** `process_de_dataframe()` in `original-build/R/reactome_analysis.R` calls `detect_gene_column()` and `detect_fc_column()` from `utils.R`. Reads CSV, normalizes column names, optionally filters by adjusted p-value.

**Python:** `parse_de_file()` in `de_parser.py`. Same logic — auto-detects gene/FC/padj columns from a list of common names, filters by padj threshold, normalizes gene names to uppercase. Also auto-detects file format (CSV/TSV/XLSX) and handles raw FC → log2FC conversion.

```
R:  process_de_dataframe(de_data, gene_column, fc_column, padj_column, padj_threshold, group_name)
Py: parse_de_file(file_path, padj_thresh=0.05, group_name=None)
```

The column name lists are equivalent:

| R (`detect_gene_column`) | Python (`GENE_COLUMNS`) |
|--------------------------|------------------------|
| gene, mgi_symbol, symbol, gene_name, Gene, SYMBOL | gene, symbol, gene_symbol, Gene, SYMBOL, mgi_symbol, gene_name, GENE |

| R (`detect_fc_column`) | Python (`FC_COLUMNS`) |
|------------------------|----------------------|
| avg_log2FC, log2FoldChange, logFC, log2FC | log2FC, log2FoldChange, avg_log2FC, logFC, FC, foldchange |

**New in v2:** `detect_species()` automatically determines human vs. mouse from gene name casing (>70% uppercase = human). In v1, the user always selected species manually. v2 still lets users pick species but flags mismatches.

### Step 2: Load Reactome Data

**R:** `load_prebuilt_reactome()` reads `{species}_hierarchy.csv` and `{species}_gmt.gmt` from `database/reactome/V{version}/prebuilt/`. Returns a list with `hierarchy` (data.frame) and `gmt_list` (named list).

**Python:** `load_hierarchy()` and `load_gmt()` in `reactome_loader.py`. Same files, same directory. Results are cached with `@lru_cache(maxsize=16)` so repeated analyses don't re-read from disk.

```
R:  result <- load_prebuilt_reactome(version="V95", species="human", base_dir="database/reactome")
Py: hierarchy = load_hierarchy("human", "V95")  # pd.DataFrame
    gmt = load_gmt("human", "V95")              # dict[str, list[str]]
```

The GMT format is identical: `pathway_name<TAB>description<TAB>gene1<TAB>gene2<TAB>...`

### Step 3: Calculate Enrichment

**R:** `calculate_pathway_enrichment()` in `original-build/R/enrichment.R`. For each group, splits DE genes into UP (log2FC > 0) and DOWN (log2FC < 0). For each pathway in the GMT, computes gene overlap and gene ratio. Produces one row per group-pathway-direction combination.

**Python:** `calculate_pathway_enrichment()` in `enrichment.py`. Identical logic. Same output columns.

```
Output columns (both): group, pathway, super_pathway, sub_pathway, direction,
                        gene_ratio, gene_ratio_signed, n_de_genes, n_pathway_genes,
                        sum_abs_fc, overlapping_genes
```

Key detail: gene matching is case-insensitive in both versions.

### Step 4: Create Pathway Summary

**R:** `create_pathway_summary()` in `original-build/R/summarize.R`. Aggregates UP + DOWN rows into one row per pathway. Computes net gene_ratio, directional gene_ratio_up/down, AFC, and merges gene lists.

**Python:** `create_pathway_summary()` in `summary.py`. Same aggregation. Also computes AGR and PIS inline (in R, these are computed later in `quality_gate()`).

```
R:  pathway_level <- create_pathway_summary(all_pathways_raw, full_pathway_table)
    # AGR and PIS computed later in quality_gate()

Py: summary_df = create_pathway_summary(enrichment_df)
    # AGR and PIS computed here directly
```

Output columns are the same: `group, pathway, super_pathway, sub_pathway, n_de_genes_up, n_de_genes_down, n_de_genes_total, n_pathway_genes, gene_ratio, gene_ratio_up, gene_ratio_down, afc, afc_up, afc_down, agr, pis, up_DE_genes, down_DE_genes, all_DE_genes`

### Step 5: Stage 1 — Quality Gate

**R:** `quality_gate()` in `original-build/R/summarize.R`. Fixed filters: pathway_size >= 10, n_de_genes >= 2. Computes AGR = gene_ratio_up + |gene_ratio_down| and PIS = AGR * AFC.

**Python:** `quality_gate()` in `filters.py`. Same fixed filters. AGR and PIS are already on the dataframe from Step 4.

```
R:  pathway_level <- quality_gate(pathway_level)
Py: filtered_df = quality_gate(summary_df)
```

### Step 6: Stage 2 — Enrichment Filter

**R:** Inside `filter_pathways()` in `original-build/R/summarize.R`. Applies AGR >= threshold and AFC >= threshold. Defaults: AGR >= 0.2, AFC >= 0.5.

**Python:** `stage2_filter()` in `filters.py`. Same thresholds, same logic.

```
R:  pathway_results_filtered <- filter_pathways(pathway_level, agr_threshold=0.2, afc_threshold=0.5)
Py: stage2_df = stage2_filter(filtered_df, agr_threshold=0.2, afc_threshold=0.5)
```

### Step 7: Stage 3 — Percentile Prioritization

This is the one step that works differently between versions:

**R (v1):** Stage 3 runs entirely in the Shiny UI as reactive expressions. The `enriched_data()` reactive applies Stage 2, then `prioritized_data()` applies per-group percentile filtering using R's `quantile()` function (Type 7, the default). This happens on every slider change — no server round-trip.

**Python (v2):** Stage 3 also runs client-side, but now in TypeScript in the Vue Pinia store (`frontend/src/stores/analysis.ts`). The `getPrioritizedData()` function implements R's Type 7 quantile algorithm:

```typescript
// R's Type 7 quantile — identical to R's default quantile()
function quantile(values: number[], p: number): number {
  const sorted = [...values].sort((a, b) => a - b)
  const n = sorted.length
  const h = (n - 1) * p
  const lo = Math.floor(h)
  const hi = Math.ceil(h)
  if (lo === hi) return sorted[lo]
  return sorted[lo] + (h - lo) * (sorted[hi] - sorted[lo])
}
```

The filtering logic is the same: for each group, compute the Nth percentile cutoff for AGR and AFC, then keep rows where AGR >= cutoff AND |AFC| >= cutoff.

**Why client-side?** The backend returns all Stage 1 and Stage 2 results. The frontend can re-apply Stage 2 and 3 with different slider values instantly without re-running the pipeline. This is the same pattern as v1 Shiny, just in TypeScript instead of R reactives.

---

## The Metrics: Nothing Changed

| Metric | Formula | Same in both? |
|--------|---------|--------------|
| **Gene Ratio (GR)** | n_de_genes_in_pathway / n_total_genes_in_pathway | Yes |
| **AGR (Absolute Gene Ratio)** | GR_up + \|GR_down\| | Yes |
| **AFC (Average Fold Change)** | sum(\|log2FC\|) / n_de_genes_total | Yes |
| **PIS (Pathway Impact Score)** | AGR * AFC | Yes |

---

## Orchestration: How the Pipeline Runs

### In v1 (R Shiny)

1. User uploads file in Shiny UI
2. `run_single_file()` in `original-build/app/app.R` calls `run_reactome_analysis()` synchronously
3. R blocks the Shiny session until analysis completes
4. Results stored in `rv$file_queue[[file_id]]$results` (Shiny reactiveValues)
5. `rebuild_combined_all()` stacks all completed results into `rv$combined_all`
6. Reactive expressions re-filter on slider changes

### In v2 (Vue + FastAPI)

1. User uploads file in Vue UI → `POST /analysis/upload` (saves to disk)
2. User clicks Run → `POST /analysis/run` creates an `AnalysisJob` DB record and dispatches `run_pipeline()` in a background thread via `asyncio.to_thread()`
3. Frontend polls `GET /analysis/{job_id}/status` every 1.5 seconds
4. When complete, frontend fetches `GET /analysis/{job_id}/results` — full results stored as JSONB in the `analysis_jobs` table
5. Results stored in Pinia store (`combinedResults` Map keyed by group name)
6. Computed properties + filter functions re-filter on slider changes

**Key difference:** v1 blocks the UI during analysis (Shiny's single-threaded model). v2 runs analysis in a background thread — the UI stays responsive and shows progress updates.

---

## Data Structures: R Lists vs. Python Dicts

### Pipeline Results

**R** returns a nested list from `run_reactome_analysis()`:
```r
result$all_pathways_raw         # data.frame — all pathway-direction pairs
result$pathway_level            # data.frame — quality-gated summaries
result$pathway_results_filtered # data.frame — Stage 2 filtered
result$summary_stats            # list — counts
result$hierarchy                # data.frame
result$gmt_list                 # named list
```

**Python** returns a JSON-serializable dict from `run_pipeline()`:
```python
{
  "summary": {                    # Counts and metadata
    "species", "reactome_ver", "padj_thresh",
    "n_input_genes_up", "n_input_genes_down", "n_input_genes_total",
    "n_pathways_tested", "n_pathways_quality_gate", "n_pathways_stage2"
  },
  "enrichment_raw": [...],       # List of dicts — all pathway-direction pairs
  "summary_all": [...],          # List of dicts — all tested pathways
  "summary_filtered": [...],     # List of dicts — after Stage 1
  "summary_stage2": [...],       # List of dicts — after Stage 2
  "hierarchy": [...]             # List of dicts
}
```

DataFrames are converted to lists of dicts (`df.to_dict(orient="records")`) with NaN replaced by `null` for JSON. The frontend receives this as typed TypeScript objects.

### Reactome Data

**R** `load_prebuilt_reactome()` returns:
```r
list(hierarchy = data.frame(...), gmt_list = list(pathway_name = c("GENE1", "GENE2", ...)))
```

**Python** equivalent:
```python
hierarchy: pd.DataFrame  # from load_hierarchy()
gmt: dict[str, list[str]]  # from load_gmt(), e.g. {"Signal Transduction": ["EGFR", "KRAS", ...]}
```

---

## UI State: Shiny reactiveValues vs. Pinia Store

| Shiny (v1) | Pinia Store (v2) | Purpose |
|------------|-----------------|---------|
| `rv$file_queue` | `queue` (ref) | List of uploaded files with status |
| `rv$combined_all` | `combinedResults` (Map) | Completed analysis results |
| `rv$groups` | `groups` (computed) | Group names from results |
| `rv$group_colors` | Managed by `useColorSystem` composable | Auto-generated palette |
| `input$agr_threshold` | `agrThreshold` (ref) | Stage 2 AGR slider |
| `input$afc_threshold` | `afcThreshold` (ref) | Stage 2 AFC slider |
| `input$percentile` | `percentile` (ref) | Stage 3 percentile slider |
| `enriched_data()` reactive | `getEnrichedData()` function | Stage 2 filtered rows |
| `prioritized_data()` reactive | `getPrioritizedData()` function | Stage 3 filtered rows |
| `rv$analysis_complete` | `hasResults` (computed) | Any results available? |

---

## Auth: Cookies vs. Tokens

**v1:** Browser cookie `sp_session` → Shiny reads via JavaScript → `mod_api.R` sends as `Authorization: Bearer` header → FastAPI validates against `sessions` table.

**v2:** `POST /auth/login` returns a JWT-style token → stored in `localStorage('sp_token')` → Axios interceptor attaches `Authorization: Bearer` header automatically → on 401, token is cleared and user is redirected to login.

Both use bcrypt for password hashing and the same role-based access (user/admin).

---

## Running the Current Build (Vue + FastAPI)

```bash
cp .env.example .env        # Edit if needed (defaults work for dev)
docker compose up --build    # Frontend at http://localhost:7002
```

### Local development (no Docker)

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

### Environment variables (.env)

```
POSTGRES_DB=superpathway_v2
POSTGRES_USER=spuser
POSTGRES_PASSWORD=changeme
ADMIN_EMAIL=admin@aol.com
ADMIN_PASSWORD=password
SECRET_KEY=change-this-in-production
```

## Running the Original Build (R Shiny)

```bash
cd original-build
cp .env.example .env
docker-compose up --build    # Shiny app at http://localhost:7000
```

Both builds can run simultaneously — they use different ports (7000 vs 7002) and different databases (`superpathway` vs `superpathway_v2`). The v1 Shiny container mounts `../database/reactome` as a read-only volume for prebuilt Reactome data.

---

## What You Don't Need Anymore

If you're working exclusively in v2, you don't need:

- **R or RStudio** — No R runtime required
- **AnnotationDbi, org.Hs.eg.db, org.Mm.eg.db** — Gene ID conversion was only needed for raw Reactome parsing; prebuilt data already has symbols
- **ComplexHeatmap, circlize, pheatmap** — Charts are now Plotly.js in the browser
- **Shiny, shinydashboard, shinyWidgets** — UI is Vue 3
- **httr2** — API calls use Axios (TypeScript)

The only R dependency that still exists is `generate_prebuilt_data.R`, which is a one-time offline script to rebuild the prebuilt Reactome CSV/GMT files. You'd only run it when a new Reactome version is released.

---

## Summary

The science didn't change. The same DE file goes through the same stages and produces the same pathways with the same metrics. What changed is the technology:

- **R functions → Python functions** (pandas/numpy instead of dplyr/tidyr)
- **Shiny reactives → Vue/Pinia reactivity** (same concept, different framework)
- **Synchronous single-thread → Async with background threads** (UI stays responsive)
- **In-memory results → JSONB in PostgreSQL** (results persist across sessions)
- **Server-rendered plots → Client-side Plotly.js** (interactive charts in the browser)

If you could read the R pipeline, you can read the Python pipeline — the function names and data flow are intentionally parallel.
