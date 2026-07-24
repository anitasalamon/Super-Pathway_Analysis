<template>
  <section class="bg-slate-50 border-t border-slate-200 py-20">
    <div class="max-w-6xl mx-auto px-6">
      <div class="flex flex-col lg:flex-row gap-12 reveal">
        <!-- ═══════════ Left column: Methodology ═══════════ -->
        <div class="flex-1">
          <div class="bg-white rounded-2xl border border-slate-200 p-7">
            <!-- Header -->
            <div class="flex items-center gap-2.5 mb-6 pb-4 border-b border-slate-100">
              <svg class="w-5 h-5 text-blue-600" fill="none" viewBox="0 0 24 24" stroke="currentColor" stroke-width="1.5">
                <path stroke-linecap="round" stroke-linejoin="round" d="M15.75 15.75V18m-7.5-6.75h.008v.008H8.25v-.008zm0 2.25h.008v.008H8.25V13.5zm0 2.25h.008v.008H8.25v-.008zm0 2.25h.008v.008H8.25V18zm2.498-6.75h.007v.008h-.007v-.008zm0 2.25h.007v.008h-.007V13.5zm0 2.25h.007v.008h-.007v-.008zm0 2.25h.007v.008h-.007V18zm2.504-6.75h.008v.008h-.008v-.008zm0 2.25h.008v.008h-.008V13.5zm0 2.25h.008v.008h-.008v-.008zm0 2.25h.008v.008h-.008V18zm2.498-6.75h.008v.008h-.008v-.008zm0 2.25h.008v.008h-.008V13.5zM8.25 6h7.5v2.25h-7.5V6zM12 2.25c-1.892 0-3.758.11-5.593.322C5.307 2.7 4.5 3.65 4.5 4.757V19.5a2.25 2.25 0 002.25 2.25h10.5a2.25 2.25 0 002.25-2.25V4.757c0-1.108-.806-2.057-1.907-2.185A48.507 48.507 0 0012 2.25z" />
              </svg>
              <h3 class="text-xl font-bold text-slate-900 tracking-tight">Methodology</h3>
            </div>

            <!-- ── Gene Ratio Calculations ── -->
            <div class="flex items-center gap-2 mb-3">
              <svg class="w-4 h-4 text-blue-600" fill="none" viewBox="0 0 24 24" stroke="currentColor" stroke-width="1.5">
                <path stroke-linecap="round" stroke-linejoin="round" d="M3.75 3v11.25A2.25 2.25 0 006 16.5h2.25M3.75 3h-1.5m1.5 0h16.5m0 0h1.5m-1.5 0v11.25A2.25 2.25 0 0118 16.5h-2.25m-7.5 0h7.5m-7.5 0l-1 3m8.5-3l1 3m0 0l.5 1.5m-.5-1.5h-9.5m0 0l-.5 1.5" />
              </svg>
              <h4 class="text-sm font-bold text-slate-900 tracking-tight">Gene Ratio Calculations</h4>
            </div>
            <p class="text-sm text-slate-500 mb-4">For each pathway, the following metrics are calculated:</p>

            <!-- Eq 1: GR-UP -->
            <h5 class="text-[13px] font-semibold text-slate-800 mb-2 flex items-center gap-1.5">
              <svg class="w-3.5 h-3.5 text-rose-500" fill="currentColor" viewBox="0 0 20 20">
                <path fill-rule="evenodd" d="M10 17a.75.75 0 01-.75-.75V5.612L5.29 9.77a.75.75 0 01-1.08-1.04l5.25-5.5a.75.75 0 011.08 0l5.25 5.5a.75.75 0 11-1.08 1.04l-3.96-4.158V16.25A.75.75 0 0110 17z" clip-rule="evenodd" />
              </svg>
              1. Upregulated Gene Ratio (GR-UP)
            </h5>
            <div class="eq-box mb-4">
              <span class="eq-label">EQ. 1</span>
              <span class="eq-formula">GR-UP<sub>X</sub> = n<sub>&uarr;</sub> / n<sub>X</sub></span>
            </div>

            <!-- Eq 2: GR-DOWN -->
            <h5 class="text-[13px] font-semibold text-slate-800 mb-2 flex items-center gap-1.5">
              <svg class="w-3.5 h-3.5 text-indigo-500" fill="currentColor" viewBox="0 0 20 20">
                <path fill-rule="evenodd" d="M10 3a.75.75 0 01.75.75v10.638l3.96-4.158a.75.75 0 111.08 1.04l-5.25 5.5a.75.75 0 01-1.08 0l-5.25-5.5a.75.75 0 111.08-1.04l3.96 4.158V3.75A.75.75 0 0110 3z" clip-rule="evenodd" />
              </svg>
              2. Downregulated Gene Ratio (GR-DOWN)
            </h5>
            <div class="eq-box mb-1">
              <span class="eq-label">EQ. 2</span>
              <span class="eq-formula">GR-DOWN<sub>X</sub> = &minus;n<sub>&darr;</sub> / n<sub>X</sub></span>
            </div>
            <p class="text-xs text-slate-400 mb-4">n<sub>&uarr;</sub>, n<sub>&darr;</sub> = upregulated and downregulated DE genes in X; n<sub>X</sub> = pathway size</p>

            <!-- Eq 3: GR -->
            <h5 class="text-[13px] font-semibold text-slate-800 mb-2 flex items-center gap-1.5">
              <span class="text-slate-400 text-sm font-mono">=</span>
              3. Net Gene Ratio (GR)
            </h5>
            <div class="eq-box mb-4">
              <span class="eq-label">EQ. 3</span>
              <span class="eq-formula">GR<sub>X</sub> = GR-UP<sub>X</sub> + GR-DOWN<sub>X</sub></span>
            </div>

            <!-- Eq 4: MGR -->
            <h5 class="text-[13px] font-semibold text-slate-800 mb-2 flex items-center gap-1.5">
              <span class="text-slate-400 text-sm font-mono">&divide;</span>
              4. Mean Gene Ratio (MGR)
            </h5>
            <p class="text-sm text-slate-500 mb-2">For super-pathways or sub-pathways (aggregated):</p>
            <div class="eq-box mb-4">
              <span class="eq-label">EQ. 4</span>
              <span class="eq-formula">MGR<sub>X</sub> = (1/n) &Sigma;<sub>j=1</sub><sup>n</sup> GR<sub>Y<sub>j</sub></sub> &nbsp;&nbsp; {Y<sub>1</sub>, ..., Y<sub>n</sub>} &sub; X</span>
            </div>

            <!-- Eq 5: SGR -->
            <h5 class="text-[13px] font-semibold text-slate-800 mb-2 flex items-center gap-1.5">
              <span class="text-slate-400 text-sm font-mono">+</span>
              5. Sum of Gene Ratios (SGR)
            </h5>
            <div class="eq-box mb-8">
              <span class="eq-label">EQ. 5</span>
              <span class="eq-formula">SGR<sub>X</sub> = &Sigma;<sub>j=1</sub><sup>n</sup> GR<sub>Y<sub>j</sub></sub> &nbsp;&nbsp; {Y<sub>1</sub>, ..., Y<sub>n</sub>} &sub; X</span>
            </div>

            <!-- ── Pathway Change Metrics ── -->
            <div class="flex items-center gap-2 mb-3">
              <svg class="w-4 h-4 text-blue-600" fill="none" viewBox="0 0 24 24" stroke="currentColor" stroke-width="1.5">
                <path stroke-linecap="round" stroke-linejoin="round" d="M7.5 21L3 16.5m0 0L7.5 12M3 16.5h13.5m0-13.5L21 7.5m0 0L16.5 12M21 7.5H7.5" />
              </svg>
              <h4 class="text-sm font-bold text-slate-900 tracking-tight">Pathway Change Metrics</h4>
            </div>
            <p class="text-sm text-slate-500 mb-4">Plotted on the Pathway Change scatter:</p>

            <!-- Eq 6: AGR -->
            <h5 class="text-[13px] font-semibold text-slate-800 mb-2 flex items-center gap-1.5">
              <svg class="w-3.5 h-3.5 text-slate-500" fill="none" viewBox="0 0 24 24" stroke="currentColor" stroke-width="1.5">
                <path stroke-linecap="round" stroke-linejoin="round" d="M7.5 21L3 16.5m0 0L7.5 12M3 16.5h13.5m0-13.5L21 7.5m0 0L16.5 12M21 7.5H7.5" />
              </svg>
              6. Range of Change (AGR)
            </h5>
            <div class="eq-box mb-1">
              <span class="eq-label">EQ. 6</span>
              <span class="eq-formula"><span class="text-blue-600 font-bold">AGR</span><sub>X</sub> = GR-UP<sub>X</sub> + |GR-DOWN<sub>X</sub>|</span>
            </div>
            <p class="text-xs text-slate-400 mb-4">Total fraction of pathway genes that are DE, regardless of direction (X-axis).</p>

            <!-- Eq 7: AFC -->
            <h5 class="text-[13px] font-semibold text-slate-800 mb-2 flex items-center gap-1.5">
              <svg class="w-3.5 h-3.5 text-slate-500" fill="none" viewBox="0 0 24 24" stroke="currentColor" stroke-width="1.5">
                <path stroke-linecap="round" stroke-linejoin="round" d="M12 3v17.25m0 0c-1.472 0-2.882.265-4.185.75M12 20.25c1.472 0 2.882.265 4.185.75M18.75 4.97A48.416 48.416 0 0012 4.5c-2.291 0-4.545.16-6.75.47m13.5 0c1.01.143 2.01.317 3 .52m-3-.52l2.62 10.726c.122.499-.106 1.028-.589 1.202a5.988 5.988 0 01-2.031.352 5.988 5.988 0 01-2.031-.352c-.483-.174-.711-.703-.59-1.202L18.75 4.971zm-16.5.52c.99-.203 1.99-.377 3-.52m0 0l2.62 10.726c.122.499-.106 1.028-.589 1.202a5.989 5.989 0 01-2.031.352 5.989 5.989 0 01-2.031-.352c-.483-.174-.711-.703-.59-1.202L5.25 4.971z" />
              </svg>
              7. Magnitude of Change (AFC)
            </h5>
            <div class="eq-box mb-1">
              <span class="eq-label">EQ. 7</span>
              <span class="eq-formula"><span class="text-blue-600 font-bold">AFC</span><sub>X</sub> = (1/n<sub>DE</sub>) &Sigma;<sub>i=1</sub><sup>n<sub>DE</sub></sup> |log<sub>2</sub>FC<sub>i</sub>|</span>
            </div>
            <p class="text-xs text-slate-400 mb-8">Mean absolute log<sub>2</sub> fold-change of the n<sub>DE</sub> differentially expressed genes in pathway X (Y-axis).</p>

            <!-- ── Cross-Dataset Concordance ── -->
            <div class="flex items-center gap-2 mb-3">
              <svg class="w-4 h-4 text-blue-600" fill="none" viewBox="0 0 24 24" stroke="currentColor" stroke-width="1.5">
                <path stroke-linecap="round" stroke-linejoin="round" d="M7.5 21L3 16.5m0 0L7.5 12M3 16.5h13.5m0-13.5L21 7.5m0 0L16.5 12M21 7.5H7.5" />
              </svg>
              <h4 class="text-sm font-bold text-slate-900 tracking-tight">Cross-Dataset Concordance</h4>
            </div>
            <p class="text-sm text-slate-500 mb-4">When comparing two conditions, each shared gene gets a Gene Concordance Score:</p>

            <!-- Eq 8: GCS -->
            <h5 class="text-[13px] font-semibold text-slate-800 mb-2 flex items-center gap-1.5">
              <svg class="w-3.5 h-3.5 text-slate-500" fill="none" viewBox="0 0 24 24" stroke="currentColor" stroke-width="1.5">
                <path stroke-linecap="round" stroke-linejoin="round" d="M9 17.25v1.007a3 3 0 01-.879 2.122L7.5 21h9l-.621-.621A3 3 0 0115 18.257V17.25m6-12V15a2.25 2.25 0 01-2.25 2.25H5.25A2.25 2.25 0 013 15V5.25m18 0A2.25 2.25 0 0018.75 3H5.25A2.25 2.25 0 003 5.25m18 0V12a2.25 2.25 0 01-2.25 2.25H5.25A2.25 2.25 0 013 12V5.25" />
              </svg>
              8. Gene Concordance Score (GCS)
            </h5>
            <div class="eq-box mb-1">
              <span class="eq-label">EQ. 8</span>
              <span class="eq-formula"><span class="text-blue-600 font-bold">GCS</span><sub>g</sub> = (FC<sub>g,A</sub> &middot; FC<sub>g,B</sub>) / (1 + |FC<sub>g,A</sub> &minus; FC<sub>g,B</sub>|)</span>
            </div>
            <p class="text-xs text-slate-400 mb-2">FC<sub>g,A</sub>, FC<sub>g,B</sub> = the log<sub>2</sub> fold-change of gene g in conditions A and B. The numerator rewards agreement in direction (GCS &gt; 0 = concordant, &lt; 0 = discordant); the denominator penalizes divergence in magnitude.</p>
            <p class="text-xs text-slate-400 mb-8">A pathway's or super-pathway's concordance is the mean GCS over its shared DE genes, and % concordant is the fraction with GCS &gt; 0.</p>

            <!-- ── 3-Stage Enrichment Pipeline ── -->
            <div class="flex items-center gap-2 mb-3">
              <svg class="w-4 h-4 text-blue-600" fill="none" viewBox="0 0 24 24" stroke="currentColor" stroke-width="1.5">
                <path stroke-linecap="round" stroke-linejoin="round" d="M12 3c2.755 0 5.455.232 8.083.678.533.09.917.556.917 1.096v1.044a2.25 2.25 0 01-.659 1.591l-5.432 5.432a2.25 2.25 0 00-.659 1.591v2.927a2.25 2.25 0 01-1.244 2.013L9.75 21v-6.568a2.25 2.25 0 00-.659-1.591L3.659 7.409A2.25 2.25 0 013 5.818V4.774c0-.54.384-1.006.917-1.096A48.32 48.32 0 0112 3z" />
              </svg>
              <h4 class="text-sm font-bold text-slate-900 tracking-tight">3-Stage Enrichment Pipeline</h4>
            </div>
            <p class="text-sm text-slate-500 mb-4">Pathways pass through three progressive filters:</p>

            <!-- Stage 1 -->
            <div class="stage-card mb-3">
              <div class="flex items-center gap-2 mb-1.5">
                <span class="stage-badge">STAGE 1</span>
                <span class="text-[13px] font-semibold text-slate-900">QC Cutoff</span>
              </div>
              <p class="text-xs text-slate-500 leading-relaxed">
                Pathway size &ge; 10 genes AND &ge; 2 DE genes. Fixed, non-adjustable gate.
              </p>
            </div>

            <!-- Down arrow -->
            <div class="flex justify-center my-1">
              <svg class="w-4 h-4 text-slate-300" fill="currentColor" viewBox="0 0 20 20">
                <path fill-rule="evenodd" d="M10 3a.75.75 0 01.75.75v10.638l3.96-4.158a.75.75 0 111.08 1.04l-5.25 5.5a.75.75 0 01-1.08 0l-5.25-5.5a.75.75 0 111.08-1.04l3.96 4.158V3.75A.75.75 0 0110 3z" clip-rule="evenodd" />
              </svg>
            </div>

            <!-- Stage 2 -->
            <div class="stage-card mb-3">
              <div class="flex items-center gap-2 mb-1.5">
                <span class="stage-badge">STAGE 2</span>
                <span class="text-[13px] font-semibold text-slate-900">Enrichment Cutoff</span>
              </div>
              <p class="text-xs text-slate-500 leading-relaxed">
                AGR &ge; 0.2 AND AFC &ge; 0.5 (defaults, adjustable in Expert Settings).
              </p>
            </div>

            <!-- Down arrow -->
            <div class="flex justify-center my-1">
              <svg class="w-4 h-4 text-slate-300" fill="currentColor" viewBox="0 0 20 20">
                <path fill-rule="evenodd" d="M10 3a.75.75 0 01.75.75v10.638l3.96-4.158a.75.75 0 111.08 1.04l-5.25 5.5a.75.75 0 01-1.08 0l-5.25-5.5a.75.75 0 111.08-1.04l3.96 4.158V3.75A.75.75 0 0110 3z" clip-rule="evenodd" />
              </svg>
            </div>

            <!-- Stage 3 -->
            <div class="stage-card mb-6">
              <div class="flex items-center gap-2 mb-1.5">
                <span class="stage-badge">STAGE 3</span>
                <span class="text-[13px] font-semibold text-slate-900">Pathway Prioritization</span>
              </div>
              <p class="text-xs text-slate-500 leading-relaxed">
                AGR AND AFC above the N<sup>th</sup> percentile (default: 75<sup>th</sup>). Adjustable via slider.
              </p>
            </div>

            <!-- Data Source -->
            <div class="flex items-center gap-2 mb-3">
              <svg class="w-4 h-4 text-blue-600" fill="none" viewBox="0 0 24 24" stroke="currentColor" stroke-width="1.5">
                <path stroke-linecap="round" stroke-linejoin="round" d="M20.25 6.375c0 2.278-3.694 4.125-8.25 4.125S3.75 8.653 3.75 6.375m16.5 0c0-2.278-3.694-4.125-8.25-4.125S3.75 4.097 3.75 6.375m16.5 0v11.25c0 2.278-3.694 4.125-8.25 4.125s-8.25-1.847-8.25-4.125V6.375m16.5 0v3.75c0 2.278-3.694 4.125-8.25 4.125s-8.25-1.847-8.25-4.125v-3.75" />
              </svg>
              <h4 class="text-sm font-bold text-slate-900 tracking-tight">Data Source</h4>
            </div>
            <p class="text-sm text-slate-500">
              Pathway annotations from the
              <a href="https://reactome.org" target="_blank" class="text-blue-600 font-semibold hover:underline">Reactome Pathway Database</a>
              (current version: 95).
              <a href="https://reactome.org/PathwayBrowser/#/" target="_blank" class="text-blue-600 hover:underline">Explore Reactome</a>
            </p>
          </div>
        </div>

        <!-- ═══════════ Right column: Developed At + Citation ═══════════ -->
        <div class="flex-1 lg:max-w-[380px]">
          <!-- Developed At -->
          <div class="bg-white rounded-2xl border border-slate-200 p-7 mb-5">
            <div class="flex items-center gap-2.5 mb-5 pb-4 border-b border-slate-100">
              <svg class="w-5 h-5 text-blue-600" viewBox="0 0 20 20" fill="currentColor">
                <path d="M10.394 2.08a1 1 0 00-.788 0l-7 3a1 1 0 000 1.84L5.25 8.051a.999.999 0 01.356-.257l4-1.714a1 1 0 11.788 1.838L7.667 9.088l1.94.831a1 1 0 00.787 0l7-3a1 1 0 000-1.838l-7-3zM3.31 9.397L5 10.12v4.102a8.969 8.969 0 00-1.05-.174 1 1 0 01-.89-.89 11.115 11.115 0 01.25-3.762zM9.3 16.573A9.026 9.026 0 007 14.935v-3.957l1.818.78a3 3 0 002.364 0l5.508-2.361a11.026 11.026 0 01.25 3.762 1 1 0 01-.89.89 8.968 8.968 0 00-5.35 2.524 1 1 0 01-1.4 0z" />
              </svg>
              <h3 class="text-xl font-bold text-slate-900 tracking-tight">Developed at</h3>
            </div>
            <p class="text-[15px] font-semibold text-slate-900 mb-1">
              <a href="https://www.cvrc.virginia.edu/Owens/" target="_blank" class="hover:text-blue-600 transition-colors">
                Gary K. Owens Laboratory
              </a>
            </p>
            <p class="text-[13px] text-slate-500 mb-0.5">Robert M. Berne Cardiovascular Research Center</p>
            <p class="text-[13px] text-slate-500 mb-5">University of Virginia</p>

            <div class="border-t border-slate-100 pt-4">
              <h4 class="text-sm font-semibold text-slate-900 mb-3 flex items-center gap-1.5">
                <svg class="w-3.5 h-3.5 text-blue-600" fill="none" viewBox="0 0 24 24" stroke="currentColor" stroke-width="1.5">
                  <path stroke-linecap="round" stroke-linejoin="round" d="M15 19.128a9.38 9.38 0 002.625.372 9.337 9.337 0 004.121-.952 4.125 4.125 0 00-7.533-2.493M15 19.128v-.003c0-1.113-.285-2.16-.786-3.07M15 19.128v.106A12.318 12.318 0 018.624 21c-2.331 0-4.512-.645-6.374-1.766l-.001-.109a6.375 6.375 0 0111.964-3.07M12 6.375a3.375 3.375 0 11-6.75 0 3.375 3.375 0 016.75 0zm8.25 2.25a2.625 2.625 0 11-5.25 0 2.625 2.625 0 015.25 0z" />
                </svg>
                Lead Developers
              </h4>

              <div class="space-y-4">
                <div>
                  <p class="text-sm font-semibold text-slate-900 mb-1">Anita Salamon, PhD</p>
                  <div class="space-y-0.5">
                    <p class="text-[13px] text-slate-400 flex items-center gap-1.5">
                      <svg class="w-3.5 h-3.5 text-slate-300 flex-shrink-0" fill="none" viewBox="0 0 24 24" stroke="currentColor" stroke-width="1.5">
                        <path stroke-linecap="round" stroke-linejoin="round" d="M21.75 6.75v10.5a2.25 2.25 0 01-2.25 2.25h-15a2.25 2.25 0 01-2.25-2.25V6.75m19.5 0A2.25 2.25 0 0019.5 4.5h-15a2.25 2.25 0 00-2.25 2.25m19.5 0v.243a2.25 2.25 0 01-1.07 1.916l-7.5 4.615a2.25 2.25 0 01-2.36 0L3.32 8.91a2.25 2.25 0 01-1.07-1.916V6.75" />
                      </svg>
                      <a href="mailto:as3gd@virginia.edu" class="hover:text-blue-600 transition-colors">as3gd@virginia.edu</a>
                    </p>
                    <p class="text-[13px] text-slate-400 flex items-center gap-1.5">
                      <svg class="w-3.5 h-3.5 text-slate-300 flex-shrink-0" fill="none" viewBox="0 0 24 24" stroke="currentColor" stroke-width="1.5">
                        <path stroke-linecap="round" stroke-linejoin="round" d="M4.26 10.147a60.436 60.436 0 00-.491 6.347A48.627 48.627 0 0112 20.904a48.627 48.627 0 018.232-4.41 60.46 60.46 0 00-.491-6.347m-15.482 0a50.57 50.57 0 00-2.658-.813A59.905 59.905 0 0112 3.493a59.902 59.902 0 0110.399 5.84c-.896.248-1.783.52-2.658.814m-15.482 0A50.697 50.697 0 0112 13.489a50.702 50.702 0 017.74-3.342" />
                      </svg>
                      <a href="https://scholar.google.com/citations?user=5SLvIw0AAAAJ&hl=en&inst=13751854044476728232" target="_blank" class="hover:text-blue-600 transition-colors">Google Scholar</a>
                    </p>
                  </div>
                </div>

                <div>
                  <p class="text-sm font-semibold text-slate-900 mb-1">Vlad Serbulea, PhD</p>
                  <div class="space-y-0.5">
                    <p class="text-[13px] text-slate-400 flex items-center gap-1.5">
                      <svg class="w-3.5 h-3.5 text-slate-300 flex-shrink-0" fill="none" viewBox="0 0 24 24" stroke="currentColor" stroke-width="1.5">
                        <path stroke-linecap="round" stroke-linejoin="round" d="M21.75 6.75v10.5a2.25 2.25 0 01-2.25 2.25h-15a2.25 2.25 0 01-2.25-2.25V6.75m19.5 0A2.25 2.25 0 0019.5 4.5h-15a2.25 2.25 0 00-2.25 2.25m19.5 0v.243a2.25 2.25 0 01-1.07 1.916l-7.5 4.615a2.25 2.25 0 01-2.36 0L3.32 8.91a2.25 2.25 0 01-1.07-1.916V6.75" />
                      </svg>
                      <a href="mailto:vs9ck@virginia.edu" class="hover:text-blue-600 transition-colors">vs9ck@virginia.edu</a>
                    </p>
                    <p class="text-[13px] text-slate-400 flex items-center gap-1.5">
                      <svg class="w-3.5 h-3.5 text-slate-300 flex-shrink-0" fill="none" viewBox="0 0 24 24" stroke="currentColor" stroke-width="1.5">
                        <path stroke-linecap="round" stroke-linejoin="round" d="M4.26 10.147a60.436 60.436 0 00-.491 6.347A48.627 48.627 0 0112 20.904a48.627 48.627 0 018.232-4.41 60.46 60.46 0 00-.491-6.347m-15.482 0a50.57 50.57 0 00-2.658-.813A59.905 59.905 0 0112 3.493a59.902 59.902 0 0110.399 5.84c-.896.248-1.783.52-2.658.814m-15.482 0A50.697 50.697 0 0112 13.489a50.702 50.702 0 017.74-3.342" />
                      </svg>
                      <a href="https://scholar.google.com/citations?user=Jb7HzpMAAAAJ&hl=en&inst=13751854044476728232" target="_blank" class="hover:text-blue-600 transition-colors">Google Scholar</a>
                    </p>
                  </div>
                </div>
              </div>
            </div>
          </div>

          <!-- Citation -->
          <div class="bg-white rounded-2xl border border-slate-200 p-7">
            <div class="flex items-center gap-2.5 mb-3 pb-3 border-b border-slate-100">
              <svg class="w-5 h-5 text-blue-600" fill="none" viewBox="0 0 24 24" stroke="currentColor" stroke-width="1.5">
                <path stroke-linecap="round" stroke-linejoin="round" d="M7.5 8.25h9m-9 3H12m-9.75 1.51c0 1.6 1.123 2.994 2.707 3.227 1.129.166 2.27.293 3.423.379.35.026.67.21.865.501L12 21l2.755-4.133a1.14 1.14 0 01.865-.501 48.172 48.172 0 003.423-.379c1.584-.233 2.707-1.626 2.707-3.228V6.741c0-1.602-1.123-2.995-2.707-3.228A48.394 48.394 0 0012 3c-2.392 0-4.744.175-7.043.513C3.373 3.746 2.25 5.14 2.25 6.741v6.018z" />
              </svg>
              <h3 class="text-lg font-bold text-slate-900 tracking-tight">Citation</h3>
            </div>
            <p class="text-[13px] text-slate-500 mb-2">If you use this tool in your research, please cite:</p>
            <p class="text-[13px] text-slate-400 italic">[Citation information will be added upon publication]</p>
          </div>
        </div>
      </div>
    </div>
  </section>
</template>

<style scoped>
.eq-box {
  background: #f8fafc;
  border: 1px solid #e2e8f0;
  border-radius: 10px;
  padding: 10px 16px;
  display: flex;
  align-items: center;
  gap: 12px;
  font-family: ui-monospace, SFMono-Regular, Menlo, Monaco, Consolas, monospace;
  font-size: 14px;
  color: #1e293b;
}

.eq-label {
  background: #e2e8f0;
  color: #64748b;
  font-size: 10px;
  font-weight: 700;
  padding: 2px 8px;
  border-radius: 6px;
  letter-spacing: 0.05em;
  white-space: nowrap;
  font-family: Inter, system-ui, sans-serif;
}

.eq-formula {
  line-height: 1.6;
}

.stage-card {
  background: #f8fafc;
  border: 1px solid #e2e8f0;
  border-radius: 10px;
  padding: 14px 16px;
}

.stage-badge {
  background: #2563eb;
  color: #fff;
  font-size: 10px;
  font-weight: 700;
  padding: 2px 8px;
  border-radius: 6px;
  letter-spacing: 0.05em;
}
</style>
