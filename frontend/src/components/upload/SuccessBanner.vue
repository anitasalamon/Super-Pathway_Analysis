<script setup lang="ts">
import { computed } from 'vue'
import { useRouter } from 'vue-router'
import { useAnalysisStore } from '@/stores/analysis'

const router = useRouter()
const store = useAnalysisStore()

const completedItems = computed(() => {
  return store.queue.filter(f => f.status === 'complete' && f.results)
})

const firstResult = computed(() => completedItems.value[0]?.results ?? null)

const metaBadges = computed(() => {
  if (!firstResult.value) return []
  const s = firstResult.value.summary
  return [
    { label: s.species, color: 'emerald', icon: 'paw' },
    { label: s.reactome_ver, color: 'blue', icon: 'database' },
    { label: new Date().toLocaleDateString(), color: 'slate', icon: 'calendar' },
  ]
})

const groupSummaries = computed(() => {
  return completedItems.value
    .filter(item => item.results)
    .map(item => ({
      group: item.groupName,
      up: item.results!.summary.n_input_genes_up,
      down: item.results!.summary.n_input_genes_down,
      total: item.results!.summary.n_input_genes_total,
    }))
})
</script>

<template>
  <div class="rounded-xl overflow-hidden bg-gradient-to-r from-slate-900 to-[#1e3a5f] p-6 text-white">
    <!-- Meta badges -->
    <div class="flex flex-wrap gap-2 mb-4 justify-end">
      <span
        v-for="badge in metaBadges"
        :key="badge.label"
        class="inline-flex items-center gap-1.5 px-2.5 py-1 rounded-full text-xs font-medium"
        :class="{
          'bg-emerald-500/20 text-emerald-300': badge.color === 'emerald',
          'bg-blue-500/20 text-blue-300': badge.color === 'blue',
          'bg-slate-500/20 text-slate-300': badge.color === 'slate',
        }"
      >
        <!-- Paw -->
        <svg v-if="badge.icon === 'paw'" class="w-3 h-3" fill="none" viewBox="0 0 24 24" stroke="currentColor" stroke-width="1.5">
          <path stroke-linecap="round" stroke-linejoin="round" d="M6.633 10.25c.806 0 1.533-.446 2.031-1.08a9.041 9.041 0 012.861-2.4c.723-.384 1.35-.956 1.653-1.715a4.498 4.498 0 00.322-1.672V3.1a2 2 0 00-.891-.317A9.97 9.97 0 0012 2.75a9.97 9.97 0 00-.609.033 2 2 0 00-.891.317v.233c0 .574.113 1.143.322 1.672.303.76.93 1.331 1.653 1.715a9.04 9.04 0 012.861 2.4c.498.634 1.225 1.08 2.031 1.08h0A2.25 2.25 0 0019.5 8c0-4.142-3.358-7.5-7.5-7.5S4.5 3.858 4.5 8a2.25 2.25 0 002.133 2.25z" />
        </svg>
        <!-- Database -->
        <svg v-if="badge.icon === 'database'" class="w-3 h-3" fill="none" viewBox="0 0 24 24" stroke="currentColor" stroke-width="1.5">
          <path stroke-linecap="round" stroke-linejoin="round" d="M20.25 6.375c0 2.278-3.694 4.125-8.25 4.125S3.75 8.653 3.75 6.375m16.5 0c0-2.278-3.694-4.125-8.25-4.125S3.75 4.097 3.75 6.375m16.5 0v11.25c0 2.278-3.694 4.125-8.25 4.125s-8.25-1.847-8.25-4.125V6.375m16.5 0v3.75c0 2.278-3.694 4.125-8.25 4.125s-8.25-1.847-8.25-4.125v-3.75" />
        </svg>
        <!-- Calendar -->
        <svg v-if="badge.icon === 'calendar'" class="w-3 h-3" fill="none" viewBox="0 0 24 24" stroke="currentColor" stroke-width="1.5">
          <path stroke-linecap="round" stroke-linejoin="round" d="M6.75 3v2.25M17.25 3v2.25M3 18.75V7.5a2.25 2.25 0 012.25-2.25h13.5A2.25 2.25 0 0121 7.5v11.25m-18 0A2.25 2.25 0 005.25 21h13.5A2.25 2.25 0 0021 18.75m-18 0v-7.5A2.25 2.25 0 015.25 9h13.5A2.25 2.25 0 0121 11.25v7.5" />
        </svg>
        {{ badge.label }}
      </span>
    </div>

    <!-- Header -->
    <div class="flex items-center gap-3 mb-4">
      <svg class="w-7 h-7 text-emerald-400" viewBox="0 0 20 20" fill="currentColor">
        <path fill-rule="evenodd" d="M10 18a8 8 0 100-16 8 8 0 000 16zm3.857-9.809a.75.75 0 00-1.214-.882l-3.483 4.79-1.88-1.88a.75.75 0 10-1.06 1.061l2.5 2.5a.75.75 0 001.137-.089l4-5.5z" clip-rule="evenodd" />
      </svg>
      <h2 class="text-lg font-bold">Analysis Complete</h2>
    </div>

    <!-- Per-group summary -->
    <div class="space-y-2 mb-5">
      <div
        v-for="g in groupSummaries"
        :key="g.group"
        class="flex items-center gap-4 text-sm"
      >
        <span class="font-medium text-slate-300 min-w-[120px]">{{ g.group }}</span>
        <span class="inline-flex items-center gap-1 text-rose-400">
          <svg class="w-3 h-3" fill="currentColor" viewBox="0 0 20 20">
            <path fill-rule="evenodd" d="M10 17a.75.75 0 01-.75-.75V5.612L5.29 9.77a.75.75 0 01-1.08-1.04l5.25-5.5a.75.75 0 011.08 0l5.25 5.5a.75.75 0 11-1.08 1.04l-3.96-4.158V16.25A.75.75 0 0110 17z" clip-rule="evenodd" />
          </svg>
          {{ g.up }} up
        </span>
        <span class="inline-flex items-center gap-1 text-indigo-400">
          <svg class="w-3 h-3" fill="currentColor" viewBox="0 0 20 20">
            <path fill-rule="evenodd" d="M10 3a.75.75 0 01.75.75v10.638l3.96-4.158a.75.75 0 111.08 1.04l-5.25 5.5a.75.75 0 01-1.08 0l-5.25-5.5a.75.75 0 111.08-1.04l3.96 4.158V3.75A.75.75 0 0110 3z" clip-rule="evenodd" />
          </svg>
          {{ g.down }} down
        </span>
        <span class="text-slate-400 text-xs">({{ g.total }} total)</span>
      </div>
    </div>

    <!-- Action button -->
    <button
      class="w-full flex items-center justify-center gap-2 px-5 py-3 rounded-lg bg-blue-600 hover:bg-blue-700 text-white text-sm font-medium transition-colors"
      @click="router.push('/pathway-change')"
    >
      <!-- Chart icon -->
      <svg class="w-4 h-4" fill="none" viewBox="0 0 24 24" stroke="currentColor" stroke-width="1.5">
        <path stroke-linecap="round" stroke-linejoin="round" d="M3 13.125C3 12.504 3.504 12 4.125 12h2.25c.621 0 1.125.504 1.125 1.125v6.75C7.5 20.496 6.996 21 6.375 21h-2.25A1.125 1.125 0 013 19.875v-6.75zM9.75 8.625c0-.621.504-1.125 1.125-1.125h2.25c.621 0 1.125.504 1.125 1.125v11.25c0 .621-.504 1.125-1.125 1.125h-2.25a1.125 1.125 0 01-1.125-1.125V8.625zM16.5 4.125c0-.621.504-1.125 1.125-1.125h2.25C20.496 3 21 3.504 21 4.125v15.75c0 .621-.504 1.125-1.125 1.125h-2.25a1.125 1.125 0 01-1.125-1.125V4.125z" />
      </svg>
      Explore Changed Pathways
      <!-- Arrow icon -->
      <svg class="w-4 h-4" fill="none" viewBox="0 0 24 24" stroke="currentColor" stroke-width="2">
        <path stroke-linecap="round" stroke-linejoin="round" d="M13.5 4.5L21 12m0 0l-7.5 7.5M21 12H3" />
      </svg>
    </button>
  </div>
</template>
