<script setup lang="ts">
import { computed, ref, watch, onMounted, onUnmounted } from 'vue'
import Plotly from 'plotly.js-dist-min'
import { useAnalysisStore } from '@/stores/analysis'
import { useColorSystem } from '@/composables/useColorSystem'
import PlotControls from '@/components/plots/PlotControls.vue'
import GeneConcordancePanel from '@/components/plots/GeneConcordancePanel.vue'

const store = useAnalysisStore()
const colors = useColorSystem()
const plotDiv = ref<HTMLDivElement>()
const barDiv = ref<HTMLDivElement>()

const groups = computed(() => store.groups)
const groupX = ref('')
const groupY = ref('')
const metric = ref<'afc' | 'agr' | 'pis'>('afc')
const colorBy = ref<'super-pathway' | 'quadrant'>('super-pathway')

// Initialize group selections when groups change
watch(groups, (g) => {
  if (g.length >= 2) {
    if (!groupX.value || !g.includes(groupX.value)) groupX.value = g[0]
    if (!groupY.value || !g.includes(groupY.value)) groupY.value = g[1]
  }
}, { immediate: true })

function swapGroups() {
  const tmp = groupX.value
  groupX.value = groupY.value
  groupY.value = tmp
}

// Resolve a group name to the job ID of its most-recent completed run.
// The queue keeps one item per uploaded file; we match on groupName.
function jobIdForGroup(groupName: string): number | null {
  if (!groupName) return null
  const item = store.queue.find(
    (q) => q.groupName === groupName && q.status === 'complete' && q.jobId != null,
  )
  return item?.jobId ?? null
}

const jobXId = computed(() => jobIdForGroup(groupX.value))
const jobYId = computed(() => jobIdForGroup(groupY.value))

// Super-pathway color palette
const SP_COLORS = [
  '#6366f1', '#8b5cf6', '#a855f7', '#d946ef', '#ec4899',
  '#f43f5e', '#ef4444', '#f97316', '#f59e0b', '#eab308',
  '#84cc16', '#22c55e', '#10b981', '#14b8a6', '#06b6d4',
  '#0ea5e9', '#3b82f6', '#2563eb', '#4f46e5', '#7c3aed',
  '#9333ea', '#c026d3', '#db2777', '#e11d48', '#dc2626',
  '#ea580c', '#d97706', '#ca8a04', '#65a30d',
]

const metricLabel = computed(() => {
  return { afc: 'AFC', agr: 'AGR', pis: 'PIS' }[metric.value]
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

// Summary stats
const summaryStats = computed(() => {
  const d = comparisonData.value
  if (!d.length) return null

  const xOnly = d.filter(r => r.xVal !== 0 && r.yVal === 0).length
  const yOnly = d.filter(r => r.xVal === 0 && r.yVal !== 0).length
  const shared = d.filter(r => r.xVal !== 0 && r.yVal !== 0).length

  // Pearson correlation for shared pathways
  const sharedPts = d.filter(r => r.xVal !== 0 && r.yVal !== 0)
  let corr = 0
  if (sharedPts.length > 2) {
    const mx = sharedPts.reduce((s, r) => s + r.xVal, 0) / sharedPts.length
    const my = sharedPts.reduce((s, r) => s + r.yVal, 0) / sharedPts.length
    let num = 0, dx = 0, dy = 0
    for (const r of sharedPts) {
      const a = r.xVal - mx, b = r.yVal - my
      num += a * b; dx += a * a; dy += b * b
    }
    corr = dx && dy ? num / Math.sqrt(dx * dy) : 0
  }

  return { total: d.length, xOnly, yOnly, shared, correlation: corr }
})

// Top differences
const topDifferences = computed(() => {
  return [...comparisonData.value]
    .map(r => ({ ...r, delta: r.xVal - r.yVal }))
    .filter(r => r.xVal !== 0 && r.yVal !== 0)
    .sort((a, b) => Math.abs(b.delta) - Math.abs(a.delta))
    .slice(0, 10)
})

function renderScatter() {
  if (!plotDiv.value || !groupX.value || !groupY.value) return

  const data = comparisonData.value
  if (!data.length) return

  const allSps = Array.from(new Set(data.map(r => r.superPathway))).sort()

  let markerColors: string[]
  if (colorBy.value === 'super-pathway') {
    markerColors = data.map(r => SP_COLORS[allSps.indexOf(r.superPathway) % SP_COLORS.length])
  } else {
    markerColors = data.map(r => {
      if (r.xVal > r.yVal) return '#e11d48'
      if (r.yVal > r.xVal) return '#6366f1'
      return '#94a3b8'
    })
  }

  const trace = {
    x: data.map(r => r.xVal),
    y: data.map(r => r.yVal),
    text: data.map(r => r.pathway),
    mode: 'markers' as const,
    type: 'scatter' as const,
    marker: { color: markerColors, size: 8, opacity: 0.7 },
    hovertemplate: '%{text}<br>' + groupX.value + ': %{x:.3f}<br>' + groupY.value + ': %{y:.3f}<extra></extra>',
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

  const layout = {
    title: { text: `Cross-Compare: ${groupX.value} vs ${groupY.value}`, font: { size: 16, family: 'Inter' } },
    xaxis: { title: `${metricLabel.value} (${groupX.value})`, gridcolor: '#e2e8f0' },
    yaxis: { title: `${metricLabel.value} (${groupY.value})`, gridcolor: '#e2e8f0' },
    plot_bgcolor: '#ffffff',
    paper_bgcolor: '#ffffff',
    font: { family: 'Inter', size: 12, color: '#334155' },
    margin: { t: 50, r: 30, b: 60, l: 70 },
  }

  Plotly.newPlot(plotDiv.value, [diagonal, trace], layout, { responsive: true })
}

function renderBarChart() {
  if (!barDiv.value) return

  const diffs = topDifferences.value
  if (!diffs.length) return

  const reversed = [...diffs].reverse() // Bottom to top for horizontal bar

  const barColors = reversed.map(d =>
    d.delta > 0 ? '#e11d48' : '#6366f1'
  )

  const trace = {
    x: reversed.map(d => d.delta),
    y: reversed.map(d => d.pathway),
    type: 'bar' as const,
    orientation: 'h' as const,
    marker: { color: barColors, opacity: 0.85 },
    hovertemplate: reversed.map(d =>
      `${d.pathway}<br>${groupX.value}: ${d.xVal.toFixed(3)}<br>${groupY.value}: ${d.yVal.toFixed(3)}<br>Delta: ${d.delta.toFixed(3)}<extra></extra>`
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

watch(() => [groupX.value, groupY.value, metric.value, colorBy.value, store.combinedResults.size], render)
onMounted(render)

// Re-render bar chart when topDifferences changes (after scatter renders)
watch(topDifferences, renderBarChart, { deep: true })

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
    <p class="text-sm text-slate-500 mb-6">Compare pathway metrics between two experimental groups.</p>

    <template v-if="groups.length >= 2">
      <!-- Group selectors and controls -->
      <div class="flex flex-wrap items-center gap-4 mb-4">
        <div class="flex items-center gap-2">
          <label class="text-xs font-medium text-slate-600">Group X:</label>
          <select v-model="groupX" class="input w-auto text-xs">
            <option v-for="g in groups" :key="g" :value="g" :disabled="g === groupY">{{ g }}</option>
          </select>
        </div>

        <button
          class="btn btn-sm btn-ghost flex items-center gap-1"
          @click="swapGroups"
          title="Swap groups"
        >
          <svg class="w-4 h-4 text-slate-500" fill="none" viewBox="0 0 24 24" stroke="currentColor" stroke-width="1.5">
            <path stroke-linecap="round" stroke-linejoin="round" d="M7.5 21L3 16.5m0 0L7.5 12M3 16.5h13.5m0-13.5L21 7.5m0 0L16.5 12M21 7.5H7.5" />
          </svg>
          <span class="text-xs">Swap</span>
        </button>

        <div class="flex items-center gap-2">
          <label class="text-xs font-medium text-slate-600">Group Y:</label>
          <select v-model="groupY" class="input w-auto text-xs">
            <option v-for="g in groups" :key="g" :value="g" :disabled="g === groupX">{{ g }}</option>
          </select>
        </div>

        <div class="w-px h-6 bg-slate-200" />

        <div class="flex items-center gap-2">
          <label class="text-xs font-medium text-slate-600">Metric:</label>
          <select v-model="metric" class="input w-auto text-xs">
            <option value="afc">AFC</option>
            <option value="agr">AGR</option>
            <option value="pis">PIS</option>
          </select>
        </div>

        <div class="flex items-center gap-2">
          <label class="text-xs font-medium text-slate-600">Color by:</label>
          <select v-model="colorBy" class="input w-auto text-xs">
            <option value="super-pathway">Super-Pathway</option>
            <option value="quadrant">Quadrant</option>
          </select>
        </div>
      </div>

      <div class="flex items-center justify-end mb-2">
        <PlotControls @export-png="exportPng" />
      </div>

      <div class="card p-4">
        <div ref="plotDiv" class="w-full h-[600px]" />
      </div>

      <!-- Summary and Top Differences panels -->
      <div class="grid grid-cols-1 md:grid-cols-2 gap-4 mt-4">
        <!-- Summary -->
        <div v-if="summaryStats" class="card p-5">
          <h3 class="text-sm font-bold text-slate-900 mb-3 flex items-center gap-2">
            <svg class="w-4 h-4 text-blue-600" fill="none" viewBox="0 0 24 24" stroke="currentColor" stroke-width="1.5">
              <path stroke-linecap="round" stroke-linejoin="round" d="M3 13.125C3 12.504 3.504 12 4.125 12h2.25c.621 0 1.125.504 1.125 1.125v6.75C7.5 20.496 6.996 21 6.375 21h-2.25A1.125 1.125 0 013 19.875v-6.75zM9.75 8.625c0-.621.504-1.125 1.125-1.125h2.25c.621 0 1.125.504 1.125 1.125v11.25c0 .621-.504 1.125-1.125 1.125h-2.25a1.125 1.125 0 01-1.125-1.125V8.625zM16.5 4.125c0-.621.504-1.125 1.125-1.125h2.25C20.496 3 21 3.504 21 4.125v15.75c0 .621-.504 1.125-1.125 1.125h-2.25a1.125 1.125 0 01-1.125-1.125V4.125z" />
            </svg>
            Summary
          </h3>
          <div class="space-y-2 text-xs text-slate-600">
            <div class="flex justify-between">
              <span>Total pathways</span>
              <span class="font-mono font-medium text-slate-900">{{ summaryStats.total }}</span>
            </div>
            <div class="flex justify-between">
              <span>Shared</span>
              <span class="font-mono font-medium text-slate-900">{{ summaryStats.shared }}</span>
            </div>
            <div class="flex justify-between">
              <span>{{ groupX }} only</span>
              <span class="font-mono font-medium text-slate-900">{{ summaryStats.xOnly }}</span>
            </div>
            <div class="flex justify-between">
              <span>{{ groupY }} only</span>
              <span class="font-mono font-medium text-slate-900">{{ summaryStats.yOnly }}</span>
            </div>
            <div class="flex justify-between border-t border-slate-100 pt-2">
              <span>Correlation (shared)</span>
              <span class="font-mono font-medium text-slate-900">{{ summaryStats.correlation.toFixed(3) }}</span>
            </div>
          </div>
        </div>

        <!-- Top Differences (diverging bar chart) -->
        <div v-if="topDifferences.length" class="card p-5">
          <h3 class="text-sm font-bold text-slate-900 mb-3 flex items-center gap-2">
            <svg class="w-4 h-4 text-rose-500" fill="none" viewBox="0 0 24 24" stroke="currentColor" stroke-width="1.5">
              <path stroke-linecap="round" stroke-linejoin="round" d="M3 7.5L7.5 3m0 0L12 7.5M7.5 3v13.5m13.5-4.5L16.5 16.5m0 0L12 12m4.5 4.5V4.5" />
            </svg>
            Top Differences
          </h3>
          <div ref="barDiv" class="w-full" />
        </div>
      </div>

      <!-- Footnote -->
      <div class="mt-2 px-1">
        <p class="text-[11px] text-slate-400 leading-relaxed">
          Points above the diagonal are enriched in {{ groupY || 'Group Y' }}; points below are enriched in {{ groupX || 'Group X' }}. Bar chart shows signed delta ({{ groupX || 'X' }} − {{ groupY || 'Y' }}).
        </p>
      </div>

      <!-- Gene Concordance section (Phase 5) -->
      <div class="mt-8 pt-6 border-t border-slate-200">
        <GeneConcordancePanel :job-x-id="jobXId" :job-y-id="jobYId" />
      </div>
    </template>

    <!-- Empty state -->
    <div v-else class="card p-12 text-center">
      <svg class="w-12 h-12 mx-auto mb-4 text-slate-300" fill="none" viewBox="0 0 24 24" stroke="currentColor" stroke-width="1">
        <path stroke-linecap="round" stroke-linejoin="round" d="M7.5 21L3 16.5m0 0L7.5 12M3 16.5h13.5m0-13.5L21 7.5m0 0L16.5 12M21 7.5H7.5" />
      </svg>
      <p class="text-slate-700 font-medium mb-1">Upload Multiple Groups</p>
      <p class="text-sm text-slate-500 mb-4">
        Upload and analyze at least 2 files to enable cross-comparison of pathway metrics between experimental groups.
      </p>
      <router-link to="/upload" class="inline-flex items-center gap-1.5 px-4 py-2 bg-blue-600 text-white text-sm rounded-lg hover:bg-blue-500 transition-colors">
        Upload & Analyze
      </router-link>
    </div>
  </div>
</template>
