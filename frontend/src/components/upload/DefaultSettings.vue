<script setup lang="ts">
import { useAnalysisStore } from '@/stores/analysis'

const store = useAnalysisStore()
</script>

<template>
  <div class="space-y-3">
    <div class="space-y-0.5">
      <p class="text-xs font-semibold text-slate-400 uppercase tracking-wider">Default settings</p>
      <p class="text-[11px] text-slate-400">Applied to new uploads and to any pending file marked "Using defaults".</p>
    </div>
    <div class="grid grid-cols-2 gap-3">
      <!-- Species -->
      <div>
        <label class="flex items-center gap-1.5 text-xs text-slate-600 mb-1">
          <!-- Paw icon -->
          <svg class="w-3.5 h-3.5 text-slate-400" fill="none" viewBox="0 0 24 24" stroke="currentColor" stroke-width="1.5">
            <path stroke-linecap="round" stroke-linejoin="round" d="M6.633 10.25c.806 0 1.533-.446 2.031-1.08a9.041 9.041 0 012.861-2.4c.723-.384 1.35-.956 1.653-1.715a4.498 4.498 0 00.322-1.672V3.1a2 2 0 00-.891-.317A9.97 9.97 0 0012 2.75a9.97 9.97 0 00-.609.033 2 2 0 00-.891.317v.233c0 .574.113 1.143.322 1.672.303.76.93 1.331 1.653 1.715a9.04 9.04 0 012.861 2.4c.498.634 1.225 1.08 2.031 1.08h0A2.25 2.25 0 0019.5 8c0-4.142-3.358-7.5-7.5-7.5S4.5 3.858 4.5 8a2.25 2.25 0 002.133 2.25z" />
          </svg>
          Species
        </label>
        <select v-model="store.defaultSpecies" class="input w-full">
          <option value="human">Human</option>
          <option value="mouse">Mouse</option>
        </select>
      </div>

      <!-- Reactome Version -->
      <div>
        <label class="flex items-center gap-1.5 text-xs text-slate-600 mb-1">
          <!-- Database icon -->
          <svg class="w-3.5 h-3.5 text-slate-400" fill="none" viewBox="0 0 24 24" stroke="currentColor" stroke-width="1.5">
            <path stroke-linecap="round" stroke-linejoin="round" d="M20.25 6.375c0 2.278-3.694 4.125-8.25 4.125S3.75 8.653 3.75 6.375m16.5 0c0-2.278-3.694-4.125-8.25-4.125S3.75 4.097 3.75 6.375m16.5 0v11.25c0 2.278-3.694 4.125-8.25 4.125s-8.25-1.847-8.25-4.125V6.375m16.5 0v3.75c0 2.278-3.694 4.125-8.25 4.125s-8.25-1.847-8.25-4.125v-3.75" />
          </svg>
          Reactome Version
        </label>
        <select v-model="store.defaultReactomeVer" class="input w-full">
          <option value="V95">V95</option>
          <option value="V94">V94</option>
          <option value="V93">V93</option>
          <option value="V92">V92</option>
          <option value="V91">V91</option>
        </select>
      </div>
    </div>
  </div>
</template>
