<script setup lang="ts">
import { ref } from 'vue'
import { useAnalysisStore } from '@/stores/analysis'

const store = useAnalysisStore()
const expanded = ref(false)
const expertExpanded = ref(false)
</script>

<template>
  <div class="border border-slate-200 rounded-lg overflow-hidden">
    <button
      class="w-full flex items-center gap-3 px-4 py-3 text-left hover:bg-slate-50 transition-colors"
      @click="expanded = !expanded"
    >
      <!-- Sliders icon -->
      <svg class="w-4 h-4 text-slate-400 flex-shrink-0" fill="none" viewBox="0 0 24 24" stroke="currentColor" stroke-width="1.5">
        <path stroke-linecap="round" stroke-linejoin="round" d="M10.5 6h9.75M10.5 6a1.5 1.5 0 11-3 0m3 0a1.5 1.5 0 10-3 0M3.75 6H7.5m3 12h9.75m-9.75 0a1.5 1.5 0 01-3 0m3 0a1.5 1.5 0 00-3 0m-3.75 0H7.5m9-6h3.75m-3.75 0a1.5 1.5 0 01-3 0m3 0a1.5 1.5 0 00-3 0m-9.75 0h9.75" />
      </svg>
      <span class="text-sm font-medium text-slate-700">Advanced Settings</span>
      <svg
        class="w-4 h-4 text-slate-400 ml-auto transition-transform"
        :class="{ 'rotate-180': expanded }"
        fill="none" viewBox="0 0 24 24" stroke="currentColor" stroke-width="2"
      >
        <path stroke-linecap="round" stroke-linejoin="round" d="M19.5 8.25l-7.5 7.5-7.5-7.5" />
      </svg>
    </button>

    <div v-if="expanded" class="px-4 pb-4 space-y-4 border-t border-slate-100 pt-3">
      <!-- Adj. P-value threshold -->
      <div>
        <label class="text-xs font-medium text-slate-600 mb-1 block">Adj. P-value Threshold</label>
        <input
          v-model.number="store.defaultPadjThresh"
          type="number"
          class="input w-full"
          step="0.01"
          min="0.001"
          max="0.1"
        />
      </div>

      <!-- Quality gate note -->
      <div class="flex items-start gap-2 text-xs text-slate-500">
        <svg class="w-3.5 h-3.5 text-slate-400 mt-0.5 flex-shrink-0" fill="none" viewBox="0 0 24 24" stroke="currentColor" stroke-width="1.5">
          <path stroke-linecap="round" stroke-linejoin="round" d="M11.25 11.25l.041-.02a.75.75 0 011.063.852l-.708 2.836a.75.75 0 001.063.853l.041-.021M21 12a9 9 0 11-18 0 9 9 0 0118 0zm-9-3.75h.008v.008H12V8.25z" />
        </svg>
        <span><strong>Quality gate (Stage 1):</strong> pathway size &ge; 10 genes, DE genes &ge; 2</span>
      </div>

      <!-- Enrichment cutoff note -->
      <div class="flex items-start gap-2 text-xs text-slate-500">
        <svg class="w-3.5 h-3.5 text-slate-400 mt-0.5 flex-shrink-0" fill="none" viewBox="0 0 24 24" stroke="currentColor" stroke-width="1.5">
          <path stroke-linecap="round" stroke-linejoin="round" d="M11.25 11.25l.041-.02a.75.75 0 011.063.852l-.708 2.836a.75.75 0 001.063.853l.041-.021M21 12a9 9 0 11-18 0 9 9 0 0118 0zm-9-3.75h.008v.008H12V8.25z" />
        </svg>
        <span><strong>Enrichment cutoff (Stage 2):</strong> AGR &ge; 0.2, AFC &ge; 0.5</span>
      </div>

      <!-- Expert Settings (nested collapsible) -->
      <div class="border border-slate-200 rounded-lg overflow-hidden">
        <button
          class="w-full flex items-center gap-2 px-3 py-2 text-left hover:bg-slate-50 transition-colors"
          @click="expertExpanded = !expertExpanded"
        >
          <!-- Flask icon -->
          <svg class="w-3.5 h-3.5 text-slate-400 flex-shrink-0" fill="none" viewBox="0 0 24 24" stroke="currentColor" stroke-width="1.5">
            <path stroke-linecap="round" stroke-linejoin="round" d="M9.75 3.104v5.714a2.25 2.25 0 01-.659 1.591L5 14.5M9.75 3.104c-.251.023-.501.05-.75.082m.75-.082a24.301 24.301 0 014.5 0m0 0v5.714c0 .597.237 1.17.659 1.591L19.8 15.3M14.25 3.104c.251.023.501.05.75.082M19.8 15.3l-1.57.393A9.065 9.065 0 0112 15a9.065 9.065 0 00-6.23.693L5 14.5m14.8.8l.402 1.607a1.125 1.125 0 01-1.032 1.407H4.83a1.125 1.125 0 01-1.032-1.407l.402-1.607" />
          </svg>
          <span class="text-xs font-medium text-slate-600">Expert Settings</span>
          <svg
            class="w-3 h-3 text-slate-400 ml-auto transition-transform"
            :class="{ 'rotate-180': expertExpanded }"
            fill="none" viewBox="0 0 24 24" stroke="currentColor" stroke-width="2"
          >
            <path stroke-linecap="round" stroke-linejoin="round" d="M19.5 8.25l-7.5 7.5-7.5-7.5" />
          </svg>
        </button>

        <div v-if="expertExpanded" class="px-3 pb-3 space-y-3 border-t border-slate-100 pt-2">
          <div>
            <label class="text-xs text-slate-600 mb-1 block">AGR Floor</label>
            <input
              v-model.number="store.agrThreshold"
              type="number"
              class="input w-full"
              step="0.05"
              min="0"
              max="1"
            />
          </div>
          <div>
            <label class="text-xs text-slate-600 mb-1 block">AFC Floor</label>
            <input
              v-model.number="store.afcThreshold"
              type="number"
              class="input w-full"
              step="0.1"
              min="0"
              max="10"
            />
          </div>
        </div>
      </div>
    </div>
  </div>
</template>
