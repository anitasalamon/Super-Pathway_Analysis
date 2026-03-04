<script setup lang="ts">
import { ref, watch, onMounted, onUnmounted } from 'vue'
import Plotly from 'plotly.js-dist-min'
import type { PathwaySummaryRow } from '@/types'
import { useColorSystem } from '@/composables/useColorSystem'

const props = withDefaults(defineProps<{
  data: PathwaySummaryRow[]
  level: 'super' | 'sub'
  metric?: 'gene_ratio' | 'agr' | 'afc' | 'pis'
  height?: number
  width?: number
  showValues?: boolean
  displayValue?: 'mean_gene_ratio' | 'sum_gene_ratios' | 'pathway_count'
}>(), {
  height: 0,
  width: 0,
  showValues: false,
  displayValue: 'mean_gene_ratio',
})

const colors = useColorSystem()
const plotDiv = ref<HTMLDivElement>()

function render() {
  if (!plotDiv.value || !props.data.length) return

  const levelKey = props.level === 'super' ? 'super_pathway' : 'sub_pathway'

  // Pivot: rows = categories, cols = groups
  const groups = [...new Set(props.data.map(r => r.group))].sort()
  const categories = [...new Set(props.data.map(r => r[levelKey]))].sort()

  // Group rows by category+group for aggregation
  const buckets = new Map<string, PathwaySummaryRow[]>()
  for (const row of props.data) {
    const key = `${row[levelKey]}|${row.group}`
    if (!buckets.has(key)) buckets.set(key, [])
    buckets.get(key)!.push(row)
  }

  const z: (number | null)[][] = []
  const textZ: (string | null)[][] = []

  for (const category of categories) {
    const row: (number | null)[] = []
    const textRow: (string | null)[] = []
    for (const group of groups) {
      const rows = buckets.get(`${category}|${group}`)
      if (!rows || rows.length === 0) {
        row.push(null)
        textRow.push(null)
      } else {
        let val: number
        switch (props.displayValue) {
          case 'sum_gene_ratios':
            val = rows.reduce((s, r) => s + r.gene_ratio, 0)
            break
          case 'pathway_count':
            val = rows.length
            break
          case 'mean_gene_ratio':
          default:
            val = rows.reduce((s, r) => s + r.gene_ratio, 0) / rows.length
            break
        }
        row.push(val)
        textRow.push(val.toFixed(3))
      }
    }
    z.push(row)
    textZ.push(textRow)
  }

  const displayLabels: Record<string, string> = {
    mean_gene_ratio: 'Mean Gene Ratio',
    sum_gene_ratios: 'Sum of Gene Ratios',
    pathway_count: 'Pathway Count',
  }

  const trace: any = {
    z,
    x: groups,
    y: categories,
    type: 'heatmap' as const,
    colorscale: colors.heatmapColorscale.value,
    zmid: props.displayValue === 'pathway_count' ? undefined : 0,
    hoverongaps: false,
    hovertemplate: '%{y}<br>Group: %{x}<br>' + displayLabels[props.displayValue] + ': %{z:.3f}<extra></extra>',
  }

  // Show cell values if enabled
  if (props.showValues) {
    trace.text = textZ
    trace.texttemplate = '%{text}'
    trace.textfont = { size: 9, color: '#334155' }
  }

  const title = props.level === 'super' ? 'Super-Pathway Heatmap' : 'Sub-Pathway Heatmap'

  const computedHeight = props.height || Math.max(400, categories.length * 25)
  const layout: any = {
    title: { text: title, font: { size: 16, family: 'Inter' } },
    xaxis: { title: 'Group', tickangle: -45 },
    yaxis: { title: '', automargin: true },
    height: computedHeight,
    plot_bgcolor: '#ffffff',
    paper_bgcolor: '#ffffff',
    font: { family: 'Inter', size: 11, color: '#334155' },
    margin: { t: 50, r: 30, b: 80, l: 200 },
  }
  if (props.width) layout.width = props.width

  Plotly.newPlot(plotDiv.value, [trace], layout, { responsive: true })
}

watch(() => [props.data, props.level, props.metric, props.height, props.width, props.showValues, props.displayValue, colors.heatmapColorscale.value], render, { deep: true })
onMounted(render)

onUnmounted(() => {
  if (plotDiv.value) Plotly.purge(plotDiv.value)
})

function exportPng() {
  if (plotDiv.value) {
    Plotly.downloadImage(plotDiv.value, {
      format: 'png', width: props.width || 1200,
      height: Math.max(600, props.data.length * 20),
      filename: `${props.level}_heatmap`,
    })
  }
}

defineExpose({ exportPng })
</script>

<template>
  <div ref="plotDiv" class="w-full" :style="{ height: (props.height || Math.max(400, props.data.length * 20)) + 'px' }" />
</template>
