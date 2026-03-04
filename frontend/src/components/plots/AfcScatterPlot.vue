<script setup lang="ts">
import { ref, watch, onMounted, onUnmounted } from 'vue'
import Plotly from 'plotly.js-dist-min'
import type { PathwaySummaryRow } from '@/types'

const props = withDefaults(defineProps<{
  qcData: PathwaySummaryRow[]
  enrichedData: PathwaySummaryRow[]
  prioritizedData: PathwaySummaryRow[]
  agrThreshold: number
  afcThreshold: number
  percentileCutoffs: { agr: number; afc: number }
  showCentroids?: boolean
  colorMap?: Record<string, string> | null
}>(), {
  showCentroids: false,
  colorMap: null,
})

const emit = defineEmits<{
  select: [pathways: PathwaySummaryRow[]]
  click: [pathway: PathwaySummaryRow]
}>()

const plotDiv = ref<HTMLDivElement>()

// Categorical palette for super-pathways
const SP_COLORS = [
  '#6366f1', '#8b5cf6', '#a855f7', '#d946ef', '#ec4899',
  '#f43f5e', '#ef4444', '#f97316', '#f59e0b', '#eab308',
  '#84cc16', '#22c55e', '#10b981', '#14b8a6', '#06b6d4',
  '#0ea5e9', '#3b82f6', '#2563eb', '#4f46e5', '#7c3aed',
  '#9333ea', '#c026d3', '#db2777', '#e11d48', '#dc2626',
  '#ea580c', '#d97706', '#ca8a04', '#65a30d',
]

function getSuperPathwayColor(sp: string, allSps: string[]): string {
  if (props.colorMap && props.colorMap[sp]) return props.colorMap[sp]
  const idx = allSps.indexOf(sp)
  return SP_COLORS[idx % SP_COLORS.length]
}

function render() {
  if (!plotDiv.value) return

  // Collect all super-pathways for consistent coloring
  const allSps = Array.from(new Set(props.qcData.map(r => r.super_pathway))).sort()

  // Build sets for fast lookup
  const enrichedKeys = new Set(props.enrichedData.map(r => `${r.group}|${r.pathway}`))
  const prioritizedKeys = new Set(props.prioritizedData.map(r => `${r.group}|${r.pathway}`))

  // Layer 1: QC-passed but NOT enriched (gray)
  const grayRows = props.qcData.filter(r => !enrichedKeys.has(`${r.group}|${r.pathway}`))

  // Layer 2: Enriched but NOT prioritized (colored, faded)
  const coloredRows = props.enrichedData.filter(r => !prioritizedKeys.has(`${r.group}|${r.pathway}`))

  // Layer 3: Prioritized (colored, bold)
  const highlightRows = props.prioritizedData

  const traces: any[] = []

  // Layer 1: Gray background dots
  if (grayRows.length > 0) {
    traces.push({
      x: grayRows.map(r => r.agr),
      y: grayRows.map(r => Math.abs(r.afc)),
      text: grayRows.map(r => `${r.pathway}<br>SP: ${r.super_pathway}<br>AGR: ${r.agr.toFixed(3)}<br>AFC: ${Math.abs(r.afc).toFixed(2)}`),
      customdata: grayRows,
      mode: 'markers',
      type: 'scatter',
      name: 'QC-passed',
      marker: {
        color: '#cbd5e1',
        size: 6,
        opacity: 0.3,
      },
      hovertemplate: '%{text}<extra>QC-passed</extra>',
    })
  }

  // Layer 2: Enriched (colored by super-pathway, faded)
  if (coloredRows.length > 0) {
    traces.push({
      x: coloredRows.map(r => r.agr),
      y: coloredRows.map(r => Math.abs(r.afc)),
      text: coloredRows.map(r => `${r.pathway}<br>SP: ${r.super_pathway}<br>AGR: ${r.agr.toFixed(3)}<br>AFC: ${Math.abs(r.afc).toFixed(2)}`),
      customdata: coloredRows,
      mode: 'markers',
      type: 'scatter',
      name: 'Enriched',
      marker: {
        color: coloredRows.map(r => getSuperPathwayColor(r.super_pathway, allSps)),
        size: 8,
        opacity: 0.5,
      },
      hovertemplate: '%{text}<extra>Enriched</extra>',
    })
  }

  // Layer 3: Prioritized (colored by super-pathway, bold)
  if (highlightRows.length > 0) {
    traces.push({
      x: highlightRows.map(r => r.agr),
      y: highlightRows.map(r => Math.abs(r.afc)),
      text: highlightRows.map(r => `${r.pathway}<br>SP: ${r.super_pathway}<br>AGR: ${r.agr.toFixed(3)}<br>AFC: ${Math.abs(r.afc).toFixed(2)}<br>DE: ${r.n_de_genes_total}`),
      customdata: highlightRows,
      mode: 'markers',
      type: 'scatter',
      name: 'Prioritized',
      marker: {
        color: highlightRows.map(r => getSuperPathwayColor(r.super_pathway, allSps)),
        size: highlightRows.map(r => Math.max(8, Math.min(22, r.n_de_genes_total))),
        opacity: 0.9,
        line: { color: '#ffffff', width: 0.5 },
      },
      hovertemplate: '%{text}<extra>Prioritized</extra>',
    })
  }

  // Centroids per super-pathway (if enabled)
  if (props.showCentroids) {
    const spGroups = new Map<string, { agrSum: number; afcSum: number; count: number }>()
    for (const r of props.prioritizedData) {
      const entry = spGroups.get(r.super_pathway) || { agrSum: 0, afcSum: 0, count: 0 }
      entry.agrSum += r.agr
      entry.afcSum += Math.abs(r.afc)
      entry.count++
      spGroups.set(r.super_pathway, entry)
    }
    const centroidSps: string[] = []
    const centroidX: number[] = []
    const centroidY: number[] = []
    const centroidColors: string[] = []
    for (const [sp, g] of spGroups) {
      centroidSps.push(sp)
      centroidX.push(g.agrSum / g.count)
      centroidY.push(g.afcSum / g.count)
      centroidColors.push(getSuperPathwayColor(sp, allSps))
    }
    traces.push({
      x: centroidX,
      y: centroidY,
      text: centroidSps.map((sp, i) => `${sp}<br>Mean AGR: ${centroidX[i].toFixed(3)}<br>Mean AFC: ${centroidY[i].toFixed(2)}`),
      mode: 'markers+text',
      type: 'scatter',
      name: 'Centroids',
      textposition: 'top center',
      textfont: { size: 9, color: '#334155' },
      marker: {
        color: centroidColors,
        size: 16,
        symbol: 'diamond',
        opacity: 1,
        line: { color: '#0f172a', width: 2 },
      },
      hovertemplate: '%{text}<extra>Centroid</extra>',
    })
  }

  // Reference lines
  const shapes: any[] = []

  // Solid gray lines at AGR/AFC floor thresholds
  if (props.agrThreshold > 0) {
    shapes.push({
      type: 'line',
      x0: props.agrThreshold, x1: props.agrThreshold,
      y0: 0, y1: 1, yref: 'paper',
      line: { color: '#94a3b8', width: 1, dash: 'solid' },
    })
  }
  if (props.afcThreshold > 0) {
    shapes.push({
      type: 'line',
      x0: 0, x1: 1, xref: 'paper',
      y0: props.afcThreshold, y1: props.afcThreshold,
      line: { color: '#94a3b8', width: 1, dash: 'solid' },
    })
  }

  // Dashed blue lines at percentile cutoffs
  if (props.percentileCutoffs.agr > 0) {
    shapes.push({
      type: 'line',
      x0: props.percentileCutoffs.agr, x1: props.percentileCutoffs.agr,
      y0: 0, y1: 1, yref: 'paper',
      line: { color: '#3b82f6', width: 1.5, dash: 'dash' },
    })
  }
  if (props.percentileCutoffs.afc > 0) {
    shapes.push({
      type: 'line',
      x0: 0, x1: 1, xref: 'paper',
      y0: props.percentileCutoffs.afc, y1: props.percentileCutoffs.afc,
      line: { color: '#3b82f6', width: 1.5, dash: 'dash' },
    })
  }

  const layout = {
    title: { text: 'Pathway Change: AGR vs AFC', font: { size: 16, family: 'Inter' } },
    xaxis: { title: 'Absolute Gene Ratio (AGR)', gridcolor: '#e2e8f0' },
    yaxis: { title: 'Average Fold Change (AFC)', gridcolor: '#e2e8f0' },
    plot_bgcolor: '#ffffff',
    paper_bgcolor: '#ffffff',
    font: { family: 'Inter', size: 12, color: '#334155' },
    legend: { x: 1, y: 1, xanchor: 'right' as const },
    margin: { t: 50, r: 30, b: 60, l: 70 },
    dragmode: 'select' as const,
    shapes,
  }

  Plotly.newPlot(plotDiv.value, traces, layout, { responsive: true })

  ;(plotDiv.value as any).on('plotly_selected', (eventData: any) => {
    if (!eventData) return
    const selected: PathwaySummaryRow[] = []
    for (const point of eventData.points) {
      if (point.customdata) {
        selected.push(point.customdata as PathwaySummaryRow)
      }
    }
    emit('select', selected)
  })

  ;(plotDiv.value as any).on('plotly_click', (eventData: any) => {
    if (!eventData?.points?.length) return
    const point = eventData.points[0]
    if (point.customdata) {
      emit('click', point.customdata as PathwaySummaryRow)
    }
  })
}

watch(
  () => [props.qcData, props.enrichedData, props.prioritizedData, props.agrThreshold, props.afcThreshold, props.percentileCutoffs, props.showCentroids, props.colorMap],
  render,
  { deep: true }
)
onMounted(render)

onUnmounted(() => {
  if (plotDiv.value) Plotly.purge(plotDiv.value)
})

function exportPng() {
  if (plotDiv.value) {
    Plotly.downloadImage(plotDiv.value, { format: 'png', width: 1200, height: 800, filename: 'afc_scatter' })
  }
}

defineExpose({ exportPng })
</script>

<template>
  <div ref="plotDiv" class="w-full h-[500px]" />
</template>
