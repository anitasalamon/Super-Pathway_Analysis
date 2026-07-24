#!/usr/bin/env python3
"""Generate the Owens-Lab demo deck (90 min, balanced) as a .pptx."""
from pptx import Presentation
from pptx.util import Inches, Pt, Emu
from pptx.dml.color import RGBColor
from pptx.enum.text import PP_ALIGN, MSO_ANCHOR
from pptx.enum.shapes import MSO_SHAPE
from pptx.oxml.ns import qn

# ── Brand palette (matches the app) ─────────────────────────────────────────
NAVY   = RGBColor(0x0F, 0x17, 0x2A)
SLATE  = RGBColor(0x33, 0x41, 0x55)
MUTED  = RGBColor(0x64, 0x74, 0x8B)
FAINT  = RGBColor(0x94, 0xA3, 0xB8)
WHITE  = RGBColor(0xFF, 0xFF, 0xFF)
PAPER  = RGBColor(0xF8, 0xFA, 0xFC)
LINE   = RGBColor(0xE2, 0xE8, 0xF0)
BLUE   = RGBColor(0x25, 0x63, 0xEB)
ROSE   = RGBColor(0xE1, 0x1D, 0x48)
INDIGO = RGBColor(0x63, 0x66, 0xF1)
EMER   = RGBColor(0x10, 0x98, 0x1B)  # emerald-ish for "prioritized"
AMBER  = RGBColor(0xB4, 0x53, 0x09)

FONT = "Arial"
MONO = "Consolas"

prs = Presentation()
prs.slide_width = Inches(13.333)
prs.slide_height = Inches(7.5)
SW, SH = prs.slide_width, prs.slide_height
BLANK = prs.slide_layouts[6]


# ── low-level helpers ───────────────────────────────────────────────────────
def slide():
    return prs.slides.add_slide(BLANK)


def bg(s, color):
    s.background.fill.solid()
    s.background.fill.fore_color.rgb = color


def rect(s, x, y, w, h, color, line=None):
    shp = s.shapes.add_shape(MSO_SHAPE.RECTANGLE, x, y, w, h)
    shp.fill.solid()
    shp.fill.fore_color.rgb = color
    if line is None:
        shp.line.fill.background()
    else:
        shp.line.color.rgb = line
        shp.line.width = Pt(1)
    shp.shadow.inherit = False
    return shp


def txt(s, x, y, w, h, runs, align=PP_ALIGN.LEFT, anchor=MSO_ANCHOR.TOP,
        space_after=6, line_spacing=1.0):
    """runs: list of paragraphs; each paragraph is list of (text, size, color, bold, font)."""
    tb = s.shapes.add_textbox(x, y, w, h)
    tf = tb.text_frame
    tf.word_wrap = True
    tf.vertical_anchor = anchor
    tf.margin_left = 0
    tf.margin_right = 0
    tf.margin_top = 0
    tf.margin_bottom = 0
    for i, para in enumerate(runs):
        p = tf.paragraphs[0] if i == 0 else tf.add_paragraph()
        p.alignment = align
        p.space_after = Pt(space_after)
        p.space_before = Pt(0)
        p.line_spacing = line_spacing
        for (t, size, color, bold, font) in para:
            r = p.add_run()
            r.text = t
            r.font.size = Pt(size)
            r.font.color.rgb = color
            r.font.bold = bold
            r.font.name = font
    return tb


def R(t, size=18, color=SLATE, bold=False, font=FONT):
    return (t, size, color, bold, font)


def notes(s, text):
    s.notes_slide.notes_text_frame.text = text


def footer(s, n, dark=False):
    c = FAINT if dark else FAINT
    txt(s, Inches(0.55), Inches(7.02), Inches(9), Inches(0.35),
        [[R("Super-Pathway Analysis  ·  Gary K. Owens Laboratory, UVA", 10, c, False)]])
    txt(s, Inches(11.6), Inches(7.02), Inches(1.2), Inches(0.35),
        [[R(str(n), 10, c, False)]], align=PP_ALIGN.RIGHT)


def chip(s, x, y, label, color, w=Inches(1.7)):
    c = rect(s, x, y, w, Inches(0.34), color)
    tf = c.text_frame
    tf.margin_top = 0
    tf.margin_bottom = 0
    p = tf.paragraphs[0]
    p.alignment = PP_ALIGN.CENTER
    r = p.add_run()
    r.text = label
    r.font.size = Pt(11)
    r.font.bold = True
    r.font.color.rgb = WHITE
    r.font.name = FONT
    return c


# ── slide templates ─────────────────────────────────────────────────────────
_n = 0


def title_slide(kicker, title_lines, subtitle, presenter):
    global _n
    _n += 1
    s = slide()
    bg(s, NAVY)
    rect(s, Inches(0.55), Inches(1.55), Inches(0.9), Inches(0.08), BLUE)
    txt(s, Inches(0.55), Inches(1.0), Inches(11), Inches(0.5),
        [[R(kicker, 15, RGBColor(0x93, 0xB4, 0xF0), True)]])
    runs = [[R(t, 46, WHITE, True)] for t in title_lines]
    txt(s, Inches(0.55), Inches(1.85), Inches(12), Inches(2.4), runs, line_spacing=1.02)
    txt(s, Inches(0.55), Inches(4.35), Inches(11.5), Inches(1.2),
        [[R(subtitle, 20, RGBColor(0xCB, 0xD5, 0xE1), False)]], line_spacing=1.15)
    txt(s, Inches(0.55), Inches(6.35), Inches(11.5), Inches(0.6),
        [[R(presenter, 15, FAINT, False)]])
    return s


def section(num, title, blurb, minutes):
    global _n
    _n += 1
    s = slide()
    bg(s, NAVY)
    txt(s, Inches(0.6), Inches(2.0), Inches(2.4), Inches(2.0),
        [[R(num, 100, RGBColor(0x1E, 0x3A, 0x6B), True)]])
    rect(s, Inches(3.05), Inches(2.35), Inches(0.08), Inches(2.0), BLUE)
    txt(s, Inches(3.4), Inches(2.25), Inches(9.2), Inches(1.4),
        [[R(title, 40, WHITE, True)]], line_spacing=1.02)
    txt(s, Inches(3.42), Inches(3.9), Inches(8.8), Inches(1.6),
        [[R(blurb, 19, RGBColor(0xCB, 0xD5, 0xE1), False)]], line_spacing=1.2)
    chip(s, Inches(3.42), Inches(5.7), minutes, BLUE, w=Inches(2.0))
    footer(s, _n, dark=True)
    return s


def head(s, title, sub=None):
    txt(s, Inches(0.6), Inches(0.5), Inches(12), Inches(0.8),
        [[R(title, 30, NAVY, True)]])
    rect(s, Inches(0.62), Inches(1.18), Inches(0.8), Inches(0.06), BLUE)
    if sub:
        txt(s, Inches(0.6), Inches(1.32), Inches(12.1), Inches(0.5),
            [[R(sub, 15, MUTED, False)]])


def content(title, sub, bullets, note=""):
    """bullets: list of (text, bold?) or (head, body) tuples handled as strings."""
    global _n
    _n += 1
    s = slide()
    bg(s, WHITE)
    head(s, title, sub)
    runs = []
    for b in bullets:
        if isinstance(b, tuple):
            lead, rest = b
            runs.append([R("›  ", 18, BLUE, True), R(lead, 18, NAVY, True),
                         R(rest, 18, SLATE, False)])
        else:
            runs.append([R("›  ", 18, BLUE, True), R(b, 18, SLATE, False)])
    txt(s, Inches(0.75), Inches(2.0), Inches(11.9), Inches(4.7), runs,
        space_after=13, line_spacing=1.06)
    footer(s, _n)
    if note:
        notes(s, note)
    return s


def demo_slide(title, minutes, clicks, say, note=""):
    global _n
    _n += 1
    s = slide()
    bg(s, PAPER)
    chip(s, Inches(0.6), Inches(0.55), "◉ LIVE DEMO", EMER, w=Inches(2.2))
    chip(s, Inches(2.95), Inches(0.55), minutes, SLATE, w=Inches(1.5))
    txt(s, Inches(0.6), Inches(1.15), Inches(12), Inches(0.9),
        [[R(title, 29, NAVY, True)]])
    rect(s, Inches(0.62), Inches(1.85), Inches(0.8), Inches(0.06), EMER)
    # left: clicks
    txt(s, Inches(0.75), Inches(2.15), Inches(6.4), Inches(0.4),
        [[R("ON SCREEN", 12, EMER, True)]])
    runs = [[R("•  ", 16, EMER, True), R(c, 16, SLATE, False)] for c in clicks]
    txt(s, Inches(0.75), Inches(2.55), Inches(6.3), Inches(4.2), runs,
        space_after=10, line_spacing=1.05)
    # right: say
    rect(s, Inches(7.5), Inches(2.15), Inches(5.2), Inches(4.35), WHITE)
    rect(s, Inches(7.5), Inches(2.15), Inches(0.08), Inches(4.35), BLUE)
    txt(s, Inches(7.75), Inches(2.35), Inches(4.8), Inches(0.4),
        [[R("SAY", 12, BLUE, True)]])
    txt(s, Inches(7.75), Inches(2.75), Inches(4.75), Inches(3.6),
        [[R(say, 16, SLATE, False)]], line_spacing=1.18)
    footer(s, _n)
    if note:
        notes(s, note)
    return s


def two_col(title, sub, left_title, left_items, right_title, right_items,
            lcolor=ROSE, rcolor=INDIGO, note=""):
    global _n
    _n += 1
    s = slide()
    bg(s, WHITE)
    head(s, title, sub)
    for (x, ttl, items, col) in [
        (Inches(0.75), left_title, left_items, lcolor),
        (Inches(6.95), right_title, right_items, rcolor),
    ]:
        rect(s, x, Inches(2.05), Inches(5.6), Inches(0.5), col)
        tf = s.shapes[-1].text_frame
        tf.margin_left = Inches(0.12)
        p = tf.paragraphs[0]
        p.alignment = PP_ALIGN.LEFT
        r = p.add_run(); r.text = ttl; r.font.size = Pt(16); r.font.bold = True
        r.font.color.rgb = WHITE; r.font.name = FONT
        runs = [[R("•  ", 15, col, True), R(it, 15, SLATE, False)] for it in items]
        txt(s, x + Inches(0.05), Inches(2.75), Inches(5.5), Inches(3.9), runs,
            space_after=9, line_spacing=1.08)
    footer(s, _n)
    if note:
        notes(s, note)
    return s


def eq_slide(title, sub, eq_parts, explain, note=""):
    """eq_parts: list of (text, color, bold) making one formula line."""
    global _n
    _n += 1
    s = slide()
    bg(s, WHITE)
    head(s, title, sub)
    box = rect(s, Inches(0.75), Inches(2.15), Inches(11.85), Inches(1.5), PAPER)
    box.line.color.rgb = LINE; box.line.width = Pt(1)
    tf = box.text_frame; tf.vertical_anchor = MSO_ANCHOR.MIDDLE
    tf.margin_left = Inches(0.3)
    p = tf.paragraphs[0]; p.alignment = PP_ALIGN.CENTER
    for (t, color, bold) in eq_parts:
        r = p.add_run(); r.text = t; r.font.size = Pt(26); r.font.bold = bold
        r.font.color.rgb = color; r.font.name = MONO
    runs = []
    for b in explain:
        if isinstance(b, tuple):
            runs.append([R("›  ", 17, BLUE, True), R(b[0], 17, NAVY, True),
                         R(b[1], 17, SLATE, False)])
        else:
            runs.append([R("›  ", 17, BLUE, True), R(b, 17, SLATE, False)])
    txt(s, Inches(0.75), Inches(4.05), Inches(11.9), Inches(2.7), runs,
        space_after=12, line_spacing=1.1)
    footer(s, _n)
    if note:
        notes(s, note)
    return s


def funnel_slide():
    global _n
    _n += 1
    s = slide()
    bg(s, WHITE)
    head(s, "The 3-stage filter", "Progressively narrow ~2,000 pathways to a handful worth talking about")
    stages = [
        ("STAGE 1 · QC gate", "Pathway size ≥ 10 genes  AND  ≥ 2 DE genes", "fixed", SLATE, Inches(11.6)),
        ("STAGE 2 · Enrichment cutoff", "AGR ≥ 0.2  AND  AFC ≥ 0.5", "default, adjustable", BLUE, Inches(9.2)),
        ("STAGE 3 · Prioritization", "Above the 75th percentile on BOTH AGR and AFC", "slider, live", EMER, Inches(6.8)),
    ]
    y = Inches(2.2)
    for (ttl, body, tag, col, w) in stages:
        x = (SW - w) / 2
        bar = rect(s, x, y, w, Inches(1.25), col)
        tf = bar.text_frame; tf.vertical_anchor = MSO_ANCHOR.MIDDLE
        tf.margin_left = Inches(0.3)
        p = tf.paragraphs[0]; p.alignment = PP_ALIGN.CENTER
        r = p.add_run(); r.text = ttl + "   "; r.font.size = Pt(17); r.font.bold = True
        r.font.color.rgb = WHITE; r.font.name = FONT
        r = p.add_run(); r.text = "(" + tag + ")"; r.font.size = Pt(12); r.font.bold = False
        r.font.color.rgb = RGBColor(0xE2, 0xE8, 0xF0); r.font.name = FONT
        p2 = tf.add_paragraph(); p2.alignment = PP_ALIGN.CENTER
        r = p2.add_run(); r.text = body; r.font.size = Pt(14); r.font.color.rgb = WHITE
        r.font.name = FONT
        y = Emu(int(y) + Inches(1.55))
    txt(s, Inches(0.75), Inches(6.75), Inches(11.9), Inches(0.5),
        [[R("Everything the app plots downstream is the Stage-3 set — but you can move the cutoffs and watch the counts change.",
            14, MUTED, False)]], align=PP_ALIGN.CENTER)
    footer(s, _n)
    notes(s, "The key point: nothing is hidden. Stage 1 is a fixed quality gate. Stages 2 and 3 "
              "are yours to move, and on the Pathway Change page you SEE the QC-passing / enriched / "
              "prioritized counts update live as you drag. That transparency is what makes people trust it.")
    return s


def hierarchy_slide():
    global _n
    _n += 1
    s = slide()
    bg(s, WHITE)
    head(s, "A 3-tier Reactome hierarchy", "Redundant child pathways roll up into a few interpretable themes")
    tiers = [
        ("TIER 1 · Super-pathway", "~29 themes", "Metabolism · Immune System · Signal Transduction · Muscle Contraction …", BLUE, Inches(11.8)),
        ("TIER 2 · Sub-pathway", "~180 groups", "Cytokine Signaling · Lipid Metabolism · ECM Organization …", INDIGO, Inches(8.8)),
        ("TIER 3 · Pathway", "~2,000 terminal", "Interleukin-6 signaling · Cholesterol biosynthesis …", SLATE, Inches(5.8)),
    ]
    y = Inches(2.15)
    for (ttl, count, ex, col, w) in tiers:
        x = Inches(0.75)
        bar = rect(s, x, y, w, Inches(1.2), col)
        txt(s, x + Inches(0.25), y + Inches(0.12), w - Inches(0.5), Inches(0.5),
            [[R(ttl + "   ", 17, WHITE, True), R(count, 15, WHITE, False)]])
        txt(s, x + Inches(0.25), y + Inches(0.62), w - Inches(0.5), Inches(0.5),
            [[R(ex, 13, RGBColor(0xE2, 0xE8, 0xF0), False)]])
        y = Emu(int(y) + Inches(1.5))
    txt(s, Inches(0.75), Inches(6.75), Inches(11.9), Inches(0.5),
        [[R("Gene ratios are computed at Tier 3, then aggregated upward. Human = 29 super-pathways, mouse = 28.",
            14, MUTED, False)]])
    footer(s, _n)
    notes(s, "This is the core idea. A flat enrichment tool gives you hundreds of overlapping terms. "
              "Reactome already organizes pathways into a tree, so we compute the signal at the leaves "
              "and roll it up. You end up reasoning about ~29 themes, then drilling down only where it matters.")
    return s


FIGDIR = "/home/anita/Documents/SMC-SuperPathway-Analysis/figures"


def _png_size(path):
    """(width_px, height_px) from a PNG header, so we can fit-scale it."""
    import struct
    with open(path, "rb") as f:
        f.read(16)
        return struct.unpack(">II", f.read(8))


def image_slide(title, sub, image_name, caption, note=""):
    """A slide with a title, a fit-scaled figure (200-dpi PNG), and a caption."""
    global _n
    _n += 1
    s = slide()
    bg(s, WHITE)
    head(s, title, sub)
    path = f"{FIGDIR}/{image_name}"
    w_px, h_px = _png_size(path)
    w_in, h_in = w_px / 200.0, h_px / 200.0        # savefig dpi = 200
    box_w, box_h = 12.4, 4.5                        # available area under the header
    scale = min(box_w / w_in, box_h / h_in)
    fw, fh = w_in * scale, h_in * scale
    left = (13.333 - fw) / 2
    top = 1.7 + (box_h - fh) / 2
    s.shapes.add_picture(path, Inches(left), Inches(top), Inches(fw), Inches(fh))
    txt(s, Inches(0.7), Inches(6.42), Inches(11.9), Inches(0.55),
        [[R(caption, 12.5, MUTED, False)]], line_spacing=1.12)
    footer(s, _n)
    if note:
        notes(s, note)
    return s


# ═══════════════════════════════════════════════════════════════════════════
#  DECK
# ═══════════════════════════════════════════════════════════════════════════

# 1 — Title
s = title_slide(
    "REACTOME PATHWAY ENRICHMENT",
    ["Super-Pathway Analysis"],
    "From a transcriptome to a handful of biological themes — and always back to the genes.",
    "Anita Salamon, PhD  ·  Owens Laboratory, Robert M. Berne Cardiovascular Research Center, UVA",
)
notes(s, "90 minutes total. Balanced: ~15 min motivation+method, ~30–35 min live demo, "
         "~15 min concordance, ~15 min biology, ~10 min wrap+Q&A. "
         "Pre-flight: docker compose up -d; log in as admin@aol.com; My Analyses → search 'Owens' → "
         "Open 'Owens 1' so nothing is empty. Do NOT refresh the browser mid-demo.")

# 2 — Agenda
content(
    "Today — 90 minutes", "A short method primer, a long live demo, then the biology",
    [
        ("Why we built it — ", "the problem with a flat list of 500 enriched terms  (~7 min)"),
        ("How it works — ", "the 3-tier hierarchy, two metrics (AGR / AFC), a 3-stage filter  (~15 min)"),
        ("Live demo — ", "upload → story → filtering → hierarchy → gene explorer  (~30–35 min)"),
        ("Comparing conditions — ", "gene concordance and the GCS metric  (~15 min)"),
        ("The biology — ", "glutamine dependence of the fibrotic SMC program, and athero stimuli  (~15 min)"),
        ("Where it's going — ", "how to use it on your own data, and Q&A  (~10 min)"),
    ],
    note="Set expectations: this is mostly a live tool, not a slide talk. The slides frame the demo. "
         "Invite questions throughout — the Compare section especially tends to spark discussion.",
)

# ── SECTION 1
section("1", "Why we built it", "Differential expression gives you thousands of genes. "
        "Then what?", "≈ 7 min")

content(
    "The gap between a gene list and a conclusion", None,
    [
        ("You run DESeq2 — ", "and get 10,000 significant genes. No one can read that."),
        ("You run enrichment — ", "and get 500 GO / pathway terms, ~80% of them redundant restatements of each other."),
        ("You still have to decide — ", "what the experiment actually means, by hand, every time."),
        ("Direction gets lost — ", "most tools collapse UP and DOWN into one score, hiding opposing regulation."),
    ],
    note="Everyone in this room has lived this. The bottleneck isn't getting DE genes — it's turning "
         "them into a story you can defend. Enrichment helps but hands you a redundant wall of terms. "
         "Our claim: impose structure, keep direction, make the filtering explicit.",
)

content(
    "The idea in one sentence", None,
    [
        ("Organize every pathway ", "into Reactome's 3-tier hierarchy, so redundancy collapses into themes."),
        ("Score with two intuitive numbers — ", "how much of a pathway moved (AGR) and how hard (AFC)."),
        ("Keep UP and DOWN separate ", "the whole way through."),
        ("Make the filtering explicit and tunable — ", "you set the thresholds and see what each one costs."),
        ("Never lose the genes — ", "every theme drills back down to the individual DE genes."),
    ],
    note="This slide is the thesis. Read the last bullet slowly — 'you can always get back to the genes' "
         "is the line that makes a skeptical audience trust the abstraction.",
)

# ── SECTION 2
section("2", "How it works", "A hierarchy, two metrics, and a three-stage filter.", "≈ 15 min")

hierarchy_slide()

eq_slide(
    "Two metrics: how much, and how hard", "Plotted as the X and Y axes of the Pathway Change scatter",
    [("AGR", BLUE, True), ("ₓ = GR-UP + |GR-DOWN|", NAVY, True)],
    [
        ("AGR — Absolute Gene Ratio. ", "The total fraction of a pathway's genes that are DE, either direction. 'Range of change.' (X-axis)"),
        ("GR-UP, GR-DOWN — ", "up- and down-regulated DE genes over pathway size; kept separate so opposing regulation stays visible."),
        ("The second metric, AFC, ", "measures magnitude — next slide."),
    ],
    note="AGR answers 'how much of this pathway is involved?' A pathway where 8 of 10 genes are DE "
         "scores high on AGR regardless of fold-change. Emphasize UP and DOWN are tracked independently.",
)

eq_slide(
    "Two metrics: how much, and how hard", "The Y-axis of the same scatter",
    [("AFC", BLUE, True), ("ₓ = (1 / n_DE) · Σ |log₂FC_i|", NAVY, True)],
    [
        ("AFC — Average Fold Change. ", "Mean absolute log₂ fold-change over the DE genes in the pathway. 'Magnitude of change.' (Y-axis)"),
        ("Two different questions. ", "3 of 200 genes changing enormously is a different claim than half the genes shifting modestly."),
        ("The scatter shows both at once — ", "AGR across, AFC up — so you read breadth and depth together."),
    ],
    note="AFC answers 'what was the magnitude of change in the involved genes?' The power of the scatter "
         "is seeing both axes together: top-right = broad AND strong = your headline pathways.",
)

funnel_slide()

# ── SECTION 3
section("3", "Live demo", "The tool, on real mouse aortic smooth-muscle-cell data.", "≈ 30–35 min")

content(
    "What you're looking at", "The bundled dataset — your own SMC experiment",
    [
        ("Mouse aortic SMC (line M607), ", "17 conditions × 4 replicates = 68 samples, ~56,000 genes, all at 24 h."),
        ("The glutamine arms — ", "vehicle, PDGF+TGFβ, ± glutamine, ± high glutamine, ± CB-839 (GLS inhibitor)."),
        ("The atherosclerosis stimuli — ", "cholesterol, cholesterol + IL-1β, IL-1β, OxPAPC, PAPC."),
        ("Five contrasts are pre-computed ", "and labeled Owens 1–5, so no DESeq2 runs live unless we want one."),
    ],
    note="Ground the audience in the data before clicking anything. This is real, it's ours, and it "
         "spans exactly the stimuli this lab cares about. Pre-computed contrasts are the safety net.",
)

demo_slide(
    "Home & method", "≈ 3 min",
    ["Landing page — scroll slowly, sections fade in",
     "Super-pathway explorer — click Metabolism, expand its children",
     "Methodology block — the AGR / AFC equations on screen",
     "Click 'Get Started'"],
    "\"Before any data — this is the hierarchy, and these are the two numbers everything reduces to: "
    "how much of a pathway moved, and how hard.\"",
    note="The home page is fully static — it cannot fail. Use the super-pathway explorer to teach the "
         "3-tier idea live. Land on the methodology equations to preview AGR/AFC, then move on.",
)

demo_slide(
    "Run an analysis, live", "≈ 4 min",
    ["Count matrix tab → 'Load: SMC fibrotic transition (M607)'",
     "One click stages 68 samples + the sample sheet",
     "Builder: condition column → vehicle = Ctrl, PDGF_50+TGF_50 = Case",
     "Group name auto-fills → Run analysis"],
    "\"This is raw counts. It's running DESeq2 right now, then the enrichment pipeline — normally a "
    "day of scripting. About a minute here.\"",
    note="30–90 s runtime. If it feels slow or risky, bail out and open Owens 1 from My Analyses — "
         "identical result. Narrate the staged progress: Reading matrix → DESeq2 → enrichment.",
)

demo_slide(
    "Overview — the story", "≈ 4 min",
    ["'See the story →'",
     "Headline sentence writes itself from the data",
     "Four stat tiles; biological-theme bars (rose = up, indigo = down)",
     "Click the top theme → drills into that super-pathway",
     "'Biggest gene changes' — the strongest movers"],
    "\"Ten thousand genes just became one sentence and a ranked list of themes — and I can click any "
    "theme, or jump straight to the biggest-moving genes.\"",
    note="This is the payoff screen. The generated headline ('N DE genes reshape M themes') always "
         "lands. End on 'Biggest gene changes' — your first 'back to the genes' beat.",
)

demo_slide(
    "Pathway Change — the filter, live", "≈ 5 min",
    ["Drag the Prioritization slider",
     "Watch QC-passing → enriched → prioritized counts update live",
     "Scatter: solid lines = Stage 2, dashed = Stage 3",
     "Click a super-pathway in the legend to isolate it",
     "Click a dot → Pathway & Gene Browser → the actual UP/DOWN genes"],
    "\"Nothing is hidden. I set the thresholds, and I can see exactly what each one costs me — and "
    "every dot opens up into its genes.\"",
    note="The single most convincing screen. The live counters ARE the 3-stage funnel. Finish in the "
         "gene browser and let it sit — the 'back to the genes' promise, delivered.",
)

demo_slide(
    "Hierarchy views & explorer", "≈ 5 min",
    ["Super-Pathways — strip plot, then Heatmap",
     "Sub-Pathways — set super-pathway to your top theme (Tier 1 → Tier 2)",
     "Lollipop — drag Top N",
     "Gene Expression — plot Acta2, Myh11, Lgals3, Klf4 across all 17 conditions",
     "'From my analyses' auto-scopes the conditions"],
    "\"The same signal, three ways — and a separate explorer for raw normalized counts of any gene "
    "across every condition, no contrast required.\"",
    note="Lollipop Top-N is the most satisfying single control — slow down there. Gene Expression is "
         "independent of the pathway pipeline; good place to show a gene the room knows. Try log scale "
         "on Il6 — spans nearly 4 orders of magnitude.",
)

# ── SECTION 4
section("4", "Comparing conditions", "Two experiments, one question: where do they agree, and where "
        "do they diverge?", "≈ 15 min")

content(
    "Why compare, and what the tool answers", None,
    [
        ("Most real questions are comparative — ", "does removing glutamine blunt the fibrotic program? Which parts?"),
        ("Gene concordance — ", "for every shared gene, do the two conditions move it the same way, and how much?"),
        ("Pathway activity — ", "do the two conditions light up the same pathways, and by how much do they differ?"),
        ("All of it drills to the super-pathway ", "and gene level — same 'back to the genes' principle."),
    ],
    note="Frame the Compare tab as answering the questions people actually ask. The default tab is "
         "gene concordance. Set A = Owens 1 (PDGF+TGFβ), B = Owens 4 (same, glutamine-deprived).",
)

eq_slide(
    "The Gene Concordance Score", "One number per shared gene, then averaged up to pathways and themes",
    [("GCS", BLUE, True), ("_g = (FC_A · FC_B) / (1 + |FC_A − FC_B|)", NAVY, True)],
    [
        ("FC_A, FC_B — ", "the log₂ fold-change of a gene in conditions A and B."),
        ("Numerator rewards agreement in direction — ", "GCS > 0 concordant, GCS < 0 discordant."),
        ("Denominator penalizes divergence in magnitude — ", "same sign but very different size scores lower."),
        ("Roll up — ", "a pathway's or super-pathway's concordance is the mean GCS over its shared DE genes."),
    ],
    note="This is Eq. 8 on the Home page now. The intuition: sign agreement is necessary but not "
         "sufficient — two genes both up but one at +0.5 and one at +5 aren't really 'the same'.",
)

demo_slide(
    "Cross-compare, live", "≈ 6 min",
    ["Compare tab · A = Owens 1, B = Owens 4",
     "Gene concordance: % concordant, mean GCS, slope, R²",
     "Super-pathway list — click one → gene-level log₂FC vs log₂FC scatter",
     "Pathway activity tab: Lin's CCC, Spearman, Top Differences"],
    "\"76% of shared genes move the same way with and without glutamine — but the ones that break away "
    "from the diagonal are the glutamine-dependent part of the program.\"",
    note="Verified numbers for Owens1 vs Owens4: gene-level 76% concordant, mean GCS ≈ 2.0, R² ≈ 0.51, "
         "8,844 shared genes. Pathway-level CCC 0.73, Spearman 0.85. If asked, swap B to Owens 5 (CB-839) "
         "to ask whether GLS inhibition phenocopies glutamine withdrawal.",
)

content(
    "Reading the agreement numbers", "What each statistic is actually telling you",
    [
        ("Lin's CCC — ", "agreement with the y = x line. Penalizes both scatter AND systematic offset."),
        ("Spearman ρ — ", "rank agreement; use it across datasets on different scales."),
        ("% concordant — ", "fraction of shared genes moving the same direction (sign of GCS)."),
        ("Mean GCS — ", "concordance with magnitude — the headline single number."),
        ("Owens 1 vs Owens 4: ", "CCC 0.73, Spearman 0.85, 76% concordant — strong but not identical."),
    ],
    note="Pre-empt the stats question. CCC vs correlation: correlation can be high even with a "
         "systematic offset; CCC won't be. That's why we lead with CCC for same-scale comparisons.",
)

# ── SECTION 5
section("5", "The biology", "A worked example: which part of the fibrotic program actually "
        "depends on glutamine?", "≈ 15 min")

content(
    "The question", "PDGF+TGFβ pushes aortic SMCs into a fibrotic / phenotypically-modulated state",
    [
        ("The stimulus — ", "PDGF+TGFβ drives a broad transcriptional program in aortic SMCs."),
        ("The metabolic question — ", "glutamine fuels anaplerosis and nucleotide synthesis. Does the fibrotic program need it?"),
        ("The design — ", "run the fibrotic contrast (stimulus vs its matched vehicle) WITH and WITHOUT glutamine, then ask where the two responses agree and where they diverge."),
        ("Two independent SMC lines — ", "M607 at 24 h and M437 at 48 h, so anything real should replicate."),
    ],
    note="Frame the biology as ONE worked example of the concordance workflow, not a finished paper. "
         "The design is matched-vehicle: (stimulus vs vehicle) compared to (stimulus vs vehicle), each "
         "run in its own glutamine state, so the concordance isolates the glutamine-dependence of the "
         "fibrotic RESPONSE itself.",
)

image_slide(
    "First: what is the fibrotic program?", "M607 · PDGF+TGFβ vs vehicle, DE genes rolled up to themes",
    "fig_signature_m607.png",
    "A broad response: signaling, immune, cell-cycle and metabolic themes all shift (UP rose, DOWN indigo). "
    "The question is which of these need glutamine.",
    note="~10,900 DE genes span most of the hierarchy. Don't dwell; this is context for the divergence "
         "figures that follow. Note cell cycle and RNA metabolism are prominent here, and remember them.",
)

image_slide(
    "Which parts depend on glutamine?", "M607 · 24 h · fibrotic response, glutamine + vs -",
    "fig_divergence_m607.png",
    "80% of shared genes move the same way ±glutamine (left). But the proliferative / biosynthetic arm "
    "(DNA replication, cell cycle, RNA metabolism, chromatin) loses concordance (right, red), while ECM "
    "and contractile programs are preserved (blue).",
    note="Left scatter: most genes on the diagonal (concordant, blue); the off-diagonal red genes are the "
         "glutamine-dependent slice. Right: super-pathways split at the overall mean GCS. The red cluster "
         "near zero is the proliferative/biosynthetic arm. ECM and muscle contraction sit right = preserved. "
         "Biologically clean: glutamine feeds proliferation and nucleotide synthesis, not matrix remodeling.",
)

image_slide(
    "The same split in a second line", "M437 · 48 h · a different SMC line and a later timepoint",
    "fig_divergence_m437.png",
    "81% concordant overall. The identical set of proliferative themes is glutamine-dependent, and ECM / "
    "muscle contraction are again preserved. Two lines, two timepoints, the same result.",
    note="This is the money slide: the finding REPLICATES across an independent line and timepoint. "
         "Same red cluster (DNA replication, cell cycle, chromatin, RNA metabolism), same blue preserved "
         "themes (ECM, muscle contraction, drug ADME). Reproducibility is the argument.",
)

content(
    "What's a result and what's a hypothesis", "Say this plainly, it earns credibility",
    [
        ("The finding — ", "the proliferative/biosynthetic arm of the fibrotic program is glutamine-dependent; the matrix/contractile arm is not. Reproduced in two lines."),
        ("Still a hypothesis — ", "n = 4 per condition, two timepoints, two lines; the tool localizes where to look, it does not replace validation."),
        ("Cheap next questions the tool sets up — ", "does CB-839 (GLS inhibitor) phenocopy withdrawal? Does DMKG (αKG) rescue it? When in the 0–72 h course does the split appear? All are one Compare away."),
        ("Every claim is traceable — ", "theme → pathway → gene → the DESeq2-normalized counts."),
    ],
    note="Do not oversell. The reproducibility is the strong part; keep the mechanism as a hypothesis. "
         "The M437 dataset already contains the CB-839, DMKG-rescue, and full time-course arms, so each "
         "'next question' is genuinely a few clicks, not a new experiment.",
)

# ── SECTION 6
section("6", "Using it & what's next", "Your data, three ways in — plus the roadmap.", "≈ 10 min")

content(
    "Getting your own data in", "Three tabs on the Upload page — human or mouse, Reactome V91–V95",
    [
        ("DE results table — ", "a CSV/TSV/Excel from DESeq2, limma, edgeR, or Seurat; columns auto-detected."),
        ("Import from GEO — ", "give a series accession, we pull the counts and run DESeq2 for you."),
        ("Count matrix — ", "upload raw counts + an optional sample sheet; we run DESeq2 and the pipeline."),
        ("Self-serve & local — ", "accounts on the login page; the whole stack is one 'docker compose up'."),
    ],
    note="Make it concrete that they can use this on Monday. The GEO path is the wow-factor for public "
         "data; the count-matrix path is what they'll use for their own experiments.",
)

content(
    "Roadmap & honest limitations", None,
    [
        ("Reactome-only today — ", "the hierarchy is Reactome's; other ontologies are future work."),
        ("Two species — ", "human and mouse; others need a prebuilt hierarchy."),
        ("Results are session-scoped in the browser — ", "saved analyses persist server-side and reload on demand."),
        ("Coming — ", "batch export of all plots, and in-app single-cell DE (with Vlad)."),
        ("Feedback wanted — ", "which comparisons, which exports, which stats you'd actually use."),
    ],
    note="Being upfront about limitations disarms the methods critics. End by explicitly asking the "
         "room what they'd want — this is a lab tool and they are the users.",
)

# Summary
_n += 1
s = slide()
bg(s, NAVY)
rect(s, Inches(0.6), Inches(1.5), Inches(0.9), Inches(0.08), BLUE)
txt(s, Inches(0.6), Inches(1.9), Inches(12), Inches(2.4),
    [[R("From 10,000 genes to a", 34, WHITE, True)],
     [R("handful of themes — and back.", 34, WHITE, True)]], line_spacing=1.05)
txt(s, Inches(0.62), Inches(4.0), Inches(11.8), Inches(2.0),
    [[R("Hierarchy collapses redundancy. AGR and AFC make the signal readable. ", 19, RGBColor(0xCB, 0xD5, 0xE1), False)],
     [R("Explicit filtering keeps it honest. Concordance compares conditions. ", 19, RGBColor(0xCB, 0xD5, 0xE1), False)],
     [R("And every theme drills back down to the genes.", 19, RGBColor(0x93, 0xB4, 0xF0), True)]],
    line_spacing=1.25)
footer(s, _n, dark=True)
notes(s, "Land the one-liner. Then straight into Q&A — leave the app open on a screen you like "
         "(the Pathway Change scatter or the Overview page both make good backdrops).")

# Q&A
_n += 1
s = slide()
bg(s, NAVY)
txt(s, Inches(0.6), Inches(0.9), Inches(12), Inches(1.0), [[R("Questions", 40, WHITE, True)]])
rect(s, Inches(0.62), Inches(1.85), Inches(0.8), Inches(0.06), BLUE)
qa = [
    ("How is this different from GSEA / Enrichr?", "Those give a flat ranked list. We impose Reactome's hierarchy so redundant terms roll up into ~29 themes, and we keep UP / DOWN separate throughout."),
    ("Why AGR/AFC instead of adjusted p-values?", "They ask different questions — what fraction of a pathway moved, and how hard. The scatter shows both at once."),
    ("Can I use my own data?", "Yes — DE table, GEO accession, or raw counts. Human or mouse, Reactome V91–V95. Accounts are self-serve."),
    ("Is the glutamine result real?", "Preliminary — n = 4, one timepoint, one cell line. Hypothesis-generating."),
]
runs = []
for q, a in qa:
    runs.append([R("Q  ", 16, RGBColor(0x93, 0xB4, 0xF0), True), R(q, 16, WHITE, True)])
    runs.append([R("     ", 15, WHITE, False), R(a, 15, RGBColor(0xCB, 0xD5, 0xE1), False)])
txt(s, Inches(0.75), Inches(2.25), Inches(11.9), Inches(4.5), runs, space_after=11, line_spacing=1.12)
footer(s, _n, dark=True)
notes(s, "Backup answers are in the notes. If asked something you can't answer live, say you'll follow "
         "up — don't improvise a stats claim.")

# Backup — metric reference
content(
    "Backup — metric definitions", "For the methods questions",
    [
        ("GR-UP / GR-DOWN — ", "up / (−down) DE genes over pathway size, per direction."),
        ("AGR — ", "GR-UP + |GR-DOWN|  ·  total DE fraction, X-axis."),
        ("AFC — ", "mean |log₂FC| over the pathway's DE genes, Y-axis."),
        ("GCS — ", "(FC_A·FC_B)/(1+|FC_A−FC_B|) per gene; mean over shared genes for a pathway."),
        ("Stages — ", "QC (size ≥ 10, DE ≥ 2) → cutoff (AGR ≥ 0.2, AFC ≥ 0.5) → 75th-percentile prioritization."),
    ],
    note="Reference slide — jump here if the method discussion goes deep.",
)

prs.save("/home/anita/Documents/SMC-SuperPathway-Analysis/demo_slides.pptx")
print(f"Saved demo_slides.pptx with {len(prs.slides.__iter__.__self__._sldIdLst)} slides")
