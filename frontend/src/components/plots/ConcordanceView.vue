<script setup lang="ts">
import { ref, computed, watch, onUnmounted, nextTick } from 'vue'
import Plotly from 'plotly.js-dist-min'
import { getMembershipConcordance } from '@/api/analysis'
import type { AnalysisListItem, MembershipConcordanceResponse, ConcordanceGene } from '@/types'

/**
 * Cross-dataset gene concordance by Reactome super-pathway membership.
 * Header (the two comparisons) → overall stat → sortable super-pathway overview
 * → per-super-pathway gene scatter with an OLS fit on the shared genes.
 */
const props = defineProps<{
  jobXId: number | null
  jobYId: number | null
  groupX: string
  groupY: string
  metaX: AnalysisListItem | null
  metaY: AnalysisListItem | null
}>()

const CONCORDANT = '#2563eb'
const DISCORDANT = '#e11d48'
const UNIQUE = '#94a3b8'

const data = ref<MembershipConcordanceResponse | null>(null)
const loading = ref(false)
const error = ref<string | null>(null)
const selectedSp = ref('')
const sortKey = ref<'mean_gcs' | 'n_shared' | 'pct_concordant' | 'r2' | 'slope'>('mean_gcs')
const geneQuery = ref('')
const plotDiv = ref<HTMLDivElement>()

watch(
  () => [props.jobXId, props.jobYId] as const,
  async ([x, y]) => {
    if (x == null || y == null) { data.value = null; return }
    loading.value = true; error.value = null
    try {
      data.value = await getMembershipConcordance(x, y)
      selectedSp.value = ''  // overview watch selects the top-ranked super-pathway
    } catch (e: any) {
      error.value = e?.response?.data?.detail || e?.message || 'Failed to compute concordance'
      data.value = null
    } finally {
      loading.value = false
    }
  },
  { immediate: true },
)

// Statistic-based sorts (mean GCS, R², slope, % concordant) are noisy for tiny
// gene sets, so super-pathways with < MIN_N shared genes sink to the bottom
// regardless. A 2-gene pathway shouldn't top "most similar". n_shared sort is exempt.
const MIN_N = 5
const overview = computed(() => {
  const sps = [...(data.value?.super_pathways ?? [])]
  const k = sortKey.value
  const stat = k !== 'n_shared'
  return sps.sort((a, b) => {
    if (stat) {
      const aOk = a.n_shared >= MIN_N, bOk = b.n_shared >= MIN_N
      if (aOk !== bOk) return aOk ? -1 : 1
    }
    return Number(b[k] ?? -Infinity) - Number(a[k] ?? -Infinity)
  })
})
// Keep the selection valid and default it to the top of the current sort.
watch(overview, (o) => {
  if (o.length && !o.find(s => s.super_pathway === selectedSp.value)) selectedSp.value = o[0].super_pathway
}, { immediate: true })
const spStat = computed(() => data.value?.super_pathways.find(s => s.super_pathway === selectedSp.value) ?? null)
const genesForSp = computed<ConcordanceGene[]>(() =>
  (data.value?.genes ?? []).filter(g => g.super_pathway === selectedSp.value),
)

function fmt(v: number | null | undefined, d = 2) { return v == null ? '-' : v.toFixed(d) }
function pct(v: number | null | undefined) { return v == null ? '-' : `${Math.round(v * 100)}%` }

// OLS on the selected super-pathway's shared genes (for the fit line; needs intercept).
function fitLine(pts: ConcordanceGene[]) {
  const s = pts.filter(p => p.concordance_type !== 'unique')
  const n = s.length
  if (n < 3) return null
  let sx = 0, sy = 0, sxy = 0, sxx = 0
  for (const p of s) { sx += p.fc_g1; sy += p.fc_g2; sxy += p.fc_g1 * p.fc_g2; sxx += p.fc_g1 * p.fc_g1 }
  const den = n * sxx - sx * sx
  if (den === 0) return null
  const slope = (n * sxy - sx * sy) / den
  const intercept = (sy - slope * sx) / n
  const xs = s.map(p => p.fc_g1)
  return { slope, intercept, xmin: Math.min(...xs), xmax: Math.max(...xs) }
}

function render() {
  if (!plotDiv.value) return
  const genes = genesForSp.value
  if (!genes.length) { Plotly.purge(plotDiv.value); return }
  const q = geneQuery.value.trim().toUpperCase()

  // Dot size encodes |GCS|: tight, strong agreement/disagreement reads large;
  // weak or magnitude-divergent genes (low |GCS|) recede. Sqrt for perception.
  const maxGcs = Math.max(0.001, ...genes.map(d => Math.abs(d.gcs)))
  const sizeOf = (gcs: number) => 5 + 12 * Math.sqrt(Math.abs(gcs) / maxGcs)

  const mk = (type: ConcordanceGene['concordance_type'], color: string, name: string) => {
    const g = genes.filter(x => x.concordance_type === type)
    return {
      type: 'scatter' as const, mode: 'markers' as const, name: `${name} (${g.length})`,
      x: g.map(d => d.fc_g1), y: g.map(d => d.fc_g2), text: g.map(d => d.gene),
      customdata: g.map(d => d.gcs),
      marker: { color, size: g.map(d => sizeOf(d.gcs)), opacity: 0.78, line: { width: 0 } },
      hovertemplate: '%{text}<br>A: %{x:.2f}  B: %{y:.2f}  GCS: %{customdata:.2f}<extra></extra>',
    }
  }
  const traces: any[] = [mk('unique', UNIQUE, 'unique'), mk('discordant', DISCORDANT, 'discordant'), mk('concordant', CONCORDANT, 'concordant')]

  const maxAbs = Math.max(1, ...genes.flatMap(g => [Math.abs(g.fc_g1), Math.abs(g.fc_g2)])) * 1.08
  const fit = fitLine(genes)
  if (fit) {
    traces.push({
      type: 'scatter', mode: 'lines', name: 'fit', hoverinfo: 'skip', showlegend: false,
      x: [fit.xmin, fit.xmax], y: [fit.slope * fit.xmin + fit.intercept, fit.slope * fit.xmax + fit.intercept],
      line: { color: '#0f172a', width: 2 },
    })
  }
  // Highlight searched gene(s).
  if (q) {
    const hit = genes.filter(g => g.gene.toUpperCase().includes(q))
    if (hit.length) traces.push({
      type: 'scatter', mode: 'markers+text', name: 'match', showlegend: false,
      x: hit.map(g => g.fc_g1), y: hit.map(g => g.fc_g2), text: hit.map(g => g.gene),
      textposition: 'top center', textfont: { size: 10, color: '#0f172a' },
      marker: { color: 'rgba(0,0,0,0)', size: 13, line: { color: '#0f172a', width: 2 } },
      hoverinfo: 'skip',
    })
  }

  // Label the most extreme shared genes (unless the user is searching).
  const annotations: any[] = []
  if (!q) {
    const labels = [...genes].filter(g => g.concordance_type !== 'unique')
      .sort((a, b) => Math.max(Math.abs(b.fc_g1), Math.abs(b.fc_g2)) - Math.max(Math.abs(a.fc_g1), Math.abs(a.fc_g2)))
      .slice(0, 8)
    for (const g of labels) annotations.push({ x: g.fc_g1, y: g.fc_g2, text: g.gene, showarrow: false, font: { size: 10, color: '#334155' }, xanchor: 'left', xshift: 5, yshift: 6 })
  }
  if (spStat.value?.slope != null) {
    annotations.push({
      xref: 'paper', yref: 'paper', x: 0.98, y: 0.04, xanchor: 'right', showarrow: false, align: 'right',
      font: { size: 11, color: '#0f172a' },
      text: `mean GCS = <b>${fmt(spStat.value.mean_gcs, 2)}</b>   slope = <b>${fmt(spStat.value.slope, 3)}</b>   R² = <b>${fmt(spStat.value.r2, 3)}</b>   n = ${spStat.value.n_shared}`,
    })
  }

  const quad = (x0: number, y0: number, x1: number, y1: number, color: string) =>
    ({ type: 'rect', xref: 'x', yref: 'y', x0, y0, x1, y1, fillcolor: color, line: { width: 0 }, layer: 'below' })
  const shapes = [
    quad(0, 0, maxAbs, maxAbs, 'rgba(37,99,235,0.05)'),
    quad(-maxAbs, -maxAbs, 0, 0, 'rgba(37,99,235,0.05)'),
    quad(-maxAbs, 0, 0, maxAbs, 'rgba(225,29,72,0.05)'),
    quad(0, -maxAbs, maxAbs, 0, 'rgba(225,29,72,0.05)'),
    { type: 'line', xref: 'x', yref: 'y', x0: -maxAbs, y0: -maxAbs, x1: maxAbs, y1: maxAbs, line: { color: '#cbd5e1', width: 1, dash: 'dot' }, layer: 'below' },
  ]

  const layout: any = {
    title: { text: selectedSp.value, font: { size: 14, color: '#0f172a' } },
    xaxis: { title: `log2FC: ${props.groupX}`, range: [-maxAbs, maxAbs], zeroline: true, zerolinecolor: '#94a3b8', gridcolor: '#f1f5f9' },
    yaxis: { title: `log2FC: ${props.groupY}`, range: [-maxAbs, maxAbs], zeroline: true, zerolinecolor: '#94a3b8', gridcolor: '#f1f5f9' },
    shapes, annotations,
    margin: { l: 64, r: 20, t: 40, b: 60 }, height: 540,
    legend: { orientation: 'h', y: -0.14 },
    font: { family: 'Inter, sans-serif', size: 11, color: '#334155' },
    paper_bgcolor: 'white', plot_bgcolor: 'white', hovermode: 'closest',
  }
  Plotly.newPlot(plotDiv.value, traces, layout, { responsive: true, displayModeBar: false })
}

watch([genesForSp, spStat, geneQuery], () => void nextTick(render))
onUnmounted(() => { if (plotDiv.value) Plotly.purge(plotDiv.value) })

function exportPng() {
  if (plotDiv.value) Plotly.downloadImage(plotDiv.value, { format: 'png', width: 900, height: 640, filename: `concordance_${selectedSp.value}`.replace(/[^A-Za-z0-9_.-]+/g, '_') })
}
function exportCsv() {
  const rows = [['super_pathway', 'gene', `log2FC_${props.groupX}`, `log2FC_${props.groupY}`, 'concordance']]
  for (const g of genesForSp.value) rows.push([g.super_pathway, g.gene, String(g.fc_g1), String(g.fc_g2), g.concordance_type])
  const csv = rows.map(r => r.map(c => /[",\n]/.test(c) ? `"${c.replace(/"/g, '""')}"` : c).join(',')).join('\n')
  const url = URL.createObjectURL(new Blob([csv], { type: 'text/csv' }))
  const a = document.createElement('a'); a.href = url; a.download = `concordance_${selectedSp.value}.csv`.replace(/[^A-Za-z0-9_.-]+/g, '_'); a.click(); URL.revokeObjectURL(url)
}
</script>

<template>
  <div>
    <!-- The two comparisons -->
    <div class="grid grid-cols-1 md:grid-cols-2 gap-3 mb-4">
      <div v-for="(m, i) in [{ label: 'A', meta: metaX, name: groupX }, { label: 'B', meta: metaY, name: groupY }]" :key="i"
           class="rounded-lg border border-slate-200 p-3">
        <div class="flex items-center gap-2 mb-0.5">
          <span class="w-5 h-5 rounded bg-slate-800 text-white text-[11px] font-bold flex items-center justify-center">{{ m.label }}</span>
          <span class="text-sm font-medium text-slate-800 truncate" :title="m.name">{{ m.name }}</span>
        </div>
        <div class="text-[11px] text-slate-400 pl-7">
          {{ m.meta?.species ?? '-' }} · Reactome {{ m.meta?.reactome_ver ?? '-' }} · {{ m.meta?.n_input_genes_total ?? '-' }} DE genes
        </div>
      </div>
    </div>

    <div v-if="loading" class="card p-8 text-center text-sm text-slate-500">Computing concordance across super-pathways…</div>
    <div v-else-if="error" class="card p-4 border-rose-200 bg-rose-50 text-sm text-rose-700">{{ error }}</div>
    <template v-else-if="data">
      <!-- Cross-dataset badges + overall headline -->
      <div class="flex flex-wrap items-center gap-3 mb-4">
        <div class="flex items-baseline gap-4 rounded-lg bg-slate-50 border border-slate-200 px-4 py-2">
          <div><span class="text-lg font-bold text-slate-900">{{ pct(data.overall.pct_concordant) }}</span><span class="text-[11px] text-slate-500 ml-1">concordant</span></div>
          <div class="w-px h-6 bg-slate-200" />
          <div><span class="text-sm font-semibold text-slate-800">{{ fmt(data.overall.mean_gcs, 2) }}</span><span class="text-[11px] text-slate-500 ml-1">mean GCS</span></div>
          <div><span class="text-sm font-semibold text-slate-800">{{ fmt(data.overall.slope, 2) }}</span><span class="text-[11px] text-slate-500 ml-1">slope</span></div>
          <div><span class="text-sm font-semibold text-slate-800">{{ fmt(data.overall.r2, 2) }}</span><span class="text-[11px] text-slate-500 ml-1">R²</span></div>
          <div><span class="text-sm font-semibold text-slate-800">{{ data.overall.n_shared }}</span><span class="text-[11px] text-slate-500 ml-1">shared genes</span></div>
        </div>
        <span v-if="data.cross_species" class="text-[11px] px-2 py-1 rounded bg-amber-50 border border-amber-200 text-amber-800">Cross-species: matched by gene symbol</span>
        <span v-if="data.cross_version" class="text-[11px] px-2 py-1 rounded bg-amber-50 border border-amber-200 text-amber-800">Different Reactome versions: using {{ data.reference_version }}</span>
      </div>

      <div class="grid grid-cols-1 lg:grid-cols-5 gap-4">
        <!-- Super-pathway overview (ranked) -->
        <div class="lg:col-span-2 border border-slate-200 rounded-lg overflow-hidden self-start">
          <div class="flex items-center justify-between px-3 py-2 bg-slate-50 border-b border-slate-200 text-[11px] text-slate-500">
            <span class="font-medium">Super-pathways</span>
            <select v-model="sortKey" class="input py-0.5 text-[11px]">
              <option value="mean_gcs">by mean GCS</option>
              <option value="n_shared">by shared genes</option>
              <option value="pct_concordant">by % concordant</option>
              <option value="r2">by R²</option>
              <option value="slope">by slope</option>
            </select>
          </div>
          <div class="max-h-[520px] overflow-y-auto divide-y divide-slate-100">
            <button v-for="sp in overview" :key="sp.super_pathway"
                    class="w-full text-left px-3 py-2 hover:bg-slate-50"
                    :class="[sp.super_pathway === selectedSp ? 'bg-indigo-50/60' : '', sp.n_shared < MIN_N ? 'opacity-60' : '']"
                    @click="selectedSp = sp.super_pathway">
              <div class="flex items-center justify-between gap-2">
                <span class="text-xs text-slate-700 truncate" :title="sp.super_pathway">{{ sp.super_pathway }}</span>
                <span class="text-[11px] text-slate-400 flex-shrink-0" :title="`${sp.n_shared} shared genes`">
                  <span v-if="sp.n_shared < MIN_N" class="text-amber-500" title="Few shared genes: stats are noisy">⚠</span>
                  {{ sp.n_shared }}
                </span>
              </div>
              <div class="flex items-center gap-2 mt-1">
                <template v-if="sp.n_shared > 0">
                  <div class="flex-1 h-1.5 rounded-full bg-rose-200 overflow-hidden">
                    <div class="h-full bg-blue-500" :style="{ width: (sp.pct_concordant ?? 0) * 100 + '%' }" />
                  </div>
                  <span class="text-[10px] text-slate-400 w-28 text-right">GCS {{ fmt(sp.mean_gcs, 2) }} · {{ pct(sp.pct_concordant) }}</span>
                </template>
                <span v-else class="text-[10px] text-slate-400">no shared genes ({{ sp.n_unique }} unique)</span>
              </div>
            </button>
          </div>
        </div>

        <!-- Scatter -->
        <div class="lg:col-span-3">
          <div class="flex flex-wrap items-center gap-2 mb-2">
            <input v-model="geneQuery" type="text" placeholder="Highlight gene…" class="input py-1 text-xs w-40" />
            <div class="flex-1" />
            <button v-if="genesForSp.length" class="btn btn-sm btn-ghost text-xs" @click="exportCsv">CSV</button>
            <button v-if="genesForSp.length" class="btn btn-sm btn-ghost text-xs" @click="exportPng">PNG</button>
          </div>
          <div class="card p-3">
            <div ref="plotDiv" class="w-full" />
            <p v-if="spStat" class="text-[11px] text-slate-400 mt-1 text-center">
              {{ spStat.n_concordant }} concordant · {{ spStat.n_discordant }} discordant · {{ spStat.n_unique }} unique
              <span class="text-slate-300">·</span> dot size ∝ |GCS| (tight agreement = large; magnitude-divergent = small)
              <span class="text-slate-300">·</span> dotted line = y=x
            </p>
          </div>
        </div>
      </div>
    </template>

    <!-- Neither job resolves to a saved analysis (e.g. a run that hasn't
         finished syncing to the catalog yet), so there's nothing to compute
         against. Without this the cards above sit alone over blank space. -->
    <div v-else class="card p-8 text-center">
      <p class="text-sm text-slate-600 mb-1">Gene concordance needs two saved analyses</p>
      <p class="text-xs text-slate-500">
        One of the selected comparisons isn't backed by a completed analysis yet.
        Pick another from the dropdowns above, or open it from My Analyses first.
      </p>
    </div>
  </div>
</template>
