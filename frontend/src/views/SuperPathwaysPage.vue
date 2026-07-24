<script setup lang="ts">
import { ref, computed, watch } from 'vue'
import { useRoute } from 'vue-router'
import { useAnalysisStore } from '@/stores/analysis'
import { useAnalysisFilters } from '@/composables/useAnalysisFilters'
import FilterToolbar from '@/components/filters/FilterToolbar.vue'
import PlotControls from '@/components/plots/PlotControls.vue'
import StripPlot from '@/components/plots/StripPlot.vue'
import HeatmapPlot from '@/components/plots/HeatmapPlot.vue'

const store = useAnalysisStore()
const route = useRoute()
const { filteredData, superPathways } = useAnalysisFilters()

const activeView = ref<'strip' | 'heatmap'>((route.query.view as 'strip' | 'heatmap') || 'strip')
const stripPlot = ref<InstanceType<typeof StripPlot>>()
const heatmapPlot = ref<InstanceType<typeof HeatmapPlot>>()
const heatmapUpPlot = ref<InstanceType<typeof HeatmapPlot>>()
const heatmapDownPlot = ref<InstanceType<typeof HeatmapPlot>>()

// Direction filter
const direction = ref<'all' | 'up' | 'down'>('all')

// Super-pathway focus. Seeded from ?sp= so the theme links on the Overview page
// land on this tier already narrowed to the theme that was clicked.
const superPathway = ref((route.query.sp as string) || 'All')
const superPathwayOptions = computed(() => ['All', ...superPathways.value])

// Results hydrate after this component mounts, so a ?sp= that names a
// super-pathway absent from the loaded analysis would otherwise leave every
// plot silently empty. Fall back to "All" once we know what's actually there.
watch(superPathways, (available) => {
  if (superPathway.value !== 'All' && available.length && !available.includes(superPathway.value)) {
    superPathway.value = 'All'
  }
}, { immediate: true })

// Display settings
const showSettings = ref(false)
// Default OFF: overlaid numeric labels on the strip plot crowd the chart
// once you have more than ~20 pathways per super-pathway. Users can flip it
// on from the Display Settings panel when they need exact values.
const showValues = ref(false)
// Default to coloring strip-plot dots by super-pathway, matching the canonical
// palette used on Pathway Change and Cross-Compare. "direction" reverts to
// the rose/indigo UP/DOWN scheme.
const stripColorBy = ref<'super-pathway' | 'direction'>('super-pathway')
const stripHeight = ref(600)
const stripWidth = ref(1000)
const heatmapHeight = ref(400)
const heatmapWidth = ref(800)

// Heatmap display values (separate for Net, UP, DOWN)
const heatmapNetValue = ref<'mean_gene_ratio' | 'sum_gene_ratios' | 'pathway_count'>('mean_gene_ratio')
const heatmapUpValue = ref<'mean_gene_ratio' | 'sum_gene_ratios' | 'pathway_count'>('mean_gene_ratio')
const heatmapDownValue = ref<'mean_gene_ratio' | 'sum_gene_ratios' | 'pathway_count'>('mean_gene_ratio')

// Base data narrowed to the focused super-pathway (if any)
const scopedData = computed(() =>
  superPathway.value === 'All'
    ? filteredData.value
    : filteredData.value.filter(r => r.super_pathway === superPathway.value)
)

// Direction-filtered data
const directionFilteredData = computed(() => {
  if (direction.value === 'all') return scopedData.value
  return scopedData.value.filter(r => {
    if (direction.value === 'up') return r.gene_ratio > 0
    return r.gene_ratio < 0
  })
})

// UP-only and DOWN-only data for heatmap splits
const upData = computed(() => scopedData.value.filter(r => r.gene_ratio_up > 0))
const downData = computed(() => scopedData.value.filter(r => r.gene_ratio_down < 0))

function exportPng() {
  if (activeView.value === 'strip') stripPlot.value?.exportPng()
  else heatmapPlot.value?.exportPng()
}
</script>

<template>
  <div class="max-w-7xl mx-auto px-6 py-8">
    <h1 class="text-2xl font-bold text-slate-900 mb-1">Super-Pathways</h1>
    <p class="text-sm text-slate-500 mb-6">Tier 1 pathway analysis: faceted strip plot and heatmap views.</p>

    <template v-if="store.hasResults">
      <FilterToolbar class="mb-4" />

      <div class="flex flex-wrap items-center justify-between gap-3 mb-4">
        <div class="flex items-center gap-3">
          <!-- View toggle -->
          <div class="flex gap-1 bg-slate-100 rounded-lg p-1">
            <button
              class="px-3 py-1.5 text-xs font-medium rounded-md transition-colors"
              :class="activeView === 'strip' ? 'bg-white text-slate-900 shadow-sm' : 'text-slate-600 hover:text-slate-900'"
              @click="activeView = 'strip'"
            >
              Strip
            </button>
            <button
              class="px-3 py-1.5 text-xs font-medium rounded-md transition-colors"
              :class="activeView === 'heatmap' ? 'bg-white text-slate-900 shadow-sm' : 'text-slate-600 hover:text-slate-900'"
              @click="activeView = 'heatmap'"
            >
              Heatmap
            </button>
          </div>

          <!-- Super-pathway focus -->
          <div class="flex items-center gap-2">
            <label class="text-xs font-medium text-slate-600">Super-pathway:</label>
            <select v-model="superPathway" class="input w-auto text-xs max-w-[16rem]">
              <option v-for="sp in superPathwayOptions" :key="sp" :value="sp">{{ sp }}</option>
            </select>
          </div>

          <!-- Direction filter -->
          <div class="flex items-center gap-2">
            <label class="text-xs font-medium text-slate-600">Direction:</label>
            <select v-model="direction" class="input w-auto text-xs">
              <option value="all">All</option>
              <option value="up">UP only</option>
              <option value="down">DOWN only</option>
            </select>
          </div>
        </div>

        <div class="flex items-center gap-2">
          <button
            class="btn btn-sm btn-ghost flex items-center gap-1"
            @click="showSettings = !showSettings"
          >
            <svg class="w-4 h-4 text-slate-500" fill="none" viewBox="0 0 24 24" stroke="currentColor" stroke-width="1.5">
              <path stroke-linecap="round" stroke-linejoin="round" d="M10.5 6h9.75M10.5 6a1.5 1.5 0 11-3 0m3 0a1.5 1.5 0 10-3 0M3.75 6H7.5m3 12h9.75m-9.75 0a1.5 1.5 0 01-3 0m3 0a1.5 1.5 0 00-3 0m-3.75 0H7.5m9-6h3.75m-3.75 0a1.5 1.5 0 01-3 0m3 0a1.5 1.5 0 00-3 0m-9.75 0h9.75" />
            </svg>
            <span class="text-xs">Settings</span>
          </button>
          <PlotControls @export-png="exportPng" />
        </div>
      </div>

      <!-- Display settings panel -->
      <div v-if="showSettings" class="card p-4 mb-4">
        <h4 class="text-xs font-bold text-slate-700 mb-3">Display Settings</h4>
        <div class="grid grid-cols-2 md:grid-cols-4 gap-4">
          <label class="flex items-center gap-2 text-xs text-slate-600 cursor-pointer">
            <input type="checkbox" v-model="showValues" class="rounded border-slate-300 text-blue-600 focus:ring-blue-500" />
            Show Values
          </label>
          <div v-if="activeView === 'strip'">
            <label class="text-xs text-slate-500 block mb-1">Color by</label>
            <select v-model="stripColorBy" class="input w-full text-xs">
              <option value="super-pathway">Super-pathway (matches other tabs)</option>
              <option value="direction">Direction (UP rose / DOWN indigo)</option>
            </select>
          </div>
          <div v-if="activeView === 'strip'">
            <label class="text-xs text-slate-500 block mb-1">Strip Height: {{ stripHeight }}px</label>
            <input type="range" v-model.number="stripHeight" min="400" max="1200" step="50" class="w-full" />
          </div>
          <div v-if="activeView === 'strip'">
            <label class="text-xs text-slate-500 block mb-1">Strip Width: {{ stripWidth }}px</label>
            <input type="range" v-model.number="stripWidth" min="600" max="1600" step="50" class="w-full" />
          </div>
          <div v-if="activeView === 'heatmap'">
            <label class="text-xs text-slate-500 block mb-1">Heatmap Height: {{ heatmapHeight }}px</label>
            <input type="range" v-model.number="heatmapHeight" min="300" max="800" step="50" class="w-full" />
          </div>
          <div v-if="activeView === 'heatmap'">
            <label class="text-xs text-slate-500 block mb-1">Heatmap Width: {{ heatmapWidth }}px</label>
            <input type="range" v-model.number="heatmapWidth" min="400" max="1200" step="50" class="w-full" />
          </div>
        </div>
      </div>

      <!-- Strip view -->
      <div v-if="activeView === 'strip'" class="card p-4">
        <StripPlot
          ref="stripPlot"
          :data="directionFilteredData"
          level="super"
          :height="stripHeight"
          :width="stripWidth"
          :show-values="showValues"
          :color-by="stripColorBy"
        />
      </div>

      <!-- Heatmap view: Net + Upregulated + Downregulated -->
      <template v-if="activeView === 'heatmap'">
        <!-- Net Gene Ratios -->
        <div class="card p-4 mb-4">
          <div class="flex items-center justify-between mb-3">
            <h4 class="text-sm font-bold text-slate-800">Net Gene Ratios</h4>
            <div class="flex items-center gap-2">
              <label class="text-xs font-medium text-slate-600">Display Value:</label>
              <select v-model="heatmapNetValue" class="input w-auto text-xs">
                <option value="mean_gene_ratio">Mean Gene Ratio</option>
                <option value="sum_gene_ratios">Sum of Gene Ratios</option>
                <option value="pathway_count">Pathway Count</option>
              </select>
            </div>
          </div>
          <HeatmapPlot
            ref="heatmapPlot"
            :data="directionFilteredData"
            level="super"
            :height="heatmapHeight"
            :width="heatmapWidth"
            :show-values="showValues"
            :display-value="heatmapNetValue"
          />
        </div>

        <hr class="border-slate-200 my-4" />

        <!-- Upregulated -->
        <div v-if="upData.length > 0" class="card p-4 mb-4">
          <div class="flex items-center justify-between mb-3">
            <h4 class="text-sm font-bold text-rose-600 flex items-center gap-1.5">
              <svg class="w-4 h-4" fill="none" viewBox="0 0 24 24" stroke="currentColor" stroke-width="2">
                <path stroke-linecap="round" stroke-linejoin="round" d="M4.5 10.5L12 3m0 0l7.5 7.5M12 3v18" />
              </svg>
              Upregulated
            </h4>
            <div class="flex items-center gap-2">
              <label class="text-xs font-medium text-slate-600">Display Value:</label>
              <select v-model="heatmapUpValue" class="input w-auto text-xs">
                <option value="mean_gene_ratio">Mean UP Gene Ratio</option>
                <option value="sum_gene_ratios">Sum of UP Gene Ratios</option>
                <option value="pathway_count">UP Pathway Count</option>
              </select>
            </div>
          </div>
          <HeatmapPlot
            ref="heatmapUpPlot"
            :data="upData"
            level="super"
            :height="heatmapHeight"
            :width="heatmapWidth"
            :show-values="showValues"
            :display-value="heatmapUpValue"
          />
        </div>

        <!-- Downregulated -->
        <div v-if="downData.length > 0" class="card p-4">
          <div class="flex items-center justify-between mb-3">
            <h4 class="text-sm font-bold text-indigo-600 flex items-center gap-1.5">
              <svg class="w-4 h-4" fill="none" viewBox="0 0 24 24" stroke="currentColor" stroke-width="2">
                <path stroke-linecap="round" stroke-linejoin="round" d="M19.5 13.5L12 21m0 0l-7.5-7.5M12 21V3" />
              </svg>
              Downregulated
            </h4>
            <div class="flex items-center gap-2">
              <label class="text-xs font-medium text-slate-600">Display Value:</label>
              <select v-model="heatmapDownValue" class="input w-auto text-xs">
                <option value="mean_gene_ratio">Mean DOWN Gene Ratio</option>
                <option value="sum_gene_ratios">Sum of DOWN Gene Ratios</option>
                <option value="pathway_count">DOWN Pathway Count</option>
              </select>
            </div>
          </div>
          <HeatmapPlot
            ref="heatmapDownPlot"
            :data="downData"
            level="super"
            :height="heatmapHeight"
            :width="heatmapWidth"
            :show-values="showValues"
            :display-value="heatmapDownValue"
          />
        </div>
      </template>

      <!-- Footnotes -->
      <div class="mt-2 px-1">
        <p v-if="activeView === 'strip'" class="text-[11px] text-slate-400 leading-relaxed">
          Each dot is a pathway. Y position = gene ratio (UP positive, DOWN negative). Dot size = |AFC|.
        </p>
        <p v-else class="text-[11px] text-slate-400 leading-relaxed">
          Cells show aggregated gene ratios across groups.
        </p>
      </div>
    </template>

    <div v-else class="card p-12 text-center">
      <svg class="w-12 h-12 mx-auto mb-4 text-slate-300" fill="none" viewBox="0 0 24 24" stroke="currentColor" stroke-width="1">
        <path stroke-linecap="round" stroke-linejoin="round" d="M3.75 3v11.25A2.25 2.25 0 006 16.5h2.25M3.75 3h-1.5m1.5 0h16.5m0 0h1.5m-1.5 0v11.25A2.25 2.25 0 0118 16.5h-2.25m-7.5 0h7.5m-7.5 0l-1 3m8.5-3l1 3m0 0l.5 1.5m-.5-1.5h-9.5m0 0l-.5 1.5" />
      </svg>
      <p class="text-slate-700 font-medium mb-1">No Results Yet</p>
      <p class="text-sm text-slate-500 mb-4">Run an analysis first to see super-pathway visualizations.</p>
      <router-link to="/upload" class="inline-flex items-center gap-1.5 px-4 py-2 bg-blue-600 text-white text-sm rounded-lg hover:bg-blue-500 transition-colors">
        Upload & Analyze
      </router-link>
    </div>
  </div>
</template>
