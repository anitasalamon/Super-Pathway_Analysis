# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

Super-Pathway Analysis is a hierarchical pathway enrichment analysis tool for RNA-seq data. It organizes differentially expressed genes into a 3-tier Reactome hierarchy (Super-pathway → Sub-pathway → pathway) using a 3-stage filtering pipeline with metrics AGR (gene ratio), AFC (average fold change), and PIS (impact score).

The primary codebase is a Vue 3 + TypeScript frontend with a Python FastAPI backend. The original R Shiny implementation is archived in `original-build/`.

## Repository Structure

```
Super-Pathway_Analysis/
├── frontend/                # Vue 3 + TypeScript + Vite + Plotly.js
├── backend/                 # FastAPI + async SQLAlchemy + Python pipeline
├── database/                # Shared prebuilt Reactome data (V91–V95)
├── docker-compose.yml       # Docker stack (port 7002)
├── original-build/          # Archived: original R Shiny + Python API (port 7000)
├── generate_prebuilt_data.R # One-time R script for Reactome CSVs
└── scripts/                 # Utility scripts
```

## Architecture

**No R runtime dependency.** All analysis is Python (pandas/numpy). Frontend is Vue 3 + TypeScript + Vite + Pinia + Plotly.js. Backend is FastAPI + async SQLAlchemy (asyncpg) + PostgreSQL (`superpathway_v2` database).

Docker services: `db` (Postgres, exposed on host port 5433), `api` (FastAPI, port 8000 internal only), `frontend` (Nginx serving Vue build, port 7002). The API container mounts `./database/reactome:/data/reactome:ro` to access prebuilt Reactome data.

**Frontend** (`frontend/`):
- Vue 3.5 + TypeScript + Vite + Pinia stores + Vue Router + Tailwind CSS
- `src/stores/analysis.ts` — Analysis state, file queue, client-side Stage 2/3 filtering
- `src/stores/auth.ts` — Auth state with localStorage token
- `src/api/client.ts` — Axios instance with Bearer token interceptor and 401 handler
- `src/api/` — Typed API clients: `analysis.ts`, `auth.ts`, `users.ts`, `scans.ts`, `audit.ts`
- `src/composables/` — `useAnalysisFilters.ts`, `useFileQueue.ts`, `useColorSystem.ts`, `useScrollReveal.ts`
- Charts rendered with Plotly.js (`plotly.js-dist-min`)

**Backend** (`backend/`):
- `app/main.py` — FastAPI entry point
- `app/routers/` — `auth.py`, `users.py`, `analysis.py`, `scans.py`, `audit.py`
- `app/pipeline/` — Pure-Python analysis pipeline: `de_parser.py`, `enrichment.py`, `summary.py`, `filters.py`, `reactome_loader.py`, `runner.py`
- `app/models/` — SQLAlchemy ORM: `user.py`, `session.py`, `analysis_job.py`, `scan.py`, `login_attempt.py`, `audit_log.py`
- `app/database.py` — Async engine + session factory (`postgresql+asyncpg://`)
- `app/config.py` — Pydantic settings (`POSTGRES_*`, `SECRET_KEY`, `REACTOME_DATA_PATH`, `UPLOAD_DIR`)
- `app/dependencies.py` — Token/role guards, `app/security.py` — bcrypt, `app/seed.py` — admin seeding

**Analysis pipeline flow:** `parse_de_file()` → `load_hierarchy()` + `load_gmt()` → `calculate_pathway_enrichment()` → `create_pathway_summary()` → `quality_gate()` (Stage 1) → `stage2_filter()` (Stage 2) → client-side Stage 3 (Vue Pinia store, R-style Type 7 quantile).

**Pipeline split:** Stages 1-2 run server-side in Python (`runner.py`). Stage 3 (percentile filtering) runs client-side in the Vue Pinia store. Analysis jobs run in `asyncio.to_thread()` to avoid blocking the event loop.

**Results storage:** Analysis results stored as JSONB in the `analysis_jobs` table (`result_json` column). Frontend polls `GET /analysis/{job_id}/status` then fetches `GET /analysis/{job_id}/results`.

**Auth flow:** `POST /auth/login` returns a Bearer token → stored in `localStorage('sp_token')` → Axios interceptor attaches `Authorization: Bearer` header → on 401 (non-auth endpoints), token is cleared and `auth:expired` event dispatched.

## Commands

```bash
# Docker (full stack — preferred)
cp .env.example .env
docker compose up --build          # frontend at http://localhost:7002

# Local frontend development
cd frontend
npm install
npm run dev                        # Vite dev server

# Local backend development
cd backend
pip install -r requirements.txt
uvicorn app.main:app --reload

# Regenerate prebuilt Reactome data (one-time, requires raw files)
Rscript generate_prebuilt_data.R
```

## Environment Variables

Defined in `.env` (gitignored), see `.env.example`: `POSTGRES_DB` (default `superpathway_v2`), `POSTGRES_USER`, `POSTGRES_PASSWORD`, `ADMIN_EMAIL`, `ADMIN_PASSWORD`, `SECRET_KEY`. Backend also reads `POSTGRES_HOST`, `POSTGRES_PORT`, `REACTOME_DATA_PATH` (default `/data/reactome`), `UPLOAD_DIR` (default `/tmp/uploads`).

## Shared Resources

- **Prebuilt Reactome data:** `database/reactome/V{91-95}/prebuilt/` contains GMT and hierarchy CSVs for human/mouse. Raw `.txt` files are gitignored (~196MB each).
- **Regenerate prebuilt data:** `Rscript generate_prebuilt_data.R` (one-time R script, sources R modules from `original-build/R/`). This is the only R dependency in the project.

## Original Build (`original-build/`)

The original R Shiny + Python FastAPI implementation is archived in `original-build/`. It is fully self-contained with its own `docker-compose.yml`, Dockerfiles, and `.env.example`.

```bash
cd original-build
cp .env.example .env
docker-compose up --build          # Shiny app at http://localhost:7000
```

Architecture: R Shiny (`app/app.R`, ~8200 lines) + Python FastAPI (`api/`) + PostgreSQL (`superpathway` database). The Shiny container mounts `../database/reactome` for prebuilt Reactome data. See `original-build/AUTOMATED_APP_PLAN.md` for v1 design documentation and `R_TO_PYTHON_SUMMARY.md` for a detailed R-to-Python translation guide.

Both builds can run simultaneously on different ports (7000 vs 7002) with separate databases.

## Key Conventions

- **Color theme:** Slate/navy (#0f172a) primary, rose (#e11d48) for UP-regulated, indigo (#6366f1) for DOWN-regulated. Inter font, Tailwind CSS.
- **Vue composables pattern:** Reusable logic in `src/composables/` (e.g., `useAnalysisFilters`, `useFileQueue`). State in Pinia stores.
- **API client:** Centralized Axios instance in `src/api/client.ts` with request/response interceptors. Typed API modules in `src/api/`.
- **Backend:** Async-first — `async_sessionmaker`, `asyncio.to_thread()` for CPU-bound pipeline work, `asyncpg` driver.
- **Prebuilt data:** `database/reactome/V{91-95}/prebuilt/` contains GMT and hierarchy CSVs for human/mouse.
