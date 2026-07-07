<script setup lang="ts">
/**
 * Gene Concordance panel — calls the backend GCS endpoint and renders:
 *   1. SP-level summary cards (concordant / discordant / unique counts)
 *   2. Top pathways lollipop (by |PGCS|)
 *   3. Per-pathway gene-level table (selected by clicking a lollipop)
 *
 * GCS = (FC_x * FC_y) / (1 + |FC_x - FC_y|), computed server-side.
 *
 * Props: jobXId / jobYId — when both set, the component fetches /analysis/gene-concordance.
 * The parent (CrossComparePage) is responsible for resolving group names -> job IDs.
 */
import { ref, computed, watch, onMounted, onUnmounted, nextTick } from 'vue'
import Plotly from 'plotly.js-dist-min'
import { getGeneConcordance, downloadGeneConcordanceCsv } from '@/api/analysis'
import type {
  GeneConcordanceResponse,
  PathwayAggregateRow,
  GeneConcordanceRow,
} from '@/types'

const props = defineProps<{
  jobXId: number | null
  jobYId: number | null
  groupX?: string
  groupY?: string
}>()

const data = ref<GeneConcordanceResponse | null>(null)
const loading = ref(false)
const error = ref<string | null>(null)
const selectedPathway = ref<string | null>(null)
// "" = all super-pathways. Clicking an SP card filters the lollipop to that SP.
const selectedSp = ref<string>('')
const lollipopDiv = ref<HTMLDivElement>()

// Fetch whenever the pair of job IDs changes
watch(
  () => [props.jobXId, props.jobYId] as const,
  async ([x, y]) => {
    data.value = null
    error.value = null
    selectedPathway.value = null
    selectedSp.value = ''
    if (x == null || y == null || x === y) return

    loading.value = true
    try {
      data.value = await getGeneConcordance(x, y)
      // Auto-select the top pathway by |PGCS| so the gene table isn't blank
      const top = data.value.pathway_aggregate[0]
      if (top) selectedPathway.value = top.pathway
    } catch (e: any) {
      error.value = e?.response?.data?.detail || e?.message || 'Failed to load gene concordance'
    } finally {
      loading.value = false
    }
  },
  { immediate: true },
)

// Top 15 pathways by absolute mean PGCS for the lollipop. When an SP card is
// clicked, restrict the ranking to that super-pathway so the user can drill in.
const topPathways = computed<PathwayAggregateRow[]>(() => {
  if (!data.value) return []
  const pool = selectedSp.value
    ? data.value.pathway_aggregate.filter(p => p.super_pathway === selectedSp.value)
    : data.value.pathway_aggregate
  return [...pool]
    .filter(p => p.pgcs_mean != null)
    .sort((a, b) => Math.abs(b.pgcs_mean!) - Math.abs(a.pgcs_mean!))
    .slice(0, 15)
})

// When the SP filter changes, default the gene-table selection to the new top pathway
// so the right-hand pane never goes blank.
watch(selectedSp, () => {
  const top = topPathways.value[0]
  selectedPathway.value = top ? top.pathway : null
})

function toggleSp(sp: string) {
  selectedSp.value = selectedSp.value === sp ? '' : sp
}

// Genes for the currently-selected pathway, sorted by GCS desc
const selectedGenes = computed<GeneConcordanceRow[]>(() => {
  if (!data.value || !selectedPathway.value) return []
  return data.value.gene_concordance
    .filter(g => g.pathway === selectedPathway.value)
    .sort((a, b) => b.gcs - a.gcs)
})

const canDownload = computed(() => props.jobXId != null && props.jobYId != null)
const downloading = ref(false)
async function onDownload() {
  if (!canDownload.value || downloading.value) return
  downloading.value = true
  try {
    await downloadGeneConcordanceCsv(props.jobXId!, props.jobYId!, props.groupX, props.groupY)
  } finally {
    downloading.value = false
  }
}

// Render the lollipop chart with Plotly. Re-runs when topPathways or container change.
function renderLollipop() {
  if (!lollipopDiv.value) return
  if (!topPathways.value.length) {
    Plotly.purge(lollipopDiv.value)
    return
  }

  // Reverse so top-ranked pathway sits at the top of the chart (Plotly bottom-up)
  const rows = [...topPathways.value].reverse()

  // Stem (line) trace
  const stems = {
    x: rows.flatMap(r => [0, r.pgcs_mean!, null]),
    y: rows.flatMap(r => [r.pathway, r.pathway, r.pathway]),
    mode: 'lines' as const,
    type: 'scatter' as const,
    line: { color: '#cbd5e1', width: 1.5 },
    showlegend: false,
    hoverinfo: 'skip' as const,
  }

  // Lollipop heads, colored by sign (concordant=teal, discordant=rose)
  const heads = {
    x: rows.map(r => r.pgcs_mean!),
    y: rows.map(r => r.pathway),
    mode: 'markers' as const,
    type: 'scatter' as const,
    marker: {
      size: 12,
      color: rows.map(r => (r.pgcs_mean! >= 0 ? '#10b981' : '#e11d48')),
      line: { color: '#ffffff', width: 1 },
    },
    text: rows.map(r =>
      `${r.pathway}<br>PGCS_mean: ${r.pgcs_mean?.toFixed(3)}<br>` +
      `${r.n_concordant} concordant / ${r.n_discordant} discordant / ${r.n_unique} unique<br>` +
      `Gene overlap: ${(r.gene_overlap * 100).toFixed(0)}%`,
    ),
    hoverinfo: 'text' as const,
    showlegend: false,
  }

  const layout = {
    xaxis: {
      title: 'Pathway Gene Concordance Score (PGCS, mean)',
      gridcolor: '#e2e8f0',
      zeroline: true,
      zerolinecolor: '#94a3b8',
      zerolinewidth: 1.5,
    },
    yaxis: {
      automargin: true,
      tickfont: { size: 10 },
    },
    plot_bgcolor: '#ffffff',
    paper_bgcolor: '#ffffff',
    font: { family: 'Inter', size: 11, color: '#334155' },
    margin: { t: 10, r: 20, b: 50, l: 220 },
    height: Math.max(280, 28 * rows.length + 80),
    hovermode: 'closest' as const,
  }

  Plotly.newPlot(lollipopDiv.value, [stems, heads], layout, {
    responsive: true,
    displayModeBar: false,
  })

  // Click on a lollipop → select that pathway
  ;(lollipopDiv.value as any).on('plotly_click', (ev: any) => {
    const pw = ev?.points?.[0]?.y
    if (typeof pw === 'string') selectedPathway.value = pw
  })
}

watch(topPathways, () => { void nextTick(renderLollipop) })
onMounted(() => { void nextTick(renderLollipop) })
onUnmounted(() => {
  if (lollipopDiv.value) Plotly.purge(lollipopDiv.value)
})
</script>

<template>
  <div class="space-y-4">
    <!-- Header + export -->
    <div class="flex items-center justify-between gap-3">
      <div>
        <h3 class="text-base font-bold text-slate-900">Gene Concordance</h3>
        <p class="text-xs text-slate-500">
          GCS = (FC<sub>x</sub> × FC<sub>y</sub>) / (1 + |FC<sub>x</sub> − FC<sub>y</sub>|).
          Concordant = same direction; discordant = opposite; unique = DE in only one group.
        </p>
      </div>
      <button
        v-if="canDownload && data"
        type="button"
        :disabled="downloading"
        @click="onDownload"
        class="btn btn-sm btn-ghost flex items-center gap-1.5 text-xs disabled:opacity-50"
        title="Download gene-level GCS as CSV"
      >
        <svg class="w-4 h-4 text-blue-600" viewBox="0 0 20 20" fill="currentColor">
          <path d="M13.75 7h-3v5.296l1.943-2.048a.75.75 0 011.114 1.004l-3.25 3.5a.75.75 0 01-1.114 0l-3.25-3.5a.75.75 0 111.114-1.004l1.943 2.048V7h-3A2.25 2.25 0 004 9.25v7.5A2.25 2.25 0 006.25 19h7.5A2.25 2.25 0 0016 16.75v-7.5A2.25 2.25 0 0013.75 7z" />
        </svg>
        {{ downloading ? 'Downloading…' : 'Download CSV' }}
      </button>
    </div>

    <!-- Loading / error / empty -->
    <div v-if="loading" class="card p-6 text-center text-sm text-slate-500">
      Computing gene concordance…
    </div>
    <div v-else-if="error" class="card p-4 border-rose-200 bg-rose-50 text-sm text-rose-700">
      <div class="font-medium mb-1">Could not load gene concordance</div>
      <div class="text-xs">{{ error }}</div>
      <p v-if="error.includes('de_genes')" class="text-xs mt-2 text-rose-600">
        Tip: re-run both groups' analyses so the parsed DE data is stored alongside the results.
      </p>
    </div>
    <div v-else-if="!data" class="card p-6 text-center text-sm text-slate-500">
      Select two groups to compute gene concordance.
    </div>
    <div v-else-if="data.n_shared_pathways === 0" class="card p-6 text-center text-sm text-slate-500">
      No prioritized pathways are shared between {{ data.group_x }} and {{ data.group_y }}.
    </div>

    <!-- Main display -->
    <template v-else>
      <!-- All super-pathways with shared genes. Click a card to filter the
           lollipop to that SP. Sorted by |sp_pgcs_mean| desc on the backend. -->
      <div class="grid grid-cols-2 sm:grid-cols-3 lg:grid-cols-4 gap-2 max-h-[420px] overflow-y-auto pr-1">
        <button
          v-for="sp in data.sp_aggregate"
          :key="sp.super_pathway"
          type="button"
          class="card p-3 text-left transition hover:border-blue-400 hover:shadow-sm focus:outline-none focus:ring-2 focus:ring-blue-300"
          :class="selectedSp === sp.super_pathway ? 'ring-2 ring-blue-500 border-blue-400 bg-blue-50/40' : ''"
          :title="selectedSp === sp.super_pathway ? 'Click again to clear filter' : `Filter lollipop to ${sp.super_pathway}`"
          @click="toggleSp(sp.super_pathway)"
        >
          <div class="text-[10px] font-semibold text-slate-400 uppercase tracking-wider truncate">
            {{ sp.super_pathway }}
          </div>
          <div class="mt-1 text-lg font-bold" :class="sp.sp_pgcs_mean! >= 0 ? 'text-emerald-600' : 'text-rose-600'">
            {{ sp.sp_pgcs_mean?.toFixed(3) ?? '—' }}
          </div>
          <div class="mt-1 flex gap-2 text-[10px]">
            <span class="text-emerald-600">{{ sp.n_concordant }}↑</span>
            <span class="text-rose-600">{{ sp.n_discordant }}↓</span>
            <span class="text-slate-400">{{ sp.n_unique }}∅</span>
          </div>
          <div class="text-[10px] text-slate-400 mt-0.5">
            {{ sp.n_pathways }} pathway{{ sp.n_pathways === 1 ? '' : 's' }}
          </div>
        </button>
      </div>

      <!-- Lollipop + gene table side by side -->
      <div class="grid grid-cols-1 lg:grid-cols-2 gap-4">
        <!-- Lollipop -->
        <div class="card p-4">
          <div class="flex items-center justify-between mb-2 gap-2">
            <div class="text-sm font-semibold text-slate-800">
              Top pathways by |PGCS|
              <span v-if="selectedSp" class="text-blue-600">— {{ selectedSp }}</span>
              <span class="text-slate-400 font-normal text-xs ml-1">(click a bar to view genes)</span>
            </div>
            <button
              v-if="selectedSp"
              type="button"
              class="text-[11px] text-blue-600 hover:underline whitespace-nowrap"
              @click="selectedSp = ''"
              title="Show top pathways across all super-pathways"
            >
              clear filter
            </button>
          </div>
          <div v-if="!topPathways.length" class="text-sm text-slate-400 text-center py-8">
            No pathways with a PGCS in {{ selectedSp || 'this comparison' }}.
          </div>
          <div ref="lollipopDiv" class="w-full" />
        </div>

        <!-- Gene table for selected pathway -->
        <div class="card p-4">
          <div class="text-sm font-semibold text-slate-800 mb-2">
            <span v-if="selectedPathway">{{ selectedPathway }}</span>
            <span v-else class="text-slate-400">No pathway selected</span>
          </div>
          <div v-if="selectedGenes.length" class="overflow-x-auto" style="max-height: 480px;">
            <table class="w-full text-xs">
              <thead class="bg-slate-50 sticky top-0">
                <tr class="text-left text-slate-500">
                  <th class="px-2 py-1.5 font-medium">Gene</th>
                  <th class="px-2 py-1.5 font-medium text-right">FC<sub>{{ data.group_x }}</sub></th>
                  <th class="px-2 py-1.5 font-medium text-right">FC<sub>{{ data.group_y }}</sub></th>
                  <th class="px-2 py-1.5 font-medium text-right">GCS</th>
                  <th class="px-2 py-1.5 font-medium">Type</th>
                </tr>
              </thead>
              <tbody>
                <tr
                  v-for="g in selectedGenes"
                  :key="g.gene"
                  class="border-t border-slate-100"
                  :class="{ 'opacity-60': g.is_weak }"
                >
                  <td class="px-2 py-1 font-medium text-slate-700">{{ g.gene }}</td>
                  <td class="px-2 py-1 font-mono text-right" :class="g.fc_g1 >= 0 ? 'text-rose-600' : 'text-indigo-600'">
                    {{ g.fc_g1.toFixed(2) }}
                  </td>
                  <td class="px-2 py-1 font-mono text-right" :class="g.fc_g2 >= 0 ? 'text-rose-600' : 'text-indigo-600'">
                    {{ g.fc_g2.toFixed(2) }}
                  </td>
                  <td class="px-2 py-1 font-mono text-right font-semibold" :class="g.gcs >= 0 ? 'text-emerald-600' : 'text-rose-600'">
                    {{ g.gcs.toFixed(3) }}
                  </td>
                  <td class="px-2 py-1">
                    <span
                      class="text-[10px] px-1.5 py-0.5 rounded"
                      :class="{
                        'bg-emerald-100 text-emerald-700': g.concordance_type === 'concordant',
                        'bg-rose-100 text-rose-700': g.concordance_type === 'discordant',
                        'bg-slate-100 text-slate-500': g.concordance_type === 'unique',
                      }"
                    >{{ g.concordance_type }}</span>
                  </td>
                </tr>
              </tbody>
            </table>
          </div>
          <div v-else class="text-sm text-slate-400 text-center py-8">
            Click a pathway in the lollipop to view genes.
          </div>
        </div>
      </div>
    </template>
  </div>
</template>
