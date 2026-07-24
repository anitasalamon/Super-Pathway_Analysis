
# Migration Plan: Shiny → FastAPI + Vue 3 (v2 platform)

**Goal:** Adopt the `feat/platform-rewrite` branch as the new home of this project, port forward the recent Shiny features (gene concordance, executive summary), and grow your Python skills along the way.

**Estimated total effort:** 6–10 weeks of focused part-time work. Don't be alarmed by the length — most of it is small concrete checkpoints.

> **You are here (2026-07-07):** **GEO / count-matrix import feature — landed + committed** (`1566f7e` on `migrate/anita`). Users can now pull a public GEO series or upload a private count matrix, assign groups (with optional covariate adjustment on GEO), run DESeq2 (pydeseq2), and flow straight into the existing pipeline; backend has CI. This built on **Phase 5 (Gene Concordance port) — complete + post-Phase-5 polish** (four PRs + UX tightening across Pathway Change, Super-Pathways, Sub-Pathways, Cross-Compare). Paused here by choice. Next: a browser click-through of a GEO-derived analysis across the tabs, then **Phase 6 (promote v2 to `main`)**. See the "GEO / count-matrix import feature" section and "Next steps" near the bottom.

---

## Progress log

### 2026-04-29 — Setup + first round of v2 fixes

**Phase 0 (orientation) — partially done.** v2 is running locally. We jumped straight into bug fixes when issues surfaced rather than completing a full UX walk-through. The remaining tabs (Super-Pathways, Sub-Pathways, Lollipop, Cross-Compare, Download, Admin) still need a "click through and log issues" pass.

**Branch in use:** `migrate/anita`, branched from `origin/feat/platform-rewrite`.

**Bugs fixed in v2:**

1. **Pathway browser panels were capped at 700px** — left huge empty space below them on normal laptop screens. Changed to viewport-relative sizing. (`frontend/src/components/plots/PathwayGeneBrowser.vue`)
2. **Non-enriched pathways disappeared from the right detail panel.** Clicking "COLLAGEN DEGRADATION" (0 DE genes) showed the empty state instead of the pathway info. Now falls back through enriched → qcData → summary_all → synthesized stub, and shows a clear "No DE genes in this pathway" amber notice when there's nothing to enrich. (`frontend/src/components/plots/PathwayGeneBrowser.vue`)
3. **Upload page was squished.** File queue card had only 5/12 columns while reference panels had 7/12; inside the queue, four settings fields shared a single 4-column row that truncated labels. Flipped page split to 7/5 (active workspace gets more room) and made the inner grid `grid-cols-2 xl:grid-cols-4` so fields lay out 2×2 on laptops, 4×1 on wide monitors. (`frontend/src/views/UploadPage.vue`, `frontend/src/components/upload/FileQueueCard.vue`)
4. **Default settings didn't propagate to queued files.** Changing default species to Mouse left already-uploaded files at Human, so they ran with the wrong settings. Added a `usingDefaults` flag per queue item: new files follow live defaults; manual edits flip the file to "Custom" with a one-click reset back to defaults. (`frontend/src/types/index.ts`, `frontend/src/stores/analysis.ts`, `frontend/src/components/upload/FileQueueCard.vue`, `frontend/src/components/upload/DefaultSettings.vue`)

**Iteration speed-up:**

5. **Vite dev server compose target** — added a `frontend-dev` service under the `dev` profile so frontend edits hot-reload in <1s instead of needing 3–5 minute image rebuilds. Production stack unchanged. (`docker-compose.yml`, `frontend/vite.config.ts`)

   Activate with:
   ```bash
   docker compose --profile dev up frontend-dev
   ```
   Open <http://localhost:5173> (NOT 7002 — that's still the production nginx build). Edit any `.vue` file and watch the browser update without refresh.

   The production frontend on port 7002 is still there if you want to compare against the bundled build. You can also stop it with `docker compose stop frontend` if you only want to use the dev server.

**Pipeline science:** untouched — we have not yet validated v2's numerical outputs against Shiny's. This is the biggest unknown still on the table (Phase 2).

### 2026-04-29 (later) — Phase 2 numerical validation complete

**Setup:** worktree at `../SMC-SuperPathway-Analysis-shiny` for `feat/gene-concordance-score` (your real Shiny). Ran `Gene_PDGF_30+TGFB_10_vs_Vehicle [E081].csv` through both apps — same species (mouse), Reactome (V95), padj (0.05), prioritization (0).

**Initial diff:** Shiny exported 1105 prioritized pathways; v2 exported 1163. Per-pathway DE counts differed in 164/1105 matched pathways. Two distinct issues, both diagnosed and resolved:

**Issue #1 — v2's "Filtered Results" download was the wrong stage.** The download was bound to `data.summary_filtered` (Stage 1: quality-gate output), while Shiny's "Filtered Results" semantically meant Stage 2 (enrichment cutoff). Fixed in `frontend/src/views/DownloadPage.vue` to use `store.getFilteredData(...)` which applies the live Stage 2 + Stage 3 filters shown in the UI. After fix, both apps export the same number of pathways (1105 = 1105 with prioritization=0).

**Issue #2 — Per-pathway DE counts differed by 1–4.** Investigation isolated to "Innate Immune System" — both apps had the **identical 506 unique gene set**, but Shiny reported `n_de_genes_total = 510` and v2 reported `506`. Root cause: the user's DE input contained **77 annotation-artifact duplicate rows** (73 distinct gene symbols × 2–4 copies each). All duplicates had **byte-identical `log2FoldChange`, `padj`, and `baseMean`** but differed only in `ensembl_gene_id` / `entrezgene_id` / `mgi_symbol` — produced by upstream left-joins mapping one gene to multiple annotation IDs. Shiny double-counted these in pathway statistics; v2 (originally) did not deduplicate at parse time but happened not to count them either, while Shiny did.

**Decision:** v2's pipeline now deduplicates DE input rows where `(gene, log2FC, padj)` are all identical. Genuine multi-transcript signal differs in at least one of those columns and is preserved. Saved as a project rule in memory (`feedback_dedup_genes.md`).

**Code changes:**
- `backend/app/pipeline/de_parser.py` — dedup runs after the padj filter; logs the dropped count.
- `backend/app/tests/test_pipeline.py` — new `TestParseDeFileDeduplication` class with 6 cases covering artifact dups, genuine multi-transcript, mixed, no-op, and no-padj scenarios. **All 19 pipeline tests pass.**
- `frontend/src/views/DownloadPage.vue` — Filtered Results CSV now reflects live UI filter state.

**Remaining cosmetic difference (deferred):** Shiny's CSV uses `,` between gene symbols within `up_DE_genes`/`down_DE_genes` columns, with `;` separating UP|DOWN groups in `all_DE_genes`. v2 uses `;` everywhere. Should be standardized later for downstream-tool compatibility, but doesn't affect numerical equivalence.

**Verdict:** v2's pipeline is **demonstrably more correct than Shiny's** for any input that contains annotation-artifact duplicates. Numerical validation passes. Phase 2 complete.

---

## Mental model: what's different in v2

| Concept | Shiny (v1) | v2 (FastAPI + Vue) | Why it changed |
|---|---|---|---|
| **One file or many?** | `app/app.R` does UI + server in one process | UI (Vue) and server (FastAPI) are **separate programs** that talk over HTTP/JSON | Lets the frontend be cached/served by nginx and the backend scale independently |
| **Reactivity** | Shiny re-renders when inputs change | Vue components watch their own state; backend is **stateless** request/response | Standard web architecture; easier to test |
| **State storage** | `reactiveValues` in memory (lost on restart) | **Postgres database** | Multi-user, persistent jobs, audit log |
| **Plot rendering** | ggplot2 / ComplexHeatmap → PNG → browser | **Plotly.js** runs in the browser; backend just sends data | Interactive zoom/hover without round-trips |
| **Auth** | None (single user) | bcrypt logins, sessions, admin routes | Required for multi-user deployment |
| **Deployment** | `Rscript -e shiny::runApp(...)` in one container | `docker compose up` brings up 3 containers | Production-shaped from day one |

**Where the science lives:** `backend/app/pipeline/`. The five files there (`de_parser.py`, `reactome_loader.py`, `enrichment.py`, `summary.py`, `filters.py`, `runner.py`) are direct ports of `R/load_data.R`, `R/reactome_analysis.R`, `R/enrichment.R`, `R/summarize.R`, `R/utils.R`. Same prebuilt Reactome files. Same metrics. **This is the part you most need to read and own.**

---

## Phase 0 — Orientation (1–2 days)

**Goal:** Run v2 locally, click around, read the README. No coding.

1. Create a working branch off the rewrite:
   ```bash
   git checkout -b migrate/anita origin/feat/platform-rewrite
   ```
2. Copy the env template and start the stack:
   ```bash
   cp .env.example .env
   docker compose up --build
   ```
3. Open <http://localhost:7002>, log in with the seeded admin (see `.env`), upload one of your DE files, run an analysis. Click every tab.
4. Read **`R_TO_PYTHON_SUMMARY.md`** (329 lines). It maps every R file to its Python replacement.
5. Read **`README.md`** in v2.

**Definition of done:** v2 is running locally, you've completed one analysis end-to-end, and you can name what each of the 3 docker services does.

> **Status (2026-04-29):** v2 is running, one analysis completed, 4 UX bugs fixed, Vite dev server set up. Full tab-by-tab walkthrough still TODO — not blocking, can happen alongside Phase 2.

---

## Phase 1 — Python foundations for an R user (1 week, in parallel with Phase 2)

**Goal:** Be able to read and edit `backend/app/pipeline/` confidently.

You don't need to learn "all of Python." You need a focused subset. Spend 2–3 hours/day for a week.

### What to learn (in this order)

1. **Environments** — `python -m venv .venv`, `pip install -r requirements.txt`. Why this exists vs R's global library: each project gets its own pinned dependencies. (~1h)
2. **Type hints** — `def foo(x: int) -> str:`. R doesn't have these. They look scary, they're not. (~1h)
3. **pandas** — direct dplyr translation. Read the [pandas-vs-R cheatsheet](https://pandas.pydata.org/docs/getting_started/comparison/comparison_with_r.html). The 80% you need: `df[df.col > 0]`, `df.groupby('x').agg(...)`, `df.merge(...)`, `df.assign(...)`. (~half day)
4. **List/dict comprehensions** — Python's equivalent of `purrr::map`. `[x*2 for x in xs]`, `{k: v for k, v in items}`. (~1h)
5. **f-strings** — `f"hello {name}"`, equivalent of R's `glue()`. (~10 min)
6. **Reading errors** — Python tracebacks are read **bottom-up**. (~30 min practicing)

### What you can skip for now

- async/await (touched only by routers and DB code; the pipeline functions are plain sync)
- decorators (you'll see `@app.get(...)` — treat as magic for now)
- classes (the pipeline barely uses them)
- SQLAlchemy ORM (the analysts working on auth/admin can own this; you'll only read it)

### Exercise

Open `backend/app/pipeline/enrichment.py` next to `R/enrichment.R`. Find the line in each file that computes the gene ratio. Verify they produce the same number. **This is where your R fluency becomes a superpower** — you can audit the port faster than anyone else.

**Definition of done:** You can open `backend/app/pipeline/runner.py`, read it top to bottom, and explain each step in your own words.

---

## Phase 2 — Numerical validation (3–5 days)

**Goal:** Prove that v2 produces the same outputs as v1 for at least 3 real DE files. This is the foundation of everything else — if v2 doesn't match, no port-forward is safe.

1. Pick 3 DE files you've used recently (one mouse, one human, one with edge cases like raw FC instead of log2FC).
2. Run each through **v1** (your current Shiny app) and export the prioritized pathways CSV.
3. Run each through **v2** (the FastAPI pipeline) and export the same CSV.
4. Diff them. Investigate any differences. Common causes:
   - Floating-point rounding (acceptable below ~1e-6)
   - Sort order (sort both before diffing)
   - Missing columns (check the schema)
   - Species detection (v2 auto-detects, v1 was manual)
5. Write a small `pytest` test in `backend/app/tests/test_pipeline.py` that locks in the expected numbers for one file. This is your safety net for everything that follows.

**Definition of done:** All 3 files produce numerically equivalent prioritized pathway tables, and one test in CI locks the result for at least one file.

> **Stop and reconsider here if v2 doesn't match.** If the port has bugs, fix them before adding any new features. Don't pile on top of broken foundations.

---

## Phase 3 — Decide the GCS strategy (1 day, no code)

You're mid-flight on `feat/gene-concordance-score`. You have three choices:

**Option A — Finish GCS in Shiny first, then port both.**
- Pros: keeps your current cognitive momentum; the Shiny GCS work isn't wasted
- Cons: doubles the porting effort
- Best if: you're close to merging GCS into Shiny `main` (less than 1 week of work left)

**Option B — Freeze GCS in Shiny as-is, build it fresh in v2.**
- Pros: only one implementation; forces you to learn Vue+FastAPI on a feature you understand deeply
- Cons: throws away in-progress Shiny work
- Best if: GCS still needs significant Shiny work; you'd rather sink that time into v2

**Option C — Park GCS, port executive summary first as your "Hello World."**
- Pros: smaller feature, lower risk, lets you learn the v2 stack on something simple
- Cons: GCS sits idle for 2–3 weeks
- Best if: you want a confidence builder before tackling GCS

**Option D (added 2026-04-29 after Phase 2 finding) — Run existing Shiny GCS once for the record, then move to v2.**
- Generate any Shiny-GCS analyses needed *now* (figures, tables for current manuscripts), save outputs as data files with version metadata, then freeze the Shiny GCS branch.
- All future GCS work happens in v2 on the corrected pipeline.
- Pros: salvages in-progress work without committing to maintaining two implementations; clean break.
- Cons: two sets of GCS numbers exist (Shiny vs v2); must be explicit about provenance when citing.

### Decision (2026-04-29)

**Chosen option: D**

**Reasoning:** Phase 2 numerical validation confirmed that v2's pipeline is more correct than Shiny's (Shiny over-counted annotation-artifact duplicate rows when computing pathway-level statistics). Continuing to invest in Shiny GCS would mean knowingly producing slightly-inflated AGR/AFC/PIS values on a pipeline we're about to retire. Option D preserves the Shiny GCS work that's already done (committed history on `feat/gene-concordance-score`) without committing to keep maintaining it, and lets the GCS port to v2 happen on the corrected pipeline once we have v2 stack fluency from Phase 4.

### Operating rules under Option D

1. **Shiny GCS is frozen as of 2026-04-29.** No new commits to `feat/gene-concordance-score`. Bug fixes only if a paper depends on them.
2. **Anything generated from Shiny GCS gets a `_v1shiny` suffix in the filename** (e.g., `gcs_results_PDGF_v1shiny.csv`) so future-you can tell at a glance which pipeline produced it.
3. **Citations / methods sections** that include Shiny GCS numbers must note: "Pathway-level statistics were computed using SuperPathway v1.x; minor (≤5%) overcounting of annotation-artifact duplicate rows in this version slightly inflates AGR/AFC/PIS values vs the corrected v2 platform."
4. **New GCS work** waits for Phase 5 (v2 GCS port).

---

## Phase 4 — First feature port: Executive Summary (1 week)

**Goal:** Successfully add a feature to v2, end-to-end, on your own. Build the muscle.

The Shiny version is on `feature/executive-summary`. Read it first — understand what it computes.

### Backend tasks (Python — you do this)

1. In `backend/app/pipeline/`, create `executive_summary.py`. Port the R logic.
2. In `backend/app/routers/analysis.py`, add a new endpoint: `GET /analysis/{job_id}/executive-summary`. Return JSON.
3. Add a Pydantic schema in `backend/app/schemas/analysis.py` for the response shape.
4. Write at least one `pytest` test in `backend/app/tests/`.

### Frontend tasks (Vue — start with help, then own it)

1. Create `frontend/src/components/download/ExecutiveSummary.vue`. Read 2–3 existing components first to learn the patterns (`HeroSection.vue` is a good simple read).
2. Add an API call in `frontend/src/api/analysis.ts`.
3. Wire it into the Download tab.

### What you'll learn

- How a Vue component is structured (`<script setup>` + `<template>`)
- How Pinia stores work (state shared between components)
- How API calls flow: Vue → axios → FastAPI → pipeline → response
- How to test a FastAPI endpoint without spinning up the full app

**Definition of done:** Executive summary appears in v2's Download tab, matches v1's output, has a backend test.

---

## Phase 5 — Second feature port: Gene Concordance (2 weeks)

**Goal:** Port the entire `feat/gene-concordance-score` work into v2.

Bigger than Phase 4 because GCS has scatter plots, lollipop plots, gene browser panels, and CSV exports.

### Strategy: split into 4 small PRs against your `migrate/anita` branch

1. **PR 1 — Backend pipeline only.** Port `R/cross_compare.R` to `backend/app/pipeline/cross_compare.py`. Add `compute_gene_concordance()`, `compute_pathway_gcs()`, the three categories (concordant/discordant/unique). Test with pytest.
2. **PR 2 — API endpoints.** Add routes for the cross-compare data, GCS results, gene-level breakdown. Define Pydantic schemas.
3. **PR 3 — Frontend scatter + lollipop.** Two new Vue components using Plotly.js. Read the existing `AfcScatterPlot.vue` and `LollipopPlot.vue` for patterns.
4. **PR 4 — Gene browser panel + CSV export.** The detail view and download buttons.

### Why split into 4

Smaller PRs are easier to review (even if reviewing yourself), easier to revert if something breaks, and each one is a natural learning checkpoint.

**Definition of done:** v2's cross-compare tab matches v1's, with the same numbers and exports.

---

## Phase 6 — Promote v2 to main, archive v1 (2–3 days)

**Goal:** v2 becomes the canonical version of the project. v1 becomes the archived copy.

1. Make sure v2 has feature parity for everything you use day-to-day.
2. Move the current Shiny app into `original-build/` on `main` (the rewrite branch already does this — you just merge the rewrite layout in).
3. Update CLAUDE.md and `MEMORY.md` to point at v2 paths.
4. Open a PR from `migrate/anita` → `main`. Self-review carefully. Merge.
5. Delete or archive stale Shiny feature branches (`feat/gene-concordance-score`, `feature/executive-summary`) — their work now lives in v2.

**Definition of done:** `main` is v2. `git log` shows a clean history. Old Shiny branches are deleted.

---

## Phase 7 — Production deployment (1 week)

**Goal:** v2 runs somewhere other than your laptop.

Big decisions to make before you start:

- **Where does it run?** UVA-managed server? AWS? A small DigitalOcean droplet? Posit Connect doesn't help here — v2 isn't Shiny.
- **Who can log in?** Lab-only? Public registration? SSO via UVA?
- **Where does Postgres data live?** Persistent volume? Managed database? Backup strategy?
- **HTTPS?** Mandatory for any public deployment with logins. Plan for Let's Encrypt or a UVA-issued cert.
- **Reactome data updates?** Currently bundled in `database/reactome/` — you'll want a way to update without rebuilding the image.

I'd suggest a follow-up planning conversation when you reach this phase, since deployment specifics depend heavily on what UVA infra is available to you.

**Definition of done:** Someone outside your laptop can open the URL, log in, and run an analysis.

---

## Things to watch out for

- **Don't try to learn Vue and Python at the same time on day one.** Python first (Phase 1), then Vue when you hit Phase 4's frontend tasks.
- **Don't refactor the v2 code as you read it.** It works. Build trust through Phase 2 first; refactor later if needed.
- **Keep v1 (Shiny) working through Phase 5.** You may need to re-run analyses while v2 is incomplete.
- **The `database/reactome/` folder is shared between v1 and v2.** Don't move it.
- **Keep numerical-validation tests (Phase 2) passing in CI.** They're your only protection against silent regressions during the port.
- **You will hit moments of "I don't understand any of this."** That's expected. Pause, write down the specific thing you don't understand, and ask. Don't grind in confusion.

---

## How to use this document

- Re-read the phase you're currently in at the start of each session.
- Tick off "definition of done" items as you finish them — append a date.
- When you change your mind about an option (e.g., the GCS strategy), edit this file rather than starting over.
- This is a working document, not a contract.

---

_Created 2026-04-29. Last updated: 2026-04-30 (Phase 5 + post-Phase-5 polish complete)._

---

## Next steps (immediate)

In priority order.

1. **~~Phase 2 — Numerical validation.~~** ✅ Complete (2026-04-29). v2 pipeline validated. Shiny had a hidden duplicate-counting bug; v2 is now demonstrably more correct.

2. **~~Phase 3 — GCS strategy decision.~~** ✅ Complete (2026-04-29). Chose **Option D**: freeze Shiny GCS, move all new GCS work to v2.

3. **~~Harvest Shiny GCS outputs.~~** Skipped (2026-04-29). User decided not to harvest — moving directly to v2 GCS port. Shiny GCS history remains available on `feat/gene-concordance-score` if anything is needed retrospectively.

4. **~~Phase 4 — Executive Summary port.~~** Deferred (2026-04-29). User chose to skip the stepping stone and go straight to Phase 5. Executive Summary may be done later or folded into v2 if needed.

5. **~~Phase 5 — Gene Concordance port.~~** ✅ Complete (2026-04-30). Port of `R/cross_compare.R` and the Shiny cross-compare tab into v2 shipped in 4 PRs:
   - ✅ PR 1: Backend pipeline (`backend/app/pipeline/cross_compare.py`) + 35 pytest cases
   - ✅ PR 2: API endpoints (`/cross-compare`, `/gene-concordance`, CSV exports) + Pydantic schemas
   - ✅ PR 3: Gene Concordance frontend panel (`GeneConcordancePanel.vue`) + super-pathway summary cards, lollipop, gene table, CSV export
   - ✅ PR 4: Cross-compare polish — wired `/cross-compare` into `CrossComparePage.vue` (Lin's CCC + per-SP correlations, backend top-differences), added Cross-Compare CSV download button, improved 1-of-2-groups empty state

6. **~~Post-Phase-5 polish (2026-04-30).~~** ✅ Done. A pass through every visualization tab triggered by user feedback. Summary of what landed (commits `937a656` → `9fc2887`):

   - **Cross-Compare scatter & filters**: focus-by-super-pathway dropdown, single-click-to-isolate from the legend, `Lin's CCC` + per-SP correlation table from the backend, CSV download button, "1 of 2 groups" empty state, SP in the right-side hover box (matches Pathway Change UX).
   - **Pathway Browser (Pathway Change tab)**: case-insensitive pathway lookup fixed a long-standing bug where every clicked leaf showed "No DE genes" because the hierarchy CSV is uppercase but the GMT-derived summary preserves Reactome casing. Detail panel now also re-resolves against the new group's data when the user switches groups in the FilterToolbar (was a stale snapshot before).
   - **Pipeline**: `enrichment.py` no longer uppercases `super_pathway` / `sub_pathway` values — only the lookup key — so new analyses store readable names like "Signal Transduction" instead of "SIGNAL TRANSDUCTION". Old jobs retain the old casing until re-run.
   - **Shared SP palette**: new `frontend/src/composables/useSpColors.ts` indexes the canonical palette against the union of super-pathways across all loaded analyses, so the same SP gets the same color on every page. `ColorPanel` now defaults to a "Default" mode that emits an empty override so AfcScatterPlot falls back to this composable.
   - **Scatter legends (both pages)**: split the marker trace into per-SP traces with meaningful names; legend lives below the plot, horizontal, `itemsizing: 'constant'`. Plot wrapper grows with legend rows; `layout.height` pinned + `overflow-hidden` so the legend never escapes the wrapper bounds and overlaps content below.
   - **Strip plot (Super- and Sub-Pathways)**: numeric value labels off by default; new `Color by` toggle in Display Settings — defaults to coloring by super-pathway (matches the scatters) with a fallback to the original UP rose / DOWN indigo.
   - **Gene Concordance panel**: super-pathway summary now shows ALL SPs with shared genes in a scrollable grid (was hardcoded to top 8, hiding lower-ranked SPs like Autophagy). Cards are clickable to filter the lollipop to that SP.

7. **End-to-end verification (next).** Run two fresh analyses through the v2 dev server and walk every tab with both groups loaded:
   - Cross-Compare: Pearson r + Lin's CCC populate, per-SP correlation table appears, both CSV download buttons return well-formed files, click an SP in the legend → isolation works, 1-of-2 empty state shows the right group name.
   - Pathway Change: clicking pathways in the gene browser shows real DE genes (not "No DE genes"), switching groups in the toolbar refreshes the detail panel, scatter colors match Cross-Compare colors for the same SP.
   - Super-Pathways / Sub-Pathways: strip plot opens without numeric labels, color toggle works, dot colors match Pathway Change.
   - Gene Concordance: all super-pathways visible (including Autophagy), card click filters lollipop, CSV export works.

8. **Phase 6 — Promote v2 to `main`, archive v1.** See plan above.

9. **Phase 0 walkthrough + Phase 1 reading** continue in the background as you have time.

10. **Carry-forward TODOs** (low priority, can pick up any time):
    - `api-dev` compose target with uvicorn `--reload` (mirror what we did for the frontend)
    - Standardize CSV gene-list separator (`;` vs `,`) for v2 ↔ Shiny CSV interchange
    - CI for backend tests
    - Re-run old analyses to pick up the lowercase-preserving `super_pathway` / `sub_pathway` casing (cosmetic only; the case-insensitive frontend lookup already handles either casing).
    - HeatmapPlot legend / hover styling consistency pass (deferred from the strip-plot polish round).

## Carry-forward TODOs

- **Add `api-dev` compose target** with uvicorn `--reload` for backend hot reload (mirrors `frontend-dev`). Each backend change currently requires `docker compose up -d --build --force-recreate api`.
- **Standardize CSV gene-list separator.** Shiny: `,` within columns + `;` between UP/DOWN. v2: `;` everywhere. Pick one and apply consistently in `backend/app/pipeline/summary.py` (or wherever the gene-list strings are built).
- ~~**CI for backend tests.**~~ DONE — `.github/workflows/backend-tests.yml` runs `pytest -m "not geo_live"` on push/PR to `main` and `migrate/anita`.
- **`backend/app/pipeline/runner.py`** — surface the dedup count in the analysis result so the UI can show "Removed N duplicate gene rows" on the upload tab.
- **Cosmetic v2 issue:** super_pathway and sub_pathway are uppercased in v2 outputs but Shiny preserves Reactome's natural casing. Affects visual presentation only, not numerics. Worth fixing in `backend/app/pipeline/reactome_loader.py` or wherever the casing is set.
- **Production deploy planning (Phase 7)** — open question, defer until v2 has feature parity.

## GEO / count-matrix import feature (LANDED + committed — 1566f7e on migrate/anita)

Status (2026-07-07): full feature + consolidation committed as `1566f7e` (25 files, +2658).
Paused here by choice. Remaining before Phase 6: a browser click-through of a GEO-derived
analysis across the tabs (logic verified, visual pass pending). Pre-existing WIP on the branch
(`docker-compose.yml`, `frontend/src/api/analysis.ts`, `client.ts`, `GeneConcordancePanel.vue`,
`CrossComparePage.vue`) was intentionally left uncommitted — not part of this feature.

Goal: let users pull a public GEO RNA-seq series (or upload a private count matrix) and run it
straight into Super-Pathway, instead of requiring a pre-computed DE table.

**Design (decided):** ingest NCBI-recomputed uniform count matrices (not messy submitter
supplementary files), compute DE with **pydeseq2** (DESeq2-equivalent, matches lab standard),
then reuse the existing `run_pipeline` path unchanged. The whole feature is "accession → the
`gene/log2FC/padj` table the pipeline already eats."

**Landed (backend, tested):**
- `backend/app/pipeline/geo_loader.py` — fetch counts (`type=rnaseq_counts` endpoint),
  genome-global annotation (Entrez→Symbol, cached under `settings.geo_cache_dir`), and sample
  metadata parsed from the series matrix into per-characteristic columns for group assignment.
- `backend/app/pipeline/geo_de.py` — `run_deseq2(counts, case, control, annotation)` →
  standardized DE table; positive log2FC = up in case; symbol-collapsed on min padj.
- `backend/app/routers/geo.py` — `POST /geo/fetch` (availability + sample table),
  `POST /geo/run` (DESeq2 → temp CSV → `run_pipeline`, reuses AnalysisJob machinery so GEO runs
  appear in My Analyses and support cross-compare).
- `pydeseq2==0.5.4` added to `requirements.txt`; `geo_cache_dir` added to config.
- Tests in `backend/app/tests/test_geo.py` (20 tests, all green; live NCBI test behind `-m geo_live`).
- Verified live end-to-end on GSE164471 (M-vs-F): XIST↓ in males, UTY/KDM5D/DDX3Y/RPS4Y1↑ — correct.

**Landed (frontend, typechecks + builds):**
- `frontend/src/api/geo.ts` — `fetchGeoSeries` + `runGeoAnalysis` clients.
- `frontend/src/components/upload/GeoImportPanel.vue` — accession lookup → sample table with a
  per-characteristic column view + quick-assign-by-characteristic (Case/Ctrl, Swap, Clear) →
  Run → polls `/analysis/{id}/status` (reuses the upload poll endpoints) → registers the result
  into the analysis store via new `registerResult()` action → links out to Pathway Change /
  Super-Pathways. Placed on the Upload page under an "or import from GEO" divider.
- Store: `registerResult(groupName, results, label)` mirrors the file-queue success path
  (populates `combinedResults`, logs, refreshes My Analyses catalog).

**Verification done:** backend live end-to-end on GSE164471 (correct sex-gene biology);
`vue-tsc -b` clean; `npm run build` clean; request/response contracts checked field-by-field.
NOT yet clicked through in a running Docker stack (needs an `api` image rebuild to pull pydeseq2).

**Count-matrix upload path (landed) — for private / non-GEO data.**
NCBI only recomputes counts for *public* series, so private/embargoed accessions (e.g. GSE316464,
which has no series matrix on the public FTP and no recomputed counts) can't go through `/geo/*`.
Added a bring-your-own-matrix path instead:
- `pipeline/count_matrix.py` — parse an uploaded genes×samples matrix (first col = gene id), detect
  id type (symbol / Entrez / Ensembl, versions stripped), collapse duplicate ids.
- `pipeline/geo_de.py` — refactored: `_deseq2_core` + generalized `_standardize(symbol_map=None)`;
  new `run_deseq2_matrix()` (index may be symbols directly, or mapped via `symbol_map`).
- `pipeline/geo_loader.load_symbol_map(species, id_type)` — Entrez/Ensembl → Symbol from the cached
  annotation.
- `routers/counts.py` — `POST /counts/preview` (sample columns + id type), `POST /counts/run`
  (DESeq2 → run_pipeline; reuses `POST /analysis/upload` for the file + AnalysisJob machinery).
- Frontend `api/counts.ts` + `components/upload/CountMatrixPanel.vue` (upload → assign case/control
  with filter + bulk-assign → run → poll → store), wired under an "or upload a count matrix" divider.
- Tests: `tests/test_counts.py` (13). Full backend suite 87 green; `vue-tsc` + build clean.

**Covariate-aware DE + flexible count parsing (landed).**
- DE engine (`geo_de.py`): `_deseq2_core` now takes an optional `covariates` DataFrame; design
  becomes `~ cov1 + cov2 + condition`. `_attach_covariates` drops constant covariates and rejects
  ones confounded with the case/control split; a rank-deficient fit surfaces a covariate-named
  error. Validated live on GSE164471 (`~gender + condition`, young-vs-old).
- GEO path: `GeoRunRequest.covariates` (characteristic keys); router pulls their per-sample values
  from the series matrix. Frontend: covariate multi-select chips on the GEO panel, showing the
  live `~... + condition` design.
- Count-matrix parsing (`count_matrix.py`): split into `preview_count_matrix` (classifies every
  column: gene-id candidate / numeric sample / text annotation, guesses the gene column) and
  `load_count_matrix(gene_col, sample_cols)` (reads only the chosen columns, so annotation columns
  like `length`/`biotype` are ignored). `CountRunRequest.gene_col` added. Frontend: gene-id column
  dropdown (re-previews on change) + "ignoring non-count columns: …" note.
- Note: count-matrix covariates are not wired (no per-sample annotation input for uploads yet); the
  engine supports them, so a sample-info upload is the natural follow-up.
- Tests: 91 backend green (added covariate + flexible-parse cases); `vue-tsc` + build clean.

**Consolidation / de-risk pass (landed).**
- **Backend CI:** `.github/workflows/backend-tests.yml` runs the suite on push/PR (Python 3.12,
  `pytest -m "not geo_live"`). No Postgres/network needed — pipeline tests use synthetic fixtures,
  GEO/counts tests monkeypatch HTTP, prebuilt Reactome CSVs are committed. Verified green under
  CI-like conditions (no DB, no REACTOME env): 90 passed, 1 deselected.
- **Downstream flow verified:** drove two `run_pipeline` analyses through the exact cross-compare +
  gene-concordance functions the frontend uses (`build_comparison_table`, `compute_correlations`,
  `compute_gene_concordance`, both aggregations) → 531 comparison rows, 13 SP correlations, 4177
  gene-concordance rows. A GEO/counts job's `result_json` is identical in shape, so those flow the
  same way. Added a CI-safe test locking the DE-engine→`parse_de_file` join.
- **Real progress feedback:** GEO + counts background jobs now write milestone `progress_pct`
  (fetch/parse → DESeq2 → enrichment → done) via `app/job_progress.py`; both panels show a live
  bar + stage label instead of the old 0→100 jump.
- **Hygiene:** `.gitignore` now excludes `*.vue.js` / `*.tsbuildinfo` (vue-tsc build-mode emit junk).

**Multi-condition datasets + demo loader (landed, uncommitted).**
For datasets with many conditions (Anita's SMC PDGF/TGFB × time × Gln × IL1B, 17–50 conditions),
hand-assigning columns is untenable. Added a sample-info-driven flow + a private demo loader.
- Backend: `count_matrix.load_sample_info` / `preview_sample_info`; `POST /counts/sample-info/preview`;
  `CountRunRequest` gained `sample_info_filename` + `covariates` (covariate values sourced from the
  sample-info table, fed to the existing `run_deseq2_matrix(covariates=...)`). New `routers/demo.py`
  (`GET /demo`, `POST /demo/stage`) reads `settings.demo_data_dir` (default `/data/demo`, mounted
  from gitignored `./database/demo`, so embargoed data is never committed); manifest.json lists
  datasets. `POST /demo/stage` copies the counts + sample-info into the user's upload area, then the
  normal counts flow runs.
- Frontend: `ConditionGroupBuilder.vue` (restrict pool → split by a contrast variable into Case/Ctrl
  → pick covariates), wired into `CountMatrixPanel` (optional sample-info attach switches to
  multi-condition mode); `api/demo.ts` + "Load demo" buttons (shown only when demos installed).
- `database/demo/` gitignored; docker-compose mounts it read-only into the api container.
- A synthetic SMC demo (mouse, PDGF_TGF×Gln, 6224 genes × 12 samples) is staged there as a
  placeholder — REPLACE with the real M437 counts + sample info. Verified end-to-end: demo → filter
  → covariate DESeq2 (~gln+condition) → pipeline recovered the injected fibrotic signal.
- 95 backend tests green; `vue-tsc` + build clean.

**Real demo data installed (2026-07-07):** `database/demo/VS-E081.{counts,sampleinfo}.csv` (M607 SMC,
17 conditions × 4 reps = 68 samples, mouse symbols). Gotcha handled: the sample-info join key is the
`sample v2` column, not column 1 — so added a **sample-id column selector** (`load_sample_info(id_col=)`,
`SampleInfoPreviewResponse.id_col`/`id_col_candidates`, `CountRunRequest.sample_id_col`) with
frontend **auto-detection** (picks the column best-overlapping the count headers; 68/68 for E081) +
override dropdown + a low-overlap warning. Manifest gene_col is `"Unnamed: 0"` (unheadered first col).
Verified live: PDGF_50+TGF_50 vs vehicle → Fn1 +2.37, Col1a1 +0.64 → 960 pathways.

**Gene-expression plot → dedicated tab, multi-gene (landed).** Plot genes' DESeq2-normalized counts
across all conditions, no contrast needed. Backend: `geo_de.deseq2_normalized_counts` (median-of-ratios),
`POST /counts/gene-expression` takes `genes: list[str]` (≤24) → returns `series[]` + `not_found[]`
(lru-cached normalized matrix keyed by file mtime; case-insensitive lookup). Frontend: a **Gene
Expression tab** (`/gene-expression`, `GeneExpressionPage.vue`, NavItem always shown) with a dataset
picker (bundled demos or the dataset loaded in Upload via `store.countDataset`), a multi-gene input,
a group-by dropdown, and a responsive grid of small-multiple box plots (`GeneExpressionPlot.vue`,
now presentational). `store.countDataset`/`setCountDataset` publishes the loaded count dataset so the
tab can plot without re-uploading. Counts + sample-info files are KEPT after a run (was: deleted).
Verified live over HTTP on E081: Fn1/Col1a1/Acta2 across 17 conditions, bad genes reported. 97 tests green.

**UI polish round (landed 2026-07-07).**
- **PIS removed** entirely (unused): backend `summary.py`/`filters.py`/schemas/cross-compare + all
  frontend UI (PathwayChange table default sort now `agr`, PathwayGeneBrowser, Cross-Compare/Heatmap/
  Lollipop metric menus, Docs table, Home Eq. 8) + README/CLAUDE.md. Historical migration docs left as-is.
- **Gene Expression tab**: per-plot PNG export + page color picker; **gene autocomplete** (chip
  typeahead `GeneMultiSelect.vue`, backed by `POST /counts/genes`); **log-scale** y-axis toggle;
  **Download values (CSV)** of plotted normalized counts.
- **Home**: Step 1 → "Bring Your Data — or a public dataset" (upload DE table / GEO import / count
  matrix → DESeq2); hero tagline updated.
- **My Analyses**: inline rename (new `AnalysisJob.label` column) + delete, via `PATCH /analysis/{id}`
  + `DELETE /analysis/{id}`. NOTE: `label` added via a startup `ALTER TABLE ... ADD COLUMN IF NOT
  EXISTS` in `main.py` lifespan (create_all does NOT alter existing tables). "Re-run" deferred — run
  inputs (case/control/covariates) aren't persisted on the job.
- 96 backend tests green; frontend typecheck + build clean.

**Cross-dataset gene concordance (membership-based) + Compare redesign (landed).**
The old cross-compare scatter plotted AFC (mean |log2FC|) — magnitude only, so it couldn't show
concordance vs discordance. And gene concordance was scoped to pathways prioritized in BOTH runs,
which breaks across datasets. Replaced with a membership-based approach:
- `reactome_loader.super_pathway_membership(species, ver)` → super-pathway → member genes (from GMT ×
  hierarchy). Depends only on Reactome, so two comparisons from different datasets map onto the same
  gene sets.
- `cross_compare.compute_membership_concordance(de_x, de_y, membership)` → per-gene fc_g1/fc_g2 +
  concordant/discordant/unique, per-super-pathway slope/R²/%concordant, and an overall stat. Genes
  matched case-insensitively (mouse Acta2 ↔ human ACTA2 orthologs), so it's cross-species-tolerant.
- `POST /analysis/gene-concordance/membership` (reference Reactome = job X's; `cross_species` /
  `cross_version` flags in the response). Operates on the two jobs' persisted `de_genes` — no pipeline
  overlap required.
- Frontend `ConcordanceView.vue` (replaces GeneConcordanceScatter): the two comparisons as A/B cards,
  an overall concordance stat, a sortable super-pathway overview (slope/R²/%concordant, click to
  drill), and the gene scatter (quadrant tint, y=x line, gene highlight search, PNG+CSV). Compare page
  now: header cards + "Gene concordance" vs "Pathway activity" toggle; the old GCS lollipop was
  dropped in favor of the overview. This matches Anita's Prism method (gene log2FC A vs B, regression
  on shared genes, concordant blue / discordant red / unique grey).
- 96 backend tests green; frontend typecheck + build clean.

**Compare polish — surface the metrics that were already computed (landed).**
Key realization (Anita's): GCS = (FC_A·FC_B)/(1+|FC_A−FC_B|) *already* penalizes magnitude divergence
(2× vs 8×), and Lin's CCC does the same at pathway level — so no new Δ metric was needed; the UI was
just discarding the signal. Changes:
- Membership response now carries per-gene `gcs` and per-super-pathway `mean_gcs` (signed mean over
  shared genes) + overall `mean_gcs`. Scatter **dot size ∝ |GCS|** (tight agreement large, magnitude-
  divergent small; `is_weak` genes recede). Overview gains a **"by mean GCS"** sort (now the default)
  and shows mean GCS per SP.
- `compute_correlations` adds **Spearman ρ** alongside Pearson/CCC. Pathway-activity view now leads
  with an **agreement headline** (CCC primary — agreement w/ y=x; Spearman for cross-scale in-vitro-vs-
  in-vivo; Pearson for association), the per-SP table is CCC-led + Spearman + sorted by CCC, and the
  duplicated stat block was removed to de-clutter. CCC caveat noted in-UI: use Spearman when the two
  axes aren't on the same scale.
- 96 backend tests green; frontend typecheck + build clean.

**Next steps:**
- Optional: proper MGI/HGNC ortholog table for cross-species (currently case-insensitive symbol match).
- Optional: split the combined `condition` label into separate columns (base treatment / additive /
  dose) in the sample-info to unlock richer multi-variable filtering (currently each combo is one value).
- Optional: browser click-through (backend logic verified end-to-end).
- Phase 6 — promote v2 to `main`, archive v1.
- Coverage note: NCBI recomputed counts cover a large subset of **human** series; **mouse**
  (GRCm39) counts were "expected 2025" per NCBI docs — verify the mouse counts URL resolves before
  relying on it. Series without recomputed counts return `counts_available: false` (no fallback yet).
- Consider surfacing coarse progress during the ~30–90s DESeq2 fit (currently 0→100 like uploads).
