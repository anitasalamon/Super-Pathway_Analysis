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

// Powers-of-ten tick labels for a manually log₁₀-transformed axis: one tick per
// integer exponent spanning the data, formatted back to real counts (1, 10, 1k…).
function log10Ticks(logVals: number[]): { tickvals: number[]; ticktext: string[] } {
  const finite = logVals.filter(v => Number.isFinite(v))
  if (!finite.length) return { tickvals: [], ticktext: [] }
  const lo = Math.floor(Math.min(...finite))
  const hi = Math.ceil(Math.max(...finite))
  const tickvals: number[] = []
  const ticktext: string[] = []
  for (let e = lo; e <= hi; e++) {
    tickvals.push(e)
    ticktext.push(Math.pow(10, e).toLocaleString('en-US'))
  }
  return { tickvals, ticktext }
}

function render() {
  if (!plotDiv.value) return

  // Plotly box traces don't rescale reliably on a `type: 'log'` axis (quartiles
  // are computed in linear space, and DESeq2 zeros are -∞ in log space and break
  // the axis). So when log scale is on we transform to log₁₀ ourselves, dropping
  // non-positive counts, which can't be shown on a log scale, and relabel the
  // ticks with the original counts. Raw values ride along as customdata for hover.
  const log = props.logScale
  const xs: string[] = []
  const ys: number[] = []
  const raw: number[] = []
  for (const p of props.points) {
    if (log && !(p.value > 0)) continue
    xs.push(p.group)
    ys.push(log ? Math.log10(p.value) : p.value)
    raw.push(p.value)
  }

  const trace: any = {
    type: 'box' as const,
    x: xs,
    y: ys,
    customdata: raw,
    boxpoints: 'all' as const,
    jitter: 0.5,
    pointpos: 0,
    marker: { color: props.color, size: 5, opacity: 0.75 },
    line: { color: props.color },
    fillcolor: hexToRgba(props.color, 0.1),
    hovertemplate: '%{x}<br>%{customdata:.0f}<extra></extra>',
  }

  const ticks = log ? log10Ticks(ys) : null
  const layout: any = {
    title: { text: props.gene, font: { size: 13, color: '#0f172a' } },
    yaxis: log
      ? { title: 'Normalized counts (log₁₀)', gridcolor: '#eef2f7', tickvals: ticks!.tickvals, ticktext: ticks!.ticktext }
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
