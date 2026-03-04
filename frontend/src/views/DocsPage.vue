<script setup lang="ts">
import { ref } from 'vue'

const activeSection = ref('overview')

const sections = [
  { id: 'overview', label: 'Overview' },
  { id: 'getting-started', label: 'Getting Started' },
  { id: 'pipeline', label: 'Analysis Pipeline' },
  { id: 'metrics', label: 'Metrics' },
  { id: 'api', label: 'API Reference' },
]

function scrollTo(id: string) {
  activeSection.value = id
  window.document.getElementById(id)?.scrollIntoView({ behavior: 'smooth' })
}
</script>

<template>
  <div class="max-w-6xl mx-auto px-6 py-12 flex gap-10">
    <!-- Sidebar nav -->
    <aside class="hidden lg:block w-48 flex-shrink-0">
      <nav class="sticky top-20 space-y-1">
        <button
          v-for="s in sections"
          :key="s.id"
          class="block w-full text-left px-3 py-1.5 rounded-md text-sm transition-colors"
          :class="activeSection === s.id
            ? 'text-slate-900 font-medium bg-slate-100'
            : 'text-slate-500 hover:text-slate-700'"
          @click="scrollTo(s.id)"
        >
          {{ s.label }}
        </button>
      </nav>
    </aside>

    <!-- Content -->
    <main class="flex-1 min-w-0">
      <h1 class="text-3xl font-bold text-slate-900 mb-2">Documentation</h1>
      <p class="text-slate-500 mb-10">Everything you need to know about Super-Pathway Analysis.</p>

      <!-- Overview -->
      <section id="overview" class="mb-14">
        <h2 class="text-xl font-bold text-slate-900 mb-4">Overview</h2>
        <p class="text-slate-600 leading-relaxed mb-4">
          Super-Pathway Analysis is a hierarchical pathway enrichment analysis tool for RNA-seq data.
          It organizes differentially expressed genes into a 3-tier Reactome hierarchy:
          <strong>Super-pathway</strong> (Tier 1) &rarr; <strong>Sub-pathway</strong> (Tier 2) &rarr; <strong>Pathway</strong> (Tier 3).
        </p>
        <p class="text-slate-600 leading-relaxed">
          A 3-stage filtering pipeline progressively refines results from ~2,600 pathways down to the
          most biologically significant ones using three quantitative metrics: AGR, AFC, and PIS.
        </p>
      </section>

      <!-- Getting Started -->
      <section id="getting-started" class="mb-14">
        <h2 class="text-xl font-bold text-slate-900 mb-4">Getting Started</h2>
        <div class="space-y-4">
          <div class="flex gap-3">
            <span class="flex-shrink-0 w-6 h-6 rounded-full bg-blue-100 text-blue-700 text-xs font-bold flex items-center justify-center">1</span>
            <div>
              <h3 class="text-sm font-semibold text-slate-900 mb-1">Create an account</h3>
              <p class="text-sm text-slate-600">Sign up with your email to get started. Your data and analysis history are saved to your account.</p>
            </div>
          </div>
          <div class="flex gap-3">
            <span class="flex-shrink-0 w-6 h-6 rounded-full bg-blue-100 text-blue-700 text-xs font-bold flex items-center justify-center">2</span>
            <div>
              <h3 class="text-sm font-semibold text-slate-900 mb-1">Upload DE results</h3>
              <p class="text-sm text-slate-600">Upload CSV, TSV, or Excel files containing gene symbols, log2 fold change, and adjusted p-values. Columns are auto-detected.</p>
            </div>
          </div>
          <div class="flex gap-3">
            <span class="flex-shrink-0 w-6 h-6 rounded-full bg-blue-100 text-blue-700 text-xs font-bold flex items-center justify-center">3</span>
            <div>
              <h3 class="text-sm font-semibold text-slate-900 mb-1">Configure &amp; run</h3>
              <p class="text-sm text-slate-600">Select species (human or mouse), Reactome version, and adjusted p-value threshold, then run the analysis.</p>
            </div>
          </div>
          <div class="flex gap-3">
            <span class="flex-shrink-0 w-6 h-6 rounded-full bg-blue-100 text-blue-700 text-xs font-bold flex items-center justify-center">4</span>
            <div>
              <h3 class="text-sm font-semibold text-slate-900 mb-1">Explore results</h3>
              <p class="text-sm text-slate-600">Navigate through Pathway Change, Super-Pathways, Sub-Pathways, and Lollipop views. Adjust AGR/AFC thresholds and percentile filtering interactively.</p>
            </div>
          </div>
        </div>
      </section>

      <!-- Analysis Pipeline -->
      <section id="pipeline" class="mb-14">
        <h2 class="text-xl font-bold text-slate-900 mb-4">Analysis Pipeline</h2>
        <p class="text-slate-600 leading-relaxed mb-6">
          The pipeline runs in 3 stages, progressively filtering pathways:
        </p>

        <div class="space-y-6">
          <div class="bg-slate-50 rounded-xl border border-slate-200 p-5">
            <h3 class="text-sm font-bold text-slate-900 mb-2">Stage 1 &mdash; Quality Gate</h3>
            <p class="text-sm text-slate-600 mb-2">Removes noise from tiny or unaffected pathways.</p>
            <ul class="text-sm text-slate-600 list-disc list-inside space-y-1">
              <li>Pathway size &ge; 10 genes</li>
              <li>&ge; 2 differentially expressed genes</li>
            </ul>
          </div>

          <div class="bg-slate-50 rounded-xl border border-slate-200 p-5">
            <h3 class="text-sm font-bold text-slate-900 mb-2">Stage 2 &mdash; Enrichment Cutoffs</h3>
            <p class="text-sm text-slate-600 mb-2">Keeps pathways with meaningful range and magnitude of change.</p>
            <ul class="text-sm text-slate-600 list-disc list-inside space-y-1">
              <li>AGR (Absolute Gene Ratio) &ge; 0.2</li>
              <li>|AFC| (Average Fold Change) &ge; 0.5</li>
            </ul>
          </div>

          <div class="bg-slate-50 rounded-xl border border-slate-200 p-5">
            <h3 class="text-sm font-bold text-slate-900 mb-2">Stage 3 &mdash; Percentile Prioritization</h3>
            <p class="text-sm text-slate-600 mb-2">Per-group percentile filtering retains the most changed pathways.</p>
            <ul class="text-sm text-slate-600 list-disc list-inside space-y-1">
              <li>Default: 75th percentile on both AGR and AFC</li>
              <li>Adjustable via the percentile slider on analysis pages</li>
            </ul>
          </div>
        </div>
      </section>

      <!-- Metrics -->
      <section id="metrics" class="mb-14">
        <h2 class="text-xl font-bold text-slate-900 mb-4">Metrics</h2>

        <div class="overflow-x-auto">
          <table class="w-full text-sm">
            <thead>
              <tr class="border-b border-slate-200">
                <th class="text-left py-3 pr-4 font-semibold text-slate-900">Metric</th>
                <th class="text-left py-3 pr-4 font-semibold text-slate-900">Name</th>
                <th class="text-left py-3 font-semibold text-slate-900">Description</th>
              </tr>
            </thead>
            <tbody class="text-slate-600">
              <tr class="border-b border-slate-100">
                <td class="py-3 pr-4 font-mono text-indigo-600 font-semibold">AGR</td>
                <td class="py-3 pr-4">Absolute Gene Ratio</td>
                <td class="py-3">Total fraction of pathway genes that are DE, regardless of direction. <code class="text-xs bg-slate-100 px-1 rounded">GR-UP + |GR-DOWN|</code></td>
              </tr>
              <tr class="border-b border-slate-100">
                <td class="py-3 pr-4 font-mono text-indigo-600 font-semibold">AFC</td>
                <td class="py-3 pr-4">Average Fold Change</td>
                <td class="py-3">Mean absolute fold change across all DE genes in the pathway.</td>
              </tr>
              <tr class="border-b border-slate-100">
                <td class="py-3 pr-4 font-mono text-indigo-600 font-semibold">PIS</td>
                <td class="py-3 pr-4">Pathway Impact Score</td>
                <td class="py-3">Combined metric: <code class="text-xs bg-slate-100 px-1 rounded">AGR &times; AFC</code></td>
              </tr>
              <tr>
                <td class="py-3 pr-4 font-mono text-indigo-600 font-semibold">GR</td>
                <td class="py-3 pr-4">Gene Ratio</td>
                <td class="py-3">Signed ratio: positive for up-regulated, negative for down-regulated.</td>
              </tr>
            </tbody>
          </table>
        </div>
      </section>

      <!-- API Reference -->
      <section id="api" class="mb-14">
        <h2 class="text-xl font-bold text-slate-900 mb-4">API Reference</h2>
        <p class="text-slate-600 leading-relaxed mb-6">
          The backend exposes a RESTful API on port 8000 (internal to Docker network). All endpoints require a session token via <code class="text-xs bg-slate-100 px-1 rounded">Authorization: Bearer &lt;token&gt;</code> unless noted otherwise.
        </p>

        <div class="space-y-4">
          <div class="bg-slate-50 rounded-xl border border-slate-200 p-5">
            <h3 class="text-sm font-bold text-slate-900 mb-3">Authentication</h3>
            <div class="space-y-2 font-mono text-xs">
              <div><span class="text-emerald-600 font-bold">POST</span> <span class="text-slate-700">/auth/login</span> <span class="text-slate-400 ml-2 font-sans">Sign in with email &amp; password</span></div>
              <div><span class="text-emerald-600 font-bold">POST</span> <span class="text-slate-700">/auth/register</span> <span class="text-slate-400 ml-2 font-sans">Create a new account</span></div>
              <div><span class="text-blue-600 font-bold">GET</span> <span class="text-slate-700">/auth/session</span> <span class="text-slate-400 ml-2 font-sans">Validate session token</span></div>
              <div><span class="text-rose-600 font-bold">DELETE</span> <span class="text-slate-700">/auth/logout</span> <span class="text-slate-400 ml-2 font-sans">Invalidate session</span></div>
            </div>
          </div>

          <div class="bg-slate-50 rounded-xl border border-slate-200 p-5">
            <h3 class="text-sm font-bold text-slate-900 mb-3">Analysis</h3>
            <div class="space-y-2 font-mono text-xs">
              <div><span class="text-emerald-600 font-bold">POST</span> <span class="text-slate-700">/analysis/upload</span> <span class="text-slate-400 ml-2 font-sans">Upload a DE results file</span></div>
              <div><span class="text-emerald-600 font-bold">POST</span> <span class="text-slate-700">/analysis/run</span> <span class="text-slate-400 ml-2 font-sans">Start analysis job</span></div>
              <div><span class="text-blue-600 font-bold">GET</span> <span class="text-slate-700">/analysis/jobs/:id</span> <span class="text-slate-400 ml-2 font-sans">Poll job status &amp; progress</span></div>
              <div><span class="text-blue-600 font-bold">GET</span> <span class="text-slate-700">/analysis/jobs/:id/results</span> <span class="text-slate-400 ml-2 font-sans">Retrieve analysis results</span></div>
            </div>
          </div>

          <div class="bg-slate-50 rounded-xl border border-slate-200 p-5">
            <h3 class="text-sm font-bold text-slate-900 mb-3">User &amp; Scans</h3>
            <div class="space-y-2 font-mono text-xs">
              <div><span class="text-blue-600 font-bold">GET</span> <span class="text-slate-700">/users/me</span> <span class="text-slate-400 ml-2 font-sans">Current user profile</span></div>
              <div><span class="text-blue-600 font-bold">GET</span> <span class="text-slate-700">/users/me/scans</span> <span class="text-slate-400 ml-2 font-sans">List user's past scans</span></div>
              <div><span class="text-emerald-600 font-bold">POST</span> <span class="text-slate-700">/scans/log</span> <span class="text-slate-400 ml-2 font-sans">Log a new scan</span></div>
              <div><span class="text-amber-600 font-bold">PUT</span> <span class="text-slate-700">/scans/:id</span> <span class="text-slate-400 ml-2 font-sans">Update scan status</span></div>
            </div>
          </div>
        </div>
      </section>
    </main>
  </div>
</template>
