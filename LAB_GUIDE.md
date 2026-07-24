# Super-Pathway Analysis: Lab Getting-Started Guide

A plain-language guide for running the app on your own computer. No coding needed. You
run it locally, so your data never leaves your machine, and each person's copy is
independent (installs do not share data).

Repo: https://github.com/anitasalamon/Super-Pathway_Analysis

---

## What you need

- **A Mac or Windows laptop** with about 3 GB of free disk space.
- **Docker Desktop** (free): https://www.docker.com/products/docker-desktop/
  Install it, open it once, and leave it running (you will see a whale icon in your
  menu bar / system tray). The app runs inside Docker, so this is the only thing you
  have to install.
- About **10 minutes** the first time (most of it is Docker downloading things).

You do NOT need to install Python, Node, R, or a database. Docker handles all of it.

---

## Step 1: Get the code

**If you use git:**
```bash
git clone https://github.com/anitasalamon/Super-Pathway_Analysis.git
cd Super-Pathway_Analysis
```

**If you do not use git:** on the GitHub page click the green **Code** button, choose
**Download ZIP**, unzip it, and open a terminal in the unzipped folder.

> If GitHub shows a 404 or "not found", the repo is private and you need access. Ask
> Anita to add you as a collaborator.

---

## Step 2: One-time setup

Copy the example settings file. The defaults work as-is:
```bash
cp .env.example .env
```
(That is the whole setup. You can optionally open `.env` and change `ADMIN_PASSWORD`
if you like, but you do not have to.)

---

## Step 3: Start the app

Make sure Docker Desktop is running, then:
```bash
docker compose up --build
```
The first run takes a few minutes while Docker builds everything. It is done when the
terminal goes quiet and shows the services running. Leave this terminal window open
while you use the app.

Now open your browser to: **http://localhost:7002**

---

## Step 4: Make an account and run something

1. Click **Login**, then **Create Account**, and register with any email and password.
   (This account lives only on your own computer.)
2. Go to **Upload & Analyze**. There are three ways to bring in data:
   - **DE results table**: a spreadsheet you already have (DESeq2, edgeR, limma, or
     Seurat/MAST output) with gene names, log2 fold changes, and adjusted p-values.
   - **Count matrix**: raw counts plus a sample sheet. The app runs DESeq2 for you.
   - **Import from GEO**: paste a public GEO series accession and it pulls the data and
     runs DESeq2.
3. Pick **species** (human or mouse) and **Reactome version** (V91 to V95 are included),
   then run it.
4. Walk the tabs: the Overview story, the Pathway Change scatter, the Super/Sub-Pathway
   views, Cross-Compare, and Download.

### DE table format

Columns are auto-detected. You need three:

| Meaning | Accepted column names |
|---|---|
| Gene | `gene`, `symbol`, `gene_symbol`, `Gene`, `SYMBOL`, `mgi_symbol` |
| Log2 fold change | `log2FC`, `log2FoldChange`, `avg_log2FC`, `logFC` |
| Adjusted p-value | `padj`, `p_val_adj`, `FDR`, `adj.P.Val`, `qvalue` |

Positive log2 fold change = up. Mouse gene symbols are title case (Acta2), human are all
caps (ACTA2).

---

## Everyday use

- **Stop the app:** press `Ctrl+C` in the terminal, or run `docker compose down`.
- **Start it again later:** `docker compose up` (no `--build` needed after the first time).
- **Your analyses are saved** between sessions (they persist in Docker), so you can close
  it and come back.
- **Get the latest version** when Anita updates the app:
  ```bash
  git pull
  docker compose up --build
  ```

---

## Troubleshooting

| Problem | Fix |
|---|---|
| "Cannot connect to the Docker daemon" | Docker Desktop is not running. Open it and wait for the whale icon, then retry. |
| Port 7002 already in use | Something else is using that port. Stop it, or ask Anita how to change the port in `docker-compose.yml`. |
| First build is slow | Normal. Docker is downloading images and building the app. It is fast on later runs. |
| No "Load demo data" button | Expected. The bundled example datasets are private lab data and are not shipped in the repo. Use your own data, or ask Anita for the demo files. |
| Page looks empty after a refresh | Analysis results are held in the browser during a session. Reopen your analysis from **My Analyses**. |
| Want to wipe everything and start clean | `docker compose down -v` (this also deletes your saved analyses). |

---

## A note on where it runs

This guide sets up the app **locally on your own laptop**: it is yours, your data stays
on your machine, and nothing is shared with other lab members. If instead the lab wants
**one shared installation** that everyone logs into from a browser, that is a hosted
deployment (a lab server or cloud host) rather than this local setup. Ask Anita.

Questions or a dataset that will not load: contact Anita Salamon (as3gd@virginia.edu).
