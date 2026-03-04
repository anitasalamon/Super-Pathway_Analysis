<script setup lang="ts">
import { ref, watch, onMounted, onUnmounted } from 'vue'
import Plotly from 'plotly.js-dist-min'
import type { PathwaySummaryRow } from '@/types'
import { useColorSystem } from '@/composables/useColorSystem'

const props = withDefaults(defineProps<{
  data: PathwaySummaryRow[]
  metric?: 'agr' | 'afc' | 'pis' | 'gene_ratio'
  topN?: number
  groupBy?: 'super_pathway' | 'sub_pathway'
  markerMetric?: 'gene_ratio' | 'afc' | 'agr'
}>(), {
  metric: 'agr',
  topN: 30,
  groupBy: 'super_pathway',
  markerMetric: 'gene_ratio',
})

const colors = useColorSystem()
const plotDiv = ref<HTMLDivElement>()

function render() {
  if (!plotDiv.value || !props.data.length) return

  const metric = props.metric
  const topN = props.topN

  // Sort and take top N
  const sorted = [...props.data]
    .filter(r => r[metric] != null)
    .sort((a, b) => Math.abs(b[metric] as number) - Math.abs(a[metric] as number))
    .slice(0, topN)
    .reverse() // Bottom to top

  const groupKey = props.groupBy

  // Assign colors: UP (rose) / DOWN (indigo) based on gene_ratio sign
  const markerColors = sorted.map(r =>
    r.gene_ratio >= 0 ? colors.upColor.value : colors.downColor.value
  )

  // Variable marker size based on markerMetric
  const sizeField = props.markerMetric
  const rawSizes = sorted.map(r => Math.abs((r[sizeField] as number) ?? 0))
  const maxSize = Math.max(...rawSizes, 0.001)
  const markerSizes = rawSizes.map(v => 6 + (v / maxSize) * 18) // Scale 6-24px

  const trace = {
    x: sorted.map(r => r[metric] as number),
    y: sorted.map(r => r.pathway),
    type: 'scatter' as const,
    mode: 'markers' as const,
    marker: {
      size: markerSizes,
      color: markerColors,
      opacity: 0.85,
      line: { color: '#ffffff', width: 0.5 },
    },
    hovertemplate: sorted.map(r =>
      `${r.pathway}<br>${groupKey === 'super_pathway' ? 'SP' : 'Sub'}: ${r[groupKey]}<br>${metric.toUpperCase()}: %{x:.3f}<br>Direction: ${r.gene_ratio >= 0 ? 'UP' : 'DOWN'}<extra></extra>`
    ),
  }

  // Lollipop stems
  const shapes = sorted.map((r, i) => ({
    type: 'line' as const,
    x0: 0,
    x1: r[metric] as number,
    y0: i,
    y1: i,
    yref: 'y' as const,
    line: { color: markerColors[i], width: 2 },
  }))

  const layout = {
    title: { text: `Top ${topN} Pathways by ${metric.toUpperCase()}`, font: { size: 16, family: 'Inter' } },
    xaxis: { title: metric.toUpperCase(), gridcolor: '#e2e8f0', zeroline: true },
    yaxis: { automargin: true, tickfont: { size: 10 } },
    shapes,
    plot_bgcolor: '#ffffff',
    paper_bgcolor: '#ffffff',
    font: { family: 'Inter', size: 11, color: '#334155' },
    margin: { t: 50, r: 30, b: 60, l: 250 },
    showlegend: false,
  }

  Plotly.newPlot(plotDiv.value, [trace], layout, { responsive: true })
}

watch(() => [props.data, props.metric, props.topN, props.markerMetric, props.groupBy, colors.upColor.value, colors.downColor.value], render, { deep: true })
onMounted(render)

onUnmounted(() => {
  if (plotDiv.value) Plotly.purge(plotDiv.value)
})

function exportPng() {
  if (plotDiv.value) {
    Plotly.downloadImage(plotDiv.value, {
      format: 'png', width: 1200,
      height: Math.max(600, props.topN * 25),
      filename: 'lollipop',
    })
  }
}

defineExpose({ exportPng })
</script>

<template>
  <div ref="plotDiv" class="w-full" :style="{ height: Math.max(400, (topN || 30) * 25) + 'px' }" />
</template>
