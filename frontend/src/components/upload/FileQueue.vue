<script setup lang="ts">
import { useAnalysisStore } from '@/stores/analysis'
import FileQueueCard from './FileQueueCard.vue'

const analysis = useAnalysisStore()
</script>

<template>
  <div class="space-y-3">
    <h2 class="text-sm font-semibold text-slate-700">
      File Queue
      <span class="text-xs font-normal text-slate-500">({{ analysis.queue.length }} file{{ analysis.queue.length !== 1 ? 's' : '' }})</span>
    </h2>

    <div class="max-h-[500px] overflow-y-auto space-y-3 pr-1">
      <FileQueueCard
        v-for="item in analysis.queue"
        :key="item.id"
        :item="item"
      />
    </div>
  </div>
</template>
