<template>
  <section class="max-w-6xl mx-auto px-6 py-24">
    <p class="text-xs font-semibold uppercase tracking-[0.2em] text-blue-600 text-center mb-3 reveal">HOW IT WORKS</p>
    <h2 class="text-3xl font-bold text-center text-slate-900 mb-16 reveal">From Transcriptome to Super-Pathways</h2>

    <!-- Step 1: Upload Data -->
    <div class="flex flex-col md:flex-row items-center gap-10 mb-20 reveal-left">
      <div class="flex-1">
        <div class="w-12 h-12 rounded-xl bg-blue-50 border border-blue-200 flex items-center justify-center mb-4">
          <span class="text-xl font-bold text-blue-600">1</span>
        </div>
        <h3 class="text-xl font-bold text-slate-900 mb-3">Bring Your Data — or a public dataset</h3>
        <p class="text-slate-600 leading-relaxed mb-4">
          Already have differential-expression results (DESeq2, limma, edgeR, Seurat)? Upload the table —
          columns are auto-detected (CSV, Excel, TSV). No DE table? Pull a public
          <span class="font-semibold text-slate-700">GEO series</span> by accession, or upload a raw
          <span class="font-semibold text-slate-700">count matrix + sample info</span> — and we run
          <span class="font-semibold text-slate-700">DESeq2</span> for you, covariates and all.
        </p>
        <div class="flex flex-wrap gap-2">
          <span class="text-xs px-2.5 py-1 rounded-full bg-blue-50 border border-blue-200 text-blue-700">Upload DE table</span>
          <span class="text-xs px-2.5 py-1 rounded-full bg-blue-50 border border-blue-200 text-blue-700">Import from GEO</span>
          <span class="text-xs px-2.5 py-1 rounded-full bg-blue-50 border border-blue-200 text-blue-700">Count matrix → DESeq2</span>
        </div>
      </div>
      <div class="flex-1 max-w-md">
        <div class="bg-slate-900 rounded-xl p-5 font-mono text-xs leading-relaxed shadow-xl">
          <div class="flex items-center gap-1.5 mb-3">
            <span class="w-2.5 h-2.5 rounded-full bg-red-500" />
            <span class="w-2.5 h-2.5 rounded-full bg-yellow-500" />
            <span class="w-2.5 h-2.5 rounded-full bg-green-500" />
          </div>
          <div class="text-slate-400">
            <span class="text-slate-600"># Option A — your DE results file</span><br />
            <span class="text-slate-600">gene</span>,<span class="text-slate-600">log2FC</span>,<span class="text-slate-600">padj</span><br />
            <span class="text-emerald-400">Acta2</span>,<span class="text-rose-400">2.34</span>,<span class="text-blue-400">0.001</span><br />
            <span class="text-emerald-400">Fn1</span>,<span class="text-rose-400">3.12</span>,<span class="text-blue-400">0.0001</span><br />
            <br />
            <span class="text-slate-600"># Option B — a public GEO series</span><br />
            <span class="text-slate-500">accession</span> <span class="text-emerald-400">GSE164471</span> <span class="text-slate-600">→ DESeq2</span><br />
            <br />
            <span class="text-slate-600"># Option C — raw counts + sample info</span><br />
            <span class="text-slate-500">counts.csv</span> + <span class="text-slate-500">samples.csv</span> <span class="text-slate-600">→ DESeq2</span>
          </div>
        </div>
      </div>
    </div>

    <!-- Step 2: Separate UP & DOWN -->
    <div class="flex flex-col md:flex-row-reverse items-center gap-10 mb-20 reveal-right">
      <div class="flex-1">
        <div class="w-12 h-12 rounded-xl bg-blue-50 border border-blue-200 flex items-center justify-center mb-4">
          <span class="text-xl font-bold text-blue-600">2</span>
        </div>
        <h3 class="text-xl font-bold text-slate-900 mb-3">Separate UP & DOWN</h3>
        <p class="text-slate-600 leading-relaxed">
          Genes are split by direction of change. Upregulated and downregulated genes are tracked independently
          throughout the entire analysis, giving you directional insight at every level.
        </p>
      </div>
      <div class="flex-1 max-w-md">
        <div class="bg-white rounded-xl border border-slate-200 p-5 shadow-sm">
          <div class="flex items-end gap-6 justify-center h-32">
            <div class="flex flex-col items-center gap-2">
              <div class="w-16 bg-rose-500 rounded-t" style="height: 72px" />
              <span class="text-xs font-semibold text-slate-700">1,894 UP</span>
            </div>
            <div class="flex flex-col items-center gap-2">
              <div class="w-16 bg-indigo-500 rounded-t" style="height: 80px" />
              <span class="text-xs font-semibold text-slate-700">2,086 DOWN</span>
            </div>
          </div>
        </div>
      </div>
    </div>

    <!-- Step 3: Measure Pathway Change -->
    <div class="flex flex-col md:flex-row items-center gap-10 mb-20 reveal-left">
      <div class="flex-1">
        <div class="w-12 h-12 rounded-xl bg-blue-50 border border-blue-200 flex items-center justify-center mb-4">
          <span class="text-xl font-bold text-blue-600">3</span>
        </div>
        <h3 class="text-xl font-bold text-slate-900 mb-3">Measure Pathway Change</h3>
        <p class="text-slate-600 leading-relaxed">
          Every gene maps onto Reactome's ~2,000 pathways. Two metrics per pathway:
          <strong>Range of Change</strong> (AGR), total fraction of DE genes, and
          <strong>Magnitude of Change</strong> (AFC), mean absolute log2 fold-change.
        </p>
      </div>
      <div class="flex-1 max-w-md">
        <div class="space-y-3">
          <div class="bg-slate-50 rounded-xl border border-slate-200 p-4">
            <div class="font-mono text-sm text-slate-800 mb-1">
              <span class="text-blue-600 font-bold">AGR</span> = GR-UP + |GR-DOWN|
            </div>
            <div class="text-xs text-slate-500">Range of Change: total fraction of DE genes</div>
          </div>
          <div class="bg-slate-50 rounded-xl border border-slate-200 p-4">
            <div class="font-mono text-sm text-slate-800 mb-1">
              <span class="text-blue-600 font-bold">AFC</span> = (1/n<sub>DE</sub>) &Sigma;|log<sub>2</sub>FC<sub>i</sub>|
            </div>
            <div class="text-xs text-slate-500">Magnitude of Change: mean absolute log2 fold-change</div>
          </div>
        </div>
      </div>
    </div>

    <!-- Step 4: 3-Tier Hierarchy -->
    <div class="flex flex-col md:flex-row-reverse items-center gap-10 mb-20 reveal-right">
      <div class="flex-1">
        <div class="w-12 h-12 rounded-xl bg-blue-50 border border-blue-200 flex items-center justify-center mb-4">
          <span class="text-xl font-bold text-blue-600">4</span>
        </div>
        <h3 class="text-xl font-bold text-slate-900 mb-3">3-Tier Hierarchy</h3>
        <p class="text-slate-600 leading-relaxed">
          ~2,600 pathways roll up into 186 sub-pathways, which aggregate into 29 super-pathways.
          Gene ratios propagate upward, so every level carries quantitative directional information.
        </p>
      </div>
      <div class="flex-1 max-w-md">
        <div class="bg-white rounded-xl border border-slate-200 p-5 shadow-sm">
          <!-- Metabolism example tree -->
          <div class="space-y-1 text-sm">
            <div class="flex items-center gap-2">
              <span class="w-3 h-3 rounded bg-blue-600" />
              <span class="font-semibold text-slate-900">Metabolism</span>
              <span class="text-xs text-slate-400 ml-auto">Tier 1</span>
            </div>
            <div class="pl-5 border-l-2 border-slate-200 ml-1.5 space-y-1 pt-1">
              <div>
                <div class="flex items-center gap-2">
                  <span class="w-2.5 h-2.5 rounded bg-indigo-400" />
                  <span class="text-slate-700">Lipid Metabolism</span>
                  <span class="text-xs text-slate-400 ml-auto">Tier 2</span>
                </div>
                <div class="pl-5 border-l-2 border-slate-100 ml-1 space-y-0.5 pt-0.5">
                  <div class="flex items-center gap-2">
                    <span class="w-2 h-2 rounded bg-slate-400" />
                    <span class="text-slate-500 text-xs">FA Synthesis</span>
                  </div>
                  <div class="flex items-center gap-2">
                    <span class="w-2 h-2 rounded bg-slate-400" />
                    <span class="text-slate-500 text-xs">Cholesterol</span>
                  </div>
                </div>
              </div>
              <div>
                <div class="flex items-center gap-2">
                  <span class="w-2.5 h-2.5 rounded bg-indigo-400" />
                  <span class="text-slate-700">Amino Acid</span>
                  <span class="text-xs text-slate-400 ml-auto">Tier 2</span>
                </div>
                <div class="pl-5 border-l-2 border-slate-100 ml-1 space-y-0.5 pt-0.5">
                  <div class="flex items-center gap-2">
                    <span class="w-2 h-2 rounded bg-slate-400" />
                    <span class="text-slate-500 text-xs">Branched</span>
                  </div>
                  <div class="flex items-center gap-2">
                    <span class="w-2 h-2 rounded bg-slate-400" />
                    <span class="text-slate-500 text-xs">Urea Cycle</span>
                  </div>
                </div>
              </div>
            </div>
          </div>
        </div>
      </div>
    </div>

    <!-- Step 5: Visualize -->
    <div class="flex flex-col md:flex-row items-center gap-10 reveal-left">
      <div class="flex-1">
        <div class="w-12 h-12 rounded-xl bg-blue-50 border border-blue-200 flex items-center justify-center mb-4">
          <span class="text-xl font-bold text-blue-600">5</span>
        </div>
        <h3 class="text-xl font-bold text-slate-900 mb-3">Visualize & Explore</h3>
        <p class="text-slate-600 leading-relaxed">
          Scatter plots, heatmaps, lollipop charts, and a hierarchical pathway browser.
          Every visualization is interactive and publication-ready.
        </p>
      </div>
      <div class="flex-1 max-w-md">
        <div class="grid grid-cols-3 gap-3">
          <div v-for="viz in [
            { icon: 'M4 5a1 1 0 011-1h14a1 1 0 011 1v2a1 1 0 01-1 1H5a1 1 0 01-1-1V5zM4 13a1 1 0 011-1h6a1 1 0 011 1v6a1 1 0 01-1 1H5a1 1 0 01-1-1v-6zM16 13a1 1 0 011-1h2a1 1 0 011 1v6a1 1 0 01-1 1h-2a1 1 0 01-1-1v-6z', label: 'Heatmaps' },
            { icon: 'M9 19v-6a2 2 0 00-2-2H5a2 2 0 00-2 2v6a2 2 0 002 2h2a2 2 0 002-2zm0 0V9a2 2 0 012-2h2a2 2 0 012 2v10m-6 0a2 2 0 002 2h2a2 2 0 002-2m0 0V5a2 2 0 012-2h2a2 2 0 012 2v14a2 2 0 01-2 2h-2a2 2 0 01-2-2z', label: 'Lollipop' },
            { icon: 'M21 21l-6-6m2-5a7 7 0 11-14 0 7 7 0 0114 0z', label: 'Explorer' },
          ]" :key="viz.label"
            class="bg-slate-50 rounded-lg border border-slate-200 p-4 text-center"
          >
            <svg class="w-6 h-6 mx-auto mb-2 text-indigo-500" fill="none" viewBox="0 0 24 24" stroke="currentColor" stroke-width="1.5">
              <path stroke-linecap="round" stroke-linejoin="round" :d="viz.icon" />
            </svg>
            <span class="text-xs font-medium text-slate-700">{{ viz.label }}</span>
          </div>
        </div>
      </div>
    </div>
  </section>
</template>
