<script setup lang="ts">
import { computed, ref, watch, onMounted, onUnmounted, nextTick } from 'vue'
import Plotly from 'plotly.js-dist-min'
import { useAnalysisStore } from '@/stores/analysis'
import { useColorSystem } from '@/composables/useColorSystem'
import PlotControls from '@/components/plots/PlotControls.vue'
import ConcordanceView from '@/components/plots/ConcordanceView.vue'
import { getCrossCompare, downloadCrossCompareCsv } from '@/api/analysis'
import { useSpColors } from '@/composables/useSpColors'
import { useQueryParam } from '@/composables/useUrlState'
import type { CrossCompareResponse, CorrelationRow, TopDifferenceRow } from '@/types'

const { colorFor: spColor } = useSpColors()

const store = useAnalysisStore()
const colors = useColorSystem()
const plotDiv = ref<HTMLDivElement>()
const barDiv = ref<HTMLDivElement>()

const groups = computed(() => store.groups)
const groupX = ref('')
const groupY = ref('')
const compareView = ref<'pathway' | 'genes'>('genes')
const metricStr = ref<string>('afc')
const colorByStr = ref<string>('super-pathway')
// "" means "All super-pathways"; any other value filters scatter + bar to one SP.
const focusSp = ref<string>('')

// URL state: pasteable links to a specific comparison view.
useQueryParam('x', groupX)
useQueryParam('y', groupY)
useQueryParam('metric', metricStr)
useQueryParam('colorBy', colorByStr)
useQueryParam('focus', focusSp)

// If the URL references groups that haven't been hydrated yet, lazy-load them
// from the backend. Mirrors the helper in PathwayChangePage.
async function ensureGroupLoaded(groupName: string): Promise<void> {
  if (!groupName || store.groups.includes(groupName)) return
  const meta = store.availableJobs.find(j => j.group_name === groupName && j.status === 'complete')
  if (!meta) return
  await store.loadJobIntoStore(meta.id)
}
watch([groupX, groupY], ([x, y]) => {
  void Promise.all([ensureGroupLoaded(x), ensureGroupLoaded(y)])
}, { immediate: true })

// Narrow the URL-backed string refs into the typed enums the rest of the
// component uses. Defaults guard against a hand-edited URL with bad values.
const metric = computed<'afc' | 'agr'>({
  get: () => (['afc', 'agr'].includes(metricStr.value) ? metricStr.value : 'afc') as any,
  set: v => { metricStr.value = v },
})
const colorBy = computed<'super-pathway' | 'quadrant'>({
  get: () => (['super-pathway', 'quadrant'].includes(colorByStr.value) ? colorByStr.value : 'super-pathway') as any,
  set: v => { colorByStr.value = v },
})

// Backend cross-compare response (correlations + top differences)
const ccData = ref<CrossCompareResponse | null>(null)
const ccLoading = ref(false)
const ccError = ref<string | null>(null)

// Initialize group selections when groups change
watch(groups, (g) => {
  if (g.length >= 2) {
    if (!groupX.value || !g.includes(groupX.value)) groupX.value = g[0]
    if (!groupY.value || !g.includes(groupY.value)) groupY.value = g[1]
  }
}, { immediate: true })

// Add analyses to compare straight from the saved catalog, so you don't have to
// pre-load them via My Analyses. Pull the catalog on mount.
onMounted(() => { void store.hydrateFromBackend() })

const addableJobs = computed(() =>
  store.availableJobs.filter(j => j.status === 'complete' && !store.groups.includes(j.group_name)),
)
const addingId = ref<number | null>(null)
function jobDisplayName(j: { label: string | null; group_name: string }) {
  return j.label || j.group_name
}
async function addAnalysis(jobId: number) {
  if (!jobId) return
  addingId.value = jobId
  try {
    const name = await store.loadJobIntoStore(jobId)
    if (name) {
      if (!groupX.value) groupX.value = name
      else if (!groupY.value || groupY.value === groupX.value) groupY.value = name
    }
  } finally {
    addingId.value = null
  }
}

// Reset the SP focus filter when the user actively changes the group pair.
// Skip the initial transition from "" → loaded values so a URL like
// ?x=A&y=B&focus=Signal+Transduction doesn't have the focus stripped on mount.
watch(() => [groupX.value, groupY.value], (_, oldValue) => {
  if (!oldValue) return
  const [oldX, oldY] = oldValue as [string, string]
  if (!oldX || !oldY) return
  focusSp.value = ''
})

function swapGroups() {
  const tmp = groupX.value
  groupX.value = groupY.value
  groupY.value = tmp
}

// Resolve a group name to the job ID of its most-recent completed run.
// Resolve a group's backing job id. File uploads live in the in-session queue;
// count-matrix / GEO / demo runs and analyses opened from My Analyses only appear
// in the server-backed catalog (availableJobs); so fall back to that. Without
// this, cross-compare couldn't use any non-file-upload analysis.
function jobIdForGroup(groupName: string): number | null {
  if (!groupName) return null
  const item = store.queue.find(
    (q) => q.groupName === groupName && q.status === 'complete' && q.jobId != null,
  )
  if (item?.jobId != null) return item.jobId
  const job = store.availableJobs.find(
    (j) => j.group_name === groupName && j.status === 'complete',
  )
  return job?.id ?? null
}

const metaForGroup = (g: string) => store.availableJobs.find(j => j.group_name === g && j.status === 'complete') ?? null
const metaX = computed(() => metaForGroup(groupX.value))
const metaY = computed(() => metaForGroup(groupY.value))

const jobXId = computed(() => jobIdForGroup(groupX.value))
const jobYId = computed(() => jobIdForGroup(groupY.value))

// Fetch backend cross-compare stats whenever the (jobs, metric) tuple changes.
// Falls back silently to client-side rendering if both jobs aren't completed yet.
watch(
  () => [jobXId.value, jobYId.value, metric.value] as const,
  async ([x, y, m]) => {
    ccData.value = null
    ccError.value = null
    if (x == null || y == null || x === y) return
    ccLoading.value = true
    try {
      ccData.value = await getCrossCompare(x, y, m, 10)
    } catch (e: any) {
      ccError.value = e?.response?.data?.detail || e?.message || 'Failed to load cross-compare stats'
    } finally {
      ccLoading.value = false
    }
  },
  { immediate: true },
)

const canDownloadCc = computed(() => jobXId.value != null && jobYId.value != null)
const downloadingCc = ref(false)
async function onDownloadCc() {
  if (!canDownloadCc.value || downloadingCc.value) return
  downloadingCc.value = true
  try {
    await downloadCrossCompareCsv(
      jobXId.value!,
      jobYId.value!,
      metric.value,
      metricLabel.value,
      groupX.value,
      groupY.value,
    )
  } finally {
    downloadingCc.value = false
  }
}

// Backend correlations split into "All Pathways" + per-SP rows
const overallCorrelation = computed<CorrelationRow | null>(() => {
  return ccData.value?.correlations.find(c => c.super_pathway === 'All Pathways') || null
})
const perSpCorrelations = computed<CorrelationRow[]>(() => {
  if (!ccData.value) return []
  return ccData.value.correlations
    .filter(c => c.super_pathway !== 'All Pathways')
    .slice()
    .sort((a, b) => (b.ccc ?? -Infinity) - (a.ccc ?? -Infinity))  // most-agreeing first
})

// Backend top differences (preferred); falls back to client compute if backend not ready
const backendTopDifferences = computed<TopDifferenceRow[]>(
  () => ccData.value?.top_differences ?? [],
)

// Super-pathway colors come from useSpColors so the same SP gets the same
// color on the Pathway Change page too.

const metricLabel = computed(() => {
  return { afc: 'AFC', agr: 'AGR' }[metric.value]
})

// Comparison data
const comparisonData = computed(() => {
  if (!groupX.value || !groupY.value) return []

  const allPathways = new Set<string>()
  const groupDataMap = new Map<string, Map<string, any>>()

  for (const [group, data] of store.combinedResults) {
    const pathwayMap = new Map<string, any>()
    for (const row of data.summary_filtered) {
      allPathways.add(row.pathway)
      pathwayMap.set(row.pathway, row)
    }
    groupDataMap.set(group, pathwayMap)
  }

  const map1 = groupDataMap.get(groupX.value) || new Map()
  const map2 = groupDataMap.get(groupY.value) || new Map()
  const result: { pathway: string; superPathway: string; xVal: number; yVal: number }[] = []

  for (const pathway of allPathways) {
    const row1 = map1.get(pathway)
    const row2 = map2.get(pathway)
    const xVal = row1 ? (row1[metric.value] ?? row1.gene_ratio ?? 0) : 0
    const yVal = row2 ? (row2[metric.value] ?? row2.gene_ratio ?? 0) : 0
    const sp = row1?.super_pathway || row2?.super_pathway || 'Unknown'
    if (xVal !== 0 || yVal !== 0) {
      result.push({ pathway, superPathway: sp, xVal, yVal })
    }
  }
  return result
})

// Pathway counts (presence buckets), derived from local store so the panel still
// shows totals even before the backend response arrives.
const summaryCounts = computed(() => {
  const d = comparisonData.value
  if (!d.length) return null
  const xOnly = d.filter(r => r.xVal !== 0 && r.yVal === 0).length
  const yOnly = d.filter(r => r.xVal === 0 && r.yVal !== 0).length
  const shared = d.filter(r => r.xVal !== 0 && r.yVal !== 0).length
  return { total: d.length, xOnly, yOnly, shared }
})

// Distinct super-pathways present in the current comparison, sorted alphabetically.
const availableSps = computed(() => {
  return Array.from(new Set(comparisonData.value.map(r => r.superPathway))).sort()
})

// Wrapper height = top + plot area + bottom margin (which reserves the
// legend.y pixel offset + per-row growth). Plot area stays constant so the
// scatter doesn't shift when the focus filter changes.
const SCATTER_PLOT_AREA = 550
const SCATTER_TOP_MARGIN = 50
function scatterBottomMargin(nLegendItems: number): number {
  // legend.y = -0.15 → 0.15 * 550 = 82 px below plot bottom for the legend top.
  const rows = Math.ceil(Math.max(nLegendItems, 1) / 4)
  return 82 + rows * 18 + 25
}
const scatterHeight = computed(() => {
  const nSps = colorBy.value === 'super-pathway'
    ? new Set(focusedComparisonData.value.map(r => r.superPathway)).size
    : 3
  return SCATTER_PLOT_AREA + SCATTER_TOP_MARGIN + scatterBottomMargin(nSps)
})

// Apply the focusSp filter on top of comparisonData; this is what the scatter renders.
const focusedComparisonData = computed(() => {
  if (!focusSp.value) return comparisonData.value
  return comparisonData.value.filter(r => r.superPathway === focusSp.value)
})

// Backend top differences also get filtered to the focused SP when one is selected.
const focusedTopDifferences = computed<TopDifferenceRow[]>(() => {
  if (!focusSp.value) return backendTopDifferences.value
  return backendTopDifferences.value.filter(r => r.super_pathway === focusSp.value)
})

function renderScatter() {
  if (!plotDiv.value || !groupX.value || !groupY.value) return

  const data = focusedComparisonData.value
  if (!data.length) {
    Plotly.purge(plotDiv.value)
    return
  }

  // Build one Plotly trace per logical group so the legend has meaningful
  // labels (instead of the default "trace 1") and so each entry is independently
  // toggle-able. The diagonal stays as a non-legend reference line.
  const traces: any[] = []

  if (colorBy.value === 'super-pathway') {
    // One trace per SP that actually has points in the (possibly focused) view.
    const spsInView = Array.from(new Set(data.map(r => r.superPathway))).sort()
    for (const sp of spsInView) {
      const rows = data.filter(r => r.superPathway === sp)
      traces.push({
        x: rows.map(r => r.xVal),
        y: rows.map(r => r.yVal),
        text: rows.map(r => r.pathway),
        mode: 'markers' as const,
        type: 'scatter' as const,
        name: sp,
        marker: {
          // Shared canonical palette so the same SP gets the same color on
          // PathwayChange's scatter too.
          color: spColor(sp),
          size: 8,
          opacity: 0.75,
        },
        // <extra>{sp}</extra> renders the super-pathway in Plotly's right-side
        // hover box (matches the AfcScatterPlot UX the user liked).
        hovertemplate: `%{text}<br>${groupX.value}: %{x:.3f}<br>${groupY.value}: %{y:.3f}<extra>${sp}</extra>`,
      })
    }
  } else {
    // Quadrant: three buckets relative to the diagonal.
    const buckets: { name: string; color: string; rows: typeof data }[] = [
      { name: `${groupX.value} leading`, color: '#e11d48', rows: data.filter(r => r.xVal > r.yVal) },
      { name: `${groupY.value} leading`, color: '#6366f1', rows: data.filter(r => r.yVal > r.xVal) },
      { name: 'equal', color: '#94a3b8', rows: data.filter(r => r.xVal === r.yVal) },
    ]
    for (const b of buckets) {
      if (!b.rows.length) continue
      traces.push({
        x: b.rows.map(r => r.xVal),
        y: b.rows.map(r => r.yVal),
        text: b.rows.map(r => r.pathway),
        mode: 'markers' as const,
        type: 'scatter' as const,
        name: b.name,
        marker: { color: b.color, size: 8, opacity: 0.75 },
        hovertemplate: '%{text}<br>' + groupX.value + ': %{x:.3f}<br>' + groupY.value + ': %{y:.3f}<extra></extra>',
      })
    }
  }

  const maxVal = Math.max(...data.map(r => r.xVal), ...data.map(r => r.yVal), 0.1)
  const diagonal = {
    x: [0, maxVal],
    y: [0, maxVal],
    mode: 'lines' as const,
    type: 'scatter' as const,
    line: { color: '#cbd5e1', dash: 'dash' as const, width: 1 },
    showlegend: false,
    hoverinfo: 'skip' as const,
  }

  // Always show the legend; it doubles as an interactive SP filter:
  //   • single-click an entry hides that super-pathway
  //   • double-click an entry isolates it (everything else hidden)
  //   • double-click again or click any entry to bring them all back
  // Wrapping horizontal layout below the plot keeps the controls in the top-
  // right uncluttered and lets the legend scale to many super-pathways.
  const nLegendItems = traces.length
  const titleSuffix = focusSp.value ? ` · ${focusSp.value}` : ''
  const layout: any = {
    title: { text: `Cross-Compare: ${groupX.value} vs ${groupY.value}${titleSuffix}`, font: { size: 16, family: 'Inter' } },
    xaxis: { title: `${metricLabel.value} (${groupX.value})`, gridcolor: '#e2e8f0' },
    yaxis: { title: `${metricLabel.value} (${groupY.value})`, gridcolor: '#e2e8f0' },
    plot_bgcolor: '#ffffff',
    paper_bgcolor: '#ffffff',
    font: { family: 'Inter', size: 12, color: '#334155' },
    // Bottom margin matches the wrapper-height calculation so the legend
    // never renders outside the wrapper bounds.
    margin: { t: SCATTER_TOP_MARGIN, r: 30, b: scatterBottomMargin(nLegendItems), l: 70 },
    // Pin the chart height; see same rationale in AfcScatterPlot.
    height: scatterHeight.value,
    showlegend: true,
    legend: {
      orientation: 'h' as const,
      x: 0.5,
      xanchor: 'center' as const,
      y: -0.15,
      yanchor: 'top' as const,
      font: { size: 10 },
      bgcolor: 'rgba(255,255,255,0.9)',
      bordercolor: '#e2e8f0',
      borderwidth: 1,
      itemsizing: 'constant' as const,
    },
  }

  Plotly.newPlot(plotDiv.value, [diagonal, ...traces], layout, { responsive: true })

  // Click an SP in the legend → isolate that SP (sets focusSp). Returning
  // false suppresses Plotly's default click-to-hide behavior so a single
  // click acts like the toolbar's Focus dropdown.
  ;(plotDiv.value as any).on('plotly_legendclick', (ev: any) => {
    if (colorBy.value !== 'super-pathway') return true
    const name = ev?.data?.[ev.curveNumber]?.name
    if (typeof name === 'string' && name) {
      // If they re-click the already-focused SP, clear the filter.
      focusSp.value = focusSp.value === name ? '' : name
    }
    return false
  })
  // Double-click anywhere in the legend → clear the focus filter.
  ;(plotDiv.value as any).on('plotly_legenddoubleclick', () => {
    focusSp.value = ''
    return false
  })
}

function renderBarChart() {
  if (!barDiv.value) return

  const diffs = focusedTopDifferences.value
  if (!diffs.length) {
    Plotly.purge(barDiv.value)
    return
  }

  const reversed = [...diffs].reverse() // Bottom to top for horizontal bar

  const barColors = reversed.map(d =>
    d.difference > 0 ? '#e11d48' : '#6366f1'
  )

  const trace = {
    x: reversed.map(d => d.difference),
    y: reversed.map(d => d.pathway),
    type: 'bar' as const,
    orientation: 'h' as const,
    marker: { color: barColors, opacity: 0.85 },
    hovertemplate: reversed.map(d =>
      `${d.pathway}<br>${groupX.value}: ${d.x_val.toFixed(3)}<br>${groupY.value}: ${d.y_val.toFixed(3)}<br>Delta: ${d.difference.toFixed(3)}<extra></extra>`
    ),
  }

  const layout = {
    title: { text: 'Top 10 Differences', font: { size: 14, family: 'Inter' } },
    xaxis: { title: `${metricLabel.value} Delta (${groupX.value} − ${groupY.value})`, gridcolor: '#e2e8f0', zeroline: true, zerolinecolor: '#94a3b8' },
    yaxis: { automargin: true, tickfont: { size: 10 } },
    plot_bgcolor: '#ffffff',
    paper_bgcolor: '#ffffff',
    font: { family: 'Inter', size: 11, color: '#334155' },
    margin: { t: 40, r: 20, b: 50, l: 220 },
    height: 350,
    showlegend: false,
  }

  Plotly.newPlot(barDiv.value, [trace], layout, { responsive: true })
}

function render() {
  renderScatter()
  renderBarChart()
}

watch(
  () => [groupX.value, groupY.value, metric.value, colorBy.value, focusSp.value, store.combinedResults.size],
  render,
)
onMounted(render)

// The pathway plot div only mounts when its view is active, so re-render on switch.
watch(compareView, (v) => { if (v === 'pathway') void nextTick(render) })

// Re-render bar chart whenever backend top-differences arrive (or the focus filter changes)
watch(focusedTopDifferences, renderBarChart, { deep: true })

onUnmounted(() => {
  if (plotDiv.value) Plotly.purge(plotDiv.value)
  if (barDiv.value) Plotly.purge(barDiv.value)
})

function exportPng() {
  if (plotDiv.value) {
    Plotly.downloadImage(plotDiv.value, { format: 'png', width: 1000, height: 800, filename: 'cross_compare' })
  }
}
</script>

<template>
  <div class="max-w-7xl mx-auto px-6 py-8">
    <h1 class="text-2xl font-bold text-slate-900 mb-1">Cross-Compare</h1>
    <p class="text-sm text-slate-500 mb-6">
      Compare two analyses (each a DE comparison, e.g. <em>vehicle vs PDGF+TGF</em>) to see which
      pathways behave the same or differently between them.
    </p>

    <template v-if="groups.length >= 2">
      <!-- Comparison selectors and controls -->
      <div class="flex flex-wrap items-center gap-4 mb-4">
        <div class="flex items-center gap-2">
          <label class="text-xs font-medium text-slate-600">Comparison A:</label>
          <select v-model="groupX" class="input w-auto text-xs max-w-[220px]">
            <option v-for="g in groups" :key="g" :value="g" :disabled="g === groupY">{{ g }}</option>
          </select>
        </div>

        <button
          class="btn btn-sm btn-ghost flex items-center gap-1"
          @click="swapGroups"
          title="Swap A and B"
        >
          <svg class="w-4 h-4 text-slate-500" fill="none" viewBox="0 0 24 24" stroke="currentColor" stroke-width="1.5">
            <path stroke-linecap="round" stroke-linejoin="round" d="M7.5 21L3 16.5m0 0L7.5 12M3 16.5h13.5m0-13.5L21 7.5m0 0L16.5 12M21 7.5H7.5" />
          </svg>
          <span class="text-xs">Swap</span>
        </button>

        <div class="flex items-center gap-2">
          <label class="text-xs font-medium text-slate-600">Comparison B:</label>
          <select v-model="groupY" class="input w-auto text-xs max-w-[220px]">
            <option v-for="g in groups" :key="g" :value="g" :disabled="g === groupX">{{ g }}</option>
          </select>
        </div>

        <div v-if="addableJobs.length" class="flex items-center gap-2">
          <select
            class="input w-auto text-xs text-slate-500"
            :disabled="addingId != null"
            @change="(e:any)=>{ const id=Number(e.target.value); if(id){addAnalysis(id); e.target.value=''} }"
          >
            <option value="">+ Add analysis…</option>
            <option v-for="j in addableJobs" :key="j.id" :value="j.id">{{ jobDisplayName(j) }}</option>
          </select>
        </div>

        <template v-if="compareView === 'pathway'">
          <div class="w-px h-6 bg-slate-200" />

          <div class="flex items-center gap-2">
            <label class="text-xs font-medium text-slate-600">Metric:</label>
            <select v-model="metric" class="input w-auto text-xs">
              <option value="afc">AFC</option>
              <option value="agr">AGR</option>
            </select>
          </div>

          <div class="flex items-center gap-2">
            <label class="text-xs font-medium text-slate-600">Color by:</label>
            <select v-model="colorBy" class="input w-auto text-xs">
              <option value="super-pathway">Super-Pathway</option>
              <option value="quadrant">Quadrant</option>
            </select>
          </div>

          <div class="flex items-center gap-2">
            <label class="text-xs font-medium text-slate-600">Focus:</label>
            <select v-model="focusSp" class="input w-auto text-xs" :disabled="!availableSps.length">
              <option value="">All super-pathways</option>
              <option v-for="sp in availableSps" :key="sp" :value="sp">{{ sp }}</option>
            </select>
            <button
              v-if="focusSp"
              class="text-[11px] text-blue-600 hover:underline"
              @click="focusSp = ''"
              title="Clear super-pathway filter"
            >
              clear
            </button>
          </div>
        </template>
      </div>

      <!-- View toggle: gene-level concordance vs pathway-level metric -->
      <div class="inline-flex gap-1 p-1 bg-slate-100 rounded-lg mb-4">
        <button
          class="px-3 py-1.5 rounded-md text-xs font-medium transition-colors"
          :class="compareView === 'genes' ? 'bg-white text-slate-900 shadow-sm' : 'text-slate-500 hover:text-slate-700'"
          @click="compareView = 'genes'"
        >Gene concordance</button>
        <button
          class="px-3 py-1.5 rounded-md text-xs font-medium transition-colors"
          :class="compareView === 'pathway' ? 'bg-white text-slate-900 shadow-sm' : 'text-slate-500 hover:text-slate-700'"
          @click="compareView = 'pathway'"
        >Pathway activity</button>
      </div>

      <!-- Gene-level concordance view (single membership-based GCS source of truth) -->
      <template v-if="compareView === 'genes'">
        <ConcordanceView
          :job-x-id="jobXId" :job-y-id="jobYId"
          :group-x="groupX" :group-y="groupY"
          :meta-x="metaX" :meta-y="metaY"
        />
      </template>

      <!-- Pathway-metric view (AFC/AGR scatter) -->
      <template v-else>
      <div class="flex items-center justify-end gap-2 mb-2">
        <button
          v-if="canDownloadCc && ccData"
          type="button"
          :disabled="downloadingCc"
          @click="onDownloadCc"
          class="btn btn-sm btn-ghost flex items-center gap-1.5 text-xs disabled:opacity-50"
          title="Download pathway comparison + correlations as CSV"
        >
          <svg class="w-4 h-4 text-blue-600" viewBox="0 0 20 20" fill="currentColor">
            <path d="M13.75 7h-3v5.296l1.943-2.048a.75.75 0 011.114 1.004l-3.25 3.5a.75.75 0 01-1.114 0l-3.25-3.5a.75.75 0 111.114-1.004l1.943 2.048V7h-3A2.25 2.25 0 004 9.25v7.5A2.25 2.25 0 006.25 19h7.5A2.25 2.25 0 0016 16.75v-7.5A2.25 2.25 0 0013.75 7z" />
          </svg>
          {{ downloadingCc ? 'Downloading…' : 'Download CSV' }}
        </button>
        <PlotControls @export-png="exportPng" />
      </div>

      <!-- Agreement headline: CCC leads (agreement w/ y=x); Spearman for cross-scale; Pearson for association -->
      <div v-if="overallCorrelation" class="flex flex-wrap items-center gap-4 rounded-lg bg-slate-50 border border-slate-200 px-4 py-2 mb-3">
        <div><span class="text-lg font-bold text-slate-900">{{ overallCorrelation.ccc != null ? overallCorrelation.ccc.toFixed(2) : '-' }}</span><span class="text-[11px] text-slate-500 ml-1" title="Lin's concordance: agreement with the y=x line">Lin's CCC</span></div>
        <div class="w-px h-6 bg-slate-200" />
        <div><span class="text-sm font-semibold text-slate-800">{{ overallCorrelation.spearman != null ? overallCorrelation.spearman.toFixed(2) : '-' }}</span><span class="text-[11px] text-slate-500 ml-1" title="Rank correlation: robust when the two axes aren't on the same scale (e.g. in vitro vs in vivo)">Spearman ρ</span></div>
        <div><span class="text-sm font-semibold text-slate-800">{{ overallCorrelation.r != null ? overallCorrelation.r.toFixed(2) : '-' }}</span><span class="text-[11px] text-slate-500 ml-1" title="Pearson: linear association (not agreement)">Pearson r</span></div>
        <div><span class="text-sm font-semibold text-slate-800">{{ summaryCounts?.shared ?? '-' }}</span><span class="text-[11px] text-slate-500 ml-1">shared pathways</span></div>
        <span class="text-[11px] text-slate-400">CCC = agreement · use Spearman across datasets on different scales</span>
      </div>

      <div class="card p-4">
        <p class="text-[11px] text-slate-400 mb-2 px-1">
          Each dot is a pathway: {{ metricLabel }} in <span class="font-medium text-slate-600">Comparison A</span>
          (x) vs <span class="font-medium text-slate-600">Comparison B</span> (y). Dots near the diagonal
          behave similarly in both; dots far off it differ.
        </p>
        <div
          ref="plotDiv"
          class="w-full overflow-hidden"
          :style="{ height: scatterHeight + 'px' }"
        />
      </div>
      <p class="mt-1 text-[11px] text-slate-400 px-1">
        Click a super-pathway chip above (or in the legend) to isolate it · click again to show all · or use the Focus dropdown.
      </p>

      <!-- Loading / error -->
      <div v-if="ccLoading" class="mt-3 text-xs text-slate-500">Loading correlation stats…</div>
      <div v-else-if="ccError" class="mt-3 card p-3 border-rose-200 bg-rose-50 text-xs text-rose-700">
        {{ ccError }}
      </div>

      <!-- Summary and Top Differences panels -->
      <div class="grid grid-cols-1 md:grid-cols-2 gap-4 mt-4">
        <!-- Summary -->
        <div v-if="summaryCounts" class="card p-5">
          <h3 class="text-sm font-bold text-slate-900 mb-3 flex items-center gap-2">
            <svg class="w-4 h-4 text-blue-600" fill="none" viewBox="0 0 24 24" stroke="currentColor" stroke-width="1.5">
              <path stroke-linecap="round" stroke-linejoin="round" d="M3 13.125C3 12.504 3.504 12 4.125 12h2.25c.621 0 1.125.504 1.125 1.125v6.75C7.5 20.496 6.996 21 6.375 21h-2.25A1.125 1.125 0 013 19.875v-6.75zM9.75 8.625c0-.621.504-1.125 1.125-1.125h2.25c.621 0 1.125.504 1.125 1.125v11.25c0 .621-.504 1.125-1.125 1.125h-2.25a1.125 1.125 0 01-1.125-1.125V8.625zM16.5 4.125c0-.621.504-1.125 1.125-1.125h2.25C20.496 3 21 3.504 21 4.125v15.75c0 .621-.504 1.125-1.125 1.125h-2.25a1.125 1.125 0 01-1.125-1.125V4.125z" />
            </svg>
            Summary
          </h3>
          <div class="space-y-2 text-xs text-slate-600">
            <div class="flex justify-between">
              <span>Total pathways</span>
              <span class="font-mono font-medium text-slate-900">{{ summaryCounts.total }}</span>
            </div>
            <div class="flex justify-between">
              <span>Shared</span>
              <span class="font-mono font-medium text-slate-900">{{ summaryCounts.shared }}</span>
            </div>
            <div class="flex justify-between">
              <span>{{ groupX }} only</span>
              <span class="font-mono font-medium text-slate-900">{{ summaryCounts.xOnly }}</span>
            </div>
            <div class="flex justify-between">
              <span>{{ groupY }} only</span>
              <span class="font-mono font-medium text-slate-900">{{ summaryCounts.yOnly }}</span>
            </div>
          </div>
        </div>

        <!-- Top Differences (diverging bar chart) -->
        <div v-if="focusedTopDifferences.length" class="card p-5">
          <h3 class="text-sm font-bold text-slate-900 mb-3 flex items-center gap-2">
            <svg class="w-4 h-4 text-rose-500" fill="none" viewBox="0 0 24 24" stroke="currentColor" stroke-width="1.5">
              <path stroke-linecap="round" stroke-linejoin="round" d="M3 7.5L7.5 3m0 0L12 7.5M7.5 3v13.5m13.5-4.5L16.5 16.5m0 0L12 12m4.5 4.5V4.5" />
            </svg>
            Top Differences
          </h3>
          <div ref="barDiv" class="w-full" />
        </div>
      </div>

      <!-- Per super-pathway agreement (only super-pathways with n_shared >= 3), sorted by CCC -->
      <div v-if="perSpCorrelations.length" class="card p-5 mt-4">
        <h3 class="text-sm font-bold text-slate-900 mb-3">Agreement by super-pathway</h3>
        <div class="overflow-x-auto" style="max-height: 320px;">
          <table class="w-full text-xs">
            <thead class="bg-slate-50 sticky top-0">
              <tr class="text-left text-slate-500">
                <th class="px-2 py-1.5 font-medium">Super-pathway</th>
                <th class="px-2 py-1.5 font-medium text-right">n shared</th>
                <th class="px-2 py-1.5 font-medium text-right">Lin's CCC</th>
                <th class="px-2 py-1.5 font-medium text-right">Spearman ρ</th>
                <th class="px-2 py-1.5 font-medium text-right">Pearson r</th>
              </tr>
            </thead>
            <tbody>
              <tr
                v-for="row in perSpCorrelations"
                :key="row.super_pathway"
                class="border-t border-slate-100"
              >
                <td class="px-2 py-1 text-slate-700">{{ row.super_pathway }}</td>
                <td class="px-2 py-1 font-mono text-right text-slate-600">{{ row.n_shared }}</td>
                <td class="px-2 py-1 font-mono text-right font-medium" :class="(row.ccc ?? 0) >= 0 ? 'text-emerald-600' : 'text-rose-600'">
                  {{ row.ccc != null ? row.ccc.toFixed(3) : '-' }}
                </td>
                <td class="px-2 py-1 font-mono text-right" :class="(row.spearman ?? 0) >= 0 ? 'text-emerald-600' : 'text-rose-600'">
                  {{ row.spearman != null ? row.spearman.toFixed(3) : '-' }}
                </td>
                <td class="px-2 py-1 font-mono text-right text-slate-500">
                  {{ row.r != null ? row.r.toFixed(3) : '-' }}
                </td>
              </tr>
            </tbody>
          </table>
        </div>
      </div>

      <!-- Footnote -->
      <div class="mt-2 px-1">
        <p class="text-[11px] text-slate-400 leading-relaxed">
          Points above the diagonal are stronger in <span class="font-medium text-slate-500">Comparison B</span> ({{ groupY }}); points below are stronger in <span class="font-medium text-slate-500">Comparison A</span> ({{ groupX }}). Bar chart shows the signed delta (A − B).
        </p>
      </div>
      </template>
    </template>

    <!-- Empty state: pick analyses to compare (0 or 1 loaded) -->
    <div v-else class="card p-8">
      <div class="text-center mb-6">
        <svg class="w-12 h-12 mx-auto mb-4 text-slate-300" fill="none" viewBox="0 0 24 24" stroke="currentColor" stroke-width="1">
          <path stroke-linecap="round" stroke-linejoin="round" d="M7.5 21L3 16.5m0 0L7.5 12M3 16.5h13.5m0-13.5L21 7.5m0 0L16.5 12M21 7.5H7.5" />
        </svg>
        <p class="text-slate-700 font-medium mb-1">Pick two analyses to compare</p>
        <p class="text-sm text-slate-500">
          <template v-if="groups.length === 1">
            <span class="font-medium text-slate-700">{{ groups[0] }}</span> is loaded. Add one more below.
          </template>
          <template v-else>Each analysis is a DE comparison (e.g. <em>vehicle vs PDGF+TGF</em>). Add two to compare.</template>
        </p>
      </div>

      <!-- Add from saved analyses -->
      <div v-if="addableJobs.length" class="max-w-lg mx-auto">
        <p class="text-[11px] font-medium text-slate-400 uppercase tracking-wider mb-2">From your saved analyses</p>
        <div class="border border-slate-200 rounded-lg divide-y divide-slate-100 max-h-72 overflow-y-auto">
          <button
            v-for="j in addableJobs"
            :key="j.id"
            class="w-full flex items-center justify-between gap-3 px-3 py-2 text-left hover:bg-slate-50"
            :disabled="addingId != null"
            @click="addAnalysis(j.id)"
          >
            <span class="text-sm text-slate-700 truncate">{{ jobDisplayName(j) }}</span>
            <span class="text-xs text-indigo-600 flex-shrink-0">{{ addingId === j.id ? 'Adding…' : '+ Add' }}</span>
          </button>
        </div>
      </div>
      <p v-else class="text-center text-sm text-slate-500">
        No completed analyses yet.
      </p>

      <div class="text-center mt-6">
        <router-link to="/upload" class="inline-flex items-center gap-1.5 px-4 py-2 bg-blue-600 text-white text-sm rounded-lg hover:bg-blue-500 transition-colors">
          + New Analysis
        </router-link>
      </div>
    </div>
  </div>
</template>
