<script setup lang="ts">
import { ref, watch, onMounted, onUnmounted } from 'vue'
import Plotly from 'plotly.js-dist-min'
import type { GeneExpressionPoint } from '@/types'

/** Presentational: one gene's DESeq2-normalized counts as a box + jittered points. */
const props = withDefaults(defineProps<{
  gene: string
  points: GeneExpressionPoint[]
  groups: string[]
  color?: string
  logScale?: boolean
}>(), { color: '#6366f1', logScale: false })

const plotDiv = ref<HTMLDivElement>()

function hexToRgba(hex: string, alpha: number): string {
  const h = hex.replace('#', '')
  const r = parseInt(h.slice(0, 2), 16)
  const g = parseInt(h.slice(2, 4), 16)
  const b = parseInt(h.slice(4, 6), 16)
  return `rgba(${r},${g},${b},${alpha})`
}

function render() {
  if (!plotDiv.value) return
  const trace = {
    type: 'box' as const,
    x: props.points.map(p => p.group),
    y: props.points.map(p => p.value),
    boxpoints: 'all' as const,
    jitter: 0.5,
    pointpos: 0,
    marker: { color: props.color, size: 5, opacity: 0.75 },
    line: { color: props.color },
    fillcolor: hexToRgba(props.color, 0.1),
    hovertemplate: '%{x}<br>%{y:.0f}<extra></extra>',
  }
  const layout: any = {
    title: { text: props.gene, font: { size: 13, color: '#0f172a' } },
    yaxis: props.logScale
      ? { title: 'Normalized counts (log₁₀)', type: 'log', gridcolor: '#eef2f7' }
      : { title: 'Normalized counts', rangemode: 'tozero', zeroline: true, gridcolor: '#eef2f7' },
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

function exportPng() {
  if (!plotDiv.value) return
  Plotly.downloadImage(plotDiv.value, {
    format: 'png',
    width: 1000,
    height: 460,
    filename: `${props.gene}_expression`,
  })
}
defineExpose({ exportPng })

onMounted(render)
watch(() => [props.gene, props.points, props.groups, props.color, props.logScale], render, { deep: true })
onUnmounted(() => { if (plotDiv.value) Plotly.purge(plotDiv.value) })
</script>

<template>
  <div class="relative rounded-md border border-slate-200 p-2 overflow-x-auto">
    <button
      class="absolute top-1.5 right-2 z-10 btn btn-sm btn-ghost px-1.5 py-1"
      title="Download PNG"
      @click="exportPng"
    >
      <svg class="w-4 h-4 text-slate-500" viewBox="0 0 20 20" fill="currentColor">
        <path d="M13.75 7h-3v5.296l1.943-2.048a.75.75 0 011.114 1.004l-3.25 3.5a.75.75 0 01-1.114 0l-3.25-3.5a.75.75 0 111.114-1.004l1.943 2.048V7h-3A2.25 2.25 0 004 9.25v7.5A2.25 2.25 0 006.25 19h7.5A2.25 2.25 0 0016 16.75v-7.5A2.25 2.25 0 0013.75 7z" />
      </svg>
    </button>
    <div ref="plotDiv" class="min-w-[460px]" />
  </div>
</template>
