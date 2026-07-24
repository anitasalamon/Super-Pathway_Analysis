<script setup lang="ts">
import { ref, computed, watch, onMounted, onUnmounted, nextTick } from 'vue'
import { useRouter } from 'vue-router'
import Plotly from 'plotly.js-dist-min'
import { useAnalysisStore } from '@/stores/analysis'
import { useAnalysisFilters } from '@/composables/useAnalysisFilters'
import { useQueryParam } from '@/composables/useUrlState'
import type { PathwaySummaryRow } from '@/types'

const store = useAnalysisStore()
const router = useRouter()
const { filteredData } = useAnalysisFilters()

const UP = '#e11d48'    // rose-600
const DOWN = '#6366f1'  // indigo-500

// Tier-1 super-pathway counts in the shipped Reactome hierarchies, so the
// "of N in the hierarchy" denominator stays honest on a mouse analysis.
const SP_TOTAL: Record<string, number> = { human: 29, mouse: 28 }

const summary = computed(() => store.activeResults?.summary ?? null)
const hasResults = computed(() => store.hasResults && filteredData.value.length > 0)
const groupName = computed(() => store.selectedGroup || store.groups[0] || '')
const spTotal = computed(() => SP_TOTAL[String(summary.value?.species ?? '').toLowerCase()] ?? 29)

// URL state: mirror the active group so /overview?group=X survives a refresh
// and can be pasted to a colleague. My Analyses "Open" hands us exactly this.
const groupParam = ref<string>('')
useQueryParam('group', groupParam)

// Lazy-hydrate a group that's in the user's catalog but not yet loaded into
// combinedResults; without this a pasted link lands on the empty state even
// though the analysis exists server-side.
async function ensureGroupLoaded(g: string): Promise<void> {
  if (!g || store.groups.includes(g)) return
  const meta = store.availableJobs.find(j => j.group_name === g && j.status === 'complete')
  if (!meta) return
  await store.loadJobIntoStore(meta.id)
}

watch(groupParam, async (g) => {
  if (!g || g === store.selectedGroup) return
  await ensureGroupLoaded(g)
  if (store.groups.includes(g)) store.selectedGroup = g
}, { immediate: true })
watch(() => store.selectedGroup, (g) => {
  if ((g ?? '') !== groupParam.value) groupParam.value = g ?? ''
})

// Aggregate prioritized pathways up to super-pathways = the biological themes.
interface SpStat {
  sp: string
  nPathways: number
  nDe: number
  up: number
  down: number
  meanAgr: number
}
const superPathwayStats = computed<SpStat[]>(() => {
  const by = new Map<string, { nPathways: number; nDe: number; up: number; down: number; agr: number }>()
  for (const r of filteredData.value) {
    const b = by.get(r.super_pathway) ?? { nPathways: 0, nDe: 0, up: 0, down: 0, agr: 0 }
    b.nPathways++
    b.nDe += r.n_de_genes_total
    b.up += r.n_de_genes_up
    b.down += r.n_de_genes_down
    b.agr += r.agr
    by.set(r.super_pathway, b)
  }
  return [...by.entries()]
    .map(([sp, b]) => ({ sp, nPathways: b.nPathways, nDe: b.nDe, up: b.up, down: b.down, meanAgr: b.agr / b.nPathways }))
    .sort((a, b) => b.nDe - a.nDe)
})

const topTheme = computed(() => superPathwayStats.value[0]?.sp ?? '')
const maxSpDe = computed(() => Math.max(1, ...superPathwayStats.value.map(s => s.nDe)))

// Top prioritized pathways for the enrichment dot plot.
const topPathways = computed<PathwaySummaryRow[]>(() =>
  [...filteredData.value].sort((a, b) => b.agr - a.agr).slice(0, 15),
)

// Top gene movers from the persisted DE table.
const deGenes = computed(() => store.activeResults?.de_genes ?? [])
const topUp = computed(() => [...deGenes.value].filter(g => g.log2FC > 0).sort((a, b) => b.log2FC - a.log2FC).slice(0, 12))
const topDown = computed(() => [...deGenes.value].filter(g => g.log2FC < 0).sort((a, b) => a.log2FC - b.log2FC).slice(0, 12))

// Width of a split bar segment, safe when the denominator is 0.
function pct(part: number, total: number): string {
  return total > 0 ? (part / total) * 100 + '%' : '0%'
}
const dotDiv = ref<HTMLDivElement>()
function renderDotPlot() {
  if (!dotDiv.value || !topPathways.value.length) return
  const rows = [...topPathways.value].reverse()  // highest AGR at top
  const netUp = rows.map(r => (r.gene_ratio_up + r.gene_ratio_down) >= 0)  // gene_ratio_down is negative
  const trace = {
    type: 'scatter' as const, mode: 'markers' as const,
    x: rows.map(r => r.agr),
    y: rows.map(r => r.pathway),
    text: rows.map(r => `${r.n_de_genes_total} DE genes · AFC ${r.afc.toFixed(2)}`),
    marker: {
      size: rows.map(r => 8 + Math.sqrt(r.n_de_genes_total) * 3),
      color: netUp.map(u => (u ? UP : DOWN)),
      opacity: 0.85, line: { width: 0 },
    },
    hovertemplate: '%{y}<br>AGR %{x:.2f} · %{text}<extra></extra>',
  }
  const layout: any = {
    xaxis: { title: 'Range of Change (AGR)', gridcolor: '#eef2f7', rangemode: 'tozero' },
    yaxis: { automargin: true, tickfont: { size: 10 } },
    margin: { l: 8, r: 20, t: 10, b: 40 },
    height: Math.max(260, rows.length * 26 + 60),
    font: { family: 'Inter, sans-serif', size: 11, color: '#334155' },
    paper_bgcolor: 'white', plot_bgcolor: 'white', showlegend: false,
  }
  Plotly.newPlot(dotDiv.value, [trace], layout, { responsive: true, displayModeBar: false })
}
watch([topPathways], () => void nextTick(renderDotPlot))
onMounted(() => void nextTick(renderDotPlot))
onUnmounted(() => { if (dotDiv.value) Plotly.purge(dotDiv.value) })

function goSuperPathway(sp: string) {
  router.push({ name: 'super-pathways', query: { sp } })
}
function goPathway() {
  router.push({ name: 'pathway-change' })
}
</script>

<template>
  <div class="max-w-6xl mx-auto px-6 py-8">
    <!-- Empty state -->
    <div v-if="!hasResults" class="card p-12 text-center">
      <p class="text-slate-700 font-medium mb-1">No analysis loaded yet</p>
      <p class="text-sm text-slate-500 mb-4">Run an analysis to see the story in your data.</p>
      <router-link to="/upload" class="inline-flex items-center gap-1.5 px-4 py-2 bg-blue-600 text-white text-sm rounded-lg hover:bg-blue-500 transition-colors">
        Upload &amp; Analyze
      </router-link>
    </div>

    <template v-else-if="summary">
      <!-- The story headline -->
      <p class="text-xs font-semibold uppercase tracking-[0.15em] text-blue-600 mb-2">Your data's story</p>
      <h1 class="text-2xl md:text-3xl font-bold text-slate-900 leading-snug mb-2">
        <span class="text-rose-600">{{ summary.n_input_genes_total.toLocaleString() }}</span>
        differentially expressed {{ summary.n_input_genes_total === 1 ? 'gene reshapes' : 'genes reshape' }}
        <span class="text-indigo-600">{{ superPathwayStats.length }}</span>
        biological {{ superPathwayStats.length === 1 ? 'theme' : 'themes' }}.
      </h1>

      <!-- Which comparison this is. With more than one analysis loaded the page
           would otherwise silently show whichever group happened to be active. -->
      <div v-if="groupName" class="flex items-center gap-2 mb-2">
        <span class="text-xs text-slate-400">Comparison:</span>
        <select
          v-if="store.groups.length > 1"
          v-model="store.selectedGroup"
          class="input w-auto text-xs max-w-[22rem]"
        >
          <option v-for="g in store.groups" :key="g" :value="g">{{ g }}</option>
        </select>
        <span v-else class="text-xs font-semibold text-slate-700">{{ groupName }}</span>
      </div>
      <p class="text-slate-500 mb-8">
        The strongest theme is <button class="font-semibold text-slate-800 hover:text-blue-600 underline decoration-dotted" @click="goSuperPathway(topTheme)">{{ topTheme }}</button>.
        Explore below, then drill into any theme.
      </p>

      <!-- Stat tiles -->
      <div class="grid grid-cols-2 md:grid-cols-4 gap-4 mb-10">
        <div class="card p-4">
          <div class="text-2xl font-bold text-slate-900">{{ summary.n_input_genes_total.toLocaleString() }}</div>
          <div class="text-xs text-slate-500 mt-0.5">DE genes</div>
          <div class="mt-2 flex h-1.5 rounded-full overflow-hidden bg-slate-100">
            <div class="bg-rose-500" :style="{ width: pct(summary.n_input_genes_up, summary.n_input_genes_total) }" />
            <div class="bg-indigo-500" :style="{ width: pct(summary.n_input_genes_down, summary.n_input_genes_total) }" />
          </div>
          <div class="mt-1 flex justify-between text-[10px]"><span class="text-rose-600">{{ summary.n_input_genes_up.toLocaleString() }} up</span><span class="text-indigo-600">{{ summary.n_input_genes_down.toLocaleString() }} down</span></div>
        </div>
        <div class="card p-4">
          <div class="text-2xl font-bold text-slate-900">{{ superPathwayStats.length }}</div>
          <div class="text-xs text-slate-500 mt-0.5">Super-pathways changed</div>
          <div class="text-[10px] text-slate-400 mt-2">of {{ spTotal }} in the hierarchy</div>
        </div>
        <div class="card p-4">
          <div class="text-2xl font-bold text-slate-900">{{ summary.n_pathways_stage2.toLocaleString() }}</div>
          <div class="text-xs text-slate-500 mt-0.5">Enriched pathways</div>
          <div class="text-[10px] text-slate-400 mt-2">{{ filteredData.length }} prioritized</div>
        </div>
        <div class="card p-4">
          <div class="text-2xl font-bold text-slate-900">{{ summary.species }}</div>
          <div class="text-xs text-slate-500 mt-0.5">Species</div>
          <div class="text-[10px] text-slate-400 mt-2">Reactome {{ summary.reactome_ver }} · padj &lt; {{ summary.padj_thresh }}</div>
        </div>
      </div>

      <!-- Top themes (super-pathways) -->
      <div class="mb-10">
        <h2 class="text-sm font-bold text-slate-900 mb-3">Biological themes driving the change</h2>
        <div class="space-y-1.5">
          <button
            v-for="s in superPathwayStats.slice(0, 10)"
            :key="s.sp"
            class="w-full text-left group flex items-center gap-3 px-2 py-1.5 rounded-md hover:bg-slate-50"
            @click="goSuperPathway(s.sp)"
          >
            <span class="w-52 shrink-0 text-xs text-slate-700 group-hover:text-blue-600 truncate" :title="s.sp">{{ s.sp }}</span>
            <div class="flex-1 flex h-4 rounded overflow-hidden bg-slate-100" :style="{ maxWidth: (s.nDe / maxSpDe * 100) + '%' }">
              <div class="bg-rose-500" :style="{ width: (s.up / (s.up + s.down || 1) * 100) + '%' }" :title="`${s.up} up`" />
              <div class="bg-indigo-500" :style="{ width: (s.down / (s.up + s.down || 1) * 100) + '%' }" :title="`${s.down} down`" />
            </div>
            <span class="text-[11px] text-slate-400 w-28 text-right shrink-0">{{ s.nDe }} genes · {{ s.nPathways }} pw</span>
          </button>
        </div>
        <p class="text-[11px] text-slate-400 mt-2">Bar length = DE genes in the theme; <span class="text-rose-600">rose</span> up / <span class="text-indigo-600">indigo</span> down. Click a theme to explore its pathways.</p>
      </div>

      <div class="grid grid-cols-1 lg:grid-cols-2 gap-8">
        <!-- Enrichment dot plot -->
        <div>
          <div class="flex items-center justify-between mb-3">
            <h2 class="text-sm font-bold text-slate-900">Top enriched pathways</h2>
            <button class="text-xs text-blue-600 hover:underline" @click="goPathway">all pathways →</button>
          </div>
          <div class="card p-3"><div ref="dotDiv" class="w-full" /></div>
          <p class="text-[11px] text-slate-400 mt-1">Dot size = # DE genes; color = net direction.</p>
        </div>

        <!-- Top gene movers -->
        <div>
          <h2 class="text-sm font-bold text-slate-900 mb-3">Biggest gene changes</h2>
          <!-- Analyses run before gene-level results were persisted have no
               de_genes table; show why the panel is empty rather than two
               headings with nothing under them. -->
          <div v-if="!deGenes.length" class="card p-6 text-center">
            <p class="text-xs text-slate-500">
              Gene-level results weren't saved with this analysis. Re-run it to see the
              biggest movers here.
            </p>
          </div>
          <div v-else class="grid grid-cols-2 gap-3">
            <div class="card p-3">
              <div class="text-[11px] font-semibold text-rose-600 mb-2">Most up</div>
              <div class="space-y-1">
                <div v-for="g in topUp" :key="g.gene" class="flex items-center justify-between text-xs">
                  <span class="font-medium text-slate-700 truncate" :title="g.gene">{{ g.gene }}</span>
                  <span class="font-mono text-rose-600">+{{ g.log2FC.toFixed(1) }}</span>
                </div>
              </div>
            </div>
            <div class="card p-3">
              <div class="text-[11px] font-semibold text-indigo-600 mb-2">Most down</div>
              <div class="space-y-1">
                <div v-for="g in topDown" :key="g.gene" class="flex items-center justify-between text-xs">
                  <span class="font-medium text-slate-700 truncate" :title="g.gene">{{ g.gene }}</span>
                  <span class="font-mono text-indigo-600">{{ g.log2FC.toFixed(1) }}</span>
                </div>
              </div>
            </div>
          </div>
          <p class="text-[11px] text-slate-400 mt-1">log2 fold-change of the strongest movers. Search any gene in the <router-link :to="{ name: 'pathway-change' }" class="text-blue-600 hover:underline">Pathway &amp; Gene Browser</router-link>.</p>
        </div>
      </div>
    </template>

    <!-- Results are loaded but the summary block is missing; without this the
         page would render as blank padding. -->
    <div v-else class="card p-12 text-center">
      <p class="text-slate-700 font-medium mb-1">This analysis has no summary</p>
      <p class="text-sm text-slate-500 mb-4">Its results are incomplete. Try re-running it, or pick another analysis.</p>
      <router-link to="/analyses" class="inline-flex items-center gap-1.5 px-4 py-2 bg-blue-600 text-white text-sm rounded-lg hover:bg-blue-500 transition-colors">
        My Analyses
      </router-link>
    </div>
  </div>
</template>
