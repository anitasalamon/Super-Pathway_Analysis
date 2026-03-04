<script setup lang="ts">
import { onMounted, ref } from 'vue'

const visible = ref(false)

onMounted(() => {
  // Slight delay for entrance animation
  setTimeout(() => { visible.value = true }, 300)
})

const stages = [
  { count: 12, label: '20,000+', sublabel: 'Genes', color: '#64748b', pulse: true },
  { count: 8, label: '~3,500', sublabel: 'DE Genes', color: null, pulse: true },   // mixed rose/indigo
  { count: 5, label: '~2,000', sublabel: 'Pathways', color: null, pulse: false },   // varied colors
  { count: 3, label: '29', sublabel: 'Super-Pathways', color: '#3b82f6', pulse: false },
]

const deColors = ['#e11d48', '#6366f1', '#e11d48', '#6366f1', '#e11d48', '#6366f1', '#e11d48', '#6366f1']
const pathwayColors = ['#6366f1', '#f59e0b', '#10b981', '#ec4899', '#0ea5e9']
</script>

<template>
  <div
    class="flex items-center justify-center gap-2 md:gap-4 transition-all duration-700"
    :class="visible ? 'opacity-100 translate-y-0' : 'opacity-0 translate-y-4'"
  >
    <template v-for="(stage, si) in stages" :key="si">
      <div class="flex flex-col items-center gap-2">
        <!-- Dots -->
        <div class="flex flex-wrap justify-center gap-1.5 max-w-[120px]">
          <span
            v-for="di in stage.count"
            :key="di"
            class="inline-block w-2.5 h-2.5 rounded-full"
            :class="stage.pulse ? 'animate-funnel-pulse' : ''"
            :style="{
              backgroundColor: si === 0
                ? stage.color!
                : si === 1
                  ? deColors[(di - 1) % deColors.length]
                  : si === 2
                    ? pathwayColors[(di - 1) % pathwayColors.length]
                    : stage.color!,
              animationDelay: stage.pulse ? `${(di - 1) * 150}ms` : '0ms',
              width: si === 3 ? '14px' : undefined,
              height: si === 3 ? '14px' : undefined,
              borderRadius: si === 3 ? '4px' : undefined,
            }"
          />
        </div>
        <!-- Label -->
        <div class="text-center">
          <div class="text-sm font-bold text-white">{{ stage.label }}</div>
          <div class="text-[10px] text-slate-500 uppercase tracking-wider">{{ stage.sublabel }}</div>
        </div>
      </div>

      <!-- Arrow between stages -->
      <svg v-if="si < stages.length - 1" class="w-5 h-5 text-slate-600 flex-shrink-0" viewBox="0 0 20 20" fill="currentColor">
        <path fill-rule="evenodd" d="M7.21 14.77a.75.75 0 01.02-1.06L11.168 10 7.23 6.29a.75.75 0 111.04-1.08l4.5 4.25a.75.75 0 010 1.08l-4.5 4.25a.75.75 0 01-1.06-.02z" />
      </svg>
    </template>
  </div>
</template>
