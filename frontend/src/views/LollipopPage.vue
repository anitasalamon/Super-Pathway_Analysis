<script setup lang="ts">
import { ref, computed } from 'vue'
import { useAnalysisStore } from '@/stores/analysis'
import { useAnalysisFilters } from '@/composables/useAnalysisFilters'
import FilterToolbar from '@/components/filters/FilterToolbar.vue'
import PlotControls from '@/components/plots/PlotControls.vue'
import LollipopPlot from '@/components/plots/LollipopPlot.vue'

const store = useAnalysisStore()
const { filteredData, superPathways } = useAnalysisFilters()
const lollipopPlot = ref<InstanceType<typeof LollipopPlot>>()

// Controls
const pointSize = ref<'gene_ratio' | 'afc'>('gene_ratio')
const topN = ref(30)
const superPathway = ref('All')

// Super-pathway options
const superPathwayOptions = computed(() => ['All', ...superPathways.value])

// Filtered data
const viewData = computed(() => {
  if (superPathway.value === 'All') return filteredData.value
  return filteredData.value.filter(r => r.super_pathway === superPathway.value)
})
</script>

<template>
  <div class="max-w-7xl mx-auto px-6 py-8">
    <h1 class="text-2xl font-bold text-slate-900 mb-1">Lollipop Plots</h1>
    <p class="text-sm text-slate-500 mb-6">Top pathways ranked by enrichment metric.</p>

    <template v-if="store.hasResults">
      <FilterToolbar class="mb-4" />

      <div class="flex flex-wrap items-center justify-between gap-3 mb-4">
        <div class="flex items-center gap-4">
          <!-- Super-pathway filter -->
          <div class="flex items-center gap-2">
            <label class="text-xs font-medium text-slate-600">Super-pathway:</label>
            <select v-model="superPathway" class="input w-auto text-xs">
              <option v-for="sp in superPathwayOptions" :key="sp" :value="sp">{{ sp }}</option>
            </select>
          </div>

          <!-- Point size radio -->
          <div class="flex items-center gap-2">
            <label class="text-xs font-medium text-slate-600">Point size:</label>
            <div class="flex items-center gap-3">
              <label class="flex items-center gap-1 text-xs text-slate-600 cursor-pointer">
                <input type="radio" v-model="pointSize" value="gene_ratio" class="text-blue-600 focus:ring-blue-500" />
                Gene Ratio
              </label>
              <label class="flex items-center gap-1 text-xs text-slate-600 cursor-pointer">
                <input type="radio" v-model="pointSize" value="afc" class="text-blue-600 focus:ring-blue-500" />
                AFC
              </label>
            </div>
          </div>

          <!-- Top N slider -->
          <div class="flex items-center gap-2">
            <label class="text-xs font-medium text-slate-600">Top N:</label>
            <input
              type="range"
              v-model.number="topN"
              min="10"
              max="100"
              step="5"
              class="w-24"
            />
            <span class="text-xs font-mono text-slate-500 w-6 text-right">{{ topN }}</span>
          </div>
        </div>
        <PlotControls @export-png="lollipopPlot?.exportPng()" />
      </div>

      <div class="card p-4">
        <LollipopPlot ref="lollipopPlot" :data="viewData" metric="gene_ratio" :marker-metric="pointSize" :top-n="topN" />
      </div>

      <!-- Plot footnote -->
      <div class="mt-2 px-1">
        <p class="text-[11px] text-slate-400 leading-relaxed">
          Segment length = gene ratio. Point size = selected metric. Color: UP / DOWN.
        </p>
      </div>
    </template>

    <div v-else class="card p-12 text-center">
      <svg class="w-12 h-12 mx-auto mb-4 text-slate-300" fill="none" viewBox="0 0 24 24" stroke="currentColor" stroke-width="1">
        <path stroke-linecap="round" stroke-linejoin="round" d="M3.75 3v11.25A2.25 2.25 0 006 16.5h2.25M3.75 3h-1.5m1.5 0h16.5m0 0h1.5m-1.5 0v11.25A2.25 2.25 0 0118 16.5h-2.25m-7.5 0h7.5m-7.5 0l-1 3m8.5-3l1 3m0 0l.5 1.5m-.5-1.5h-9.5m0 0l-.5 1.5" />
      </svg>
      <p class="text-slate-700 font-medium mb-1">No Results Yet</p>
      <p class="text-sm text-slate-500 mb-4">Run an analysis first to see lollipop plots.</p>
      <router-link to="/upload" class="inline-flex items-center gap-1.5 px-4 py-2 bg-blue-600 text-white text-sm rounded-lg hover:bg-blue-500 transition-colors">
        Upload & Analyze
      </router-link>
    </div>
  </div>
</template>
