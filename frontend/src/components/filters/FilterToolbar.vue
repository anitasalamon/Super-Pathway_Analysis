<script setup lang="ts">
import { useAnalysisStore } from '@/stores/analysis'
import { useAnalysisFilters } from '@/composables/useAnalysisFilters'

const store = useAnalysisStore()
const { qcData, enrichedData, prioritizedData, filteredData, superPathways } = useAnalysisFilters()
</script>

<template>
  <div class="card p-4 flex flex-wrap items-center gap-4">
    <!-- Group selector -->
    <div v-if="store.groups.length > 1" class="flex flex-col gap-1">
      <label class="text-[10px] font-semibold text-slate-400 uppercase tracking-wider">Group</label>
      <select
        class="input w-auto min-w-[180px]"
        :value="store.selectedGroup || store.groups[0]"
        @change="store.selectedGroup = ($event.target as HTMLSelectElement).value"
      >
        <option v-for="g in store.groups" :key="g" :value="g">{{ g }}</option>
      </select>
    </div>

    <!-- Separator -->
    <div v-if="store.groups.length > 1" class="w-px h-7 bg-slate-200" />

    <!-- Prioritization slider -->
    <div class="flex flex-col gap-1">
      <label class="text-[10px] font-semibold text-slate-400 uppercase tracking-wider">Prioritization</label>
      <div class="flex items-center gap-2">
        <input
          type="range"
          class="w-[140px] accent-indigo-500"
          :value="store.percentile"
          min="0"
          max="95"
          step="5"
          @input="store.percentile = parseInt(($event.target as HTMLInputElement).value)"
        />
        <span class="text-xs font-medium text-slate-600 w-12">{{ store.percentile }}th %ile</span>
      </div>
    </div>

    <!-- Separator -->
    <div class="w-px h-7 bg-slate-200" />

    <!-- Live stage counts badge -->
    <div class="flex items-center gap-2.5 px-3.5 py-2 bg-slate-50 border border-slate-200 rounded-lg">
      <!-- QC-passing -->
      <div class="flex items-center gap-1">
        <span class="text-sm font-bold text-slate-700">{{ qcData.length.toLocaleString() }}</span>
        <span class="text-[11px] text-slate-400">QC-passing</span>
      </div>
      <div class="w-px h-4 bg-slate-200" />
      <!-- Enriched -->
      <div class="flex items-center gap-1">
        <span class="text-sm font-bold text-blue-600">{{ enrichedData.length.toLocaleString() }}</span>
        <span class="text-[11px] text-slate-400">enriched</span>
      </div>
      <div class="w-px h-4 bg-slate-200" />
      <!-- Prioritized -->
      <div class="flex items-center gap-1">
        <span class="text-sm font-bold text-emerald-600">{{ prioritizedData.length.toLocaleString() }}</span>
        <span class="text-[11px] text-slate-400">prioritized</span>
      </div>
    </div>

    <div class="flex-1" />

    <!-- AGR threshold -->
    <div class="flex items-center gap-2">
      <label class="text-xs font-medium text-slate-600">AGR &ge;</label>
      <input
        type="number"
        class="input w-20"
        :value="store.agrThreshold"
        step="0.05"
        min="0"
        max="2"
        @change="store.agrThreshold = parseFloat(($event.target as HTMLInputElement).value)"
      />
    </div>

    <!-- AFC threshold -->
    <div class="flex items-center gap-2">
      <label class="text-xs font-medium text-slate-600">AFC &ge;</label>
      <input
        type="number"
        class="input w-20"
        :value="store.afcThreshold"
        step="0.1"
        min="0"
        @change="store.afcThreshold = parseFloat(($event.target as HTMLInputElement).value)"
      />
    </div>
  </div>
</template>
