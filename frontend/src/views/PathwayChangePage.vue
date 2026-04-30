<script setup lang="ts">
import { ref, computed } from 'vue'
import { useAnalysisStore } from '@/stores/analysis'
import { useAnalysisFilters } from '@/composables/useAnalysisFilters'
import FilterToolbar from '@/components/filters/FilterToolbar.vue'
import AfcScatterPlot from '@/components/plots/AfcScatterPlot.vue'
import PlotControls from '@/components/plots/PlotControls.vue'
import ColorPanel from '@/components/plots/ColorPanel.vue'
import PathwayGeneBrowser from '@/components/plots/PathwayGeneBrowser.vue'
import type { PathwaySummaryRow } from '@/types'

const store = useAnalysisStore()
const { qcData, enrichedData, prioritizedData, percentileCutoffs, filteredData } = useAnalysisFilters()
const scatterPlot = ref<InstanceType<typeof AfcScatterPlot>>()
const browser = ref<InstanceType<typeof PathwayGeneBrowser>>()
const selectedPathways = ref<PathwaySummaryRow[]>([])
const showCentroids = ref(false)
const scatterColorMap = ref<Record<string, string> | null>(null)
// "" = all super-pathways. Set by clicking a chip below the toolbar.
const focusSp = ref<string>('')

// Super-pathways list for the color panel
const superPathwaysForColor = computed(() =>
  Array.from(new Set(qcData.value.map(r => r.super_pathway))).sort()
)

// SP color palette — must match AfcScatterPlot's palette so chip dots align with markers.
const SP_COLORS = [
  '#6366f1', '#8b5cf6', '#a855f7', '#d946ef', '#ec4899',
  '#f43f5e', '#ef4444', '#f97316', '#f59e0b', '#eab308',
  '#84cc16', '#22c55e', '#10b981', '#14b8a6', '#06b6d4',
  '#0ea5e9', '#3b82f6', '#2563eb', '#4f46e5', '#7c3aed',
  '#9333ea', '#c026d3', '#db2777', '#e11d48', '#dc2626',
  '#ea580c', '#d97706', '#ca8a04', '#65a30d',
]
function spColorFor(sp: string): string {
  const i = superPathwaysForColor.value.indexOf(sp)
  return SP_COLORS[i >= 0 ? i % SP_COLORS.length : 0]
}

// Apply the focusSp filter on top of qcData/enrichedData/prioritizedData.
const focusedQcData = computed(() => {
  if (!focusSp.value) return qcData.value
  return qcData.value.filter(r => r.super_pathway === focusSp.value)
})
const focusedEnrichedData = computed(() => {
  if (!focusSp.value) return enrichedData.value
  return enrichedData.value.filter(r => r.super_pathway === focusSp.value)
})
const focusedPrioritizedData = computed(() => {
  if (!focusSp.value) return prioritizedData.value
  return prioritizedData.value.filter(r => r.super_pathway === focusSp.value)
})

// Pathway count per SP for the chip badges (over QC-passing data).
const spCounts = computed<Record<string, number>>(() => {
  const counts: Record<string, number> = {}
  for (const r of qcData.value) {
    counts[r.super_pathway] = (counts[r.super_pathway] || 0) + 1
  }
  return counts
})

// Subtab state
const activeSubtab = ref<'scatter' | 'browser'>('scatter')
const navigateTarget = ref<{ pathway: PathwaySummaryRow; ts: number } | null>(null)

// Table pagination
const tablePage = ref(0)
const tablePageSize = 15
const tableSortKey = ref<'pis' | 'agr' | 'afc' | 'n_de_genes_total'>('pis')
const tableSortDesc = ref(true)

const sortedPrioritized = computed(() => {
  const data = [...prioritizedData.value]
  const key = tableSortKey.value
  data.sort((a, b) => {
    const av = (a[key] as number) ?? 0
    const bv = (b[key] as number) ?? 0
    return tableSortDesc.value ? bv - av : av - bv
  })
  return data
})

const tablePages = computed(() => Math.ceil(sortedPrioritized.value.length / tablePageSize))
const pagedRows = computed(() => {
  const start = tablePage.value * tablePageSize
  return sortedPrioritized.value.slice(start, start + tablePageSize)
})

function toggleSort(key: typeof tableSortKey.value) {
  if (tableSortKey.value === key) {
    tableSortDesc.value = !tableSortDesc.value
  } else {
    tableSortKey.value = key
    tableSortDesc.value = true
  }
  tablePage.value = 0
}

function sortIndicator(key: string) {
  if (tableSortKey.value !== key) return ''
  return tableSortDesc.value ? ' \u25BC' : ' \u25B2'
}

function onSelect(pathways: PathwaySummaryRow[]) {
  selectedPathways.value = pathways
}

function onPathwayClick(pathway: PathwaySummaryRow) {
  navigateTarget.value = { pathway, ts: Date.now() }
  activeSubtab.value = 'browser'
}

function exploreAllPrioritized() {
  activeSubtab.value = 'browser'
}

function clearSelection() {
  selectedPathways.value = []
}

function downloadCsv() {
  const data = prioritizedData.value
  if (!data.length) return

  const cols = [
    'pathway', 'super_pathway', 'sub_pathway', 'agr', 'afc',
    'afc_up', 'afc_down', 'n_de_genes_total', 'pis'
  ]
  const headers = ['Pathway', 'Super-pathway', 'Sub-pathway', 'AGR', 'AFC', 'AFC-UP', 'AFC-DOWN', '#DE Genes', 'PIS']
  const csvContent = [
    headers.join(','),
    ...data.map(row =>
      cols.map(c => {
        const val = row[c as keyof PathwaySummaryRow]
        if (val === null || val === undefined) return ''
        const str = String(val)
        return str.includes(',') || str.includes('"') ? `"${str.replace(/"/g, '""')}"` : str
      }).join(',')
    ),
  ].join('\n')

  const group = store.selectedGroup || store.groups[0] || 'results'
  const blob = new Blob([csvContent], { type: 'text/csv;charset=utf-8;' })
  const link = document.createElement('a')
  link.href = URL.createObjectURL(blob)
  link.download = `Prioritized_Pathways_${group}_${new Date().toISOString().slice(0, 10)}.csv`
  link.click()
  URL.revokeObjectURL(link.href)
}
</script>

<template>
  <div class="max-w-7xl mx-auto px-6 py-8">
    <h1 class="text-2xl font-bold text-slate-900 mb-1">Pathway Change</h1>
    <p class="text-sm text-slate-500 mb-6">
      AGR vs AFC scatter plot showing pathway enrichment across three filtering stages.
      Select points to explore pathways.
    </p>

    <template v-if="store.hasResults">
      <FilterToolbar class="mb-4" />

      <!-- Subtab toggle -->
      <div class="flex gap-2 mb-4">
        <button
          class="px-5 py-2 text-sm font-medium rounded-full transition-all border"
          :class="activeSubtab === 'scatter'
            ? 'bg-blue-600 text-white border-blue-600 shadow-md shadow-blue-600/20'
            : 'bg-white text-slate-600 border-slate-300 hover:border-slate-400 hover:text-slate-900'"
          @click="activeSubtab = 'scatter'"
        >
          AFC Scatter Plot
        </button>
        <button
          class="px-5 py-2 text-sm font-medium rounded-full transition-all border"
          :class="activeSubtab === 'browser'
            ? 'bg-blue-600 text-white border-blue-600 shadow-md shadow-blue-600/20'
            : 'bg-white text-slate-600 border-slate-300 hover:border-slate-400 hover:text-slate-900'"
          @click="activeSubtab = 'browser'"
        >
          Pathway &amp; Gene Browser
        </button>
      </div>

      <!-- Scatter Plot subtab -->
      <div v-show="activeSubtab === 'scatter'">
        <div class="flex items-center justify-between mb-2">
          <div class="flex items-center gap-4">
            <PlotControls @export-png="scatterPlot?.exportPng()" />
            <label class="flex items-center gap-1.5 text-xs text-slate-600 cursor-pointer select-none">
              <input type="checkbox" v-model="showCentroids" class="rounded border-slate-300 text-blue-600 focus:ring-blue-500" />
              Centroids
            </label>
            <ColorPanel
              :super-pathways="superPathwaysForColor"
              @update:color-map="scatterColorMap = $event"
            />
          </div>
          <button
            class="btn btn-sm btn-ghost flex items-center gap-1.5"
            @click="downloadCsv"
            title="Download prioritized pathways as CSV"
          >
            <svg class="w-4 h-4 text-slate-400" fill="none" viewBox="0 0 24 24" stroke="currentColor" stroke-width="1.5">
              <path stroke-linecap="round" stroke-linejoin="round" d="M3 16.5v2.25A2.25 2.25 0 005.25 21h13.5A2.25 2.25 0 0021 18.75V16.5M16.5 12L12 16.5m0 0L7.5 12m4.5 4.5V3" />
            </svg>
            <span class="text-xs">CSV</span>
          </button>
        </div>

        <!-- Super-pathway chips: click any chip to isolate that SP on the scatter. -->
        <div class="card p-3 mb-2 border-2 border-blue-200 bg-blue-50/30">
          <div class="flex items-center gap-2 mb-2">
            <span class="text-xs font-bold text-blue-700 uppercase tracking-wider">
              🎯 Click a super-pathway to isolate it on the scatter
            </span>
            <span class="text-[11px] text-slate-500">({{ superPathwaysForColor.length }} available)</span>
            <button
              v-if="focusSp"
              class="ml-auto text-xs text-blue-600 hover:underline font-medium"
              @click="focusSp = ''"
            >
              ← show all
            </button>
          </div>
          <div v-if="!superPathwaysForColor.length" class="text-xs text-slate-500 italic py-1">
            No super-pathways yet. Run an analysis first.
          </div>
          <div v-else class="flex flex-wrap gap-1.5">
            <button
              v-for="sp in superPathwaysForColor"
              :key="sp"
              type="button"
              class="inline-flex items-center gap-1.5 px-2.5 py-1.5 rounded-full text-xs font-medium border-2 transition"
              :class="focusSp === sp
                ? 'bg-slate-900 text-white border-slate-900 shadow-md'
                : focusSp
                  ? 'bg-white text-slate-400 border-slate-200 hover:border-slate-300'
                  : 'bg-white text-slate-700 border-slate-300 hover:border-slate-500 hover:shadow-sm'"
              :title="focusSp === sp ? 'Click again to show all super-pathways' : `Isolate ${sp}`"
              @click="focusSp = focusSp === sp ? '' : sp"
            >
              <span class="w-2.5 h-2.5 rounded-full flex-shrink-0" :style="{ backgroundColor: spColorFor(sp) }" />
              <span class="truncate max-w-[180px]">{{ sp }}</span>
              <span class="text-[10px] opacity-60">{{ spCounts[sp] }}</span>
            </button>
          </div>
        </div>

        <div class="card p-4">
          <AfcScatterPlot
            ref="scatterPlot"
            :qc-data="focusedQcData"
            :enriched-data="focusedEnrichedData"
            :prioritized-data="focusedPrioritizedData"
            :agr-threshold="store.agrThreshold"
            :afc-threshold="store.afcThreshold"
            :percentile-cutoffs="percentileCutoffs"
            :show-centroids="showCentroids"
            :color-map="scatterColorMap"
            @select="onSelect"
            @click="onPathwayClick"
          />
        </div>

        <!-- Plot footnote -->
        <div class="mt-2 px-1 space-y-0.5">
          <p class="text-[11px] text-slate-400 leading-relaxed">
            Each point is a pathway. X&nbsp;=&nbsp;total fraction of DE genes (AGR). Y&nbsp;=&nbsp;mean absolute log2FC (AFC).
            Size&nbsp;=&nbsp;DE gene count. See Methodology (Eq.&nbsp;6&ndash;8).
          </p>
          <p class="text-[11px] text-slate-400 leading-relaxed">
            <span class="inline-block w-3 border-t border-slate-400 align-middle mr-1" />Solid lines&nbsp;=&nbsp;enrichment cutoff (Stage 2).
            <span class="inline-block w-3 border-t border-dashed border-blue-500 align-middle mx-1" />Dashed lines&nbsp;=&nbsp;percentile cutoffs (Stage 3).
          </p>
          <p class="text-[11px] text-blue-500 leading-relaxed mt-1">
            Click any pathway dot to view its detailed gene-level breakdown in the Pathway &amp; Gene Browser.
          </p>
        </div>

        <!-- Explore Selected Pathways bar -->
        <div v-if="prioritizedData.length > 0" class="mt-4">
          <button
            class="w-full flex items-center justify-center gap-2 px-4 py-3 bg-gradient-to-r from-blue-600 to-indigo-600 text-white rounded-xl hover:from-blue-500 hover:to-indigo-500 transition-all shadow-sm hover:shadow-md"
            @click="exploreAllPrioritized"
          >
            <svg class="w-5 h-5" fill="none" viewBox="0 0 24 24" stroke="currentColor" stroke-width="1.5">
              <path stroke-linecap="round" stroke-linejoin="round" d="M21 21l-5.197-5.197m0 0A7.5 7.5 0 105.196 5.196a7.5 7.5 0 0010.607 10.607z" />
            </svg>
            <span class="text-sm font-semibold">Explore</span>
            <span class="inline-flex items-center justify-center px-2 py-0.5 rounded-full text-xs font-bold bg-white/20">
              {{ prioritizedData.length }}
            </span>
            <span class="text-sm font-semibold">Selected Pathways</span>
            <svg class="w-4 h-4 ml-1 opacity-70" fill="none" viewBox="0 0 24 24" stroke="currentColor" stroke-width="2">
              <path stroke-linecap="round" stroke-linejoin="round" d="M13.5 4.5L21 12m0 0l-7.5 7.5M21 12H3" />
            </svg>
          </button>
        </div>

        <!-- Selection bar -->
        <div v-if="selectedPathways.length > 0" class="card p-4 mt-4">
          <div class="flex items-center justify-between mb-3">
            <span class="text-sm font-medium text-slate-700">
              {{ selectedPathways.length }} pathway{{ selectedPathways.length !== 1 ? 's' : '' }} selected
            </span>
            <button class="btn btn-sm btn-ghost" @click="clearSelection">Clear</button>
          </div>
          <div class="flex flex-wrap gap-2">
            <span
              v-for="p in selectedPathways"
              :key="p.pathway"
              class="inline-flex items-center px-2.5 py-1 rounded-full text-xs font-medium bg-indigo-100 text-indigo-700"
            >
              {{ p.pathway }}
            </span>
          </div>
        </div>

        <!-- Prioritized Pathways Table -->
        <div v-if="prioritizedData.length > 0" class="mt-6 bg-white border border-slate-200 rounded-xl p-5">
          <div class="flex items-center justify-between mb-4">
            <div class="flex items-center gap-2">
              <svg class="w-4 h-4 text-blue-600" fill="none" viewBox="0 0 24 24" stroke="currentColor" stroke-width="1.5">
                <path stroke-linecap="round" stroke-linejoin="round" d="M3.375 19.5h17.25m-17.25 0a1.125 1.125 0 01-1.125-1.125M3.375 19.5h7.5c.621 0 1.125-.504 1.125-1.125m-9.75 0V5.625m0 12.75v-1.5c0-.621.504-1.125 1.125-1.125m18.375 2.625V5.625m0 12.75c0 .621-.504 1.125-1.125 1.125m1.125-1.125v-1.5c0-.621-.504-1.125-1.125-1.125m0 3.75h-7.5A1.125 1.125 0 0112 18.375m9.75-12.75c0-.621-.504-1.125-1.125-1.125H3.375c-.621 0-1.125.504-1.125 1.125m19.5 0v1.5c0 .621-.504 1.125-1.125 1.125M2.25 5.625v1.5c0 .621.504 1.125 1.125 1.125m0 0h17.25m-17.25 0h7.5c.621 0 1.125.504 1.125 1.125M3.375 8.25c-.621 0-1.125.504-1.125 1.125v1.5c0 .621.504 1.125 1.125 1.125m17.25-3.75h-7.5c-.621 0-1.125.504-1.125 1.125m8.625-1.125c.621 0 1.125.504 1.125 1.125v1.5c0 .621-.504 1.125-1.125 1.125m-17.25 0h7.5m-7.5 0c-.621 0-1.125.504-1.125 1.125v1.5c0 .621.504 1.125 1.125 1.125M12 10.875v-1.5m0 1.5c0 .621-.504 1.125-1.125 1.125M12 10.875c0 .621.504 1.125 1.125 1.125m-2.25 0c.621 0 1.125.504 1.125 1.125M13.125 12h7.5m-7.5 0c-.621 0-1.125.504-1.125 1.125M20.625 12c.621 0 1.125.504 1.125 1.125v1.5c0 .621-.504 1.125-1.125 1.125m-17.25 0h7.5M12 14.625v-1.5m0 1.5c0 .621-.504 1.125-1.125 1.125M12 14.625c0 .621.504 1.125 1.125 1.125m-2.25 0c.621 0 1.125.504 1.125 1.125m0 0v1.5c0 .621-.504 1.125-1.125 1.125" />
              </svg>
              <span class="text-sm font-bold text-slate-900">Prioritized Pathways</span>
            </div>
            <span class="text-[11px] text-slate-400">Pathways passing all three filter stages</span>
          </div>

          <div class="overflow-x-auto">
            <table class="w-full text-xs">
              <thead>
                <tr class="border-b border-slate-200 bg-slate-50">
                  <th class="px-3 py-2 text-left font-medium text-slate-500">Pathway</th>
                  <th class="px-3 py-2 text-left font-medium text-slate-500">Super-pathway</th>
                  <th class="px-3 py-2 text-left font-medium text-slate-500">Sub-pathway</th>
                  <th
                    class="px-3 py-2 text-right font-medium text-slate-500 cursor-pointer hover:text-slate-700 select-none"
                    @click="toggleSort('agr')"
                  >AGR{{ sortIndicator('agr') }}</th>
                  <th
                    class="px-3 py-2 text-right font-medium text-slate-500 cursor-pointer hover:text-slate-700 select-none"
                    @click="toggleSort('afc')"
                  >AFC{{ sortIndicator('afc') }}</th>
                  <th class="px-3 py-2 text-right font-medium text-slate-500">AFC-UP</th>
                  <th class="px-3 py-2 text-right font-medium text-slate-500">AFC-DOWN</th>
                  <th
                    class="px-3 py-2 text-right font-medium text-slate-500 cursor-pointer hover:text-slate-700 select-none"
                    @click="toggleSort('n_de_genes_total')"
                  >#DE Genes{{ sortIndicator('n_de_genes_total') }}</th>
                  <th
                    class="px-3 py-2 text-right font-medium text-slate-500 cursor-pointer hover:text-slate-700 select-none"
                    @click="toggleSort('pis')"
                  >PIS{{ sortIndicator('pis') }}</th>
                </tr>
              </thead>
              <tbody>
                <tr
                  v-for="row in pagedRows"
                  :key="row.pathway"
                  class="border-b border-slate-100 hover:bg-slate-50 cursor-pointer"
                  @click="onPathwayClick(row)"
                >
                  <td class="px-3 py-2 font-medium text-slate-700 max-w-[200px] truncate" :title="row.pathway">{{ row.pathway }}</td>
                  <td class="px-3 py-2 text-slate-500 max-w-[140px] truncate" :title="row.super_pathway">{{ row.super_pathway }}</td>
                  <td class="px-3 py-2 text-slate-500 max-w-[140px] truncate" :title="row.sub_pathway">{{ row.sub_pathway }}</td>
                  <td class="px-3 py-2 text-right font-mono text-slate-700">{{ row.agr.toFixed(3) }}</td>
                  <td class="px-3 py-2 text-right font-mono text-slate-700">{{ row.afc.toFixed(3) }}</td>
                  <td class="px-3 py-2 text-right font-mono text-rose-600">{{ row.afc_up != null ? row.afc_up.toFixed(3) : '—' }}</td>
                  <td class="px-3 py-2 text-right font-mono text-indigo-500">{{ row.afc_down != null ? row.afc_down.toFixed(3) : '—' }}</td>
                  <td class="px-3 py-2 text-right font-mono text-slate-700">{{ row.n_de_genes_total }}</td>
                  <td class="px-3 py-2 text-right font-mono font-medium text-slate-900">{{ row.pis != null ? row.pis.toFixed(3) : '—' }}</td>
                </tr>
              </tbody>
            </table>
          </div>

          <!-- Pagination -->
          <div v-if="tablePages > 1" class="flex items-center justify-between mt-3 pt-3 border-t border-slate-100">
            <span class="text-[11px] text-slate-400">
              Showing {{ tablePage * tablePageSize + 1 }}–{{ Math.min((tablePage + 1) * tablePageSize, sortedPrioritized.length) }}
              of {{ sortedPrioritized.length }}
            </span>
            <div class="flex gap-1">
              <button
                class="btn btn-sm btn-ghost"
                :disabled="tablePage === 0"
                @click="tablePage--"
              >Prev</button>
              <button
                class="btn btn-sm btn-ghost"
                :disabled="tablePage >= tablePages - 1"
                @click="tablePage++"
              >Next</button>
            </div>
          </div>
        </div>
      </div>

      <!-- Pathway & Gene Browser subtab -->
      <div v-show="activeSubtab === 'browser'">
        <PathwayGeneBrowser
          ref="browser"
          :navigate-to="navigateTarget"
        />
      </div>
    </template>

    <div v-else class="card p-12 text-center">
      <p class="text-slate-500 mb-3">No analysis results yet.</p>
      <router-link to="/upload" class="text-sm text-blue-600 hover:underline">Upload & analyze files</router-link>
    </div>
  </div>
</template>
