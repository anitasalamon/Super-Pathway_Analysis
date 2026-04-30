<script setup lang="ts">
import { ref, watch, onMounted, onUnmounted } from 'vue'
import Plotly from 'plotly.js-dist-min'
import type { PathwaySummaryRow } from '@/types'
import { useColorSystem } from '@/composables/useColorSystem'
import { useSpColors } from '@/composables/useSpColors'

const props = withDefaults(defineProps<{
  data: PathwaySummaryRow[]
  level: 'super' | 'sub'
  height?: number
  width?: number
  showValues?: boolean
  // 'super-pathway' = each dot uses the canonical SP color (matches Pathway
  // Change / Cross-Compare scatters). 'direction' = rose for UP, indigo for
  // DOWN (the original strip-plot scheme).
  colorBy?: 'super-pathway' | 'direction'
}>(), {
  height: 600,
  width: 1000,
  showValues: false,
  colorBy: 'super-pathway',
})

const colors = useColorSystem()
const { colorFor: spColor } = useSpColors()
const plotDiv = ref<HTMLDivElement>()

// Seeded pseudo-random for consistent jitter across renders
function seededRandom(seed: number) {
  let s = seed
  return () => {
    s = (s * 16807 + 0) % 2147483647
    return (s / 2147483647) - 0.5
  }
}

function render() {
  if (!plotDiv.value || !props.data.length) return

  const levelKey = props.level === 'super' ? 'super_pathway' : 'sub_pathway'
  const categories = [...new Set(props.data.map(r => r[levelKey] as string))].sort()

  // Pivot data: each pathway creates UP and DOWN entries
  interface PivotedPoint {
    catIdx: number
    category: string
    geneRatio: number
    direction: 'UP' | 'DOWN'
    afcDir: number
    pathway: string
    superPathway: string
  }

  const pivoted: PivotedPoint[] = []
  for (const r of props.data) {
    const cat = r[levelKey] as string
    const catIdx = categories.indexOf(cat)

    if (r.gene_ratio_up > 0) {
      pivoted.push({
        catIdx,
        category: cat,
        geneRatio: r.gene_ratio_up,
        direction: 'UP',
        afcDir: Math.abs(r.afc_up ?? r.afc),
        pathway: r.pathway,
        superPathway: r.super_pathway,
      })
    }
    if (r.gene_ratio_down < 0) {
      pivoted.push({
        catIdx,
        category: cat,
        geneRatio: r.gene_ratio_down, // Keep negative!
        direction: 'DOWN',
        afcDir: Math.abs(r.afc_down ?? r.afc),
        pathway: r.pathway,
        superPathway: r.super_pathway,
      })
    }
  }

  if (!pivoted.length) return

  // Scale marker sizes by |AFC| (range 4-16px)
  const maxAfc = Math.max(...pivoted.map(p => p.afcDir), 0.001)

  // Create UP and DOWN traces with jitter on X
  const upPoints = pivoted.filter(p => p.direction === 'UP')
  const downPoints = pivoted.filter(p => p.direction === 'DOWN')
  const rng = seededRandom(42)

  const traces: any[] = []

  // Resolve marker color per dot or per direction depending on colorBy mode.
  const upDirColor = colors.upColor.value
  const downDirColor = colors.downColor.value
  function colorForPoint(p: PivotedPoint): string {
    if (props.colorBy === 'super-pathway') return spColor(p.superPathway)
    return p.direction === 'UP' ? upDirColor : downDirColor
  }

  if (upPoints.length > 0) {
    const sizes = upPoints.map(p => 4 + (p.afcDir / maxAfc) * 12)
    const markerColors = upPoints.map(colorForPoint)
    traces.push({
      x: upPoints.map(p => p.catIdx + rng() * 0.35),
      y: upPoints.map(p => p.geneRatio),
      text: upPoints.map(p =>
        `${p.pathway}<br>${levelKey === 'super_pathway' ? 'SP' : 'Sub'}: ${p.category}<br>Gene Ratio UP: ${p.geneRatio.toFixed(3)}<br>AFC: ${p.afcDir.toFixed(2)}`
      ),
      customdata: props.showValues ? upPoints.map(p => p.geneRatio.toFixed(3)) : undefined,
      name: 'UP',
      type: 'scatter' as const,
      mode: (props.showValues ? 'markers+text' : 'markers') as any,
      textposition: 'top center',
      textfont: { size: 8, color: upDirColor },
      marker: {
        color: markerColors,
        size: sizes,
        opacity: 0.75,
        line: props.colorBy === 'super-pathway'
          ? { color: '#ffffff', width: 0.5 }
          : undefined,
      },
      hovertemplate: '%{text}<extra>UP</extra>',
    })
    if (props.showValues) {
      traces[traces.length - 1].text = upPoints.map(p => p.geneRatio.toFixed(3))
      traces[traces.length - 1].hovertext = upPoints.map(p =>
        `${p.pathway}<br>${levelKey === 'super_pathway' ? 'SP' : 'Sub'}: ${p.category}<br>Gene Ratio UP: ${p.geneRatio.toFixed(3)}<br>AFC: ${p.afcDir.toFixed(2)}`
      )
      traces[traces.length - 1].hovertemplate = '%{hovertext}<extra>UP</extra>'
    }
  }

  if (downPoints.length > 0) {
    const sizes = downPoints.map(p => 4 + (p.afcDir / maxAfc) * 12)
    const markerColors = downPoints.map(colorForPoint)
    traces.push({
      x: downPoints.map(p => p.catIdx + rng() * 0.35),
      y: downPoints.map(p => p.geneRatio),
      text: downPoints.map(p =>
        `${p.pathway}<br>${levelKey === 'super_pathway' ? 'SP' : 'Sub'}: ${p.category}<br>Gene Ratio DOWN: ${p.geneRatio.toFixed(3)}<br>AFC: ${p.afcDir.toFixed(2)}`
      ),
      name: 'DOWN',
      type: 'scatter' as const,
      mode: (props.showValues ? 'markers+text' : 'markers') as any,
      textposition: 'bottom center',
      textfont: { size: 8, color: downDirColor },
      marker: {
        color: markerColors,
        size: sizes,
        opacity: 0.75,
        line: props.colorBy === 'super-pathway'
          ? { color: '#ffffff', width: 0.5 }
          : undefined,
      },
      hovertemplate: '%{text}<extra>DOWN</extra>',
    })
    if (props.showValues) {
      traces[traces.length - 1].text = downPoints.map(p => p.geneRatio.toFixed(3))
      traces[traces.length - 1].hovertext = downPoints.map(p =>
        `${p.pathway}<br>${levelKey === 'super_pathway' ? 'SP' : 'Sub'}: ${p.category}<br>Gene Ratio DOWN: ${p.geneRatio.toFixed(3)}<br>AFC: ${p.afcDir.toFixed(2)}`
      )
      traces[traces.length - 1].hovertemplate = '%{hovertext}<extra>DOWN</extra>'
    }
  }

  const title = props.level === 'super' ? 'Super-Pathway Strip Plot' : 'Sub-Pathway Strip Plot'

  const layout: any = {
    title: { text: title, font: { size: 16, family: 'Inter' } },
    xaxis: {
      tickvals: categories.map((_, i) => i),
      ticktext: categories,
      tickangle: -45,
      range: [-0.5, categories.length - 0.5],
    },
    yaxis: {
      title: 'Gene Ratio',
      gridcolor: '#e2e8f0',
      zeroline: true,
      zerolinecolor: '#475569',
      zerolinewidth: 1.5,
    },
    height: props.height,
    width: props.width,
    plot_bgcolor: '#ffffff',
    paper_bgcolor: '#ffffff',
    font: { family: 'Inter', size: 11, color: '#334155' },
    // Bottom margin holds the rotated SP labels (110 px) plus the legend
    // strip when shown — consistent with the Cross-Compare and Pathway
    // Change scatters' below-the-plot placement.
    margin: { t: 50, r: 30, b: props.colorBy === 'direction' ? 170 : 130, l: 70 },
    // In 'super-pathway' mode the X-axis labels already identify the SPs
    // and a UP/DOWN swatch with multi-colored dots would be misleading.
    showlegend: props.colorBy === 'direction',
    legend: {
      orientation: 'h' as const,
      x: 0.5,
      xanchor: 'center' as const,
      y: -0.32,
      yanchor: 'top' as const,
      font: { size: 10 },
      bgcolor: 'rgba(255,255,255,0.9)',
      bordercolor: '#e2e8f0',
      borderwidth: 1,
      itemsizing: 'constant' as const,
    },
    // Zero line shape
    shapes: [{
      type: 'line',
      x0: -0.5,
      x1: categories.length - 0.5,
      y0: 0,
      y1: 0,
      line: { color: '#475569', width: 1.5 },
    }],
  }

  Plotly.newPlot(plotDiv.value, traces, layout, { responsive: true })
}

watch(() => [props.data, props.level, props.height, props.width, props.showValues, props.colorBy, colors.upColor.value, colors.downColor.value], render, { deep: true })
onMounted(render)

onUnmounted(() => {
  if (plotDiv.value) Plotly.purge(plotDiv.value)
})

function exportPng() {
  if (plotDiv.value) {
    const categories = new Set(props.data.map(r =>
      props.level === 'super' ? r.super_pathway : r.sub_pathway
    ))
    Plotly.downloadImage(plotDiv.value, {
      format: 'png', width: props.width || 1200,
      height: Math.max(400, categories.size * 30),
      filename: `${props.level}_strip`,
    })
  }
}

defineExpose({ exportPng })
</script>

<template>
  <div
    ref="plotDiv"
    class="w-full overflow-hidden"
    :style="{ height: `${height}px` }"
  />
</template>
