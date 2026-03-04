<script setup lang="ts">
import { ref } from 'vue'
import { useAnalysisStore } from '@/stores/analysis'

const store = useAnalysisStore()
const expanded = ref(false)
</script>

<template>
  <div class="card">
    <button
      class="w-full flex items-center justify-between p-4 text-sm font-medium text-slate-700 hover:bg-slate-50"
      @click="expanded = !expanded"
    >
      Expert Filter Settings
      <svg class="w-4 h-4 transition-transform" :class="{ 'rotate-180': expanded }" viewBox="0 0 20 20" fill="currentColor">
        <path fill-rule="evenodd" d="M5.23 7.21a.75.75 0 011.06.02L10 11.168l3.71-3.938a.75.75 0 111.08 1.04l-4.25 4.5a.75.75 0 01-1.08 0l-4.25-4.5a.75.75 0 01.02-1.06z" />
      </svg>
    </button>
    <div v-if="expanded" class="p-4 border-t border-slate-200 space-y-4">
      <div class="grid grid-cols-3 gap-4">
        <div>
          <label class="label">AGR Threshold</label>
          <input
            type="number"
            class="input"
            :value="store.agrThreshold"
            step="0.05"
            min="0"
            max="2"
            @change="store.agrThreshold = parseFloat(($event.target as HTMLInputElement).value)"
          />
          <p class="text-xs text-slate-400 mt-1">Absolute Gene Ratio minimum</p>
        </div>
        <div>
          <label class="label">AFC Threshold</label>
          <input
            type="number"
            class="input"
            :value="store.afcThreshold"
            step="0.1"
            min="0"
            @change="store.afcThreshold = parseFloat(($event.target as HTMLInputElement).value)"
          />
          <p class="text-xs text-slate-400 mt-1">Average Fold Change minimum</p>
        </div>
        <div>
          <label class="label">Percentile</label>
          <input
            type="number"
            class="input"
            :value="store.percentile"
            step="5"
            min="0"
            max="100"
            @change="store.percentile = parseInt(($event.target as HTMLInputElement).value)"
          />
          <p class="text-xs text-slate-400 mt-1">Keep pathways above Nth percentile</p>
        </div>
      </div>
    </div>
  </div>
</template>
