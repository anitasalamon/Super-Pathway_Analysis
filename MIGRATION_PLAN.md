# Migration Plan: Shiny → FastAPI + Vue 3 (v2 platform)

**Goal:** Adopt the `feat/platform-rewrite` branch as the new home of this project, port forward the recent Shiny features (gene concordance, executive summary), and grow your Python skills along the way.

**Estimated total effort:** 6–10 weeks of focused part-time work. Don't be alarmed by the length — most of it is small concrete checkpoints.

> **You are here:** End of Phase 0 (partial). Iteration loop now fast (Vite dev server). Next up: **Phase 2 — numerical validation of v2's pipeline against your Shiny app.** See "Next steps" at the bottom.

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

**My recommendation:** Option C. The executive summary is contained, you already know its logic, and it touches both backend (data shaping) and frontend (Vue component) — perfect first end-to-end feature. Then do GCS as your second feature, when you understand the patterns.

**Definition of done:** A written decision in this file (edit the section below) explaining which option you chose and why.

> _Decision (Anita to fill in):_
>
> Chosen option: ___
>
> Reasoning: ___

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

_Created 2026-04-29. Last updated: 2026-04-29._

---

## Next steps (immediate)

In priority order. Cross out as you complete.

1. **Phase 2 — Numerical validation.** Pick one DE file you've used recently. Run it through your Shiny app (still on `feat/gene-concordance-score`) and through v2 (on `migrate/anita`). Export the prioritized pathways CSV from each. Diff them. Investigate any gap above ~1e-6.
   - The most likely sources of difference: species auto-detection (v2 does it, v1 doesn't), padj threshold defaults, sort order, gene casing.
   - Lock the result in a `pytest` test in `backend/app/tests/test_pipeline.py` once it matches.
   - **Decision gate:** if numbers diverge, *stop adding features* and fix the pipeline before anything else.

2. **Pick a Phase 3 GCS strategy** (Option A / B / C in Phase 3 above). Don't write code for this — just write your decision into the placeholder in Phase 3.

3. **Finish the Phase 0 walkthrough.** Click through Super-Pathways, Sub-Pathways, Lollipop, Cross-Compare, Download, Admin tabs. Log any bug you find to a list (or fix as you go now that hot reload is fast). Cross-Compare is empty in v2 — that's expected (Phase 5 work).

4. **Start Phase 1 reading** in parallel — the pandas-vs-R cheatsheet is the highest-leverage 2 hours you can spend.

## Carry-forward TODOs

- Commit the `migrate/anita` branch's accumulated changes once you're at a natural stopping point (`git status` will show ~7 modified files: vite.config.ts, docker-compose.yml, types/index.ts, stores/analysis.ts, components/upload/{FileQueueCard,DefaultSettings}.vue, views/UploadPage.vue, components/plots/PathwayGeneBrowser.vue, MIGRATION_PLAN.md).
- Backend test: when you write the first numerical-validation pytest, put it in CI (GitHub Actions workflow) so future regressions are caught automatically.
- Production deploy planning (Phase 7) — open question, defer.
