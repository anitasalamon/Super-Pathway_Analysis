<script setup lang="ts">
import { ref } from 'vue'

const emit = defineEmits<{ filesAdded: [files: File[]] }>()

const dragActive = ref(false)
const fileInput = ref<HTMLInputElement>()

function handleDrop(e: DragEvent) {
  dragActive.value = false
  const files = Array.from(e.dataTransfer?.files || [])
  if (files.length) emit('filesAdded', files)
}

function handleFileInput(e: Event) {
  const target = e.target as HTMLInputElement
  const files = Array.from(target.files || [])
  if (files.length) emit('filesAdded', files)
  target.value = ''
}
</script>

<template>
  <div
    class="border-2 border-dashed rounded-xl p-8 text-center transition-colors cursor-pointer"
    :class="dragActive ? 'border-indigo-500 bg-indigo-50' : 'border-slate-300 hover:border-slate-400 bg-white'"
    @dragover.prevent="dragActive = true"
    @dragleave="dragActive = false"
    @drop.prevent="handleDrop"
    @click="fileInput?.click()"
  >
    <svg class="w-10 h-10 text-slate-400 mx-auto mb-3" viewBox="0 0 20 20" fill="currentColor">
      <path fill-rule="evenodd" d="M3 17a1 1 0 011-1h12a1 1 0 110 2H4a1 1 0 01-1-1zM6.293 6.707a1 1 0 010-1.414l3-3a1 1 0 011.414 0l3 3a1 1 0 01-1.414 1.414L11 5.414V13a1 1 0 11-2 0V5.414L7.707 6.707a1 1 0 01-1.414 0z" />
    </svg>
    <p class="text-sm font-medium text-slate-700 mb-1">
      Drop files here or click to browse
    </p>
    <p class="text-xs text-slate-500">
      Supports CSV, TSV, TXT, and Excel files with DE results
    </p>
    <input ref="fileInput" type="file" class="hidden" multiple accept=".csv,.tsv,.txt,.xlsx,.xls" @change="handleFileInput" />
  </div>
</template>
