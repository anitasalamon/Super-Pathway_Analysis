<script setup lang="ts">
import { ref, computed, watch } from 'vue'

/**
 * Multi-variable DE group builder for a sample-info table.
 * Model: (1) restrict the sample pool by filtering on any columns, (2) split the
 * pool into Case vs Control by the values of one "contrast" column, (3) pick
 * remaining columns as covariates. Emits the resolved sample lists + covariates.
 */
const props = defineProps<{
  columns: string[]
  values: Record<string, string[]>
  rows: Record<string, string>[]
  disabled?: boolean
}>()

const emit = defineEmits<{
  (e: 'change', payload: { caseSamples: string[]; controlSamples: string[]; covariates: string[]; label: string }): void
}>()

// Pool filters: column -> set of allowed values (empty = no restriction).
const filters = ref<Record<string, string[]>>({})
const contrastCol = ref<string>(props.columns[0] ?? '')
// contrast value -> 'case' | 'control' | 'none'
const valueAssign = ref<Record<string, 'case' | 'control' | 'none'>>({})
const covariates = ref<string[]>([])

function toggleFilter(col: string, val: string) {
  const cur = filters.value[col] ?? []
  filters.value[col] = cur.includes(val) ? cur.filter(v => v !== val) : [...cur, val]
}

function isFiltered(col: string, val: string): boolean {
  return (filters.value[col] ?? []).includes(val)
}

// A row is in the pool if, for every filtered column, its value is selected.
const pool = computed(() =>
  props.rows.filter(r =>
    Object.entries(filters.value).every(([col, vals]) => vals.length === 0 || vals.includes(r[col])),
  ),
)

// Distinct contrast values present in the current pool.
const contrastValues = computed(() => {
  if (!contrastCol.value) return []
  const seen = new Set<string>()
  for (const r of pool.value) seen.add(r[contrastCol.value])
  return Array.from(seen).sort()
})

function cycleValue(val: string) {
  const cur = valueAssign.value[val] ?? 'none'
  valueAssign.value[val] = cur === 'none' ? 'case' : cur === 'case' ? 'control' : 'none'
}

function toggleCovariate(col: string) {
  const i = covariates.value.indexOf(col)
  if (i === -1) covariates.value.push(col)
  else covariates.value.splice(i, 1)
}

const caseSamples = computed(() =>
  pool.value
    .filter(r => valueAssign.value[r[contrastCol.value]] === 'case')
    .map(r => r.sample_id),
)
const controlSamples = computed(() =>
  pool.value
    .filter(r => valueAssign.value[r[contrastCol.value]] === 'control')
    .map(r => r.sample_id),
)

// Covariates can't include the contrast column (that's the condition itself).
const covariateOptions = computed(() => props.columns.filter(c => c !== contrastCol.value))

// A human-readable contrast label, e.g. "PDGF_50+TGF_50 vs vehicle" — used as the
// default analysis name so two contrasts from one dataset don't collide.
const contrastLabel = computed(() => {
  const caseVals = contrastValues.value.filter(v => valueAssign.value[v] === 'case')
  const ctrlVals = contrastValues.value.filter(v => valueAssign.value[v] === 'control')
  if (!caseVals.length || !ctrlVals.length) return ''
  return `${caseVals.join('+')} vs ${ctrlVals.join('+')}`
})

// Reset value assignments when the contrast column changes.
watch(contrastCol, () => {
  valueAssign.value = {}
  covariates.value = covariates.value.filter(c => c !== contrastCol.value)
})

watch([caseSamples, controlSamples, covariates, contrastLabel], () => {
  emit('change', {
    caseSamples: caseSamples.value,
    controlSamples: controlSamples.value,
    covariates: [...covariates.value],
    label: contrastLabel.value,
  })
}, { deep: true, immediate: true })
</script>

<template>
  <div class="space-y-3">
    <!-- 1. Restrict pool -->
    <div class="rounded-md bg-slate-50 border border-slate-200 px-3 py-2.5 space-y-2">
      <p class="text-xs font-medium text-slate-600">1. Restrict samples <span class="font-normal text-slate-400">(optional — click values to keep; none selected = keep all)</span></p>
      <div v-for="col in columns" :key="col" class="flex flex-wrap items-center gap-1.5">
        <span class="text-[11px] text-slate-500 w-20 shrink-0">{{ col }}</span>
        <button
          v-for="val in values[col]"
          :key="val"
          class="px-1.5 py-0.5 text-[11px] rounded border transition-colors"
          :class="isFiltered(col, val)
            ? 'bg-slate-600 text-white border-slate-600'
            : 'bg-white text-slate-600 border-slate-200 hover:border-slate-400'"
          :disabled="disabled"
          @click="toggleFilter(col, val)"
        >{{ val }}</button>
      </div>
    </div>

    <!-- 2. Contrast -->
    <div class="rounded-md bg-slate-50 border border-slate-200 px-3 py-2.5 space-y-2">
      <div class="flex items-center gap-2">
        <span class="text-xs font-medium text-slate-600">2. Compare by</span>
        <select v-model="contrastCol" class="input py-1 text-xs" :disabled="disabled">
          <option v-for="c in columns" :key="c" :value="c">{{ c }}</option>
        </select>
        <span class="text-[11px] text-slate-400">— click a value to cycle Case → Ctrl → off</span>
      </div>
      <div class="flex flex-wrap gap-1.5">
        <button
          v-for="val in contrastValues"
          :key="val"
          class="px-2 py-0.5 text-[11px] rounded border transition-colors"
          :class="valueAssign[val] === 'case' ? 'bg-rose-600 text-white border-rose-600'
            : valueAssign[val] === 'control' ? 'bg-indigo-500 text-white border-indigo-500'
            : 'bg-white text-slate-600 border-slate-200 hover:border-slate-400'"
          :disabled="disabled"
          @click="cycleValue(val)"
        >
          {{ val }}
          <span v-if="valueAssign[val] === 'case'"> · Case</span>
          <span v-else-if="valueAssign[val] === 'control'"> · Ctrl</span>
        </button>
      </div>
    </div>

    <!-- 3. Covariates -->
    <div v-if="covariateOptions.length" class="rounded-md bg-slate-50 border border-slate-200 px-3 py-2.5 space-y-1.5">
      <div class="flex items-center gap-1.5">
        <span class="text-xs font-medium text-slate-600">3. Adjust for (covariates)</span>
        <span class="text-[11px] text-slate-400">— design: ~{{ [...covariates, 'condition'].join(' + ') }}</span>
      </div>
      <div class="flex flex-wrap gap-1.5">
        <button
          v-for="col in covariateOptions"
          :key="col"
          class="px-2 py-0.5 text-[11px] rounded border transition-colors"
          :class="covariates.includes(col)
            ? 'bg-slate-700 text-white border-slate-700'
            : 'bg-white text-slate-600 border-slate-200 hover:border-slate-400'"
          :disabled="disabled"
          @click="toggleCovariate(col)"
        >{{ col }}</button>
      </div>
    </div>

    <!-- Resolved counts -->
    <div class="text-xs text-slate-500">
      <span class="text-rose-600 font-medium">{{ caseSamples.length }} case</span>
      ·
      <span class="text-indigo-600 font-medium">{{ controlSamples.length }} control</span>
      <span class="text-slate-400"> (of {{ pool.length }} in pool)</span>
    </div>
  </div>
</template>
