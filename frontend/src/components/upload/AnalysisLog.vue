<script setup lang="ts">
import { useAnalysisStore } from '@/stores/analysis'

const store = useAnalysisStore()
</script>

<template>
  <div class="card overflow-hidden">
    <div class="flex items-center gap-2 p-4 border-b border-slate-100">
      <!-- Terminal icon -->
      <svg class="w-4 h-4 text-slate-400" fill="none" viewBox="0 0 24 24" stroke="currentColor" stroke-width="1.5">
        <path stroke-linecap="round" stroke-linejoin="round" d="M6.75 7.5l3 2.25-3 2.25m4.5 0h3m-9 8.25h13.5A2.25 2.25 0 0021 18V6a2.25 2.25 0 00-2.25-2.25H5.25A2.25 2.25 0 003 6v12a2.25 2.25 0 002.25 2.25z" />
      </svg>
      <h3 class="text-sm font-semibold text-slate-700">Analysis Log</h3>
    </div>
    <div class="p-4">
      <pre
        class="bg-slate-50 rounded-lg p-3 text-xs font-mono max-h-[300px] overflow-y-auto leading-relaxed"
      ><template v-if="store.logEntries.length === 0"><span class="text-slate-400">Upload a file and click Run Analysis to begin.</span></template><template v-for="entry in store.logEntries" :key="entry.id"><span
          :class="{
            'text-slate-600': entry.type === 'info' || entry.type === 'processing',
            'text-emerald-600': entry.type === 'success',
            'text-rose-600': entry.type === 'error',
          }"
        ><template v-if="entry.type === 'processing'"><span class="animate-pulse">&#9679;</span> </template><template v-else-if="entry.type === 'success'">&#10003; </template><template v-else-if="entry.type === 'error'">&#10007; </template><template v-else>&#8226; </template>{{ entry.message }}
</span></template></pre>
    </div>
  </div>
</template>
