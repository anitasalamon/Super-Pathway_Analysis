<script setup lang="ts">
import { ref, computed } from 'vue'
import { useAnalysisStore } from '@/stores/analysis'

const store = useAnalysisStore()
const expanded = ref(false)
const page = ref(0)
const pageSize = 10

const previewItem = computed(() => {
  return store.queue.find(f => f.previewData && f.previewData.length > 0) ?? null
})

const headers = computed(() => {
  if (!previewItem.value?.previewData?.length) return []
  return Object.keys(previewItem.value.previewData[0])
})

const totalRows = computed(() => previewItem.value?.previewData?.length ?? 0)

const totalPages = computed(() => Math.ceil(totalRows.value / pageSize))

const pagedRows = computed(() => {
  if (!previewItem.value?.previewData) return []
  const start = page.value * pageSize
  return previewItem.value.previewData.slice(start, start + pageSize)
})
</script>

<template>
  <div v-if="previewItem" class="card overflow-hidden">
    <button
      class="w-full flex items-center gap-3 p-4 text-left hover:bg-slate-50 transition-colors"
      @click="expanded = !expanded"
    >
      <!-- Eye icon -->
      <svg class="w-5 h-5 text-slate-400 flex-shrink-0" fill="none" viewBox="0 0 24 24" stroke="currentColor" stroke-width="1.5">
        <path stroke-linecap="round" stroke-linejoin="round" d="M2.036 12.322a1.012 1.012 0 010-.639C3.423 7.51 7.36 4.5 12 4.5c4.638 0 8.573 3.007 9.963 7.178.07.207.07.431 0 .639C20.577 16.49 16.64 19.5 12 19.5c-4.638 0-8.573-3.007-9.963-7.178z" />
        <path stroke-linecap="round" stroke-linejoin="round" d="M15 12a3 3 0 11-6 0 3 3 0 016 0z" />
      </svg>
      <div class="flex-1">
        <span class="text-sm font-semibold text-slate-700">File Preview</span>
        <span class="text-xs text-slate-400 ml-2">click to {{ expanded ? 'collapse' : 'expand' }}</span>
      </div>
      <svg
        class="w-4 h-4 text-slate-400 transition-transform"
        :class="{ 'rotate-180': expanded }"
        fill="none" viewBox="0 0 24 24" stroke="currentColor" stroke-width="2"
      >
        <path stroke-linecap="round" stroke-linejoin="round" d="M19.5 8.25l-7.5 7.5-7.5-7.5" />
      </svg>
    </button>

    <div v-if="expanded" class="px-4 pb-4">
      <p class="text-xs text-slate-500 mb-3">
        Preview of: <strong>{{ previewItem.filename }}</strong> (first {{ totalRows }} rows)
      </p>

      <div class="overflow-x-auto border border-slate-200 rounded-lg">
        <table class="w-full text-xs">
          <thead>
            <tr class="bg-slate-50">
              <th
                v-for="h in headers"
                :key="h"
                class="px-3 py-2 text-left font-medium text-slate-500 whitespace-nowrap"
              >{{ h }}</th>
            </tr>
          </thead>
          <tbody>
            <tr
              v-for="(row, i) in pagedRows"
              :key="i"
              class="border-t border-slate-100 hover:bg-slate-50"
            >
              <td
                v-for="h in headers"
                :key="h"
                class="px-3 py-1.5 font-mono text-slate-700 whitespace-nowrap"
              >{{ row[h] }}</td>
            </tr>
          </tbody>
        </table>
      </div>

      <!-- Pagination -->
      <div v-if="totalPages > 1" class="flex items-center justify-between mt-3">
        <span class="text-xs text-slate-500">
          Page {{ page + 1 }} of {{ totalPages }}
        </span>
        <div class="flex gap-2">
          <button
            class="btn btn-sm btn-ghost"
            :disabled="page === 0"
            @click="page--"
          >Prev</button>
          <button
            class="btn btn-sm btn-ghost"
            :disabled="page >= totalPages - 1"
            @click="page++"
          >Next</button>
        </div>
      </div>
    </div>
  </div>
</template>
