<script setup lang="ts">
import { computed } from 'vue'
import type { FileQueueItem } from '@/types'
import { useAnalysisStore } from '@/stores/analysis'

const props = defineProps<{ item: FileQueueItem }>()
const analysis = useAnalysisStore()

const statusColors = {
  pending: 'bg-slate-400',
  uploading: 'bg-blue-500 animate-pulse',
  running: 'bg-blue-500 animate-pulse',
  complete: 'bg-emerald-500',
  error: 'bg-rose-500',
}

const statusLabel = computed(() => {
  if (props.item.status === 'complete' && props.item.results) {
    const count = props.item.results.summary.n_pathways_stage2
    return `Complete — ${count} pathway${count !== 1 ? 's' : ''}`
  }
  const labels: Record<string, string> = {
    pending: 'Pending',
    uploading: 'Uploading...',
    running: 'Running',
    complete: 'Complete',
    error: 'Error',
  }
  return labels[props.item.status]
})

const isStale = computed(() => {
  if (props.item.status !== 'complete') return false
  if (!props.item.ranSpecies || !props.item.ranVersion) return false
  return (
    props.item.species !== props.item.ranSpecies ||
    props.item.reactomeVer !== props.item.ranVersion
  )
})

function rerun() {
  // Reset to pending so runFile picks it up
  props.item.status = 'pending'
  props.item.progress = 0
  props.item.error = null
  props.item.results = null
  analysis.runFile(props.item.id)
}
</script>

<template>
  <div class="card p-4">
    <!-- Stale settings warning -->
    <div
      v-if="isStale"
      class="mb-3 flex items-center gap-2 px-3 py-2 rounded-lg bg-amber-50 border border-amber-200 text-xs text-amber-800"
    >
      <svg class="w-4 h-4 text-amber-500 flex-shrink-0" fill="none" viewBox="0 0 24 24" stroke="currentColor" stroke-width="1.5">
        <path stroke-linecap="round" stroke-linejoin="round" d="M12 9v3.75m-9.303 3.376c-.866 1.5.217 3.374 1.948 3.374h14.71c1.73 0 2.813-1.874 1.948-3.374L13.949 3.378c-.866-1.5-3.032-1.5-3.898 0L2.697 16.126zM12 15.75h.007v.008H12v-.008z" />
      </svg>
      Settings have changed since last run. Results may be outdated.
    </div>

    <div class="flex items-start gap-4">
      <!-- Status dot -->
      <div class="mt-1">
        <span class="block w-2.5 h-2.5 rounded-full" :class="statusColors[item.status]" />
      </div>

      <!-- File info -->
      <div class="flex-1 min-w-0">
        <div class="flex items-center gap-2 mb-2 flex-wrap">
          <h3 class="text-sm font-medium text-slate-900 truncate">{{ item.filename }}</h3>
          <span class="text-xs text-slate-500">{{ statusLabel }}</span>
          <!-- Defaults / custom badge -->
          <span
            v-if="item.usingDefaults"
            class="text-[10px] px-1.5 py-0.5 rounded bg-slate-100 text-slate-500 font-medium"
            title="Settings follow the global Defaults panel above. Editing any setting will detach this file."
          >Using defaults</span>
          <button
            v-else-if="item.status === 'pending'"
            class="text-[10px] px-1.5 py-0.5 rounded bg-amber-100 text-amber-700 font-medium hover:bg-amber-200 transition-colors flex items-center gap-1"
            title="This file has custom settings. Click to reset to current defaults."
            @click="analysis.resetFileToDefaults(item.id)"
          >
            <svg class="w-2.5 h-2.5" fill="none" viewBox="0 0 24 24" stroke="currentColor" stroke-width="2.5">
              <path stroke-linecap="round" stroke-linejoin="round" d="M16.023 9.348h4.992v-.001M2.985 19.644v-4.992m0 0h4.992m-4.993 0l3.181 3.183a8.25 8.25 0 0013.803-3.7M4.031 9.865a8.25 8.25 0 0113.803-3.7l3.181 3.182m0-4.991v4.99" />
            </svg>
            Custom · reset
          </button>
          <span
            v-else
            class="text-[10px] px-1.5 py-0.5 rounded bg-amber-50 text-amber-600 font-medium"
            title="This file used custom settings (not the current defaults)."
          >Custom</span>
        </div>

        <!-- Settings (editable when pending or complete) -->
        <div v-if="item.status === 'pending' || item.status === 'complete'" class="grid grid-cols-2 xl:grid-cols-4 gap-3">
          <div>
            <label class="text-xs text-slate-500">Species</label>
            <select
              class="input mt-1"
              :value="item.species"
              @change="analysis.updateFileSettings(item.id, { species: ($event.target as HTMLSelectElement).value })"
            >
              <option value="human">Human</option>
              <option value="mouse">Mouse</option>
            </select>
          </div>
          <div>
            <label class="text-xs text-slate-500">Reactome Version</label>
            <select
              class="input mt-1"
              :value="item.reactomeVer"
              @change="analysis.updateFileSettings(item.id, { reactomeVer: ($event.target as HTMLSelectElement).value })"
            >
              <option value="V95">V95</option>
              <option value="V94">V94</option>
              <option value="V93">V93</option>
              <option value="V92">V92</option>
              <option value="V91">V91</option>
            </select>
          </div>
          <div>
            <label class="text-xs text-slate-500">p-adj Threshold</label>
            <input
              type="number"
              class="input mt-1"
              :value="item.padjThresh"
              step="0.01"
              min="0"
              max="1"
              @change="analysis.updateFileSettings(item.id, { padjThresh: parseFloat(($event.target as HTMLInputElement).value) })"
            />
          </div>
          <div>
            <label class="text-xs text-slate-500">Group Name</label>
            <input
              type="text"
              class="input mt-1"
              :value="item.groupName"
              @change="analysis.updateFileSettings(item.id, { groupName: ($event.target as HTMLInputElement).value })"
            />
          </div>
        </div>

        <!-- Settings summary (non-editable when running/uploading) -->
        <div v-else-if="item.status === 'running' || item.status === 'uploading'" class="flex gap-4 text-xs text-slate-500">
          <span>{{ item.species }}</span>
          <span>{{ item.reactomeVer }}</span>
          <span>padj &lt; {{ item.padjThresh }}</span>
          <span>{{ item.groupName }}</span>
        </div>

        <!-- Error settings summary -->
        <div v-else-if="item.status === 'error'" class="flex gap-4 text-xs text-slate-500">
          <span>{{ item.species }}</span>
          <span>{{ item.reactomeVer }}</span>
          <span>padj &lt; {{ item.padjThresh }}</span>
          <span>{{ item.groupName }}</span>
        </div>

        <!-- Progress bar -->
        <div v-if="item.status === 'running' || item.status === 'uploading'" class="mt-3">
          <div class="h-1.5 bg-slate-200 rounded-full overflow-hidden">
            <div
              class="h-full bg-indigo-500 rounded-full transition-all duration-300"
              :style="{ width: `${item.progress}%` }"
            />
          </div>
          <p class="text-xs text-slate-500 mt-1">{{ item.progress }}%</p>
        </div>

        <!-- Error message -->
        <p v-if="item.error" class="text-xs text-rose-600 mt-2">{{ item.error }}</p>

        <!-- Results summary -->
        <div v-if="item.status === 'complete' && item.results" class="mt-2 flex gap-4 text-xs">
          <span class="text-emerald-600 font-medium">
            {{ item.results.summary.n_input_genes_total }} DE genes
          </span>
          <span class="text-rose-600">
            {{ item.results.summary.n_input_genes_up }} up
          </span>
          <span class="text-indigo-500">
            {{ item.results.summary.n_input_genes_down }} down
          </span>
          <span class="text-slate-600">
            {{ item.results.summary.n_pathways_stage2 }} significant pathways
          </span>
        </div>
      </div>

      <!-- Actions -->
      <div class="flex items-center gap-2">
        <button
          v-if="item.status === 'pending'"
          class="btn btn-sm btn-primary"
          @click="analysis.runFile(item.id)"
        >
          Run
        </button>
        <button
          v-if="item.status === 'complete'"
          class="btn btn-sm btn-primary"
          @click="rerun"
        >
          Re-run
        </button>
        <button
          v-if="item.status === 'pending' || item.status === 'error'"
          class="btn btn-sm btn-ghost text-slate-400 hover:text-rose-500"
          @click="analysis.removeFile(item.id)"
        >
          <svg class="w-4 h-4" viewBox="0 0 20 20" fill="currentColor">
            <path d="M6.28 5.22a.75.75 0 00-1.06 1.06L8.94 10l-3.72 3.72a.75.75 0 101.06 1.06L10 11.06l3.72 3.72a.75.75 0 101.06-1.06L11.06 10l3.72-3.72a.75.75 0 00-1.06-1.06L10 8.94 6.28 5.22z" />
          </svg>
        </button>
      </div>
    </div>
  </div>
</template>
