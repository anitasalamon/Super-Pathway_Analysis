<script setup lang="ts">
import { ref, watch, onMounted, nextTick } from 'vue'
import Plotly from 'plotly.js-dist-min'
import { useAdminStore } from '@/stores/admin'

const admin = useAdminStore()

const scansChartDiv = ref<HTMLDivElement>()
const statusChartDiv = ref<HTMLDivElement>()
const signupsChartDiv = ref<HTMLDivElement>()

const baseLayout: Partial<Plotly.Layout> = {
  plot_bgcolor: '#ffffff',
  paper_bgcolor: '#ffffff',
  font: { family: 'Inter', size: 11, color: '#334155' },
  margin: { t: 40, r: 20, b: 40, l: 50 },
}

const statusColors: Record<string, string> = {
  complete: '#10b981',
  error: '#ef4444',
  running: '#f59e0b',
  pending: '#94a3b8',
}

function renderCharts() {
  if (!admin.metrics) return

  // 1. Scans Over Time — line chart
  if (scansChartDiv.value) {
    const hasScanData = admin.metrics.daily_counts.length > 0
    Plotly.newPlot(scansChartDiv.value, hasScanData ? [{
      x: admin.metrics.daily_counts.map(d => d.date),
      y: admin.metrics.daily_counts.map(d => d.count),
      type: 'scatter',
      mode: 'lines+markers',
      line: { color: '#6366f1', width: 2 },
      marker: { size: 5 },
      fill: 'tozeroy',
      fillcolor: 'rgba(99,102,241,0.08)',
    }] : [], {
      ...baseLayout,
      title: { text: 'Scans Over Time (30 days)', font: { size: 14, family: 'Inter' } },
      xaxis: { gridcolor: '#e2e8f0' },
      yaxis: { title: 'Scans', gridcolor: '#e2e8f0', rangemode: 'tozero' },
      ...(hasScanData ? {} : {
        annotations: [{
          text: 'No scan data yet',
          xref: 'paper', yref: 'paper', x: 0.5, y: 0.5,
          showarrow: false, font: { size: 14, color: '#94a3b8' },
        }],
      }),
    }, { responsive: true })
  }

  // 2. Scan Status Breakdown — donut chart
  if (statusChartDiv.value) {
    const counts = admin.metrics.scan_status_counts
    const hasStatusData = counts.length > 0
    Plotly.newPlot(statusChartDiv.value, hasStatusData ? [{
      labels: counts.map(s => s.status.charAt(0).toUpperCase() + s.status.slice(1)),
      values: counts.map(s => s.count),
      type: 'pie',
      hole: 0.5,
      marker: {
        colors: counts.map(s => statusColors[s.status] || '#6366f1'),
      },
      textinfo: 'label+percent',
      textfont: { size: 11, family: 'Inter' },
      hoverinfo: 'label+value+percent',
    }] : [], {
      ...baseLayout,
      title: { text: 'Scan Status Breakdown', font: { size: 14, family: 'Inter' } },
      showlegend: false,
      margin: { t: 40, r: 20, b: 20, l: 20 },
      ...(hasStatusData ? {} : {
        annotations: [{
          text: 'No scan data yet',
          xref: 'paper', yref: 'paper', x: 0.5, y: 0.5,
          showarrow: false, font: { size: 14, color: '#94a3b8' },
        }],
      }),
    }, { responsive: true })
  }

  // 3. Registration Trend — area chart
  if (signupsChartDiv.value) {
    const hasSignupData = admin.metrics.daily_signups.length > 0
    Plotly.newPlot(signupsChartDiv.value, hasSignupData ? [{
      x: admin.metrics.daily_signups.map(d => d.date),
      y: admin.metrics.daily_signups.map(d => d.count),
      type: 'scatter',
      mode: 'lines+markers',
      line: { color: '#10b981', width: 2 },
      marker: { size: 5 },
      fill: 'tozeroy',
      fillcolor: 'rgba(16,185,129,0.1)',
    }] : [], {
      ...baseLayout,
      title: { text: 'Registration Trend (30 days)', font: { size: 14, family: 'Inter' } },
      xaxis: { gridcolor: '#e2e8f0' },
      yaxis: { title: 'Signups', gridcolor: '#e2e8f0', rangemode: 'tozero' },
      ...(hasSignupData ? {} : {
        annotations: [{
          text: 'No signup data yet',
          xref: 'paper', yref: 'paper', x: 0.5, y: 0.5,
          showarrow: false, font: { size: 14, color: '#94a3b8' },
        }],
      }),
    }, { responsive: true })
  }
}

onMounted(() => {
  nextTick(renderCharts)
})

watch(() => admin.metrics, () => nextTick(renderCharts))
</script>

<template>
  <div>
    <!-- Metric Cards -->
    <div v-if="admin.metrics" class="grid grid-cols-2 md:grid-cols-3 gap-4 mb-8">
      <div v-for="card in [
        { label: 'Total Users', value: admin.metrics.total_users, color: 'text-indigo-600' },
        { label: 'Total Scans', value: admin.metrics.total_scans, color: 'text-emerald-600' },
        { label: 'Active Sessions', value: admin.metrics.active_sessions, color: 'text-blue-600' },
        { label: 'Scans Today', value: admin.metrics.scans_today, color: 'text-amber-600' },
        { label: '7-Day Signups', value: admin.metrics.signups_7d, color: 'text-violet-600' },
        { label: '30-Day Signups', value: admin.metrics.signups_30d, color: 'text-rose-600' },
      ]" :key="card.label" class="card p-5">
        <p class="text-xs font-medium text-slate-500 uppercase tracking-wider">{{ card.label }}</p>
        <p class="text-3xl font-bold mt-1" :class="card.color">{{ card.value }}</p>
      </div>
    </div>

    <!-- Charts -->
    <div class="grid md:grid-cols-3 gap-6">
      <div class="card p-4">
        <div ref="scansChartDiv" class="w-full h-[300px]" />
      </div>
      <div class="card p-4">
        <div ref="statusChartDiv" class="w-full h-[300px]" />
      </div>
      <div class="card p-4">
        <div ref="signupsChartDiv" class="w-full h-[300px]" />
      </div>
    </div>
  </div>
</template>
