# Automated SuperPathway Analysis App - Implementation Plan

## Executive Summary

This application performs super-pathway enrichment analysis using Reactome pathway data, supporting:
1. **Direct Reactome integration** — no MsigDB dependency
2. **Multiple species** — Human and Mouse with species-specific annotation databases
3. **Multiple Reactome versions** — V91 and V95 with pre-built data for instant loading
4. **Automated 3-tier hierarchy** — P1 (Super-pathway) / C1 (Subcategory) / CAll (Terminal pathway)
5. **Interactive Shiny app** — file upload, parameter tuning, visualization, and export

---

## Part 1: Current State (What's Built)

### Implemented Modules

| Module | File | Status | Purpose |
|--------|------|--------|---------|
| Reactome Download | `R/reactome_download.R` | Done | Download + cache raw Reactome files |
| Reactome Parser | `R/reactome_parser.R` | Done | Parse PE mapping + pathway relations |
| Hierarchy Builder | `R/hierarchy_builder.R` | Done | Build 3-tier P1/C1/CAll structure |
| GMT Builder | `R/gmt_builder.R` | Done | Generate pathway-to-gene GMT files |
| Analysis Pipeline | `R/reactome_analysis.R` | Done | Full enrichment analysis pipeline |
| Shiny App | `app/app.R` | Done | Interactive UI with all features |

### Pre-built Data (Committed to Git)

The 3-tier hierarchy and GMT files are pre-generated for each version x species combination. The app loads these instantly instead of parsing the ~175-196MB raw files at runtime.

```
database/reactome/
  V91/ through V95/                       # Each version directory contains:
    NCBI2Reactome_PE_All_Levels.txt       (168-196MB — gitignored)
    ReactomePathwaysRelation.txt          (593-611KB — gitignored)
    prebuilt/
      mouse_hierarchy.csv                 # 3-tier hierarchy (committed)
      mouse_gmt.gmt                       # Unfiltered GMT gene sets (committed)
      human_hierarchy.csv
      human_gmt.gmt
```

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

Only two raw files are needed:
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
│   ├── enrichment.R              # Pathway enrichment calculations
│   ├── summarize.R               # Pathway-level summary statistics
│   └── plotting_script.R         # Visualization functions
│
├── app/
│   └── app.R                     # Shiny application (single-file)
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
           │  (V91|V95) x (mouse|human)  │  Falls back to raw parsing
           └──────────┬───────────────────┘
                      │
              ┌───────┴───────┐
              │               │
          hierarchy      gmt_list (unfiltered)
              │               │
              │    Apply user's min/max gene filters
              │               │
              ▼               ▼
     create_pathway_mapping_from_hierarchy()
                      │
                      ▼
        calculate_pathway_enrichment()
                      │
                      ▼
          create_pathway_summary()
                      │
                      ▼
            filter_pathways()
                      │
                      ▼
          Results (tables, heatmaps, exports)
```

### Key Design Decisions

**3-Tier Hierarchy:**
- **P1 (Super-pathway):** Root ancestor — e.g., "Immune System", "Metabolism"
- **C1 (Subcategory):** Direct child of P1 — e.g., "Adaptive Immunity", "Lipid Metabolism"
- **CAll (Terminal):** Leaf pathway with genes — e.g., "BCR Signaling", "Fatty Acid Beta-Oxidation"
- Reactome has up to 11 levels; the 3-tier collapse preserves the most useful granularity

**Pre-built GMT is unfiltered:** The GMT files on disk contain ALL terminal pathways (min_genes=1, no max). The user's `min_pathway_size` / `max_pathway_size` settings are applied at runtime when loading. This preserves user flexibility.

**Species filtering:** Reactome raw files contain all species. Filtering by `R-HSA-*` (human) or `R-MMU-*` (mouse) pathway ID prefixes happens during parsing. Gene symbol conversion uses `org.Hs.eg.db` / `org.Mm.eg.db` annotation packages.

---

## Part 3: Key Functions Reference

### Core Pipeline

```r
# Main entry point — called from app
run_reactome_analysis(
  de_data,                    # data.frame of DE results
  species = "mouse",          # "human" or "mouse"
  reactome_version = "V95",   # "V95" or "V91"
  padj_threshold = 0.05,
  min_pathway_size = 10,
  max_pathway_size = NULL,
  min_de_genes = 2,
  min_effect_size = 0.2,
  group_name = "Analysis"
)
# Returns: list(all_pathways_raw, pathway_level, pathway_results_filtered,
#               summary_stats, hierarchy, gmt_list)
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

### Building & Export

```r
# Build 3-tier hierarchy from parsed data
build_pathway_hierarchy(reactome_data)

# Create GMT gene sets
create_gmt_list(reactome_data, terminal_only = TRUE, use_pathway_names = TRUE)

# Read/write GMT files
read_gmt_file("path/to/file.gmt")
write_gmt_file(gmt_list, "path/to/file.gmt")

# Export hierarchy
export_hierarchy_csv(hierarchy, "path/to/hierarchy.csv")
```

---

## Part 4: Adding a New Reactome Version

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

## Part 5: Remaining Work

### Completed
- [x] Reactome download + caching system
- [x] PE mapping parser with species filtering
- [x] Pathway relations parser
- [x] 3-tier hierarchy builder (P1/C1/CAll)
- [x] GMT builder (create, read, write)
- [x] Full analysis pipeline (enrichment, summary, filtering)
- [x] Pre-built data for V91, V92, V93, V94, and V95
- [x] Reactome version selector wired up in app
- [x] Species selector (human/mouse) functional
- [x] Shiny app with upload, parameters, results, heatmap, export
- [x] .gitignore for raw data files

### Future Enhancements
- [ ] Gene symbol validation (warn if uploaded gene format doesn't match selected species)
- [ ] Matrisome/NABA pathway integration (separate from Reactome)
- [ ] Gene search functionality across pathways
- [ ] Dynamic version discovery from Reactome API
- [ ] Pathway browser with interactive hierarchy exploration
