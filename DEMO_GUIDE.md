# Demo run-sheet — Owens Lab, Friday

Everything below is set up and verified against the running stack. Read the pre-flight
section the morning of; the rest is the click path and what to say.

---

## Pre-flight (5 minutes before)

```bash
cd ~/Documents/SMC-SuperPathway-Analysis
docker compose up -d          # all three services
curl -s localhost:8001/health # expect {"status":"ok"}
```

Open **http://localhost:7002** and **log in before anyone is watching** —
`admin@aol.com` / `password`. The step bar across the top only appears once you're
authenticated, and you don't want it popping in mid-sentence.

Then, still before you start: go to **My Analyses**, type `Owens` in the search box, and
click **Open** on *Owens 1*. This loads results into the explorer so no page is empty if
you jump around.

> **The one thing that will bite you:** analysis results live in browser memory. If you
> refresh the page, every plot page reverts to "No Results Yet." Recovery is ten seconds:
> **My Analyses → search `Owens` → Open**. Don't refresh unless you mean to.

---

## What's already loaded

The bundled dataset is your own: **mouse aortic SMC (M607), 17 conditions × 4 replicates,
68 samples, ~56,000 genes, all at 24 h.** It includes both your glutamine arms and the
stimuli this lab works on — cholesterol, cholesterol + IL-1β, IL-1β, OxPAPC, PAPC.

Five contrasts are pre-computed and labeled so you never have to wait on DESeq2 live.
Search `Owens` in My Analyses to pull up exactly these five (it filters out the ~98 older
test runs sitting in the database):

| Label | Contrast | DE genes |
|---|---|---|
| Owens 1 | PDGF+TGFβ vs vehicle — the fibrotic stimulus | 10,895 |
| Owens 2 | Cholesterol + IL-1β vs vehicle | 10,052 |
| Owens 3 | OxPAPC vs vehicle | 5,578 |
| Owens 4 | PDGF+TGFβ, glutamine-deprived | 12,747 |
| Owens 5 | PDGF+TGFβ + CB-839 (GLS inhibitor) | 11,394 |

---

## The through-line

The problem this tool solves: a standard enrichment run hands you 500 significant GO
terms that are 80% redundant, and you still have to decide what the experiment *means*.
This organizes every pathway into Reactome's 3-tier hierarchy and filters in three
explicit, tunable stages, so you end up with a handful of biological themes you can
actually talk about — and you can always click back down to the individual genes.

The line worth repeating: **"you can always get back to the genes."** That's the thing
that makes people trust it.

---

## Click path (~25 min)

### 1 · Home page (2 min)
Start logged in but on `/`. Scroll slowly — the sections fade in as you go.

- **How it works** — the five illustrated steps.
- **Super-pathway explorer** — click a chip (try *Metabolism* or *Muscle Contraction*)
  to expand its children. Use this to explain the 3-tier idea *before* any data is on
  screen. It's static, so it can't fail.
- **Methodology** — the equations. Point at two: **AGR** (how much of a pathway moved)
  and **AFC** (how hard it moved). Everything downstream is those two numbers.

### 2 · Run one analysis live (4 min)
Click **Get Started** → the **Count matrix** tab → **Load: SMC fibrotic transition
(M607, E081)**.

One click stages 68 samples and the sample sheet. Then in the condition builder:
pick contrast column **condition**, click **vehicle** → Ctrl, **PDGF_50+TGF_50** → Case.
Watch the group name auto-fill.

Say while it runs: *"This is raw counts. It's running DESeq2 right now, then the
enrichment pipeline — normally a day of scripting."* Takes 30–90 s.

> If it's slow or you'd rather not risk it: skip the live run and open **Owens 1** from
> My Analyses instead. Identical result.

### 3 · Overview — "the story" (4 min)
Click **See the story →**.

This is the payoff slide. The headline sentence writes itself from the data:
*"10,895 differentially expressed genes reshape N biological themes."* Then:

- Four stat tiles — DE genes with the up/down split, super-pathways changed, enriched
  pathways, species/Reactome/padj.
- **Biological themes** — ranked bars, rose = up, indigo = down. **Click the top theme**;
  it drills straight into that super-pathway.
- **Top enriched pathways** dot plot — dot size = number of DE genes, colour = net
  direction.
- **Biggest gene changes** — the strongest movers by log2FC. This is your "back to the
  genes" beat.

### 4 · Pathway Change — the filtering (5 min)
**Step 2** in the nav. This is the most convincing single screen.

Drag the **Prioritization** slider and point at the three live counters —
*QC-passing → enriched → prioritized*. That's the 3-stage funnel doing its job in real
time, and it makes the point that nothing is hidden: **you set the thresholds, and you can
see exactly what each one costs you.**

On the scatter (AGR on x, AFC on y):
- Solid lines = Stage 2 cutoffs, dashed = Stage 3 percentile.
- **Click a super-pathway in the legend** to isolate it.
- **Box-select** a cluster of points → then **Explore N Selected Pathways →**.
- **Click any single dot** → jumps to the **Pathway & Gene Browser**, where you expand
  the 3-tier tree and see the actual UP and DOWN gene lists for that pathway.

Land on the browser and let it sit for a second. That's the "back to the genes" promise
delivered.

### 5 · The hierarchy views (3 min)
- **Super-Pathways (Step 3)** — strip plot, then flip to **Heatmap**. There's now a
  super-pathway dropdown here too, so you can narrow to one theme.
- **Sub-Pathways (Step 4)** — set the **Super-pathway** dropdown to your top theme; this
  is the tier-1 → tier-2 drill-down. Then show **Grouped Lollipop**.
- **Lollipop (Step 5)** — drag **Top N**. Most satisfying control in the app; good place
  to slow down.

### 6 · Cross-compare — the part they'll ask about (5 min)
**Compare (2B)**. If it says you need a second analysis, use the **+ Add** buttons right
there in the empty state — they load saved runs on the spot.

**Set A = Owens 1 (PDGF+TGFβ), B = Owens 4 (PDGF+TGFβ, −Gln).**
The question this answers: *does removing glutamine blunt the fibrotic program, and
which parts of it?*

- **Gene concordance** (default tab) — % concordant, mean GCS, slope, R². The
  super-pathway list on the left ranks where the two conditions agree and disagree;
  click one and the gene-level log2FC-vs-log2FC scatter shows you exactly which genes
  break away from the diagonal.
- **Pathway activity** tab — Lin's CCC, Spearman, and **Top Differences** as a diverging
  bar chart. Pathways above the diagonal are running harder in A than in B.

If there's appetite, swap B to **Owens 5 (CB-839)** and ask whether pharmacological GLS
inhibition phenocopies glutamine withdrawal. That's a real question this lab will engage
with, and the tool answers it in about four clicks.

For a pure Owens-lab framing instead: **A = Owens 2 (cholesterol + IL-1β)** vs
**B = Owens 3 (OxPAPC)** — do two different athero-relevant stimuli converge on the same
SMC programs?

### 7 · Gene Expression (2 min)
**Explore** in the nav. Independent of the pathway pipeline — plots normalized counts
across *all 17 conditions*, no contrast needed.

Type a few genes the room knows — **Acta2, Myh11, Lgals3, Fn1, Klf4** — then click
**From my analyses** to auto-scope the x-axis to the conditions you've been discussing,
and **Plot**.

### 8 · Download (1 min)
Show that everything on screen is exportable: **Filtered Results (CSV)** respects the
exact slider settings currently applied. Mention the sticky summary panel on the right.

**Do not click "All Plots (ZIP)"** — it's greyed out, marked *Coming soon*.

---

## Things to avoid on camera

- **Refreshing the browser.** Empties the explorer. Recover via My Analyses → Open.
- **"All Plots (ZIP)"** on the Download page — deliberately disabled.
- **The GEO import tab**, unless you've tested your accession that morning. Many series
  have no uniformly-recomputed count matrix at NCBI, and you'll get an amber warning
  with no way forward. `GSE164471` has worked before, but re-test it.
- **Cross-compare with only one analysis loaded** — go through the **+ Add** buttons in
  the empty state rather than fighting the dropdowns.
- The older ~98 unlabeled runs in My Analyses. Search `Owens` and they disappear.

---

## Likely questions

**"How is this different from GSEA / DAVID / Enrichr?"**
Those give you a flat ranked list. This imposes Reactome's hierarchy so redundant child
pathways roll up into ~29 interpretable themes, and it keeps UP and DOWN separate the
whole way through instead of collapsing them into one score.

**"Why not just use adjusted p-values?"**
AGR and AFC ask different questions — what *fraction* of a pathway moved, and how *hard*
it moved. A pathway where 3 of 200 genes change enormously is a different biological
claim than one where half the genes shift modestly. The scatter shows both axes at once.

**"Can I use my own data?"**
Three ways in: a DE table from DESeq2/limma/edgeR/Seurat, raw counts plus a sample sheet
(it runs DESeq2 for you), or a GEO accession. Human or mouse, Reactome V91–V95.

**"Is the glutamine result real?"**
Be ready to say what's preliminary. Demos 4 and 5 are single-timepoint, n=4, one cell
line — hypothesis-generating.

**"Can I try it?"**
It's running locally on this machine right now. Accounts are self-serve on the login
page, and deployment is a `docker compose up`.

---

## If something breaks

| Symptom | Fix |
|---|---|
| Page says "No Results Yet" | My Analyses → search `Demo` → **Open**. Ten seconds. |
| Plot area blank | Resize the window once — Plotly re-renders on resize. |
| Cross-compare won't populate | Use **+ Add** in the empty state, not the dropdowns. |
| A page is genuinely stuck | `docker compose restart frontend api`, ~15 s, then log in again. |
| Everything is on fire | Fall back to the **Home page** — the methodology and hierarchy explorer are fully static and tell the story without any data. |
