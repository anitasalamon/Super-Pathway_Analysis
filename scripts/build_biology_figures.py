#!/usr/bin/env python3
"""Build the glutamine-biology figures from the pipeline JSON dumps."""
import json, sys
import numpy as np
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.patches import Patch

SCRATCH = "/tmp/claude-1000/-home-anita-Documents-SMC-SuperPathway-Analysis/4b385264-0a0d-46c5-ad4a-ed58d15a1be3/scratchpad"
FIGDIR = "/home/anita/Documents/SMC-SuperPathway-Analysis/figures"
import os; os.makedirs(FIGDIR, exist_ok=True)

# Brand palette
ROSE = "#e11d48"; INDIGO = "#6366f1"; BLUE = "#2563eb"; SLATE = "#334155"
NAVY = "#0f172a"; MUTED = "#64748b"; FAINT = "#94a3b8"; GRID = "#eef2f7"; PAPER = "#f8fafc"

plt.rcParams.update({
    "font.family": "DejaVu Sans", "font.size": 11, "axes.edgecolor": "#cbd5e1",
    "axes.labelcolor": SLATE, "text.color": NAVY, "xtick.color": SLATE,
    "ytick.color": SLATE, "axes.linewidth": 0.8, "figure.dpi": 200,
    "savefig.dpi": 200, "savefig.bbox": "tight", "savefig.facecolor": "white",
})


def find(o, key):
    if isinstance(o, dict):
        if key in o and isinstance(o[key], list):
            return o[key]
        for v in o.values():
            r = find(v, key)
            if r is not None:
                return r
    return None


SMALL = {"of", "and", "to", "the", "in", "a", "an", "or", "for"}
ACRONYM = {"DNA", "RNA", "ADME", "ECM", "TCA", "ATP", "GPCR", "MRNA", "TRNA", "RRNA"}


def title_case_sp(s):
    """Title-case a Reactome ALL-CAPS name, keeping acronyms and small words right."""
    out = []
    for i, w in enumerate(s.split()):
        wu = w.upper()
        if wu in ACRONYM:
            out.append(wu)
        elif i > 0 and w.lower() in SMALL:
            out.append(w.lower())
        else:
            out.append(w.capitalize())
    return " ".join(out)


# ── Figure 1: fibrotic-signature themes (top super-pathways, up/down split) ───
def fig_signature(results_path, out, dataset_label):
    res = json.load(open(results_path))
    rows = find(res, "summary_all")
    agg = {}
    for r in rows:
        sp = r.get("super_pathway") or "Unassigned"
        a = agg.setdefault(sp, [0, 0])
        a[0] += r.get("n_de_genes_up", 0) or 0
        a[1] += r.get("n_de_genes_down", 0) or 0
    items = sorted(agg.items(), key=lambda kv: kv[1][0] + kv[1][1], reverse=True)[:12]
    items = items[::-1]  # largest at top
    labels = [title_case_sp(k) for k, _ in items]
    up = np.array([v[0] for _, v in items]); dn = np.array([v[1] for _, v in items])

    fig, ax = plt.subplots(figsize=(7.2, 5.0))
    y = np.arange(len(items))
    ax.barh(y, up, color=ROSE, label="UP DE genes", height=0.66)
    ax.barh(y, dn, left=up, color=INDIGO, label="DOWN DE genes", height=0.66)
    ax.set_yticks(y); ax.set_yticklabels(labels, fontsize=9.5)
    ax.set_xlabel("DE genes in theme")
    ax.set_title(f"The fibrotic program ({dataset_label})\nPDGF+TGF vs vehicle, DE genes by theme",
                 fontsize=12.5, color=NAVY, weight="bold", loc="left")
    ax.set_xlabel("DE genes per theme (summed across pathways)")
    ax.legend(frameon=False, fontsize=9, loc="lower right")
    ax.spines[["top", "right"]].set_visible(False)
    ax.set_axisbelow(True); ax.xaxis.grid(True, color=GRID)
    fig.savefig(out); plt.close(fig)
    print("wrote", out)


# ── Figure 2: glutamine divergence (2 panels: gene scatter + SP mean-GCS bar) ─
def fig_divergence(conc_path, out, dataset_label, group_x="+Gln", group_y="-Gln"):
    conc = json.load(open(conc_path))
    genes = conc.get("genes", [])
    # dedupe genes (a gene appears once per super-pathway; fc values are gene-level)
    seen = {}
    for g in genes:
        seen.setdefault(g["gene"], g)
    G = list(seen.values())
    fx = np.array([g["fc_g1"] for g in G]); fy = np.array([g["fc_g2"] for g in G])
    ctype = np.array([g["concordance_type"] for g in G])
    ov = conc.get("overall", {})

    fig, (axL, axR) = plt.subplots(1, 2, figsize=(11.6, 5.1),
                                   gridspec_kw={"width_ratios": [1.05, 1]})

    # -- left: gene log2FC scatter --
    lim = np.nanpercentile(np.abs(np.concatenate([fx, fy])), 99.3) * 1.05
    lim = max(lim, 1.0)
    for t, col, z in [("unique", FAINT, 1), ("discordant", ROSE, 2), ("concordant", BLUE, 3)]:
        m = ctype == t
        axL.scatter(fx[m], fy[m], s=9, c=col, alpha=0.5, linewidths=0, zorder=z,
                    label=f"{t} ({int(m.sum())})")
    axL.plot([-lim, lim], [-lim, lim], ls=":", c="#cbd5e1", lw=1.2, zorder=0)
    axL.axhline(0, c="#e2e8f0", lw=0.8, zorder=0); axL.axvline(0, c="#e2e8f0", lw=0.8, zorder=0)
    axL.set_xlim(-lim, lim); axL.set_ylim(-lim, lim); axL.set_aspect("equal")
    axL.set_xlabel(f"log2FC  ({group_x} fibrotic response)")
    axL.set_ylabel(f"log2FC  ({group_y} fibrotic response)")
    axL.set_title("Gene-level response, glutamine + vs -", fontsize=11.5, color=NAVY,
                  weight="bold", loc="left")
    axL.legend(frameon=False, fontsize=8.5, loc="upper left", handletextpad=0.2)
    axL.spines[["top", "right"]].set_visible(False)
    pct = ov.get("pct_concordant"); mg = ov.get("mean_gcs")
    axL.text(0.98, 0.03, f"{pct*100:.0f}% concordant   mean GCS = {mg:.2f}   n = {ov.get('n_shared')}",
             transform=axL.transAxes, ha="right", va="bottom", fontsize=9, color=SLATE)

    # -- right: super-pathway mean GCS, lollipop, red/blue split at the overall mean --
    # mean GCS is the app's concordance metric. Splitting at the OVERALL mean is
    # self-consistent across datasets (e.g. ECM lands above-average/preserved in
    # both), and a lollipop keeps near-zero (glutamine-dependent) themes visible
    # where tiny bars would vanish. Axis capped so one big outlier can't flatten it.
    thr = ov.get("mean_gcs", 0)
    CAP = 6.0
    sps = [s for s in conc.get("super_pathways", []) if (s.get("n_shared") or 0) >= 12
           and s.get("mean_gcs") is not None and s["mean_gcs"] > 0]
    sps.sort(key=lambda s: s["mean_gcs"])
    sel = sps[:8] + sps[-5:]            # 8 most-dependent + 5 most-preserved
    sel.sort(key=lambda s: s["mean_gcs"])
    labels = [title_case_sp(s["super_pathway"]) for s in sel]
    y = np.arange(len(sel))
    for yi, s in zip(y, sel):
        v = s["mean_gcs"]; vp = min(v, CAP)
        col = ROSE if v < thr else BLUE
        axR.plot([0, vp], [yi, yi], color=col, lw=2, alpha=0.45, zorder=2)
        axR.scatter([vp], [yi], color=col, s=70, zorder=3)
        axR.text(0.06, yi + 0.32, f"n={s['n_shared']}", fontsize=6.5, color=FAINT, va="bottom")
        if v > CAP:
            axR.text(CAP, yi, f"  {v:.1f}→", va="center", fontsize=7.5, color=col, weight="bold")
    axR.set_yticks(y); axR.set_yticklabels(labels, fontsize=8.5)
    axR.set_xlim(0, CAP * 1.02)
    axR.set_xlabel("mean GCS  (low = glutamine-dependent)")
    axR.set_title("Which themes depend on glutamine", fontsize=11.5, color=NAVY,
                  weight="bold", loc="left")
    axR.axvline(thr, color=SLATE, lw=1, ls="--", zorder=1)
    axR.text(thr, len(sel) - 0.4, f" overall mean = {thr:.2f}", fontsize=8, color=SLATE, va="top")
    axR.legend(handles=[Patch(color=ROSE, label="glutamine-dependent"),
                        Patch(color=BLUE, label="preserved")],
               frameon=False, fontsize=8.5, loc="lower right")
    axR.spines[["top", "right"]].set_visible(False)
    axR.set_axisbelow(True); axR.xaxis.grid(True, color=GRID)

    fig.suptitle(f"Glutamine dependence of the fibrotic program  ·  {dataset_label}",
                 fontsize=13, color=NAVY, weight="bold", x=0.02, ha="left")
    fig.tight_layout(rect=[0, 0, 1, 0.95])
    fig.savefig(out); plt.close(fig)
    print("wrote", out)
    # return the most glutamine-dependent themes for the narrative
    dep = sorted([s for s in sps], key=lambda s: s["mean_gcs"])[:5]
    return {"overall": ov, "most_dependent": [(title_case_sp(s["super_pathway"]),
            round(s["mean_gcs"], 2), s["n_shared"]) for s in dep]}


if __name__ == "__main__":
    fig_signature(f"{SCRATCH}/bio_m607_fibGln_results.json",
                  f"{FIGDIR}/fig_signature_m607.png", "M607")
    fig_signature(f"{SCRATCH}/bio_m437_fibGln_results.json",
                  f"{FIGDIR}/fig_signature_m437.png", "M437")
    n607 = fig_divergence(f"{SCRATCH}/bio_m607_concordance.json",
                          f"{FIGDIR}/fig_divergence_m607.png", "M607 (24h)")
    n437 = fig_divergence(f"{SCRATCH}/bio_m437_concordance.json",
                          f"{FIGDIR}/fig_divergence_m437.png", "M437 (48h)")
    json.dump({"m607": n607, "m437": n437}, open(f"{SCRATCH}/bio_narrative.json", "w"), indent=1)
    print("\nNARRATIVE:")
    print(json.dumps({"m607": n607, "m437": n437}, indent=1))
