<script setup lang="ts">
import { ref, computed, reactive } from 'vue'
import { RouterLink } from 'vue-router'
import { useAnalysisStore } from '@/stores/analysis'
import { fetchGeoSeries, runGeoAnalysis } from '@/api/geo'
import { getJobStatus, getJobResults } from '@/api/analysis'
import type { GeoSample } from '@/types'

const store = useAnalysisStore()

type Phase = 'idle' | 'fetching' | 'ready' | 'running' | 'done' | 'error'
type Assign = 'case' | 'control' | 'none'

const accession = ref('')
const species = ref(store.defaultSpecies)
const reactomeVer = ref(store.defaultReactomeVer)
const padjThresh = ref(store.defaultPadjThresh)
const groupName = ref('')

const phase = ref<Phase>('idle')
const error = ref<string | null>(null)
const progress = ref(0)
const countsAvailable = ref(false)

const progressLabel = computed(() => {
  if (progress.value < 35) return 'Fetching data…'
  if (progress.value < 80) return 'Running DESeq2…'
  return 'Computing enrichment…'
})
const samples = ref<GeoSample[]>([])
const characteristicKeys = ref<string[]>([])
const assignment = reactive<Record<string, Assign>>({})

// Quick-assign helper state
const quickKey = ref<string>('')
// Covariates to adjust for in the DESeq2 design (~cov + condition).
const covariates = ref<string[]>([])

function toggleCovariate(key: string) {
  const i = covariates.value.indexOf(key)
  if (i === -1) covariates.value.push(key)
  else covariates.value.splice(i, 1)
}

const caseSamples = computed(() =>
  samples.value.filter(s => assignment[s.gsm] === 'case').map(s => s.gsm),
)
const controlSamples = computed(() =>
  samples.value.filter(s => assignment[s.gsm] === 'control').map(s => s.gsm),
)
const canRun = computed(
  () =>
    countsAvailable.value &&
    caseSamples.value.length >= 2 &&
    controlSamples.value.length >= 2,
)

const distinctValues = computed<string[]>(() => {
  if (!quickKey.value) return []
  const seen = new Set<string>()
  for (const s of samples.value) {
    const v = s.characteristics[quickKey.value]
    if (v) seen.add(v)
  }
  return Array.from(seen).sort()
})

function countFor(value: string): number {
  return samples.value.filter(s => s.characteristics[quickKey.value] === value).length
}

async function onFetch() {
  const acc = accession.value.trim().toUpperCase()
  if (!acc) return
  phase.value = 'fetching'
  error.value = null
  samples.value = []
  characteristicKeys.value = []
  for (const k of Object.keys(assignment)) delete assignment[k]

  try {
    const res = await fetchGeoSeries(acc, species.value)
    accession.value = res.accession
    countsAvailable.value = res.counts_available
    samples.value = res.samples
    characteristicKeys.value = res.characteristic_keys
    for (const s of res.samples) assignment[s.gsm] = 'none'
    quickKey.value = res.characteristic_keys[0] ?? ''
    covariates.value = []
    if (!groupName.value) groupName.value = res.accession
    phase.value = 'ready'
  } catch (e: any) {
    error.value = e?.response?.data?.detail || e?.message || 'Failed to fetch GEO series'
    phase.value = 'error'
  }
}

function setAssign(gsm: string, group: Assign) {
  assignment[gsm] = assignment[gsm] === group ? 'none' : group
}

function quickAssign(value: string, group: Assign) {
  for (const s of samples.value) {
    if (s.characteristics[quickKey.value] === value) assignment[s.gsm] = group
  }
}

function clearAssignments() {
  for (const s of samples.value) assignment[s.gsm] = 'none'
}

function swapGroups() {
  for (const s of samples.value) {
    if (assignment[s.gsm] === 'case') assignment[s.gsm] = 'control'
    else if (assignment[s.gsm] === 'control') assignment[s.gsm] = 'case'
  }
}

async function onRun() {
  if (!canRun.value) return
  const name = groupName.value.trim() || accession.value
  phase.value = 'running'
  progress.value = 5
  error.value = null
  store.addLogEntry('processing', `Running GEO analysis: ${accession.value} (${species.value}, ${reactomeVer.value}, padj < ${padjThresh.value})`)

  try {
    const job = await runGeoAnalysis({
      accession: accession.value,
      species: species.value,
      reactome_ver: reactomeVer.value,
      padj_thresh: padjThresh.value,
      group_name: name,
      case_samples: caseSamples.value,
      control_samples: controlSamples.value,
      covariates: covariates.value,
    })

    // Poll until the background job finishes (DESeq2 fit can take 30–90s).
    while (true) {
      await new Promise(r => setTimeout(r, 2000))
      const status = await getJobStatus(job.id)
      progress.value = Math.max(progress.value, status.progress_pct)
      if (status.status === 'complete') {
        const full = await getJobResults(job.id)
        if (full.results) {
          store.registerResult(name, full.results, `${accession.value} (GEO)`)
          store.selectedGroup = name
        }
        phase.value = 'done'
        break
      }
      if (status.status === 'error') {
        throw new Error(status.error || 'GEO analysis failed')
      }
    }
  } catch (e: any) {
    error.value = e?.response?.data?.detail || e?.message || 'GEO analysis failed'
    store.addLogEntry('error', `Error analyzing ${accession.value}: ${error.value}`)
    phase.value = 'error'
  }
}

function reset() {
  phase.value = 'idle'
  error.value = null
  samples.value = []
  accession.value = ''
  groupName.value = ''
}
</script>

<template>
  <div class="card p-5 space-y-4">
    <!-- Header -->
    <div class="space-y-0.5">
      <h2 class="flex items-center gap-2 text-sm font-semibold text-slate-800">
        <svg class="w-4 h-4 text-indigo-500" fill="none" viewBox="0 0 24 24" stroke="currentColor" stroke-width="1.5">
          <path stroke-linecap="round" stroke-linejoin="round" d="M3 16.5v2.25A2.25 2.25 0 005.25 21h13.5A2.25 2.25 0 0021 18.75V16.5M16.5 12L12 16.5m0 0L7.5 12m4.5 4.5V3" />
        </svg>
        Import from GEO
      </h2>
      <p class="text-[11px] text-slate-400">
        Pull a public RNA-seq series, define two sample groups, and run DESeq2 → Super-Pathway. Uses
        NCBI's uniformly-recomputed counts (available for many human series).
      </p>
    </div>

    <!-- Accession lookup -->
    <div class="flex items-end gap-2">
      <div class="flex-1">
        <label class="block text-xs text-slate-600 mb-1">GEO series accession</label>
        <input
          v-model="accession"
          type="text"
          placeholder="e.g. GSE164471"
          class="input w-full"
          :disabled="phase === 'running'"
          @keyup.enter="onFetch"
        />
      </div>
      <div>
        <label class="block text-xs text-slate-600 mb-1">Species</label>
        <select v-model="species" class="input" :disabled="phase === 'running'">
          <option value="human">Human</option>
          <option value="mouse">Mouse</option>
        </select>
      </div>
      <button
        class="btn btn-primary px-4 py-2 text-sm"
        :disabled="!accession.trim() || phase === 'fetching' || phase === 'running'"
        @click="onFetch"
      >
        {{ phase === 'fetching' ? 'Fetching…' : 'Fetch' }}
      </button>
    </div>

    <!-- Error -->
    <div v-if="error" class="rounded-md bg-rose-50 border border-rose-200 px-3 py-2 text-xs text-rose-700">
      {{ error }}
    </div>

    <!-- Counts-unavailable warning -->
    <div
      v-if="(phase === 'ready') && !countsAvailable"
      class="rounded-md bg-amber-50 border border-amber-200 px-3 py-2 text-xs text-amber-800"
    >
      NCBI has no uniformly-recomputed count matrix for <strong>{{ accession }}</strong> ({{ species }}).
      This series can't be imported automatically yet — you can still run it by uploading a DE table on the left.
    </div>

    <!-- Group assignment -->
    <template v-if="(phase === 'ready' || phase === 'running') && countsAvailable">
      <!-- Run settings -->
      <div class="grid grid-cols-3 gap-3">
        <div>
          <label class="block text-xs text-slate-600 mb-1">Group name</label>
          <input v-model="groupName" type="text" class="input w-full" :disabled="phase === 'running'" />
        </div>
        <div>
          <label class="block text-xs text-slate-600 mb-1">Reactome version</label>
          <select v-model="reactomeVer" class="input w-full" :disabled="phase === 'running'">
            <option value="V95">V95</option>
            <option value="V94">V94</option>
            <option value="V93">V93</option>
            <option value="V92">V92</option>
            <option value="V91">V91</option>
          </select>
        </div>
        <div>
          <label class="block text-xs text-slate-600 mb-1">padj &lt;</label>
          <input v-model.number="padjThresh" type="number" step="0.01" min="0.001" max="1" class="input w-full" :disabled="phase === 'running'" />
        </div>
      </div>

      <!-- Quick assign -->
      <div class="rounded-md bg-slate-50 border border-slate-200 px-3 py-2.5 space-y-2">
        <div class="flex items-center gap-2">
          <span class="text-xs font-medium text-slate-600">Quick-assign by</span>
          <select v-model="quickKey" class="input py-1 text-xs" :disabled="phase === 'running'">
            <option v-for="k in characteristicKeys" :key="k" :value="k">{{ k }}</option>
          </select>
          <div class="flex-1" />
          <button class="text-xs text-slate-500 hover:text-slate-700 underline" :disabled="phase === 'running'" @click="swapGroups">Swap</button>
          <button class="text-xs text-slate-500 hover:text-slate-700 underline" :disabled="phase === 'running'" @click="clearAssignments">Clear</button>
        </div>
        <div v-if="quickKey" class="flex flex-wrap gap-1.5">
          <div
            v-for="v in distinctValues"
            :key="v"
            class="inline-flex items-center gap-1 rounded border border-slate-200 bg-white pl-2 text-[11px]"
          >
            <span class="text-slate-600">{{ v }} <span class="text-slate-400">({{ countFor(v) }})</span></span>
            <button class="px-1.5 py-0.5 text-rose-600 hover:bg-rose-50" title="Assign to Case" :disabled="phase === 'running'" @click="quickAssign(v, 'case')">Case</button>
            <button class="px-1.5 py-0.5 text-indigo-600 hover:bg-indigo-50 rounded-r" title="Assign to Control" :disabled="phase === 'running'" @click="quickAssign(v, 'control')">Ctrl</button>
          </div>
        </div>
      </div>

      <!-- Covariates -->
      <div v-if="characteristicKeys.length" class="rounded-md bg-slate-50 border border-slate-200 px-3 py-2.5 space-y-1.5">
        <div class="flex items-center gap-1.5">
          <span class="text-xs font-medium text-slate-600">Adjust for (covariates)</span>
          <span class="text-[11px] text-slate-400">— design: ~{{ [...covariates, 'condition'].join(' + ') }}</span>
        </div>
        <div class="flex flex-wrap gap-1.5">
          <button
            v-for="k in characteristicKeys"
            :key="k"
            class="px-2 py-0.5 text-[11px] rounded border transition-colors"
            :class="covariates.includes(k)
              ? 'bg-slate-700 text-white border-slate-700'
              : 'bg-white text-slate-600 border-slate-200 hover:border-slate-400'"
            :disabled="phase === 'running'"
            @click="toggleCovariate(k)"
          >{{ k }}</button>
        </div>
        <p class="text-[11px] text-slate-400">
          Adjusts DESeq2 for these variables (e.g. batch, sex). A covariate confounded with your
          case/control split will be rejected at run time.
        </p>
      </div>

      <!-- Sample table -->
      <div class="border border-slate-200 rounded-md overflow-hidden">
        <div class="max-h-72 overflow-y-auto">
          <table class="w-full text-[11px]">
            <thead class="bg-slate-100 text-slate-500 sticky top-0">
              <tr>
                <th class="px-2 py-1.5 text-left font-medium w-28">Group</th>
                <th class="px-2 py-1.5 text-left font-medium">Sample</th>
                <th v-for="k in characteristicKeys" :key="k" class="px-2 py-1.5 text-left font-medium">{{ k }}</th>
              </tr>
            </thead>
            <tbody class="divide-y divide-slate-100">
              <tr v-for="s in samples" :key="s.gsm" class="hover:bg-slate-50">
                <td class="px-2 py-1">
                  <div class="inline-flex rounded overflow-hidden border border-slate-200">
                    <button
                      class="px-1.5 py-0.5"
                      :class="assignment[s.gsm] === 'case' ? 'bg-rose-600 text-white' : 'text-rose-600 hover:bg-rose-50'"
                      :disabled="phase === 'running'"
                      @click="setAssign(s.gsm, 'case')"
                    >Case</button>
                    <button
                      class="px-1.5 py-0.5 border-l border-slate-200"
                      :class="assignment[s.gsm] === 'control' ? 'bg-indigo-500 text-white' : 'text-indigo-600 hover:bg-indigo-50'"
                      :disabled="phase === 'running'"
                      @click="setAssign(s.gsm, 'control')"
                    >Ctrl</button>
                  </div>
                </td>
                <td class="px-2 py-1">
                  <div class="font-mono text-slate-500">{{ s.gsm }}</div>
                  <div class="text-slate-700 truncate max-w-[220px]" :title="s.title">{{ s.title }}</div>
                </td>
                <td v-for="k in characteristicKeys" :key="k" class="px-2 py-1 text-slate-600">{{ s.characteristics[k] || '—' }}</td>
              </tr>
            </tbody>
          </table>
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
      <p class="font-medium">
        Analysis complete — loaded as group “{{ groupName || accession }}”.
      </p>
      <div class="flex flex-wrap gap-2">
        <RouterLink :to="{ name: 'pathway-change' }" class="btn btn-primary px-3 py-1.5 text-xs">Pathway Change</RouterLink>
        <RouterLink :to="{ name: 'super-pathways' }" class="btn btn-ghost px-3 py-1.5 text-xs">Super-Pathways</RouterLink>
        <button class="text-emerald-700 underline px-2" @click="reset">Import another series</button>
      </div>
    </div>
  </div>
</template>
