<script setup lang="ts">
import { ref, computed, watch, nextTick } from 'vue'
import { useAnalysisStore } from '@/stores/analysis'
import { useAnalysisFilters } from '@/composables/useAnalysisFilters'
import type { PathwaySummaryRow, HierarchyRow } from '@/types'

const props = defineProps<{
  navigateTo?: { pathway: PathwaySummaryRow; ts: number } | null
}>()

const store = useAnalysisStore()
const { filteredData, qcData } = useAnalysisFilters()

// Search
const searchQuery = ref('')
const searchFocused = ref(false)

// Tree state
const expandedP1 = ref<Set<string>>(new Set())
const expandedC1 = ref<Set<string>>(new Set())
const selectedPathway = ref<string | null>(null)

// Detail panel
const detailPathway = ref<PathwaySummaryRow | null>(null)

// Build the 3-tier tree from hierarchy + enrichment data
interface TreeCAll {
  name: string
  id: string
  genes: number
  enriched: boolean
  row: PathwaySummaryRow | null
}
interface TreeC1 {
  name: string
  id: string
  children: TreeCAll[]
  totalGenes: number
}
interface TreeP1 {
  name: string
  id: string
  children: TreeC1[]
  totalGenes: number
  totalPathways: number
}

const tree = computed<TreeP1[]>(() => {
  const activeData = store.activeResults
  if (!activeData) return []

  const hierarchy = activeData.hierarchy
  if (!hierarchy?.length) return []

  // CASE-INSENSITIVE LOOKUP: the hierarchy CSV stores pathway / super-pathway /
  // sub-pathway names in ALL CAPS (e.g. "INTRINSIC PATHWAY FOR APOPTOSIS"),
  // while the GMT-derived summary preserves Reactome's original casing
  // (e.g. "Intrinsic Pathway for Apoptosis"). Without normalisation, every
  // tree node's enrichment lookup misses and every pathway falls through to
  // the synthesised "No DE genes" stub regardless of which group is active.
  const enrichedMap = new Map<string, PathwaySummaryRow>()
  for (const row of qcData.value) {
    enrichedMap.set(row.pathway.toUpperCase(), row)
  }

  // Build tree from hierarchy
  const p1Map = new Map<string, { name: string; id: string; c1Map: Map<string, { name: string; id: string; calls: { name: string; id: string }[] }> }>()

  for (const row of hierarchy) {
    const p1Name = row['P1.Name'] || row['P1_Name'] || row['P1']
    const p1Id = row['P1'] || p1Name
    const c1Name = row['C1.Name'] || row['C1_Name'] || row['C1']
    const c1Id = row['C1'] || c1Name
    const callName = row['CAll.Name'] || row['CAll_Name'] || row['CAll']
    const callId = row['CAll'] || callName

    if (!p1Name || !c1Name || !callName) continue

    if (!p1Map.has(p1Name)) {
      p1Map.set(p1Name, { name: p1Name, id: p1Id, c1Map: new Map() })
    }
    const p1 = p1Map.get(p1Name)!
    if (!p1.c1Map.has(c1Name)) {
      p1.c1Map.set(c1Name, { name: c1Name, id: c1Id, calls: [] })
    }
    p1.c1Map.get(c1Name)!.calls.push({ name: callName, id: callId })
  }

  // Convert to tree array
  const result: TreeP1[] = []
  for (const [, p1] of [...p1Map.entries()].sort((a, b) => a[0].localeCompare(b[0]))) {
    const children: TreeC1[] = []
    let totalPathways = 0
    let totalGenes = 0

    for (const [, c1] of [...p1.c1Map.entries()].sort((a, b) => a[0].localeCompare(b[0]))) {
      const callChildren: TreeCAll[] = []
      let c1Genes = 0

      for (const call of c1.calls.sort((a, b) => a.name.localeCompare(b.name))) {
        const enrichRow = enrichedMap.get(call.name.toUpperCase()) || null
        const geneCount = enrichRow?.n_pathway_genes ?? 0
        // Prefer the enriched row's display casing when we have it; only fall
        // back to the hierarchy CSV's all-caps name for non-enriched leaves.
        const displayName = enrichRow?.pathway || call.name
        callChildren.push({
          name: displayName,
          id: call.id,
          genes: geneCount,
          enriched: enrichRow !== null,
          row: enrichRow,
        })
        c1Genes += geneCount
        totalPathways++
      }

      children.push({
        name: c1.name,
        id: c1.id,
        children: callChildren,
        totalGenes: c1Genes,
      })
      totalGenes += c1Genes
    }

    result.push({
      name: p1.name,
      id: p1.id,
      children,
      totalGenes,
      totalPathways,
    })
  }

  return result
})

// Search results
const searchResults = computed(() => {
  const q = searchQuery.value.trim().toLowerCase()
  if (!q || q.length < 2) return []

  const results: { type: 'pathway' | 'gene'; pathway: string; p1: string; c1: string; gene?: string }[] = []

  for (const p1 of tree.value) {
    for (const c1 of p1.children) {
      for (const call of c1.children) {
        // Match pathway name
        if (call.name.toLowerCase().includes(q)) {
          results.push({ type: 'pathway', pathway: call.name, p1: p1.name, c1: c1.name })
        }
        // Match gene names
        if (call.row) {
          const allGenes = call.row.all_DE_genes?.split(';') || []
          for (const gene of allGenes) {
            if (gene.toLowerCase().includes(q)) {
              results.push({ type: 'gene', pathway: call.name, p1: p1.name, c1: c1.name, gene })
              break
            }
          }
        }
        if (results.length >= 50) break
      }
      if (results.length >= 50) break
    }
    if (results.length >= 50) break
  }

  return results
})

// Stats
const stats = computed(() => {
  const p1Count = tree.value.length
  const c1Count = tree.value.reduce((s, p) => s + p.children.length, 0)
  const callCount = tree.value.reduce((s, p) => s + p.totalPathways, 0)
  const geneCount = new Set(qcData.value.flatMap(r => r.all_DE_genes?.split(';') || [])).size
  return { p1Count, c1Count, callCount, geneCount }
})

// Toggle functions
function toggleP1(name: string) {
  const s = new Set(expandedP1.value)
  if (s.has(name)) s.delete(name)
  else s.add(name)
  expandedP1.value = s
}

function toggleC1(key: string) {
  const s = new Set(expandedC1.value)
  if (s.has(key)) s.delete(key)
  else s.add(key)
  expandedC1.value = s
}

function expandAll() {
  expandedP1.value = new Set(tree.value.map(p => p.name))
  const c1Keys = new Set<string>()
  for (const p1 of tree.value) {
    for (const c1 of p1.children) {
      c1Keys.add(`${p1.name}|${c1.name}`)
    }
  }
  expandedC1.value = c1Keys
}

function collapseAll() {
  expandedP1.value = new Set()
  expandedC1.value = new Set()
}

// Select pathway and show detail
function selectPathway(call: TreeCAll, p1Name: string, c1Name: string) {
  selectedPathway.value = call.name

  // Find the matching row: enriched data first, then unfiltered summary, then synthesize a stub
  // so that pathways which had no DE genes still display their identity in the right panel.
  // Comparisons are case-insensitive — see the long comment in tree.value.
  const callKey = call.name.toUpperCase()
  const row =
    call.row
    || qcData.value.find(r => r.pathway.toUpperCase() === callKey)
    || store.activeResults?.summary_all?.find((r: PathwaySummaryRow) => r.pathway.toUpperCase() === callKey)
    || synthesizePathwayStub(call, p1Name, c1Name)
  detailPathway.value = row
}

// Build a placeholder row for pathways that have no enrichment data (no DE genes in user's set).
// Only the identity fields are meaningful; the template hides enrichment metrics for these rows.
function synthesizePathwayStub(call: TreeCAll, p1Name: string, c1Name: string): PathwaySummaryRow {
  return {
    group: '—',
    pathway: call.name,
    super_pathway: p1Name,
    sub_pathway: c1Name,
    n_de_genes_up: 0,
    n_de_genes_down: 0,
    n_de_genes_total: 0,
    n_pathway_genes: call.genes,
    gene_ratio: 0,
    gene_ratio_up: 0,
    gene_ratio_down: 0,
    afc: 0,
    afc_up: null,
    afc_down: null,
    agr: 0,
    pis: null,
    up_DE_genes: null,
    down_DE_genes: null,
    all_DE_genes: null,
  }
}

function closeDetail() {
  detailPathway.value = null
  selectedPathway.value = null
}

// Navigate to search result
function navigateToResult(result: { pathway: string; p1: string; c1: string }) {
  searchQuery.value = ''
  expandToPathway(result.p1, result.c1, result.pathway, null)
}

// Expand tree to a specific pathway, optionally with a known row.
// All comparisons are case-insensitive: callers may pass mixed-case names from
// the summary while the tree's underlying hierarchy CSV is uppercase (or vice
// versa for super_pathway / sub_pathway after the recent enrichment.py fix).
function expandToPathway(p1Name: string, c1Name: string, pathwayName: string, knownRow?: PathwaySummaryRow | null) {
  const p1Up = p1Name.toUpperCase()
  const c1Up = c1Name.toUpperCase()
  const pwUp = pathwayName.toUpperCase()

  let foundP1 = ''
  let foundC1 = ''
  let foundCall: TreeCAll | null = null

  for (const p1 of tree.value) {
    if (p1.name.toUpperCase() === p1Up) {
      for (const c1 of p1.children) {
        if (c1.name.toUpperCase() === c1Up) {
          const call = c1.children.find(c => c.name.toUpperCase() === pwUp)
          if (call) {
            foundP1 = p1.name; foundC1 = c1.name; foundCall = call
            break
          }
        }
      }
      if (foundCall) break
    }
  }

  // Fallback: scan entire tree for this pathway name
  if (!foundCall) {
    for (const p1 of tree.value) {
      for (const c1 of p1.children) {
        const call = c1.children.find(c => c.name.toUpperCase() === pwUp)
        if (call) {
          foundP1 = p1.name; foundC1 = c1.name; foundCall = call
          break
        }
      }
      if (foundCall) break
    }
  }

  // Expand the tree nodes
  const p1Key = foundP1 || p1Name
  const c1Key = foundC1 || c1Name
  expandedP1.value = new Set([...expandedP1.value, p1Key])
  expandedC1.value = new Set([...expandedC1.value, `${p1Key}|${c1Key}`])
  // Use the tree's actual display name when we resolved one, so the highlight
  // matches the [data-pathway] attribute we render against.
  selectedPathway.value = foundCall?.name ?? pathwayName

  // Set detail panel — use the known row if provided, or the tree's row, or search qcData
  if (knownRow) {
    detailPathway.value = knownRow
  } else if (foundCall?.row) {
    detailPathway.value = foundCall.row
  } else {
    const match = qcData.value.find(r => r.pathway.toUpperCase() === pwUp)
      || store.activeResults?.summary_all?.find((r: PathwaySummaryRow) => r.pathway.toUpperCase() === pwUp)
      || null
    detailPathway.value = match
  }

  // Scroll into view
  nextTick(() => {
    const el = document.querySelector(`[data-pathway="${CSS.escape(selectedPathway.value ?? pathwayName)}"]`)
    el?.scrollIntoView({ behavior: 'smooth', block: 'center' })
  })
}

// Gene parsing helpers
function getUpGenes(row: PathwaySummaryRow): string[] {
  return row.up_DE_genes?.split(';').filter(Boolean) || []
}

function getDownGenes(row: PathwaySummaryRow): string[] {
  return row.down_DE_genes?.split(';').filter(Boolean) || []
}

// Stage filtering info
function getStageInfo(row: PathwaySummaryRow) {
  const s1Pass = (row.n_pathway_genes >= 10) && (row.n_de_genes_total >= 2)
  const s2Pass = (row.agr >= store.agrThreshold) && (Math.abs(row.afc) >= store.afcThreshold)
  const prioritized = filteredData.value.some(r => r.pathway === row.pathway && r.group === row.group)
  return {
    s1: { pass: s1Pass, genes: row.n_pathway_genes, de: row.n_de_genes_total },
    s2: { pass: s2Pass, agr: row.agr, afc: Math.abs(row.afc), agrFloor: store.agrThreshold, afcFloor: store.afcThreshold },
    s3: { pass: prioritized },
  }
}

// Super-pathway color palette
const SP_COLORS = [
  '#6366f1', '#8b5cf6', '#a855f7', '#d946ef', '#ec4899',
  '#f43f5e', '#ef4444', '#f97316', '#f59e0b', '#eab308',
  '#84cc16', '#22c55e', '#10b981', '#14b8a6', '#06b6d4',
  '#0ea5e9', '#3b82f6', '#2563eb', '#4f46e5', '#7c3aed',
]

function spColor(name: string): string {
  const allSps = tree.value.map(p => p.name)
  const idx = allSps.indexOf(name)
  return SP_COLORS[idx % SP_COLORS.length]
}

// Watch for navigation from scatter plot — ts field ensures watch fires even for same pathway
watch(() => props.navigateTo?.ts, () => {
  const nav = props.navigateTo
  if (!nav) return
  const pw = nav.pathway
  expandToPathway(pw.super_pathway, pw.sub_pathway, pw.pathway, pw)
})

// When the active group changes, re-resolve detailPathway against the new
// group's data so the right-hand panel reflects the new condition's DE genes
// and metrics. Without this, detailPathway stays frozen on the row captured
// when the user first clicked the pathway, and the only way to refresh is to
// click a different pathway and click back.
watch(
  () => store.selectedGroup,
  () => {
    if (!selectedPathway.value) return
    const key = selectedPathway.value.toUpperCase()
    const fresh =
      qcData.value.find(r => r.pathway.toUpperCase() === key)
      || store.activeResults?.summary_all?.find((r: PathwaySummaryRow) => r.pathway.toUpperCase() === key)
    if (fresh) {
      detailPathway.value = fresh
    } else if (detailPathway.value) {
      // Pathway exists in hierarchy but has no DE genes in the new group.
      // Keep the identity fields, zero out the metrics so the panel shows the
      // amber "No DE genes" notice for this group.
      detailPathway.value = {
        ...detailPathway.value,
        group: '—',
        n_de_genes_up: 0,
        n_de_genes_down: 0,
        n_de_genes_total: 0,
        gene_ratio: 0,
        gene_ratio_up: 0,
        gene_ratio_down: 0,
        afc: 0,
        afc_up: null,
        afc_down: null,
        agr: 0,
        pis: null,
        up_DE_genes: null,
        down_DE_genes: null,
        all_DE_genes: null,
      }
    }
  },
)

function blurSearch() {
  globalThis.setTimeout(() => { searchFocused.value = false }, 200)
}

defineExpose({ expandToPathway })
</script>

<template>
  <div class="space-y-4">
    <!-- Search bar + Stats -->
    <div class="flex flex-col sm:flex-row gap-3">
      <div class="relative flex-1">
        <svg class="absolute left-3 top-1/2 -translate-y-1/2 w-4 h-4 text-slate-400" fill="none" viewBox="0 0 24 24" stroke="currentColor" stroke-width="1.5">
          <path stroke-linecap="round" stroke-linejoin="round" d="M21 21l-5.197-5.197m0 0A7.5 7.5 0 105.196 5.196a7.5 7.5 0 0010.607 10.607z" />
        </svg>
        <input
          v-model="searchQuery"
          type="text"
          class="input pl-9 w-full text-sm"
          placeholder="Search genes or pathways..."
          @focus="searchFocused = true"
          @blur="blurSearch"
        />
        <!-- Search results dropdown -->
        <div
          v-if="searchFocused && searchResults.length > 0"
          class="absolute z-20 top-full left-0 right-0 mt-1 bg-white border border-slate-200 rounded-lg shadow-lg max-h-64 overflow-y-auto"
        >
          <button
            v-for="(r, i) in searchResults"
            :key="i"
            class="w-full px-3 py-2 text-left text-xs hover:bg-slate-50 border-b border-slate-50 last:border-0"
            @mousedown.prevent="navigateToResult(r)"
          >
            <span v-if="r.type === 'gene'" class="inline-block px-1.5 py-0.5 bg-emerald-100 text-emerald-700 rounded text-[10px] font-medium mr-1.5">Gene</span>
            <span v-else class="inline-block px-1.5 py-0.5 bg-blue-100 text-blue-700 rounded text-[10px] font-medium mr-1.5">Pathway</span>
            <span class="text-slate-700">{{ r.gene ? `${r.gene} in ` : '' }}{{ r.pathway }}</span>
            <span class="text-slate-400 ml-1 text-[10px]">{{ r.p1 }} &rsaquo; {{ r.c1 }}</span>
          </button>
        </div>
      </div>

      <!-- Stats badges -->
      <div class="flex items-center gap-2 flex-shrink-0">
        <span class="px-2 py-1 bg-blue-50 text-blue-700 rounded text-[10px] font-medium">{{ stats.p1Count }} Super</span>
        <span class="px-2 py-1 bg-indigo-50 text-indigo-700 rounded text-[10px] font-medium">{{ stats.c1Count }} Sub</span>
        <span class="px-2 py-1 bg-slate-100 text-slate-600 rounded text-[10px] font-medium">{{ stats.callCount }} Pathways</span>
        <span class="px-2 py-1 bg-emerald-50 text-emerald-700 rounded text-[10px] font-medium">{{ stats.geneCount }} Genes</span>
      </div>
    </div>

    <!-- Controls -->
    <div class="flex items-center gap-2">
      <button class="btn btn-sm btn-ghost text-xs" @click="expandAll">Expand All</button>
      <button class="btn btn-sm btn-ghost text-xs" @click="collapseAll">Collapse All</button>
    </div>

    <!-- Split layout: Tree + Detail -->
    <div class="flex gap-4">
      <!-- Tree panel -->
      <div class="flex-1 border border-slate-200 rounded-xl bg-white overflow-y-auto" style="height: calc(100vh - 360px); min-height: 480px;">
        <div v-if="tree.length === 0" class="p-8 text-center text-sm text-slate-400">
          No hierarchy data available. Run an analysis first.
        </div>

        <div v-for="p1 in tree" :key="p1.name" class="border-b border-slate-100 last:border-0">
          <!-- P1 (Super-pathway) header -->
          <button
            class="w-full flex items-center gap-2 px-4 py-2.5 hover:bg-slate-50 transition-colors text-left"
            @click="toggleP1(p1.name)"
          >
            <svg
              class="w-3.5 h-3.5 text-slate-400 transition-transform flex-shrink-0"
              :class="{ 'rotate-90': expandedP1.has(p1.name) }"
              fill="none" viewBox="0 0 24 24" stroke="currentColor" stroke-width="2"
            >
              <path stroke-linecap="round" stroke-linejoin="round" d="M8.25 4.5l7.5 7.5-7.5 7.5" />
            </svg>
            <span class="w-2.5 h-2.5 rounded flex-shrink-0" :style="{ backgroundColor: spColor(p1.name) }" />
            <span class="text-sm font-semibold text-slate-900 truncate">{{ p1.name }}</span>
            <span class="ml-auto flex items-center gap-2 flex-shrink-0">
              <span class="text-[10px] text-slate-400">{{ p1.children.length }} sub</span>
              <span class="text-[10px] text-slate-400">{{ p1.totalPathways }} pw</span>
            </span>
          </button>

          <!-- C1 (Sub-pathway) children -->
          <div v-if="expandedP1.has(p1.name)" class="pl-4 border-l-2 ml-6" :style="{ borderColor: spColor(p1.name) + '40' }">
            <div v-for="c1 in p1.children" :key="c1.name" class="border-b border-slate-50 last:border-0">
              <button
                class="w-full flex items-center gap-2 px-3 py-2 hover:bg-slate-50 transition-colors text-left"
                @click="toggleC1(`${p1.name}|${c1.name}`)"
              >
                <svg
                  class="w-3 h-3 text-slate-400 transition-transform flex-shrink-0"
                  :class="{ 'rotate-90': expandedC1.has(`${p1.name}|${c1.name}`) }"
                  fill="none" viewBox="0 0 24 24" stroke="currentColor" stroke-width="2"
                >
                  <path stroke-linecap="round" stroke-linejoin="round" d="M8.25 4.5l7.5 7.5-7.5 7.5" />
                </svg>
                <span class="w-2 h-2 rounded bg-indigo-300 flex-shrink-0" />
                <span class="text-xs font-medium text-slate-700 truncate">{{ c1.name }}</span>
                <span class="ml-auto text-[10px] text-slate-400 flex-shrink-0">{{ c1.children.length }} pw</span>
              </button>

              <!-- CAll (Pathway) leaves -->
              <div v-if="expandedC1.has(`${p1.name}|${c1.name}`)" class="pl-5 border-l border-slate-100 ml-4">
                <button
                  v-for="call in c1.children"
                  :key="call.name"
                  class="w-full flex items-center gap-2 px-3 py-1.5 text-left transition-colors rounded-md"
                  :class="{
                    'bg-blue-50 ring-1 ring-blue-200': selectedPathway === call.name,
                    'hover:bg-slate-50': selectedPathway !== call.name,
                  }"
                  :data-pathway="call.name"
                  @click="selectPathway(call, p1.name, c1.name)"
                >
                  <span
                    class="w-1.5 h-1.5 rounded-full flex-shrink-0"
                    :class="call.enriched ? 'bg-emerald-500' : 'bg-slate-300'"
                  />
                  <span class="text-xs text-slate-600 truncate">{{ call.name }}</span>
                  <span v-if="call.row" class="ml-auto flex items-center gap-1.5 flex-shrink-0">
                    <span v-if="call.row.n_de_genes_up > 0" class="text-[9px] px-1 py-0.5 rounded bg-rose-100 text-rose-700">{{ call.row.n_de_genes_up }} UP</span>
                    <span v-if="call.row.n_de_genes_down > 0" class="text-[9px] px-1 py-0.5 rounded bg-indigo-100 text-indigo-700">{{ call.row.n_de_genes_down }} DN</span>
                  </span>
                  <span v-else class="ml-auto text-[9px] text-slate-300 flex-shrink-0">{{ call.genes }} genes</span>
                </button>
              </div>
            </div>
          </div>
        </div>
      </div>

      <!-- Detail panel -->
      <div class="w-[380px] flex-shrink-0 border border-slate-200 rounded-xl bg-white overflow-y-auto" style="height: calc(100vh - 360px); min-height: 480px;">
        <!-- Empty state -->
        <div v-if="!detailPathway" class="flex flex-col items-center justify-center h-full p-8 text-center">
          <svg class="w-10 h-10 text-slate-200 mb-3" fill="none" viewBox="0 0 24 24" stroke="currentColor" stroke-width="1">
            <path stroke-linecap="round" stroke-linejoin="round" d="M19.5 14.25v-2.625a3.375 3.375 0 00-3.375-3.375h-1.5A1.125 1.125 0 0113.5 7.125v-1.5a3.375 3.375 0 00-3.375-3.375H8.25m5.231 13.481L15 17.25m-4.5-15H5.625c-.621 0-1.125.504-1.125 1.125v16.5c0 .621.504 1.125 1.125 1.125h12.75c.621 0 1.125-.504 1.125-1.125V11.25a9 9 0 00-9-9zm3.75 11.625a2.625 2.625 0 11-5.25 0 2.625 2.625 0 015.25 0z" />
          </svg>
          <p class="text-sm text-slate-400">Select a pathway from the tree to view its gene-level details.</p>
        </div>

        <!-- Detail content -->
        <div v-else class="p-4 space-y-4">
          <!-- Header -->
          <div class="flex items-start justify-between gap-2">
            <div class="min-w-0">
              <h3 class="text-sm font-bold text-slate-900 leading-tight">{{ detailPathway.pathway }}</h3>
              <p class="text-[10px] text-slate-400 mt-0.5">
                <span :style="{ color: spColor(detailPathway.super_pathway) }">{{ detailPathway.super_pathway }}</span>
                &rsaquo; {{ detailPathway.sub_pathway }}
              </p>
            </div>
            <button class="p-1 hover:bg-slate-100 rounded flex-shrink-0" @click="closeDetail">
              <svg class="w-4 h-4 text-slate-400" fill="none" viewBox="0 0 24 24" stroke="currentColor" stroke-width="2">
                <path stroke-linecap="round" stroke-linejoin="round" d="M6 18L18 6M6 6l12 12" />
              </svg>
            </button>
          </div>

          <!-- Gene summary -->
          <div class="bg-slate-50 rounded-lg p-3">
            <div class="flex items-center justify-between text-xs text-slate-600 mb-2">
              <span>{{ detailPathway.n_pathway_genes }} genes in pathway</span>
              <span class="font-medium">{{ detailPathway.n_de_genes_total }} DE</span>
            </div>
            <div class="flex gap-2">
              <div class="flex-1 bg-rose-50 rounded px-2 py-1.5 text-center">
                <div class="text-lg font-bold text-rose-600">{{ detailPathway.n_de_genes_up }}</div>
                <div class="text-[10px] text-rose-500">UP</div>
              </div>
              <div class="flex-1 bg-indigo-50 rounded px-2 py-1.5 text-center">
                <div class="text-lg font-bold text-indigo-600">{{ detailPathway.n_de_genes_down }}</div>
                <div class="text-[10px] text-indigo-500">DOWN</div>
              </div>
            </div>
          </div>

          <!-- No-DE notice (pathway not enriched in user's DE set) -->
          <div v-if="detailPathway.n_de_genes_total === 0" class="bg-amber-50 border border-amber-200 rounded-lg px-3 py-2 text-xs text-amber-800">
            <div class="font-medium mb-0.5">No DE genes in this pathway</div>
            <div class="text-[11px] text-amber-700">This pathway is in the Reactome hierarchy but none of its genes were differentially expressed in your dataset, so it has no enrichment metrics.</div>
          </div>

          <!-- Enrichment metrics (hidden when there are no DE genes — they would all be zero) -->
          <div v-if="detailPathway.n_de_genes_total > 0" class="space-y-1.5">
            <h4 class="text-[10px] font-bold text-slate-500 uppercase tracking-wider">Enrichment Metrics</h4>
            <div class="grid grid-cols-2 gap-2 text-xs">
              <div class="bg-slate-50 rounded px-2.5 py-2">
                <div class="text-slate-500 text-[10px]">GR-UP</div>
                <div class="font-mono font-medium text-rose-600">{{ detailPathway.gene_ratio_up.toFixed(4) }}</div>
              </div>
              <div class="bg-slate-50 rounded px-2.5 py-2">
                <div class="text-slate-500 text-[10px]">GR-DOWN</div>
                <div class="font-mono font-medium text-indigo-600">{{ detailPathway.gene_ratio_down.toFixed(4) }}</div>
              </div>
              <div class="bg-slate-50 rounded px-2.5 py-2">
                <div class="text-slate-500 text-[10px]">AGR</div>
                <div class="font-mono font-medium text-slate-800">{{ detailPathway.agr.toFixed(4) }}</div>
              </div>
              <div class="bg-slate-50 rounded px-2.5 py-2">
                <div class="text-slate-500 text-[10px]">AFC</div>
                <div class="font-mono font-medium text-slate-800">{{ detailPathway.afc.toFixed(3) }}</div>
              </div>
              <div class="bg-slate-50 rounded px-2.5 py-2">
                <div class="text-slate-500 text-[10px]">AFC-UP</div>
                <div class="font-mono font-medium text-rose-600">{{ detailPathway.afc_up != null ? detailPathway.afc_up.toFixed(3) : '—' }}</div>
              </div>
              <div class="bg-slate-50 rounded px-2.5 py-2">
                <div class="text-slate-500 text-[10px]">AFC-DOWN</div>
                <div class="font-mono font-medium text-indigo-600">{{ detailPathway.afc_down != null ? detailPathway.afc_down.toFixed(3) : '—' }}</div>
              </div>
            </div>
            <div v-if="detailPathway.pis != null" class="bg-slate-50 rounded px-2.5 py-2 text-xs">
              <div class="text-slate-500 text-[10px]">PIS (Impact Score)</div>
              <div class="font-mono font-medium text-slate-900">{{ detailPathway.pis.toFixed(4) }}</div>
            </div>
          </div>

          <!-- 3-Stage filter status (only meaningful when enrichment data exists) -->
          <div v-if="detailPathway.n_de_genes_total > 0" class="space-y-1.5">
            <h4 class="text-[10px] font-bold text-slate-500 uppercase tracking-wider">Filter Stages</h4>
            <div class="space-y-1">
              <div
                v-for="(stage, idx) in [
                  getStageInfo(detailPathway).s1,
                  getStageInfo(detailPathway).s2,
                  getStageInfo(detailPathway).s3,
                ]"
                :key="idx"
                class="flex items-center gap-2 rounded px-2.5 py-1.5 text-xs"
                :class="stage.pass ? 'bg-emerald-50' : 'bg-red-50'"
              >
                <span :class="stage.pass ? 'text-emerald-600' : 'text-red-500'" class="text-sm">{{ stage.pass ? '✓' : '✗' }}</span>
                <span class="text-slate-700 font-medium">Stage {{ idx + 1 }}</span>
                <span class="text-[10px] text-slate-500 ml-auto">
                  <template v-if="idx === 0">{{ (stage as any).genes }} genes, {{ (stage as any).de }} DE</template>
                  <template v-else-if="idx === 1">AGR {{ (stage as any).agr?.toFixed(3) }} / AFC {{ (stage as any).afc?.toFixed(2) }}</template>
                  <template v-else>Percentile filter</template>
                </span>
              </div>
            </div>
          </div>

          <!-- Gene chips -->
          <div class="space-y-1.5">
            <h4 class="text-[10px] font-bold text-slate-500 uppercase tracking-wider">DE Genes</h4>

            <!-- UP genes -->
            <div v-if="getUpGenes(detailPathway).length > 0">
              <div class="text-[10px] text-rose-500 font-medium mb-1">Upregulated ({{ getUpGenes(detailPathway).length }})</div>
              <div class="flex flex-wrap gap-1">
                <span
                  v-for="gene in getUpGenes(detailPathway)"
                  :key="gene"
                  class="inline-block px-1.5 py-0.5 rounded text-[10px] font-medium bg-rose-100 text-rose-700"
                >{{ gene }}</span>
              </div>
            </div>

            <!-- DOWN genes -->
            <div v-if="getDownGenes(detailPathway).length > 0" class="mt-2">
              <div class="text-[10px] text-indigo-500 font-medium mb-1">Downregulated ({{ getDownGenes(detailPathway).length }})</div>
              <div class="flex flex-wrap gap-1">
                <span
                  v-for="gene in getDownGenes(detailPathway)"
                  :key="gene"
                  class="inline-block px-1.5 py-0.5 rounded text-[10px] font-medium bg-indigo-100 text-indigo-700"
                >{{ gene }}</span>
              </div>
            </div>
          </div>

          <!-- Group info (hidden for synthesized stubs where group is '—') -->
          <div v-if="detailPathway.group !== '—'" class="text-[10px] text-slate-400 pt-2 border-t border-slate-100">
            Group: {{ detailPathway.group }}
          </div>
        </div>
      </div>
    </div>
  </div>
</template>
