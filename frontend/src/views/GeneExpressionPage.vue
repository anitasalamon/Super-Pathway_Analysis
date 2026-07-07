<script setup lang="ts">
import { ref, computed, onMounted } from 'vue'
import { useAnalysisStore } from '@/stores/analysis'
import type { CountDataset } from '@/stores/analysis'
import { listDemos, stageDemo } from '@/api/demo'
import { previewCounts, previewSampleInfo, getGeneExpression } from '@/api/counts'
import type { DemoDataset, GeneExpressionResponse } from '@/types'
import GeneExpressionPlot from '@/components/upload/GeneExpressionPlot.vue'

const store = useAnalysisStore()

const demos = ref<DemoDataset[]>([])
const active = ref<CountDataset | null>(store.countDataset)
const loadingDataset = ref(false)

const genesInput = ref('')
const groupCol = ref('')
const loading = ref(false)
const error = ref<string | null>(null)
const response = ref<GeneExpressionResponse | null>(null)

const groupOptions = computed(() => active.value?.sampleInfo.columns ?? [])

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

function setActive(d: CountDataset | null) {
  active.value = d
  response.value = null
  if (d) groupCol.value = defaultGroupCol(d)
}

onMounted(async () => {
  if (active.value) groupCol.value = defaultGroupCol(active.value)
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

const parsedGenes = computed(() =>
  Array.from(new Set(genesInput.value.split(/[\s,;]+/).map(g => g.trim()).filter(Boolean))).slice(0, 24),
)

async function plot() {
  if (!active.value || !parsedGenes.value.length) return
  loading.value = true
  error.value = null
  try {
    response.value = await getGeneExpression({
      counts_filename: active.value.countsFilename,
      gene_col: active.value.geneCol,
      sample_info_filename: active.value.sampleInfoFilename,
      sample_id_col: active.value.sampleIdCol,
      group_col: groupCol.value,
      genes: parsedGenes.value,
    })
  } catch (e: any) {
    error.value = e?.response?.data?.detail || e?.message || 'Failed to load gene expression'
    response.value = null
  } finally {
    loading.value = false
  }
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
        <div class="flex-1 min-w-[260px]">
          <label class="block text-xs text-slate-600 mb-1">Genes <span class="text-slate-400">(comma/space separated, up to 24)</span></label>
          <input
            v-model="genesInput"
            type="text"
            placeholder="e.g. Fn1, Col1a1, Acta2, Tagln"
            class="input w-full"
            @keyup.enter="plot"
          />
        </div>
        <div>
          <label class="block text-xs text-slate-600 mb-1">Group by</label>
          <select v-model="groupCol" class="input" @change="response && plot()">
            <option v-for="c in groupOptions" :key="c" :value="c">{{ c }}</option>
          </select>
        </div>
        <button class="btn btn-primary px-5 py-2 text-sm font-semibold" :disabled="!parsedGenes.length || loading" @click="plot">
          {{ loading ? 'Loading…' : 'Plot' }}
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
    <div v-if="response?.series.length" class="grid grid-cols-1 xl:grid-cols-2 gap-4 mt-6">
      <GeneExpressionPlot
        v-for="s in response.series"
        :key="s.gene"
        :gene="s.gene"
        :points="s.points"
        :groups="response.groups"
      />
    </div>
  </div>
</template>
