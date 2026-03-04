> **Note:** This file will be removed from the public repository.

# Automated SuperPathway Analysis App — Complete Reference

## Executive Summary

This application performs super-pathway enrichment analysis using Reactome pathway data, supporting:
1. **Direct Reactome integration** — no MsigDB dependency
2. **Multiple species** — Human and Mouse with species-specific annotation databases
3. **Multiple Reactome versions** — V91–V95 with pre-built data for instant loading
4. **Automated 3-tier hierarchy** — P1 (Super-pathway) / C1 (Subcategory) / CAll (Terminal pathway)
5. **Interactive Shiny app** — file upload, parameter tuning, visualization, and export

---

## Part 1: Current State (What's Built)

### Implemented Modules

| Module | File | Lines | Purpose |
|--------|------|-------|---------|
| Reactome Download | `R/reactome_download.R` | 328 | Download + cache raw Reactome files |
| Reactome Parser | `R/reactome_parser.R` | 509 | Parse PE mapping + pathway relations |
| Hierarchy Builder | `R/hierarchy_builder.R` | 323 | Build 3-tier P1/C1/CAll structure |
| GMT Builder | `R/gmt_builder.R` | 291 | Generate/read/write pathway-to-gene GMT files |
| Analysis Pipeline | `R/reactome_analysis.R` | 680 | Full enrichment + species validation + padj enforcement |
| Enrichment | `R/enrichment.R` | 92 | Gene ratio calculation per pathway per direction |
| Summary & Filter | `R/summarize.R` | ~230 | Pathway-level summary + quality_gate() + filter_pathways() |
| Utilities | `R/utils.R` | 139 | Gene ratio formula, column detection, color palette |
| Plotting | `R/plotting_script.R` | 797 | Visualization functions (heatmaps, lollipops) |
| Shiny App | `app/app.R` | ~7,200 | Blue/slate UI, horizontal top nav, scroll animations, Pathway Browser, 3-stage pipeline |
| Launch Script | `run_app.R` | 15 | Cross-environment launcher (RStudio/console/terminal) |

### Pre-built Data (Committed to Git)

The 3-tier hierarchy and GMT files are pre-generated for each version × species combination. The app loads these instantly instead of parsing the ~175–196 MB raw files at runtime.

```
database/reactome/
  V91/ through V95/                       # Each version directory contains:
    NCBI2Reactome_PE_All_Levels.txt       (168-196MB — gitignored)
    ReactomePathwaysRelation.txt          (593-611KB — gitignored)
    prebuilt/
      mouse_hierarchy.csv                 # 3-tier hierarchy (committed)
      mouse_gmt.gmt                       # UNFILTERED GMT gene sets (committed)
      human_hierarchy.csv
      human_gmt.gmt
```

**GMT files are unfiltered on disk:** All terminal pathways are included (min_genes=1, no max). This preserves user flexibility — the quality gate (pathway size ≥ 10, DE genes ≥ 2) is applied after enrichment, not at load time.

### Reactome Data Sources

| Version | Raw Data URL | Release Date |
|---------|-------------|--------------|
| Current | `https://reactome.org/download/current/` | Rolling |
| V91 | `https://download.reactome.org/91/` | Nov 30, 2024 |
| V92 | `https://download.reactome.org/92/` | 2024 |
| V93 | `https://download.reactome.org/93/` | 2024 |
| V94 | `https://download.reactome.org/94/` | 2024 |
| V95 | `https://download.reactome.org/95/` | Current as of Feb 2025 |
| Archived | `https://download.reactome.org/{VERSION}/` | V60, V65, V70+ available |

Only two raw files are needed per version:
- `NCBI2Reactome_PE_All_Levels.txt` — gene symbols, pathway IDs, pathway names, species (all in one file)
- `ReactomePathwaysRelation.txt` — parent-child hierarchy

### Version Comparison — Mouse

| Metric | V91 | V92 | V93 | V94 | V95 |
|--------|-----|-----|-----|-----|-----|
| Terminal pathways | 1,170 | 1,183 | 1,189 | 1,201 | 1,201 |
| Super-pathways | 27 | 28 | 28 | 28 | 28 |
| Subcategories | 145 | 148 | 149 | 149 | 149 |
| Unique genes | 8,583 | 8,731 | 8,744 | 8,695 | 8,778 |
| Raw file rows | 1,072,200 | 1,127,729 | 1,206,607 | 1,193,340 | 1,245,764 |

### Version Comparison — Human

| Metric | V91 | V92 | V93 | V94 | V95 |
|--------|-----|-----|-----|-----|-----|
| Terminal pathways | 1,850 | 1,915 | 1,933 | 1,903 | 1,963 |
| Super-pathways | 29 | 29 | 29 | 29 | 29 |
| Subcategories | 176 | 184 | 185 | 186 | 186 |
| Unique genes | 10,082 | 11,213 | 11,199 | 10,173 | 11,230 |

---

## Part 2: Architecture

### Project Structure

```
SuperPathwayAnalysis/
├── R/
│   ├── reactome_download.R       # Download + cache raw Reactome files
│   ├── reactome_parser.R         # Parse PE mapping, pathway relations, load data
│   ├── hierarchy_builder.R       # Build 3-tier hierarchy from parsed data
│   ├── gmt_builder.R             # Create/read/write GMT gene set files
│   ├── reactome_analysis.R       # Main analysis pipeline + prebuilt loader
│   ├── enrichment.R              # Pathway enrichment calculations (UP/DOWN)
│   ├── summarize.R               # Pathway-level summary + quality_gate() + filter_pathways()
│   ├── utils.R                   # Gene ratio formula, column detection, colors
│   ├── plotting_script.R         # Visualization functions
│   ├── load_data.R               # Legacy data loading helpers
│   ├── run_analysis.R            # Legacy analysis runner
│   ├── visualize.R               # Legacy visualization helpers
│   └── report_generation.R       # Report generation functions
│
├── app/
│   └── app.R                     # Shiny application (single-file, ~7,200 lines)
│
├── database/
│   ├── SuperParentPathwayTable.csv   # Legacy hierarchy (for reference)
│   ├── msigdb_v2024.1.Mm_GMTs/      # Legacy MSigDB files (for reference)
│   └── reactome/
│       ├── V91/prebuilt/             # Pre-built data (committed)
│       ├── V92/prebuilt/
│       ├── V93/prebuilt/
│       ├── V94/prebuilt/
│       └── V95/prebuilt/
│
├── generate_prebuilt_data.R      # Script to regenerate prebuilt files
├── run_app.R                     # Cross-environment app launcher
├── AUTOMATED_APP_PLAN.md         # This file
├── .gitignore                    # Excludes raw .txt files (>100MB)
├── DESCRIPTION                   # R package metadata
└── NAMESPACE
```

### Analysis Pipeline Flow

```
User uploads DE data + selects Species + Reactome Version
                          │
                          ▼
           ┌──────────────────────────────┐
           │  load_prebuilt_reactome()    │  Instant load from prebuilt/
           │  (V91-V95) x (mouse|human)  │  Falls back to raw parsing
           └──────────┬───────────────────┘
                      │
              ┌───────┴───────┐
              │               │
          hierarchy      gmt_list (ALL pathways, unfiltered)
              │               │
              ▼               ▼
     create_pathway_mapping_from_hierarchy()
                      │
                      ▼
        calculate_pathway_enrichment()     ← Runs on ALL pathways
                      │
                      ▼
          create_pathway_summary()
                      │
                      ▼
     ┌────────────────────────────────────────────┐
     │  STAGE 1 — quality_gate() [FIXED]         │
     │  pathway size ≥ 10, DE genes ≥ 2          │
     │  + computes AGR, PIS                       │
     └──────────────────┬─────────────────────────┘
                        │
            rv$combined_all (QC-gated)
                        │
     ┌──────────────────┼──────────────────────────┐
     │                  │                           │
     ▼                  ▼                           ▼
  CSV export     ┌─────────────────────┐    ┌─────────────────────┐
  (filter_       │ STAGE 2 — Enrichment│    │ Scatter plot         │
   pathways())   │ Floor (reactive)    │    │ Gray dots = QC-only  │
                 │ AGR ≥ 0.2, AFC ≥ 0.5│    │ Colored = enriched   │
                 │ enriched_data()     │    │ Highlighted = prior. │
                 └────────┬────────────┘    └──────────────────────┘
                          │
               ┌──────────────────────┐
               │ STAGE 3 — Percentile │
               │ Prioritization       │
               │ (default 75th %ile)  │
               │ prioritized_data()   │
               │ prioritized_all_     │
               │   groups()           │
               └──────────┬───────────┘
                          │
                          ▼
              Heatmaps, Lollipops, Downloads
```

---

## Part 3: Analysis Pipeline — Detailed Steps

### Step 1-3: Load Data

**Prebuilt path (fast):** Load hierarchy CSV + GMT file from `database/reactome/{version}/prebuilt/`.

**Fallback path:** Download raw Reactome files → parse PE mapping → build hierarchy → create GMT with `min_genes=1, max_genes=NULL` (all pathways).

**Key point:** No size filtering happens at load time. The full unfiltered GMT (all ~1,201 mouse or ~1,963 human terminal pathways) enters the pipeline. This ensures the raw output contains every pathway regardless of size.

### Step 4: Process DE Data

Auto-detects columns in the uploaded DE file:
- **Gene column:** `gene`, `symbol`, `gene_symbol`, `Gene`, `SYMBOL`, `mgi_symbol`, `gene_name`, `GENE` (or falls back to first character column)
- **Fold change column:** `log2FC`, `log2FoldChange`, `avg_log2FC`, `logFC`, `FC`, `foldchange`
- **Adjusted p-value column (REQUIRED):** `padj`, `p_val_adj`, `FDR`, `adj.P.Val`, `qvalue`, `p.adjust`, `BH`, `fdr`, `adjusted_pvalue`

If no recognized padj column is found, `stop()` is called with a detailed error listing accepted column names and the user's actual columns.

**P-value filtering:** Only genes with `padj < padj_threshold` (default 0.05) are kept. Genes with NA p-values are excluded.

**Fold change auto-conversion:** If the detected column is `FC` or `foldchange` (raw fold change, not log2), the pipeline automatically converts to log2 scale via `log2()` and logs a message. Values ≤ 0 become NA with a warning.

### Step 4b: Species Validation

After DE data is loaded, the pipeline samples the first 100 gene names (length > 2 chars) and checks casing:
- **Mouse genes:** Title case (`Acta2`, `Il6`, `Jak2`) — expects >50% title case
- **Human genes:** ALL CAPS (`ACTA2`, `IL6`, `JAK2`) — expects >70% uppercase

If detected species doesn't match the user's selection, `stop()` is called with a clear error message. This prevents silent incorrect results from `toupper()` case-insensitive matching.

### Step 5: Create Pathway Mapping

Converts the 3-tier hierarchy into a flat mapping table: `pathway ↔ super_pathway ↔ subcategory`. Only pathways present in both the hierarchy and the GMT list are included.

### Step 6: Calculate Pathway Enrichment (`R/enrichment.R`)

For each pathway in the mapping:
1. Split DE genes into UP (`log2FC > 0`) and DOWN (`log2FC < 0`)
2. Call `calculate_gene_ratio_filtered()` separately for each direction
3. Record `gene_ratio_signed`: positive for UP, negative for DOWN
4. Track `sum_abs_fc` per direction — sum of `|log2FC|` for all DE genes in pathway (used later for AFC calculation in Step 7)

**Gene Ratio Formula** (`R/utils.R:calculate_gene_ratio_filtered`):
```
GR = n_de_genes_in_pathway / n_pathway_genes
```

- Uses case-insensitive matching: `toupper(de_genes) %in% toupper(pathway_genes)`
- Returns `NULL` if zero DE genes overlap the pathway (pathway excluded from raw results)
- Returns ALL non-zero overlaps without any pre-filtering — no minimum thresholds applied here
- All filtering is deferred to the quality gate (Step 7b) and enrichment pipeline (Steps 7c–7d)

### Step 7: Create Pathway Summary (`R/summarize.R:create_pathway_summary`)

Aggregates the raw UP/DOWN rows into pathway-level summaries:
- `gene_ratio` = sum of `gene_ratio_signed` (net: UP positive + DOWN negative)
- `gene_ratio_up` = `n_de_genes_up / n_pathway_genes` (always positive)
- `gene_ratio_down` = `-(n_de_genes_down / n_pathway_genes)` (always negative)
- `afc` = `sum_abs_fc / n_de_genes_total` — Average Fold Change (magnitude metric, computed from enrichment step's `sum_abs_fc`)
- Separate gene lists: `up_DE_genes`, `down_DE_genes`, `all_DE_genes` (direction prefixes stripped during aggregation)
- Pathway name cleanup via hierarchy lookup tables (P1.Pathway, C1.Pathway, CAll.Pathway)

### Step 7b: Quality Gate & Derived Metrics (`R/summarize.R:quality_gate`)

**Stage 1 — Quality Gate (fixed, non-adjustable):**

| # | Criterion | Value |
|---|-----------|-------|
| 1 | Pathway size ≥ minimum | 10 genes |
| 2 | DE genes in pathway ≥ minimum | 2 genes |

After filtering, the function computes two derived columns:

- **AGR** (Absolute Gene Ratio) = `gene_ratio_up + |gene_ratio_down|` — measures breadth/range of change
- **PIS** (Pathway Impact Score) = `AGR × AFC` — composite metric combining range and magnitude

PIS ranks pathways by both how broadly and how intensely they are affected. Used for default ranking in the prioritized pathways table. Displayed as "PIS" in table headers and "Impact (PIS)" in hover text.

The result is stored as `rv$combined_all` in the app — the base dataset for all downstream reactives.

### Step 7c–7d: Enrichment Floor & Prioritization (reactive, in `app/app.R`)

**Stage 2 — Enrichment Floor (default: AGR ≥ 0.2 AND AFC ≥ 0.5):**

Applied reactively in the app via `enriched_data()` (single group) and within `prioritized_all_groups()` (all groups). Adjustable via Expert Settings: `input$expert_agr_floor` and `input$expert_afc_floor`.

**Stage 3 — Percentile Prioritization (default: 75th percentile):**

Among enriched pathways, keep those above the Nth percentile for BOTH AGR AND AFC. Applied reactively via `prioritized_data()` (single group) and `prioritized_all_groups()` (all groups, computed per-group). Adjustable via `input$afc_percentile` slider (50–95, step 5).

| Reactive | Scope | Stages Applied | Used By |
|----------|-------|---------------|---------|
| `enriched_data()` | Single group (`input$afc_group`) | Stage 2 | Scatter colored layer, centroids |
| `prioritized_data()` | Single group | Stage 2 + 3 | Scatter highlighted layer, pathways table |
| `prioritized_all_groups()` | All groups (per-group percentiles) | Stage 2 + 3 | Heatmaps, lollipops, downloads, browser overlay |

### Step 8: Filter Pathways for CSV Export (`R/summarize.R:filter_pathways`)

A convenience wrapper used for CLI/CSV export. Internally calls `quality_gate()` (Stage 1) then applies the enrichment floor (Stage 2: AGR ≥ threshold AND AFC ≥ threshold). Parameters:

| Parameter | Default | Description |
|-----------|---------|-------------|
| `max_pathway_size` | NULL (no limit) | Optional upper bound on pathway size |
| `agr_threshold` | 0.2 | Minimum AGR for enrichment floor |
| `afc_threshold` | 0.5 | Minimum AFC for enrichment floor |

**Direction handling:** UP and DOWN directions are shown wherever `gene_ratio_up > 0` or `gene_ratio_down < 0` — no boolean flags. The old `significant_up`/`significant_down` flags have been removed.

### Step 9: Save Results

Three CSV files are saved per analysis group:

| File | Content | What's included |
|------|---------|----------------|
| `{group}_All_Pathway_Results_Raw.csv` | Every pathway-direction with ≥1 DE gene overlap | ALL sizes, no filtering |
| `{group}_Pathway_Level_Summary_All.csv` | Pathway-level summaries (QC-gated, with AGR/PIS) | Stage 1 only (size ≥ 10, DE ≥ 2) |
| `{group}_Pathway_Level_Summary_Filtered.csv` | Pathways passing quality gate + enrichment floor | Stage 1 + Stage 2 |
| `Reactome_Hierarchy.csv` | Full 3-tier hierarchy reference | N/A |

---

## Part 4: UI Architecture (`app/app.R`)

### App Structure

| Section | Approx Lines | Content |
|---------|-------------|---------|
| Package loading | 1–45 | Libraries + R file sourcing |
| Color palette variables | 47–68 | Blue/slate/rose/indigo theme colors |
| Header/sidebar setup | 70–105 | Dashboard frame, hidden sidebar (for Shiny tab tracking) |
| `tags$head()` block | ~110–930 | Tailwind CDN config, full CSS stylesheet, animations |
| Tab-switching JS | ~930–1050 | `switchToTab()`, logo click handler, init |
| Scroll reveal JS | ~1050–1080 | Intersection Observer for scroll animations |
| Pathway Browser JS | ~1080–1590 | Tree rendering, search, enrichment overlay, detail panel |
| Top navigation bar | ~1620–1650 | Horizontal nav with step numbers |
| `tabItems()` | ~1650+ | Home, Upload, Super-Pathways, Sub-pathways, Lollipop, Explorer, Download |
| Server | ~3400+ | `reactiveValues`, observers, analysis logic, plot rendering |

### Navigation: Horizontal Top Nav (replaces sidebar)

The traditional shinydashboard sidebar is **hidden via CSS** (`display: none`) but kept in the DOM for Shiny's internal tab tracking. A custom horizontal top navigation bar provides the user-facing navigation:

```
Home | Step 1: Upload & Analyze | Step 2: Super-Pathways | Step 3: Sub-pathways |
     | Step 4: Lollipop Plots   | Step 5: Pathway Explorer | Step 6: Download
```

- Each tab (except Home) has a small "STEP N" label above the tab name
- Active tab: white text + blue underline (#2563eb)
- Tab switching handled by `switchToTab(tabName)` JS function that syncs:
  1. Top nav active state
  2. Hidden sidebar (for Shiny tab tracking)
  3. `Shiny.setInputValue('sidebar', tabName)`
  4. Scrolls to top

### Settings Location

Species selector, Reactome Version, and Advanced Settings (padj threshold + quality gate/enrichment floor info) are placed in the **Upload & Analyze tab** (not the sidebar). Advanced Settings are in a collapsible `<details>` block. Expert Settings (AGR Floor, AFC Floor overrides) are nested inside Advanced Settings in a second collapsible `<details>` block.

### CSS Architecture

- **Tailwind CSS v3** loaded via CDN with prefix `tw-` and `preflight: false` to avoid AdminLTE conflicts
- **shadcn design tokens** for consistent spacing and typography
- **Font:** Inter (body, weights 300–800) + JetBrains Mono (code)
- **AdminLTE overrides:** `.skin-black .main-header`, `.box`, `.btn`, `.form-control`, `.nav-tabs-custom`, `.shiny-notification`
- **Dark mode:** REMOVED — single light theme only
- **Sidebar:** Hidden via CSS (`.main-sidebar { display: none !important; }`)

### Color Palette (Blue/Slate Theme)

| Role | Color | Hex |
|------|-------|-----|
| Dark background / header / hero | Navy | `#0f172a` |
| Primary accent / buttons | Blue-600 | `#2563eb` |
| Light accent on dark bg | Blue-400 | `#60a5fa` |
| Data UP genes | Rose-600 | `#e11d48` |
| Data DOWN genes | Indigo-500 | `#6366f1` |
| Page background | Slate-100 | `#f1f5f9` |
| Card background | White | `#ffffff` |
| Card border | Slate-200 | `#e2e8f0` |
| Muted background | Slate-50 | `#f8fafc` |
| Body text | Navy | `#0f172a` |
| Muted text | Slate-500 | `#64748b` |
| Inactive sidebar text | Slate-400 | `#94a3b8` |
| Heatmap colors | Indigo-900 → White → Rose-800 | diverging scale |

### Animations

| Animation | CSS | Purpose |
|-----------|-----|---------|
| `fadeIn` | opacity 0→1, 0.3s | Tab pane entrance |
| `genePulse` | opacity + scale, 3s | Gene dots in funnel |
| `pipFade` | opacity + scale, 3s | Pathway pips in funnel |
| `blockPop` | opacity + scale, 3s | Super-pathway blocks in funnel |
| `.reveal` | translateY(40px)→0, 0.8s | Scroll-triggered fade up |
| `.reveal-left` | translateX(-60px)→0, 0.8s | Scroll-triggered slide from left |
| `.reveal-right` | translateX(60px)→0, 0.8s | Scroll-triggered slide from right |
| `.reveal-stagger` | Children stagger 0.1s each | Staggered child entrance |

Scroll animations triggered by **Intersection Observer** (threshold: 0.12, rootMargin: -40px bottom).

### Cards

- `.box`: `border-radius: 20px`, `border: none`, `overflow: visible` (important for dropdowns), shadow-only hover effect (no transform — avoids stacking context issues with dropdowns)
- `.info-box`: Compact (64px height, 14px radius), stacked vertically in analysis log column

### Home Page — Scroll-Based Storytelling (jeton.com-inspired)

**Section 1: Hero** (dark navy #0f172a background)
- Radial gradient overlay (no floating orbs)
- "REACTOME PATHWAY ENRICHMENT" subtitle (blue-400)
- "Super-Pathway Analysis" heading (clamp 2.5–4rem, weight 800)
- "Group thousands of differentially expressed genes into interpretable biological super-pathways."
- Get Started (blue pill button) + GitHub (ghost button)
- **Funnel visualization** — 4 stages in flexbox layout showing data distillation:
  1. **20,000+ Genes** — 12 grey scattered dots (5px, gene-cloud 90×72px)
  2. **~3,500 DE Genes** — 8 dots in rose (UP) + indigo (DOWN) (6px, deg-cloud 68×72px)
  3. **~2,000 Pathways** — 5 colored square pips (14px) + "AGR + AFC" sublabel
  4. **29 Super-Pathways** — 3 bold blue blocks (20px)
  - All visual containers 72px tall for baseline alignment
  - Stages connected by static CSS arrows (line + `::after` triangular arrowhead)

**Section 2: "HOW IT WORKS" Pipeline Steps**
- 5 alternating left/right step cards with scroll reveal animations:
  - Step 1: Upload Your Data (code block visual showing DE file format)
  - Step 2: Separate UP & DOWN (diverging bar chart — UP grows up, DOWN grows down from shared baseline via CSS grid)
  - Step 3: Measure Pathway Change (AGR + AFC formula cards)
  - Step 4: 3-Tier Hierarchy (tree diagram with real Reactome names: Metabolism→Lipid Metabolism/Amino Acid→FA Synthesis/Cholesterol/Branched/Urea Cycle; tier labels: "TIER 1 · Super-Pathway", "TIER 2 · Sub-Pathway", "TIER 3 · Pathway")
  - Step 5: Visualize & Explore (icon cards: Heatmaps, Lollipop, Explorer)

**Section 3: Super-Pathways constellation** — Interactive 29 super-pathway pills, dark navy background, click to expand C1 children (pure client-side JS)

**Section 4: CTA** — "Your data has a story. Let's find it." with Get Started button

**Section 5: Methodology & Credits**
- Custom `.methodology-card` CSS class (no AdminLTE `box()`)
- Left column: Equations 1-8 with professional mathematical notation (subscripts, summation bounds, ⊂ set notation)
- Right column: Developer card + collapsible citation card
- Below: 3-stage pipeline cards (QC Cutoff, Enrichment Cutoff, Pathway Prioritization)

### Upload Page

- File upload widget (accepts `.csv`, `.tsv`, `.txt`)
- Species selector + Reactome Version selector (moved from sidebar)
- Advanced Settings in collapsible `<details>` block:
  - Padj threshold (default 0.05)
  - Quality gate info text (fixed: pathway size ≥ 10, DE genes ≥ 2)
  - Enrichment cutoff info text (default: AGR ≥ 0.2, AFC ≥ 0.5)
  - **Expert Settings** (nested collapsible): AGR Floor override, AFC Floor override
- Example DE table showing expected format
- Accepted column names listed for gene, log2FC, and padj
- Run Analysis button
- **Analysis Log** — Split layout: log text on left (8 cols), info boxes on right (4 cols)
  - On success: green banner with check-circle icon ("Analysis Complete") + summary stats
  - Info boxes: QC-Passing Pathways, Groups, Super-pathways (stacked vertically, width 12)

### App Tabs

| Tab | Step | Purpose |
|-----|------|---------|
| Home | — | Pipeline overview + animated funnel + interactive constellation |
| Upload & Analyze | Step 1 | File upload, species/version, parameters, run analysis |
| Super-Pathways | Step 2 | Heatmap at super-pathway (P1) level — MGR and SGR |
| Sub-pathways | Step 3 | Heatmap at subcategory (C1) level within selected P1 |
| Lollipop Plots | Step 4 | Lollipop charts for individual pathway gene ratios |
| Pathway Explorer | Step 5 | Tree browser + Pathway Change scatter (AGR vs AFC with quadrants, centroids, PIS) |
| Download | Step 6 | Export filtered/raw CSV, summary CSV, and all plots as ZIP |

### Download Tab (Step 6)

**Conditional visibility:** Uses `conditionalPanel(condition = "output.analysis_done")` — before analysis, shows a "No Results Yet" message with a link back to Upload. After analysis, shows download buttons and analysis summary.

**Data Files (CSV):**
| Button ID | Content | Guard |
|-----------|---------|-------|
| `download_filtered_csv` | Prioritized pathways (Stage 2 + 3) | `req(prioritized_all_groups())` |
| `download_all_csv` | QC-passing pathways (Stage 1 only) | `req(rv$combined_all)` |
| `download_summary_csv` | Per-group summary + pipeline metadata | `req(prioritized_all_groups())` |

**All Plots (ZIP) — `download_all_plots`:**
- Super-pathway heatmap (PDF) — mean gene ratios across groups
- Sub-pathway heatmap (PDF) — subcategory-level detail
- Per-group lollipop plots (PDF each) — UP/DOWN gene ratios by pathway
- All wrapped in `tryCatch()` for resilience; bundled via `zip()`

**Analysis Summary panel** (`download_summary_info` renderUI): Species, Reactome version, groups analyzed, prioritized/QC-passing pathway counts, super-pathway count, Stage 2 floors (AGR/AFC), Stage 3 percentile, timestamp.

### Pathway Browser (Step 5)

Full client-side tree browser with:
- **Search** — Find genes or pathways by name
- **3-tier tree** — P1 → C1 → CAll, expandable/collapsible
- **Gene detail panel** — Click a terminal pathway to see all genes, with UP/DOWN/DE highlighting
- **Enrichment overlay** — After analysis, overlay gene ratios on the tree with UP/DOWN/MIXED badges
- **Stats bar** — Shows count of super-pathways, sub-pathways, terminal pathways
- **Enrichment group selector** — Native `<select>` with array-safety fix (handles single-group edge case where R sends a string instead of array)

### Pathway Change Scatter (within Pathway Explorer)

Plots QC-passing terminal pathways for a selected group on a 2D scatter with **3-layer rendering** reflecting the enrichment pipeline stages.

**Axes:**
- **X-axis**: "Range of Change (AGR)" — the Absolute Gene Ratio (AGR = GR-UP + |GR-DOWN|), i.e., breadth of change
- **Y-axis**: "Magnitude of Change (AFC)" — the Average Fold Change, i.e., intensity of change
- Definitions linked to Methodology section on Home tab (Eq. 6–8)

**3-Layer Scatter Rendering:**
| Layer | Source | Appearance | Alpha |
|-------|--------|------------|-------|
| 1. QC-only | `afc_plot_data()` (all QC-passing) | Gray dots | 0.3 |
| 2. Enriched | `enriched_data()` (Stage 2 passing) | Colored by super-pathway | 0.5 |
| 3. Prioritized | `prioritized_data()` (Stage 3 passing) | Colored, highlighted | 0.9 |

**Reference lines on scatter:**
- **Solid gray lines** (`#94a3b8`) — Stage 2 enrichment cutoff (AGR and AFC thresholds)
- **Dashed blue lines** (`#3b82f6`) — Stage 3 percentile cutoffs (computed from enriched data)

**Toolbar** (with labeled sections: GROUP / PRIORITIZATION / OVERLAYS):
- **Group** — dropdown to select analysis group
- **Prioritization** — percentile slider (50th–95th, step 5, default 75th)
- **Stage counts** — text showing "N enriched, M prioritized of K QC-passing"
- **Overlays** — Quadrants and Centroids checkboxes
- Customize Colors button (palette mode or highlight mode with colourpicker per super-pathway)
- Plot (PDF) and CSV download buttons

**Color customization panel** (toggle via "Customize Colors" button):
- **Palette mode** — choose from Set2, Paired, Dark2, Set1, Set3, Pastel1; preview grid shows color-to-pathway mapping
- **Highlight mode** — pick one super-pathway to highlight in a chosen color; all others shown in a base color
- Bug fix: highlight dropdown uses `observeEvent(rv$combined_all)` to prevent circular dependency

**Quadrant annotations** (toggle: `afc_show_quadrants`):
- Median-based dividing lines (dotted, `#cbd5e1`) — adapts to each dataset
- Four corner labels: "High/Low AGR × High/Low AFC"
- Muted italic text (`#94a3b8`, size 2.8)

**Super-pathway centroid overlay** (toggle: `afc_show_centroids`):
- Computes mean AGR and mean AFC per super-pathway from **enriched** pathways
- Displayed as filled diamonds (shape 18, size 6) colored by super-pathway palette
- Labels via `ggrepel::geom_text_repel()` with `max.overlaps = 29`
- Hover text shows: super-pathway name, "centroid", mean AGR, mean AFC, pathway count

**Prioritized pathways table** (below scatter, always visible):
- Columns: Pathway, Super-pathway, Sub-pathway, AGR, AFC, #DE Genes, PIS
- Default sorted by PIS descending
- Shows `prioritized_data()` result (Stage 2 + 3 filtered)

**Footnote**: "Each point is a terminal pathway (unfiltered). Point size reflects DE gene count. Hover for details. See Methodology (Eq. 6–8) for definitions."

**PDF download** mirrors all interactive features (3-layer rendering, floor lines, percentile lines, quadrant annotations, centroids) based on current toggle states.

---

## Part 5: Key Functions Reference

### Core Pipeline

```r
# Main entry point — called from app
run_reactome_analysis(
  de_data,                    # data.frame of DE results
  species = "mouse",          # "human" or "mouse"
  reactome_version = "V95",   # "V91" through "V95"
  padj_threshold = 0.05,      # Required — padj column must exist
  max_pathway_size = NULL,    # Optional upper bound (applied at filter step)
  agr_threshold = 0.2,       # Stage 2 enrichment floor: min AGR
  afc_threshold = 0.5,       # Stage 2 enrichment floor: min AFC
  group_name = "Analysis"
)
# Returns: list(all_pathways_raw, pathway_level_unfiltered, pathway_level,
#               pathway_results_filtered, summary_stats, hierarchy,
#               gmt_list, output_directory)
# pathway_level = QC-gated (Stage 1) with agr/pis columns → becomes rv$combined_all
# pathway_level_unfiltered = pre-quality-gate data
# pathway_results_filtered = Stage 1 + Stage 2 (for CSV export)
```

### Data Loading

```r
# Load pre-built hierarchy + GMT (fast path)
load_prebuilt_reactome(version = "V95", species = "mouse")
# Returns: list(hierarchy, gmt_list) or NULL if not found

# Load from raw files (fallback)
load_reactome_data(species = "mouse", cache_dir = "database/reactome/V95")
# Returns: list(pe_mapping, pathway_relations, pathway_names, species, version)
```

### Gene Ratio Calculation

```r
# Core formula — returns ALL non-zero overlaps, no pre-filtering
calculate_gene_ratio_filtered(de_genes, pathway_genes, gene_column = "gene")
# gene_ratio = n_de_genes_in_pathway / n_pathway_genes
# Returns: list(gene_ratio, n_de_genes, n_pathway_genes, de_genes) or NULL
```

### Enrichment

```r
# Calculates UP and DOWN gene ratios for all pathways
calculate_pathway_enrichment(de_results_all, pathway_mapping, pathway_gene_list)
# Calls calculate_gene_ratio_filtered() separately for UP (log2FC > 0) and DOWN (log2FC < 0)
# Also tracks sum_abs_fc per direction for AFC calculation
# Returns: data.frame with gene_ratio_signed (positive UP, negative DOWN), sum_abs_fc
```

### Summary & Filtering

```r
# Aggregate UP+DOWN into pathway-level net enrichment
# Also computes AFC from sum_abs_fc if available
create_pathway_summary(all_pathways_raw, full_pathway_table)
# Output columns include: up_DE_genes, down_DE_genes, all_DE_genes, afc

# Stage 1 — Quality Gate (fixed: size >= 10, DE >= 2, computes agr/pis)
quality_gate(pathway_level)
# Returns: filtered data.frame with added agr, pis columns

# Convenience wrapper for CLI/CSV export (calls quality_gate + enrichment floor)
filter_pathways(
  pathway_level,
  max_pathway_size = NULL,     # Optional upper bound on pathway size
  agr_threshold = 0.2,        # Stage 2: min AGR
  afc_threshold = 0.5         # Stage 2: min AFC (skipped if afc column absent)
)
# Directions shown where gene_ratio_up > 0 or gene_ratio_down < 0
```

### Building & Export

```r
# Build 3-tier hierarchy from parsed data
build_pathway_hierarchy(reactome_data)

# Create GMT gene sets (unfiltered for prebuilt files)
create_gmt_list(reactome_data, terminal_only = TRUE, min_genes = 1, max_genes = NULL, use_pathway_names = TRUE)

# Read/write GMT files
read_gmt_file("path/to/file.gmt")
write_gmt_file(gmt_list, "path/to/file.gmt")

# Export hierarchy
export_hierarchy_csv(hierarchy, "path/to/hierarchy.csv")
```

---

## Part 6: Key Design Decisions

### 3-Tier Hierarchy
- **P1 (Super-pathway):** Root ancestor — e.g., "Immune System", "Metabolism"
- **C1 (Subcategory):** Direct child of P1 — e.g., "Adaptive Immunity", "Lipid Metabolism"
- **CAll (Terminal):** Leaf pathway with genes — e.g., "BCR Signaling", "Fatty Acid Beta-Oxidation"
- Reactome has up to 11 levels; the 3-tier collapse preserves the most useful granularity

### 3-Stage Enrichment Pipeline (Design Principle)
Pathway filtering is organized into three progressive stages, each with a clear role:

1. **Stage 1 — Quality Gate** (`quality_gate()`, fixed): Removes pathways with insufficient data (size < 10 or DE genes < 2). Computes AGR and PIS. Applied once in the backend; result stored as `rv$combined_all`.
2. **Stage 2 — Enrichment Floor** (reactive, adjustable via Expert Settings): Keeps pathways with AGR ≥ 0.2 AND AFC ≥ 0.5 (defaults). Applied reactively in the app.
3. **Stage 3 — Percentile Prioritization** (reactive, user slider): Among enriched pathways, keeps those above the Nth percentile for BOTH AGR AND AFC. Default 75th. Applied reactively per group.

No filtering happens before enrichment calculation — `calculate_gene_ratio_filtered()` returns ALL non-zero overlaps. The raw "All Pathway Results" CSV contains every pathway that had any DE gene overlap, regardless of size.

### No Size Filtering at Load Time
The GMT files are loaded fully unfiltered (all terminal pathways, including those with 1–9 genes). The quality gate (size ≥ 10) is applied after enrichment, not at load time. This means:
- Raw "All Pathway Results" includes pathways of ALL sizes
- QC-gated results exclude small pathways
- Users get complete visibility into the data

### Species Filtering
Reactome raw files contain all species. Filtering by `R-HSA-*` (human) or `R-MMU-*` (mouse) pathway ID prefixes happens during parsing. Gene symbol conversion uses `org.Hs.eg.db` / `org.Mm.eg.db` annotation packages.

### Species Mismatch Detection (Step 4b)
After DE data is loaded, the pipeline samples the first 100 gene names and checks casing — mouse genes use title case (`Acta2`, `Il6`), human genes use ALL CAPS (`ACTA2`, `IL6`). If the detected species doesn't match the user's selection, `stop()` is called with a clear error message. This prevents silent incorrect results from `toupper()` case-insensitive matching.

### Adjusted P-value Required
The padj column is mandatory. If no recognized column is found (`padj`, `p_val_adj`, `FDR`, `adj.P.Val`, `qvalue`, `p.adjust`, `BH`, `fdr`, `adjusted_pvalue`), the analysis stops with an error listing the user's actual columns. Genes are filtered by `padj < 0.05` (configurable threshold).

### Direction Handling
UP and DOWN directions are shown wherever the gene ratio is non-zero: `gene_ratio_up > 0` for UP, `gene_ratio_down < 0` for DOWN. The old `significant_up`/`significant_down` boolean flags have been removed. All underlying data (gene ratios, counts, gene lists) is preserved — the 3-stage pipeline filters at the pathway level, not the direction level.

### UI Framework
The Shiny app uses `shinydashboard` (AdminLTE base) with Tailwind CSS v3 loaded via CDN (`tw-` prefix, `preflight: false` to avoid AdminLTE conflicts) and shadcn design tokens. Horizontal top navigation replaces the sidebar. Color palette: blue-600 (#2563eb) primary, navy (#0f172a) dark, rose-600 (#e11d48) for UP genes, indigo-500 (#6366f1) for DOWN genes. Page bg slate-100 (#f1f5f9).

---

## Part 7: Adding a New Reactome Version

To add a new version (e.g., V96):

```bash
# 1. Create directory
mkdir -p database/reactome/V96

# 2. Download raw files
curl -o database/reactome/V96/NCBI2Reactome_PE_All_Levels.txt \
     "https://download.reactome.org/96/NCBI2Reactome_PE_All_Levels.txt"
curl -o database/reactome/V96/ReactomePathwaysRelation.txt \
     "https://download.reactome.org/96/ReactomePathwaysRelation.txt"

# 3. Add version to generate_prebuilt_data.R versions list, then run:
Rscript generate_prebuilt_data.R

# 4. Update app/app.R selectInput choices to include V96
# 5. Commit the prebuilt/ directory (raw files are gitignored)
```

---

## Part 8: Launch Setup

### `run_app.R` — Cross-Environment Launcher

```r
# Works from RStudio Run button, console, or terminal
if (requireNamespace("rstudioapi", quietly = TRUE) && rstudioapi::isAvailable()) {
  setwd(dirname(rstudioapi::getActiveDocumentContext()$path))
} else {
  if (!file.exists("app/app.R")) {
    stop("Please run from the project root directory")
  }
}
shiny::runApp("app", launch.browser = TRUE)
```

### Required R Packages

```r
# Core
shiny, shinydashboard, shinyWidgets, colourpicker

# Data manipulation
dplyr, tidyr, readr

# Visualization
ggplot2, plotly, RColorBrewer, scales, DT, ggrepel

# Bioinformatics
AnnotationDbi, org.Mm.eg.db (mouse), org.Hs.eg.db (human)
```

---

## Part 9: Completed Features

- [x] Reactome download + caching system
- [x] PE mapping parser with species filtering
- [x] Pathway relations parser
- [x] 3-tier hierarchy builder (P1/C1/CAll)
- [x] GMT builder (create, read, write) — unfiltered on disk
- [x] Full analysis pipeline (enrichment, summary, filtering)
- [x] Pre-built data for V91, V92, V93, V94, and V95
- [x] Reactome version selector wired up in app (V91–V95)
- [x] Species selector (human/mouse) functional
- [x] Shiny app with upload, parameters, results, heatmap, export
- [x] .gitignore for raw data files
- [x] Gene symbol validation — species mismatch detection (`stop()` on mismatch in Step 4b)
- [x] Adjusted p-value column required — analysis stops if no padj column found
- [x] Pipeline verification — gene ratio, enrichment, summary, filtering all verified
- [x] Removed hidden adaptive pre-filter from `calculate_gene_ratio_filtered()`
- [x] Moved pathway size filtering from GMT load time to `filter_pathways()`
- [x] Robust launch script (`run_app.R`)
- [x] **UI redesign: Blue/Slate theme** — replaced violet/zinc and peach/cream palettes
- [x] **Horizontal top navigation** — sidebar hidden, custom top nav with step numbers (Step 1–6)
- [x] **Settings moved to Upload tab** — species, version, advanced settings in collapsible details
- [x] **Renamed Level 1/Level 2** → Super-Pathways / Sub-pathways throughout app
- [x] **Removed all purple** — systematically replaced ~60+ purple color references
- [x] **Removed dark mode** — single light theme
- [x] **Home page: Scroll-based storytelling** (jeton.com-inspired) with 5 sections
- [x] **Animated funnel visualization** — 5-stage pipeline (Genes → DE Genes → Pathways → Super-Pathways → Interpretation/Gene Ratio) with flowing particle arrows
- [x] **Scroll reveal animations** — Intersection Observer with `.reveal`, `.reveal-left`, `.reveal-right`, `.reveal-stagger` classes
- [x] **Tab entrance animation** — opacity-only `fadeIn` (no transform to avoid stacking context issues)
- [x] **Green "Analysis Complete" banner** — split log with green success box, check-circle icon
- [x] **Info box layout fix** — stacked vertically (width 12) instead of cramped side-by-side
- [x] **Dropdown overflow fix** — `.box { overflow: visible }`, `.selectize-dropdown { z-index: 10000 }`, `.selectize-dropdown-content { max-height: 320px; overflow-y: auto }`
- [x] **Stacking context fix** — removed `transform` from `.box:hover` and `fadeInUp` animation to prevent dropdown clipping
- [x] **Enrichment group selector fix** — JS array-safety check for single-group edge case
- [x] **Pathway Browser** — interactive tree with search, enrichment overlay, gene detail panel
- [x] **Download tab fix** — all download buttons now functional:
  - `conditionalPanel` shows "No Results Yet" before analysis, download content after
  - `req()` guards on all download handlers prevent silent failures
  - `download_all_csv` handler exports all unfiltered pathway results
  - `download_summary_csv` handler exports per-group summary statistics
  - `download_all_plots` handler generates super-pathway heatmap PDF, sub-pathway heatmap PDF, and per-group lollipop PDFs bundled into a ZIP
  - `download_summary_info` renderUI shows analysis metadata (species, version, gene counts, thresholds, timestamp)

- [x] **Pathway Impact Score (PIS)** — composite metric `AGR × AFC` (Eq. 8 in methodology); displayed in hover text ("Impact (PIS)") and table headers; default table ranking
- [x] **Quadrant annotations** — toggle checkbox adds median-based dotted lines + 4 corner labels (High/Low AGR × High/Low AFC) to Pathway Change scatter; mirrored in PDF download
- [x] **Super-pathway centroid overlay** — toggle checkbox displays mean AGR/AFC per super-pathway from enriched data as filled diamonds (shape 18) with ggrepel labels; hover shows centroid stats; mirrored in PDF download
- [x] **Pipeline: AFC support** — `enrichment.R` tracks `sum_abs_fc` per direction; `summarize.R` computes `afc = sum_abs_fc / n_de_genes_total`
- [x] **Pipeline: Gene list column renames** — `overlapping_genes_up` → `up_DE_genes`, `overlapping_genes_down` → `down_DE_genes`, `overlapping_genes_all` → `all_DE_genes`; direction prefixes stripped during aggregation
- [x] **Pipeline: FC auto-conversion** — `reactome_analysis.R` auto-converts raw `FC`/`foldchange` columns to log2 scale
- [x] **Highlight dropdown fix** — changed `observe()` → `observeEvent(rv$combined_all)` to break circular dependency that reset highlight selection to "Autophagy"
- [x] **Toolbar section labels** — small uppercase labels (GROUP / PRIORITIZATION / OVERLAYS) above each toolbar control group
- [x] **Scatter axis labels updated** — X: "Range of Change (AGR)", Y: "Magnitude of Change (AFC)"; concise footnote referencing Methodology Eq. 6–8
- [x] **3-Stage Enrichment Pipeline** (Feb 2026):
  - `quality_gate()` added to `summarize.R` — fixed Stage 1 filter (size ≥ 10, DE ≥ 2), computes AGR/PIS
  - `run_reactome_analysis()` now returns `pathway_level` (QC-gated) and `pathway_level_unfiltered`
  - `filter_pathways()` rewritten — convenience wrapper calling `quality_gate()` + enrichment floor (AGR/AFC thresholds)
  - Old params removed: `min_pathway_size`, `min_de_genes`, `min_effect_size` → replaced by `agr_threshold`, `afc_threshold`
  - Old `significant_up`/`significant_down` boolean flags removed — directions shown where gene_ratio > 0
  - App reactives: `enriched_data()` (Stage 2), `prioritized_data()` (Stage 3), `prioritized_all_groups()` (cross-group)
  - Scatter plot: 3-layer rendering (gray/colored/highlighted) with solid floor lines + dashed percentile lines
  - Prioritization percentile slider (50th–95th, default 75th) replaces old Selection modes (None/Threshold/Top%)
  - Expert Settings panel (collapsible) for AGR Floor and AFC Floor overrides
  - Stage counts text in toolbar ("N enriched, M prioritized of K QC-passing")
  - Heatmaps, lollipops, downloads, browser overlay all wired to `prioritized_all_groups()`
  - Prioritized Pathways table (always visible, replaces conditional Selected Pathways table)
  - Download metadata: `stage1_quality_gate`, `stage2_agr_floor`, `stage2_afc_floor`, `stage3_percentile`
  - Dead code cleanup: removed `all_filtered`, orphaned `.afc-selection-row` CSS, empty output stubs

### Known CSS Considerations
- `.box` must NOT have `transform` in base state or hover — creates stacking context that traps dropdown z-index
- `.tab-pane.active` animation must be opacity-only (no `transform`) for same reason
- `.selectize-dropdown` needs `z-index: 10000 !important` and `position: absolute !important`
- Enrichment group `<select>` needs `min-width: 200px` (starts empty, options injected via JS)
- Enrichment groups JS handler needs `if (typeof groups === 'string') groups = [groups]` for single-group case

### Future Enhancements
- [ ] Matrisome/NABA pathway integration (separate from Reactome)
- [x] Gene search functionality across pathways (in Pathway & Gene Browser tab)
- [ ] Dynamic version discovery from Reactome API
- [ ] Multi-group comparison visualizations
- [ ] PDF/HTML report export
