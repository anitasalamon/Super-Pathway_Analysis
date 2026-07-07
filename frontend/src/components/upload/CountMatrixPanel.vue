<script setup lang="ts">
import { ref, computed, reactive } from 'vue'
import { RouterLink } from 'vue-router'
import { useAnalysisStore } from '@/stores/analysis'
import { uploadFile, getJobStatus, getJobResults } from '@/api/analysis'
import { previewCounts, runCounts } from '@/api/counts'

const store = useAnalysisStore()

type Phase = 'idle' | 'uploading' | 'ready' | 'running' | 'done' | 'error'
type Assign = 'case' | 'control' | 'none'

const species = ref(store.defaultSpecies)
const reactomeVer = ref(store.defaultReactomeVer)
const padjThresh = ref(store.defaultPadjThresh)
const groupName = ref('')

const phase = ref<Phase>('idle')
const error = ref<string | null>(null)
const progress = ref(0)
const filename = ref('')

const progressLabel = computed(() => {
  if (progress.value < 40) return 'Reading matrix…'
  if (progress.value < 85) return 'Running DESeq2…'
  return 'Computing enrichment…'
})
const nGenes = ref(0)
const idType = ref<'symbol' | 'entrez' | 'ensembl'>('symbol')
const geneCol = ref('')
const geneColCandidates = ref<string[]>([])
const annotationColumns = ref<string[]>([])
const samples = ref<string[]>([])
const assignment = reactive<Record<string, Assign>>({})
const filterText = ref('')

const idTypeLabel = computed(() => ({
  symbol: 'gene symbols',
  entrez: 'Entrez GeneIDs (mapped to symbols)',
  ensembl: 'Ensembl IDs (mapped to symbols)',
}[idType.value]))

const caseSamples = computed(() => samples.value.filter(s => assignment[s] === 'case'))
const controlSamples = computed(() => samples.value.filter(s => assignment[s] === 'control'))
const canRun = computed(() => caseSamples.value.length >= 2 && controlSamples.value.length >= 2)

const visibleSamples = computed(() => {
  const q = filterText.value.trim().toLowerCase()
  return q ? samples.value.filter(s => s.toLowerCase().includes(q)) : samples.value
})

async function onFileSelected(e: Event) {
  const input = e.target as HTMLInputElement
  const file = input.files?.[0]
  if (!file) return
  phase.value = 'uploading'
  error.value = null
  samples.value = []
  for (const k of Object.keys(assignment)) delete assignment[k]

  try {
    await uploadFile(file)
    filename.value = file.name
    if (!groupName.value) groupName.value = file.name.replace(/\.[^.]+$/, '')
    applyPreview(await previewCounts(file.name))
    phase.value = 'ready'
  } catch (err: any) {
    error.value = err?.response?.data?.detail || err?.message || 'Failed to read count matrix'
    phase.value = 'error'
  } finally {
    input.value = ''
  }
}

function applyPreview(info: {
  gene_col: string
  gene_col_candidates: string[]
  sample_columns: string[]
  annotation_columns: string[]
  n_genes: number
  id_type: 'symbol' | 'entrez' | 'ensembl'
}) {
  geneCol.value = info.gene_col
  geneColCandidates.value = info.gene_col_candidates
  samples.value = info.sample_columns
  annotationColumns.value = info.annotation_columns
  nGenes.value = info.n_genes
  idType.value = info.id_type
  for (const k of Object.keys(assignment)) delete assignment[k]
  for (const s of info.sample_columns) assignment[s] = 'none'
}

// Re-classify columns when the user changes which column holds the gene ids.
async function onGeneColChange() {
  error.value = null
  try {
    applyPreview(await previewCounts(filename.value, geneCol.value))
  } catch (err: any) {
    error.value = err?.response?.data?.detail || err?.message || 'Failed to re-read matrix'
  }
}

function setAssign(sample: string, group: Assign) {
  assignment[sample] = assignment[sample] === group ? 'none' : group
}

function assignVisible(group: Assign) {
  for (const s of visibleSamples.value) assignment[s] = group
}

function swapGroups() {
  for (const s of samples.value) {
    if (assignment[s] === 'case') assignment[s] = 'control'
    else if (assignment[s] === 'control') assignment[s] = 'case'
  }
}

function clearAssignments() {
  for (const s of samples.value) assignment[s] = 'none'
}

async function onRun() {
  if (!canRun.value) return
  const name = groupName.value.trim() || filename.value
  phase.value = 'running'
  progress.value = 5
  error.value = null
  store.addLogEntry('processing', `Running count-matrix analysis: ${filename.value} (${species.value}, ${reactomeVer.value}, padj < ${padjThresh.value})`)

  try {
    const job = await runCounts({
      filename: filename.value,
      gene_col: geneCol.value,
      species: species.value,
      reactome_ver: reactomeVer.value,
      padj_thresh: padjThresh.value,
      group_name: name,
      case_samples: caseSamples.value,
      control_samples: controlSamples.value,
    })

    while (true) {
      await new Promise(r => setTimeout(r, 2000))
      const status = await getJobStatus(job.id)
      progress.value = Math.max(progress.value, status.progress_pct)
      if (status.status === 'complete') {
        const full = await getJobResults(job.id)
        if (full.results) {
          store.registerResult(name, full.results, `${filename.value} (counts)`)
          store.selectedGroup = name
        }
        phase.value = 'done'
        break
      }
      if (status.status === 'error') {
        throw new Error(status.error || 'Count-matrix analysis failed')
      }
    }
  } catch (err: any) {
    error.value = err?.response?.data?.detail || err?.message || 'Count-matrix analysis failed'
    store.addLogEntry('error', `Error analyzing ${filename.value}: ${error.value}`)
    phase.value = 'error'
  }
}

function reset() {
  phase.value = 'idle'
  error.value = null
  samples.value = []
  filename.value = ''
  groupName.value = ''
}
</script>

<template>
  <div class="card p-5 space-y-4">
    <!-- Header -->
    <div class="space-y-0.5">
      <h2 class="flex items-center gap-2 text-sm font-semibold text-slate-800">
        <svg class="w-4 h-4 text-indigo-500" fill="none" viewBox="0 0 24 24" stroke="currentColor" stroke-width="1.5">
          <path stroke-linecap="round" stroke-linejoin="round" d="M3.75 3v11.25A2.25 2.25 0 006 16.5h2.25M3.75 3h-1.5m1.5 0h16.5m0 0h1.5m-1.5 0v11.25A2.25 2.25 0 0118.75 16.5H16.5m-2.25 0h-6m6 0l2.25 4.5m-8.25-4.5L6 21m0-4.5h4.5" />
        </svg>
        Upload a count matrix
      </h2>
      <p class="text-[11px] text-slate-400">
        For private or non-GEO data. Upload a raw counts table (genes × samples: first column gene id,
        remaining columns per-sample counts), assign two groups, and run DESeq2 → Super-Pathway.
      </p>
    </div>

    <!-- File picker -->
    <div v-if="phase === 'idle' || phase === 'uploading' || phase === 'error'">
      <label class="btn btn-primary px-4 py-2 text-sm cursor-pointer inline-flex items-center gap-2">
        <input type="file" accept=".csv,.tsv,.txt,.xlsx,.xls" class="hidden" @change="onFileSelected" />
        {{ phase === 'uploading' ? 'Reading…' : 'Choose count matrix' }}
      </label>
    </div>

    <!-- Error -->
    <div v-if="error" class="rounded-md bg-rose-50 border border-rose-200 px-3 py-2 text-xs text-rose-700">
      {{ error }}
    </div>

    <!-- Group assignment -->
    <template v-if="phase === 'ready' || phase === 'running'">
      <div class="text-[11px] text-slate-500">
        <span class="font-medium text-slate-700">{{ filename }}</span>
        — {{ nGenes.toLocaleString() }} genes, {{ samples.length }} sample columns
      </div>

      <!-- Gene-id column selector -->
      <div class="flex flex-wrap items-center gap-2">
        <label class="text-xs text-slate-600">Gene-id column</label>
        <select v-model="geneCol" class="input py-1 text-xs" :disabled="phase === 'running'" @change="onGeneColChange">
          <option v-for="c in geneColCandidates" :key="c" :value="c">{{ c }}</option>
        </select>
        <span class="text-[11px] text-slate-400">ids look like {{ idTypeLabel }}</span>
        <span v-if="annotationColumns.length" class="text-[11px] text-slate-400">
          · ignoring non-count column{{ annotationColumns.length > 1 ? 's' : '' }}:
          {{ annotationColumns.join(', ') }}
        </span>
      </div>

      <!-- Run settings -->
      <div class="grid grid-cols-4 gap-3">
        <div class="col-span-2">
          <label class="block text-xs text-slate-600 mb-1">Group name</label>
          <input v-model="groupName" type="text" class="input w-full" :disabled="phase === 'running'" />
        </div>
        <div>
          <label class="block text-xs text-slate-600 mb-1">Species</label>
          <select v-model="species" class="input w-full" :disabled="phase === 'running'">
            <option value="human">Human</option>
            <option value="mouse">Mouse</option>
          </select>
        </div>
        <div>
          <label class="block text-xs text-slate-600 mb-1">Reactome</label>
          <select v-model="reactomeVer" class="input w-full" :disabled="phase === 'running'">
            <option value="V95">V95</option>
            <option value="V94">V94</option>
            <option value="V93">V93</option>
            <option value="V92">V92</option>
            <option value="V91">V91</option>
          </select>
        </div>
      </div>

      <!-- Assign controls -->
      <div class="rounded-md bg-slate-50 border border-slate-200 px-3 py-2.5 flex items-center gap-2">
        <input v-model="filterText" type="text" placeholder="Filter samples…" class="input py-1 text-xs flex-1" :disabled="phase === 'running'" />
        <span class="text-[11px] text-slate-500">Assign shown:</span>
        <button class="px-2 py-0.5 text-[11px] rounded text-rose-600 hover:bg-rose-50 border border-rose-200" :disabled="phase === 'running'" @click="assignVisible('case')">Case</button>
        <button class="px-2 py-0.5 text-[11px] rounded text-indigo-600 hover:bg-indigo-50 border border-indigo-200" :disabled="phase === 'running'" @click="assignVisible('control')">Ctrl</button>
        <button class="text-[11px] text-slate-500 hover:text-slate-700 underline" :disabled="phase === 'running'" @click="swapGroups">Swap</button>
        <button class="text-[11px] text-slate-500 hover:text-slate-700 underline" :disabled="phase === 'running'" @click="clearAssignments">Clear</button>
      </div>

      <!-- Sample list -->
      <div class="border border-slate-200 rounded-md overflow-hidden">
        <div class="max-h-72 overflow-y-auto divide-y divide-slate-100">
          <div v-for="s in visibleSamples" :key="s" class="flex items-center gap-2 px-2 py-1 hover:bg-slate-50">
            <div class="inline-flex rounded overflow-hidden border border-slate-200">
              <button
                class="px-1.5 py-0.5 text-[11px]"
                :class="assignment[s] === 'case' ? 'bg-rose-600 text-white' : 'text-rose-600 hover:bg-rose-50'"
                :disabled="phase === 'running'"
                @click="setAssign(s, 'case')"
              >Case</button>
              <button
                class="px-1.5 py-0.5 text-[11px] border-l border-slate-200"
                :class="assignment[s] === 'control' ? 'bg-indigo-500 text-white' : 'text-indigo-600 hover:bg-indigo-50'"
                :disabled="phase === 'running'"
                @click="setAssign(s, 'control')"
              >Ctrl</button>
            </div>
            <span class="text-[11px] font-mono text-slate-600 truncate">{{ s }}</span>
          </div>
        </div>
      </div>

      <!-- Progress bar (during the run) -->
      <div v-if="phase === 'running'" class="space-y-1">
        <div class="flex items-center justify-between text-[11px] text-slate-500">
          <span>{{ progressLabel }}</span>
          <span>{{ progress }}%</span>
        </div>
        <div class="h-1.5 rounded-full bg-slate-100 overflow-hidden">
          <div class="h-full bg-indigo-500 transition-all duration-500" :style="{ width: progress + '%' }" />
        </div>
      </div>

      <!-- Counts + run -->
      <div class="flex items-center justify-between">
        <div class="text-xs text-slate-500">
          <span class="text-rose-600 font-medium">{{ caseSamples.length }} case</span>
          ·
          <span class="text-indigo-600 font-medium">{{ controlSamples.length }} control</span>
          <span v-if="!canRun" class="text-slate-400"> — need ≥2 per group</span>
        </div>
        <button
          class="btn btn-success px-5 py-2 text-sm font-semibold"
          :disabled="!canRun || phase === 'running'"
          @click="onRun"
        >
          <span v-if="phase === 'running'">Running…</span>
          <span v-else>Run analysis</span>
        </button>
      </div>
    </template>

    <!-- Done -->
    <div v-if="phase === 'done'" class="rounded-md bg-emerald-50 border border-emerald-200 px-3 py-3 text-xs text-emerald-800 space-y-2">
      <p class="font-medium">Analysis complete — loaded as group “{{ groupName || filename }}”.</p>
      <div class="flex flex-wrap gap-2">
        <RouterLink :to="{ name: 'pathway-change' }" class="btn btn-primary px-3 py-1.5 text-xs">Pathway Change</RouterLink>
        <RouterLink :to="{ name: 'super-pathways' }" class="btn btn-ghost px-3 py-1.5 text-xs">Super-Pathways</RouterLink>
        <button class="text-emerald-700 underline px-2" @click="reset">Upload another matrix</button>
      </div>
    </div>
  </div>
</template>
