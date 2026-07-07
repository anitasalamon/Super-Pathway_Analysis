<script setup lang="ts">
import { computed } from 'vue'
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

const allComplete = computed(() => {
  return analysis.queue.length > 0 && analysis.queue.every(f => f.status === 'complete')
})

const pendingCount = computed(() => {
  return analysis.queue.filter(f => f.status === 'pending').length
})

const hasFiles = computed(() => analysis.queue.length > 0)
</script>

<template>
  <div class="max-w-7xl mx-auto px-6 py-8">
    <!-- Page heading -->
    <h1 class="text-2xl font-bold text-slate-900 mb-1">Upload & Analyze</h1>
    <p class="text-sm text-slate-500 mb-6">
      Upload results from differential expression analysis (DESeq2, limma, edgeR, Seurat, etc.)
      to map genes onto Reactome pathway hierarchies.
    </p>

    <!-- Success Banner -->
    <SuccessBanner v-if="allComplete" class="mb-6" />

    <!-- Two-column layout -->
    <div class="grid grid-cols-12 gap-6">
      <!-- LEFT column (wider — this is the active workspace) -->
      <div class="col-span-12 lg:col-span-7 space-y-5">
        <!-- Upload card -->
        <div class="card p-5 space-y-5">
          <FileUploader @files-added="(files: File[]) => files.forEach(f => analysis.addFile(f))" />
          <DefaultSettings />
          <AdvancedSettings />
        </div>

        <!-- Divider -->
        <div class="flex items-center gap-3">
          <div class="flex-1 h-px bg-slate-200" />
          <span class="text-[11px] font-medium text-slate-400 uppercase tracking-wider">or import from GEO</span>
          <div class="flex-1 h-px bg-slate-200" />
        </div>

        <!-- GEO import -->
        <GeoImportPanel />

        <!-- Divider -->
        <div class="flex items-center gap-3">
          <div class="flex-1 h-px bg-slate-200" />
          <span class="text-[11px] font-medium text-slate-400 uppercase tracking-wider">or upload a count matrix</span>
          <div class="flex-1 h-px bg-slate-200" />
        </div>

        <!-- Raw count-matrix upload (private / non-GEO data) -->
        <CountMatrixPanel />

        <!-- Run All Pending button -->
        <button
          v-if="pendingCount > 0"
          class="w-full btn btn-success py-3 text-sm font-semibold"
          @click="analysis.runAll()"
        >
          Run All Pending ({{ pendingCount }})
        </button>

        <!-- File Queue -->
        <FileQueue v-if="hasFiles" />
      </div>

      <!-- RIGHT column (reference panels — narrower) -->
      <div class="col-span-12 lg:col-span-5 space-y-5">
        <ExpectedFileFormat />
        <AnalysisLog />
      </div>
    </div>

    <!-- File Preview (full-width below columns) -->
    <FilePreview class="mt-6" />
  </div>
</template>
