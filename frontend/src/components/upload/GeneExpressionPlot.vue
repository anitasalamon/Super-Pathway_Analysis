<script setup lang="ts">
import { ref, watch, onMounted, onUnmounted } from 'vue'
import Plotly from 'plotly.js-dist-min'
import type { GeneExpressionPoint } from '@/types'

/** Presentational: one gene's DESeq2-normalized counts as a box + jittered points. */
const props = defineProps<{
  gene: string
  points: GeneExpressionPoint[]
  groups: string[]
}>()

const plotDiv = ref<HTMLDivElement>()

function render() {
  if (!plotDiv.value) return
  const trace = {
    type: 'box' as const,
    x: props.points.map(p => p.group),
    y: props.points.map(p => p.value),
    boxpoints: 'all' as const,
    jitter: 0.5,
    pointpos: 0,
    marker: { color: '#6366f1', size: 5, opacity: 0.75 },
    line: { color: '#6366f1' },
    fillcolor: 'rgba(99,102,241,0.10)',
    hovertemplate: '%{x}<br>%{y:.0f}<extra></extra>',
  }
  const layout: any = {
    title: { text: props.gene, font: { size: 13, color: '#0f172a' } },
    yaxis: { title: 'Normalized counts', rangemode: 'tozero', zeroline: true, gridcolor: '#eef2f7' },
    xaxis: { categoryorder: 'array', categoryarray: props.groups, tickangle: -40, automargin: true },
    margin: { l: 64, r: 16, t: 34, b: 120 },
    height: 360,
    boxgap: 0.4,
    showlegend: false,
    font: { family: 'Inter, sans-serif', size: 11, color: '#334155' },
    paper_bgcolor: 'white',
    plot_bgcolor: 'white',
  }
  Plotly.newPlot(plotDiv.value, [trace], layout, { responsive: true, displayModeBar: false })
}

onMounted(render)
watch(() => [props.gene, props.points, props.groups], render, { deep: true })
onUnmounted(() => { if (plotDiv.value) Plotly.purge(plotDiv.value) })
</script>

<template>
  <div class="rounded-md border border-slate-200 p-2 overflow-x-auto">
    <div ref="plotDiv" class="min-w-[460px]" />
  </div>
</template>
