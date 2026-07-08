<script setup lang="ts">
import { ref, computed } from 'vue'
import { useAnalysisStore } from '@/stores/analysis'
import FileUploader from '@/components/upload/FileUploader.vue'
import FileQueue from '@/components/upload/FileQueue.vue'
import GeoImportPanel from '@/components/upload/GeoImportPanel.vue'
import CountMatrixPanel from '@/components/upload/CountMatrixPanel.vue'
import DefaultSettings from '@/components/upload/DefaultSettings.vue'
import AdvancedSettings from '@/components/upload/AdvancedSettings.vue'
import ExpectedFileFormat from '@/components/upload/ExpectedFileFormat.vue'
import FilePreview from '@/components/upload/FilePreview.vue'
import AnalysisLog from '@/components/upload/AnalysisLog.vue'
import SuccessBanner from '@/components/upload/SuccessBanner.vue'

const analysis = useAnalysisStore()

type InputTab = 'file' | 'geo' | 'counts'
const activeTab = ref<InputTab>('file')

const tabs: { id: InputTab; label: string; hint: string }[] = [
  { id: 'file', label: 'DE results table', hint: 'Already have DESeq2 / limma / edgeR / Seurat output? Upload the table.' },
  { id: 'geo', label: 'Import from GEO', hint: 'Pull a public GEO series by accession — we run DESeq2 for you.' },
  { id: 'counts', label: 'Count matrix', hint: 'Upload raw counts + sample info (or load demo data) — we run DESeq2.' },
]
const activeHint = computed(() => tabs.find(t => t.id === activeTab.value)?.hint ?? '')

const allComplete = computed(() =>
  analysis.queue.length > 0 && analysis.queue.every(f => f.status === 'complete'),
)
const pendingCount = computed(() => analysis.queue.filter(f => f.status === 'pending').length)
const hasFiles = computed(() => analysis.queue.length > 0)
const hasResults = computed(() => analysis.hasResults)
</script>

<template>
  <div class="max-w-7xl mx-auto px-6 py-8">
    <!-- Page heading -->
    <h1 class="text-2xl font-bold text-slate-900 mb-1">Upload &amp; Analyze</h1>
    <p class="text-sm text-slate-500 mb-6">
      Bring a differential-expression table, a public GEO series, or a raw count matrix — Super-Pathway
      runs the DE (DESeq2) when needed and maps the genes onto Reactome pathway hierarchies.
    </p>

    <!-- Demo nudge (only before anything is loaded) -->
    <div
      v-if="!hasResults && !hasFiles"
      class="mb-6 rounded-lg bg-indigo-50/70 border border-indigo-100 px-4 py-3 flex flex-wrap items-center gap-3"
    >
      <span class="text-sm text-indigo-900 font-medium">New here?</span>
      <span class="text-sm text-indigo-700/90 flex-1">Try the app instantly with a bundled example dataset — no files needed.</span>
      <button class="btn btn-primary px-4 py-1.5 text-sm" @click="activeTab = 'counts'">
        Try demo data →
      </button>
    </div>

    <!-- Success Banner -->
    <SuccessBanner v-if="allComplete" class="mb-6" />

    <!-- Two-column layout -->
    <div class="grid grid-cols-12 gap-6">
      <!-- LEFT column (wider — the active workspace) -->
      <div class="col-span-12 lg:col-span-7 space-y-5">
        <!-- Input-method tabs -->
        <div>
          <div class="flex gap-1 p-1 bg-slate-100 rounded-lg">
            <button
              v-for="t in tabs"
              :key="t.id"
              class="flex-1 px-3 py-2 rounded-md text-sm font-medium transition-colors"
              :class="activeTab === t.id ? 'bg-white text-slate-900 shadow-sm' : 'text-slate-500 hover:text-slate-700'"
              @click="activeTab = t.id"
            >{{ t.label }}</button>
          </div>
          <p class="text-[11px] text-slate-400 mt-1.5 px-1">{{ activeHint }}</p>
        </div>

        <!-- File-upload path -->
        <template v-if="activeTab === 'file'">
          <div class="card p-5 space-y-5">
            <FileUploader @files-added="(files: File[]) => files.forEach(f => analysis.addFile(f))" />
            <DefaultSettings />
            <AdvancedSettings />
          </div>

          <button
            v-if="pendingCount > 0"
            class="w-full btn btn-success py-3 text-sm font-semibold"
            @click="analysis.runAll()"
          >
            Run All Pending ({{ pendingCount }})
          </button>

          <FileQueue v-if="hasFiles" />
        </template>

        <!-- GEO path -->
        <GeoImportPanel v-else-if="activeTab === 'geo'" />

        <!-- Count-matrix path -->
        <CountMatrixPanel v-else />
      </div>

      <!-- RIGHT column (reference panels) -->
      <div class="col-span-12 lg:col-span-5 space-y-5">
        <ExpectedFileFormat v-if="activeTab === 'file'" />
        <AnalysisLog />
      </div>
    </div>

    <!-- File Preview (file path only) -->
    <FilePreview v-if="activeTab === 'file'" class="mt-6" />
  </div>
</template>
