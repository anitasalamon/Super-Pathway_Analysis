<script setup lang="ts">
import { ref, computed, onMounted, watch } from 'vue'
import { useAnalysisStore } from '@/stores/analysis'
import type { CountDataset } from '@/stores/analysis'
import { listDemos, stageDemo } from '@/api/demo'
import { previewCounts, previewSampleInfo, getGeneExpression, getGenes } from '@/api/counts'
import type { DemoDataset, GeneExpressionResponse } from '@/types'
import GeneExpressionPlot from '@/components/upload/GeneExpressionPlot.vue'
import GeneMultiSelect from '@/components/upload/GeneMultiSelect.vue'

const store = useAnalysisStore()

const demos = ref<DemoDataset[]>([])
const active = ref<CountDataset | null>(store.countDataset)
const loadingDataset = ref(false)

const selectedGenes = ref<string[]>([])
const allGenes = ref<string[]>([])
const groupCol = ref('')
const plotColor = ref('#6366f1')
const logScale = ref(false)
const loading = ref(false)
const error = ref<string | null>(null)
const response = ref<GeneExpressionResponse | null>(null)

const groupOptions = computed(() => active.value?.sampleInfo.columns ?? [])

// Which condition values to show in the plots. Empty = show all.
const visibleGroups = ref<string[]>([])
const groupValues = computed<string[]>(() => active.value?.sampleInfo.values[groupCol.value] ?? [])

// Conditions referenced by the analyses you've loaded, parsed from their contrast
// names (e.g. "PDGF_50+TGF_50 vs vehicle"). Used to auto-scope the plot to the
// conditions you're actually working with. Empty if none match this column.
function conditionsFromAnalyses(values: string[]): string[] {
  const set = new Set(values)
  const picked: string[] = []
  for (const name of store.groups) {
    for (const tok of name.split(' vs ')) {
      const t = tok.trim()
      if (set.has(t) && !picked.includes(t)) picked.push(t)
    }
  }
  return picked
}
function resetVisibleGroups() {
  visibleGroups.value = conditionsFromAnalyses(groupValues.value)
}
function toggleGroup(g: string) {
  const i = visibleGroups.value.indexOf(g)
  if (i === -1) visibleGroups.value.push(g)
  else visibleGroups.value.splice(i, 1)
}

// Re-derive the condition selection when the grouping column changes.
watch(groupCol, resetVisibleGroups)

// Plot-ready, filtered to the visible conditions (empty selection = all).
const displayGroups = computed(() => {
  const all = response.value?.groups ?? []
  return visibleGroups.value.length ? all.filter(g => visibleGroups.value.includes(g)) : all
})
const displaySeries = computed(() => {
  const r = response.value
  if (!r) return []
  if (!visibleGroups.value.length) return r.series
  const keep = new Set(visibleGroups.value)
  return r.series.map(s => ({ gene: s.gene, points: s.points.filter(p => keep.has(p.group)) }))
})

// Best default grouping: variable column with the most distinct values that
// still groups samples (fewer distinct values than samples).
function defaultGroupCol(d: CountDataset): string {
  const si = d.sampleInfo
  let best = si.columns[0] ?? ''
  let bestN = -1
  for (const c of si.columns) {
    const n = si.values[c]?.length ?? 0
    if (n > bestN && n < si.rows.length) { best = c; bestN = n }
  }
  return best
}

async function setActive(d: CountDataset | null) {
  active.value = d
  response.value = null
  allGenes.value = []
  if (d) {
    groupCol.value = defaultGroupCol(d)
    resetVisibleGroups()
    // Load the gene list for autocomplete (cached server-side; ~1s first time).
    try {
      allGenes.value = await getGenes(d.countsFilename, d.geneCol)
    } catch { /* autocomplete degrades to free typing */ }
  }
}

onMounted(async () => {
  if (active.value) await setActive(active.value)
  try {
    const res = await listDemos()
    demos.value = res.datasets
  } catch { /* demos optional */ }
})

// Auto-detect the sample-info id column that best matches the count columns.
async function loadSampleInfoAuto(fname: string, countCols: string[]) {
  let info = await previewSampleInfo(fname)
  const cols = new Set(countCols)
  let best = info.id_col
  let bestN = -1
  for (const c of info.id_col_candidates) {
    const vals = new Set(info.rows.map(r => (c === info.id_col ? r.sample_id : r[c])))
    let n = 0
    for (const v of vals) if (cols.has(v)) n++
    if (n > bestN) { best = c; bestN = n }
  }
  if (best !== info.id_col) info = await previewSampleInfo(fname, best)
  return info
}

async function onPickDemo(d: DemoDataset) {
  loadingDataset.value = true
  error.value = null
  try {
    const staged = await stageDemo(d.id)
    const cp = await previewCounts(staged.counts_filename, d.gene_col ?? undefined)
    const si = await loadSampleInfoAuto(staged.sample_info_filename, cp.sample_columns)
    const ds: CountDataset = {
      label: d.name,
      countsFilename: staged.counts_filename,
      geneCol: cp.gene_col,
      sampleInfoFilename: staged.sample_info_filename,
      sampleIdCol: si.id_col,
      sampleInfo: si,
    }
    store.setCountDataset(ds)
    setActive(ds)
  } catch (e: any) {
    error.value = e?.response?.data?.detail || e?.message || 'Failed to load dataset'
  } finally {
    loadingDataset.value = false
  }
}

async function plot() {
  if (!active.value || !selectedGenes.value.length) return
  loading.value = true
  error.value = null
  try {
    response.value = await getGeneExpression({
      counts_filename: active.value.countsFilename,
      gene_col: active.value.geneCol,
      sample_info_filename: active.value.sampleInfoFilename,
      sample_id_col: active.value.sampleIdCol,
      group_col: groupCol.value,
      genes: selectedGenes.value,
    })
  } catch (e: any) {
    error.value = e?.response?.data?.detail || e?.message || 'Failed to load gene expression'
    response.value = null
  } finally {
    loading.value = false
  }
}

// Export the plotted (visible-condition) normalized counts (long format) as CSV.
function downloadCsv() {
  const r = response.value
  if (!r) return
  const rows = [['gene', 'sample_id', r.group_col, 'normalized_count']]
  for (const s of displaySeries.value) {
    for (const p of s.points) rows.push([s.gene, p.sample_id, p.group, String(p.value)])
  }
  const csv = rows.map(row => row.map(c => /[",\n]/.test(c) ? `"${c.replace(/"/g, '""')}"` : c).join(',')).join('\n')
  const blob = new Blob([csv], { type: 'text/csv' })
  const url = URL.createObjectURL(blob)
  const a = document.createElement('a')
  a.href = url
  a.download = `gene_expression_${active.value?.label ?? 'dataset'}.csv`.replace(/[^A-Za-z0-9_.-]+/g, '_')
  a.click()
  URL.revokeObjectURL(url)
}
</script>

<template>
  <div class="max-w-7xl mx-auto px-6 py-8">
    <h1 class="text-2xl font-bold text-slate-900 mb-1">Gene Expression</h1>
    <p class="text-sm text-slate-500 mb-6">
      Plot genes' DESeq2-normalized counts across every condition in a count-matrix dataset — no
      differential-expression contrast required.
    </p>

    <!-- No dataset yet -->
    <div v-if="!active" class="card p-6 space-y-4">
      <p class="text-sm text-slate-600">
        Load a dataset to explore. Load a count matrix + sample-info on the
        <RouterLink :to="{ name: 'upload' }" class="text-indigo-600 underline">Upload</RouterLink>
        page, or pick a bundled dataset:
      </p>
      <div v-if="demos.length" class="flex flex-wrap gap-2">
        <button
          v-for="d in demos"
          :key="d.id"
          class="btn btn-primary px-4 py-2 text-sm"
          :disabled="loadingDataset"
          :title="d.description"
          @click="onPickDemo(d)"
        >{{ loadingDataset ? 'Loading…' : `Load: ${d.name}` }}</button>
      </div>
      <p v-else class="text-xs text-slate-400">No bundled datasets are installed on this instance.</p>
    </div>

    <!-- Controls -->
    <div v-else class="card p-5 space-y-4">
      <div class="flex flex-wrap items-center gap-2 text-xs">
        <span class="text-slate-500">Dataset:</span>
        <span class="font-medium text-slate-800">{{ active.label }}</span>
        <span class="text-slate-400">({{ active.sampleInfo.rows.length }} samples)</span>
        <div class="flex-1" />
        <select
          v-if="demos.length"
          class="input py-1 text-xs"
          :disabled="loadingDataset"
          @change="(e:any)=>{ const d=demos.find(x=>x.id===e.target.value); if(d) onPickDemo(d) }"
        >
          <option value="">Switch dataset…</option>
          <option v-for="d in demos" :key="d.id" :value="d.id">{{ d.name }}</option>
        </select>
      </div>

      <div class="flex flex-wrap items-end gap-3">
        <div class="flex-1 min-w-[280px]">
          <label class="block text-xs text-slate-600 mb-1">Genes <span class="text-slate-400">(type to search, up to 24)</span></label>
          <GeneMultiSelect v-model="selectedGenes" :options="allGenes" :max="24" />
        </div>
        <div>
          <label class="block text-xs text-slate-600 mb-1">Group by</label>
          <select v-model="groupCol" class="input" @change="response && plot()">
            <option v-for="c in groupOptions" :key="c" :value="c">{{ c }}</option>
          </select>
        </div>
        <div>
          <label class="block text-xs text-slate-600 mb-1">Color</label>
          <input v-model="plotColor" type="color" class="h-9 w-12 border border-slate-200 rounded cursor-pointer p-0.5" title="Plot color" />
        </div>
        <button class="btn btn-primary px-5 py-2 text-sm font-semibold" :disabled="!selectedGenes.length || loading" @click="plot">
          {{ loading ? 'Loading…' : 'Plot' }}
        </button>
      </div>

      <!-- Condition filter — auto-scoped to the analyses you've loaded -->
      <div v-if="groupValues.length > 1" class="rounded-md bg-slate-50 border border-slate-200 px-3 py-2.5 space-y-1.5">
        <div class="flex items-center gap-2">
          <span class="text-xs font-medium text-slate-600">Conditions shown</span>
          <span class="text-[11px] text-slate-400">— {{ visibleGroups.length ? `${visibleGroups.length} selected` : 'all' }}</span>
          <div class="flex-1" />
          <button v-if="visibleGroups.length" class="text-[11px] text-slate-500 hover:text-slate-700 underline" @click="visibleGroups = []">Show all</button>
          <button class="text-[11px] text-slate-500 hover:text-slate-700 underline" @click="resetVisibleGroups">From my analyses</button>
        </div>
        <div class="flex flex-wrap gap-1.5">
          <button
            v-for="v in groupValues"
            :key="v"
            class="px-2 py-0.5 text-[11px] rounded border transition-colors"
            :class="(!visibleGroups.length || visibleGroups.includes(v))
              ? 'bg-indigo-50 text-indigo-700 border-indigo-200'
              : 'bg-white text-slate-400 border-slate-200 hover:border-slate-400'"
            @click="toggleGroup(v)"
          >{{ v }}</button>
        </div>
      </div>

      <div class="flex flex-wrap items-center gap-4 text-xs">
        <label class="inline-flex items-center gap-1.5 text-slate-600 cursor-pointer">
          <input v-model="logScale" type="checkbox" class="rounded border-slate-300" />
          Log scale (y-axis)
        </label>
        <div class="flex-1" />
        <button v-if="response?.series.length" class="btn btn-sm btn-ghost text-xs" @click="downloadCsv">
          Download values (CSV)
        </button>
      </div>

      <div v-if="error" class="rounded-md bg-rose-50 border border-rose-200 px-3 py-2 text-xs text-rose-700">
        {{ error }}
      </div>
      <div v-if="response?.not_found.length" class="rounded-md bg-amber-50 border border-amber-200 px-3 py-2 text-[11px] text-amber-800">
        Not found in this dataset: {{ response.not_found.join(', ') }}
      </div>
    </div>

    <!-- Plots -->
    <div v-if="displaySeries.length" class="grid grid-cols-1 xl:grid-cols-2 gap-4 mt-6">
      <GeneExpressionPlot
        v-for="s in displaySeries"
        :key="s.gene"
        :gene="s.gene"
        :points="s.points"
        :groups="displayGroups"
        :color="plotColor"
        :log-scale="logScale"
      />
    </div>
  </div>
</template>
