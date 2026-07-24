<script setup lang="ts">
import { computed } from 'vue'
import { useAnalysisStore } from '@/stores/analysis'

const store = useAnalysisStore()

// Canonical CSV column order: pathway identity first, then hierarchy, the group,
// the headline metrics (AGR/AFC), the component gene ratios, the DE-gene counts,
// and finally the wide gene-list columns. Any column not listed here keeps its
// original position at the end, so this stays correct for the hierarchy, raw
// enrichment, and summary-stats files too (their columns just pass through).
const COLUMN_ORDER = [
  'pathway', 'sub_pathway', 'super_pathway',
  'group',
  'agr', 'afc', 'afc_up', 'afc_down',
  'gene_ratio', 'gene_ratio_up', 'gene_ratio_down',
  'n_de_genes_total', 'n_de_genes_up', 'n_de_genes_down', 'n_pathway_genes',
  'all_DE_genes', 'up_DE_genes', 'down_DE_genes',
]

function orderHeaders(headers: string[]): string[] {
  const rank = (h: string) => {
    const i = COLUMN_ORDER.indexOf(h)
    return i === -1 ? Infinity : i
  }
  // Stable: known columns by canonical rank, unknown columns keep original order.
  return headers
    .map((h, i) => ({ h, i }))
    .sort((a, b) => (rank(a.h) - rank(b.h)) || (a.i - b.i))
    .map(x => x.h)
}

function downloadCsv(data: Record<string, any>[], filename: string) {
  if (!data.length) return

  const headers = orderHeaders(Object.keys(data[0]))
  const csvContent = [
    headers.join(','),
    ...data.map(row =>
      headers.map(h => {
        const val = row[h]
        if (val === null || val === undefined) return ''
        const str = String(val)
        return str.includes(',') || str.includes('"') || str.includes('\n')
          ? `"${str.replace(/"/g, '""')}"`
          : str
      }).join(',')
    ),
  ].join('\n')

  const blob = new Blob([csvContent], { type: 'text/csv;charset=utf-8;' })
  const link = document.createElement('a')
  link.href = URL.createObjectURL(blob)
  link.download = filename
  link.click()
  URL.revokeObjectURL(link.href)
}

// Summary statistics per group (expanded)
const groupStats = computed(() => {
  const stats: {
    group: string
    deGenes: number
    upGenes: number
    downGenes: number
    pathwaysTested: number
    qcPassing: number
    significant: number
    species: string
    version: string
    padjThresh: number
    superPathways: number
  }[] = []
  for (const [group, data] of store.combinedResults) {
    const superPathwaySet = new Set(data.summary_filtered.map(r => r.super_pathway))
    stats.push({
      group,
      deGenes: data.summary.n_input_genes_total,
      upGenes: data.summary.n_input_genes_up,
      downGenes: data.summary.n_input_genes_down,
      pathwaysTested: data.summary.n_pathways_tested,
      qcPassing: data.summary.n_pathways_quality_gate,
      significant: data.summary.n_pathways_stage2,
      species: data.summary.species,
      version: data.summary.reactome_ver,
      padjThresh: data.summary.padj_thresh,
      superPathways: superPathwaySet.size,
    })
  }
  return stats
})

// Build summary statistics CSV data
function downloadSummaryStats() {
  const rows = groupStats.value.map(s => ({
    Group: s.group,
    'DE Genes (Total)': s.deGenes,
    'DE Genes (UP)': s.upGenes,
    'DE Genes (DOWN)': s.downGenes,
    'Pathways Tested': s.pathwaysTested,
    'QC-Passing (Stage 1)': s.qcPassing,
    'Significant (Stage 2)': s.significant,
    'Super-Pathways': s.superPathways,
    Species: s.species,
    'Reactome Version': s.version,
    'P-adj Threshold': s.padjThresh,
  }))
  downloadCsv(rows, `summary_statistics_${new Date().toISOString().slice(0, 10)}.csv`)
}

const downloadIcon = 'M13.75 7h-3v5.296l1.943-2.048a.75.75 0 011.114 1.004l-3.25 3.5a.75.75 0 01-1.114 0l-3.25-3.5a.75.75 0 111.114-1.004l1.943 2.048V7h-3A2.25 2.25 0 004 9.25v7.5A2.25 2.25 0 006.25 19h7.5A2.25 2.25 0 0016 16.75v-7.5A2.25 2.25 0 0013.75 7z'
</script>

<template>
  <div class="max-w-6xl mx-auto px-6 py-8">
    <h1 class="text-2xl font-bold text-slate-900 mb-1">Download Results</h1>
    <p class="text-sm text-slate-500 mb-6">Export analysis data as CSV files.</p>

    <template v-if="store.hasResults">
      <div class="grid grid-cols-1 lg:grid-cols-3 gap-6">
        <!-- Data Files (left, 2 cols) -->
        <div class="lg:col-span-2 space-y-4">
          <div class="card p-6">
            <h2 class="text-lg font-semibold text-slate-900 mb-1">Data Files</h2>
            <p class="text-xs text-slate-500 mb-5">Download your analysis results as CSV files.</p>

            <div v-for="[group, data] in store.combinedResults" :key="group" class="mb-6 last:mb-0">
              <h3 class="text-sm font-bold text-slate-800 mb-3 pb-2 border-b border-slate-100">{{ group }}</h3>
              <div class="grid grid-cols-1 sm:grid-cols-2 gap-3">
                <button
                  class="flex items-start gap-3 p-3 rounded-lg border border-slate-200 hover:border-blue-300 hover:bg-blue-50/50 transition-colors text-left"
                  @click="downloadCsv(store.getFilteredData(data.summary_filtered), `${group}_filtered_results.csv`)"
                >
                  <svg class="w-5 h-5 mt-0.5 text-blue-500 flex-shrink-0" viewBox="0 0 20 20" fill="currentColor">
                    <path :d="downloadIcon" />
                  </svg>
                  <div>
                    <div class="text-sm font-medium text-slate-800">Filtered Results (CSV)</div>
                    <div class="text-xs text-slate-500">Pathways passing the live Stage 2 + Stage 3 filters shown in the app</div>
                  </div>
                </button>

                <button
                  class="flex items-start gap-3 p-3 rounded-lg border border-slate-200 hover:border-blue-300 hover:bg-blue-50/50 transition-colors text-left"
                  @click="downloadCsv(data.summary_all, `${group}_all_pathway_results.csv`)"
                >
                  <svg class="w-5 h-5 mt-0.5 text-blue-500 flex-shrink-0" viewBox="0 0 20 20" fill="currentColor">
                    <path :d="downloadIcon" />
                  </svg>
                  <div>
                    <div class="text-sm font-medium text-slate-800">All Pathway Results (CSV)</div>
                    <div class="text-xs text-slate-500">Every pathway with DE gene overlap, no filters applied</div>
                  </div>
                </button>

                <button
                  class="flex items-start gap-3 p-3 rounded-lg border border-slate-200 hover:border-blue-300 hover:bg-blue-50/50 transition-colors text-left"
                  @click="downloadCsv(data.hierarchy, `${group}_hierarchy.csv`)"
                >
                  <svg class="w-5 h-5 mt-0.5 text-blue-500 flex-shrink-0" viewBox="0 0 20 20" fill="currentColor">
                    <path :d="downloadIcon" />
                  </svg>
                  <div>
                    <div class="text-sm font-medium text-slate-800">Hierarchy (CSV)</div>
                    <div class="text-xs text-slate-500">3-tier pathway hierarchy mapping</div>
                  </div>
                </button>
              </div>
            </div>

            <!-- Cross-group downloads -->
            <div class="pt-4 border-t border-slate-200 mt-4">
              <h3 class="text-sm font-bold text-slate-800 mb-3">Cross-Group</h3>
              <div class="grid grid-cols-1 sm:grid-cols-2 gap-3">
                <button
                  class="flex items-start gap-3 p-3 rounded-lg border border-slate-200 hover:border-blue-300 hover:bg-blue-50/50 transition-colors text-left"
                  @click="downloadSummaryStats"
                >
                  <svg class="w-5 h-5 mt-0.5 text-blue-500 flex-shrink-0" viewBox="0 0 20 20" fill="currentColor">
                    <path :d="downloadIcon" />
                  </svg>
                  <div>
                    <div class="text-sm font-medium text-slate-800">Summary Statistics (CSV)</div>
                    <div class="text-xs text-slate-500">Per-group summary with pathway counts and mean gene ratios</div>
                  </div>
                </button>

                <button
                  class="flex items-start gap-3 p-3 rounded-lg border border-slate-200 hover:border-blue-300 hover:bg-blue-50/50 transition-colors text-left opacity-60 cursor-not-allowed"
                  disabled
                  title="Coming soon"
                >
                  <svg class="w-5 h-5 mt-0.5 text-slate-400 flex-shrink-0" viewBox="0 0 20 20" fill="currentColor">
                    <path :d="downloadIcon" />
                  </svg>
                  <div>
                    <div class="text-sm font-medium text-slate-600">All Plots (ZIP)</div>
                    <div class="text-xs text-slate-400">Super-pathway heatmap, sub-pathway heatmap, and lollipop plots as PDF</div>
                  </div>
                </button>
              </div>
            </div>
          </div>
        </div>

        <!-- Analysis Summary (right, 1 col) -->
        <div>
          <div class="card p-6 sticky top-24">
            <h2 class="text-lg font-semibold text-slate-900 mb-4">Analysis Summary</h2>
            <div class="space-y-5">
              <div v-for="s in groupStats" :key="s.group" class="pb-4 border-b border-slate-100 last:border-0 last:pb-0">
                <h3 class="text-sm font-bold text-slate-800 mb-2">{{ s.group }}</h3>
                <div class="space-y-1.5 text-xs text-slate-600">
                  <div class="flex justify-between">
                    <span>DE Genes (Total)</span>
                    <span class="font-mono font-medium text-slate-900">{{ s.deGenes.toLocaleString() }}</span>
                  </div>
                  <div class="flex justify-between pl-3 text-rose-600">
                    <span>UP</span>
                    <span class="font-mono font-medium">{{ s.upGenes.toLocaleString() }}</span>
                  </div>
                  <div class="flex justify-between pl-3 text-indigo-600">
                    <span>DOWN</span>
                    <span class="font-mono font-medium">{{ s.downGenes.toLocaleString() }}</span>
                  </div>
                  <div class="flex justify-between border-t border-slate-50 pt-1">
                    <span>Pathways Tested</span>
                    <span class="font-mono font-medium text-slate-900">{{ s.pathwaysTested.toLocaleString() }}</span>
                  </div>
                  <div class="flex justify-between">
                    <span>QC-Passing (Stage 1)</span>
                    <span class="font-mono font-medium text-slate-900">{{ s.qcPassing.toLocaleString() }}</span>
                  </div>
                  <div class="flex justify-between">
                    <span>Significant (Stage 2)</span>
                    <span class="font-mono font-medium text-slate-900">{{ s.significant }}</span>
                  </div>
                  <div class="flex justify-between">
                    <span>Super-Pathways</span>
                    <span class="font-mono font-medium text-slate-900">{{ s.superPathways }}</span>
                  </div>
                  <div class="flex justify-between border-t border-slate-50 pt-1">
                    <span>P-adj Threshold</span>
                    <span class="font-mono font-medium text-slate-700">{{ s.padjThresh }}</span>
                  </div>
                  <div class="flex justify-between">
                    <span>Species</span>
                    <span class="font-medium text-slate-700">{{ s.species }}</span>
                  </div>
                  <div class="flex justify-between">
                    <span>Reactome</span>
                    <span class="font-medium text-slate-700">{{ s.version }}</span>
                  </div>
                </div>
              </div>
            </div>
          </div>
        </div>
      </div>
    </template>

    <!-- Empty state -->
    <div v-else class="card p-12 text-center">
      <svg class="w-12 h-12 mx-auto mb-4 text-slate-300" fill="none" viewBox="0 0 24 24" stroke="currentColor" stroke-width="1">
        <path stroke-linecap="round" stroke-linejoin="round" d="M3 16.5v2.25A2.25 2.25 0 005.25 21h13.5A2.25 2.25 0 0021 18.75V16.5M16.5 12L12 16.5m0 0L7.5 12m4.5 4.5V3" />
      </svg>
      <p class="text-slate-700 font-medium mb-1">No Results Yet</p>
      <p class="text-sm text-slate-500 mb-4">
        Run an analysis first to download your results. Upload your differential expression files and the pipeline will generate downloadable CSV files and plots.
      </p>
      <router-link to="/upload" class="inline-flex items-center gap-1.5 px-4 py-2 bg-blue-600 text-white text-sm rounded-lg hover:bg-blue-500 transition-colors">
        Upload & Analyze
      </router-link>
    </div>
  </div>
</template>
