<script setup lang="ts">
import { ref } from 'vue'

defineProps<{
  label: string
  path: string
  active: boolean
  step?: string
  completed?: boolean
  submenu?: { label: string; path: string }[]
}>()

defineEmits<{
  click: [path: string]
}>()

const showSubmenu = ref(false)
</script>

<template>
  <div
    class="relative"
    @mouseenter="submenu && (showSubmenu = true)"
    @mouseleave="showSubmenu = false"
  >
    <button
      class="flex flex-col items-center gap-px px-[18px] py-[14px] text-xs font-medium transition-all duration-150 border-b-2"
      :class="active
        ? 'text-white font-semibold border-indigo-500'
        : completed
          ? 'text-emerald-400 hover:text-emerald-300 border-emerald-500/50'
          : 'text-slate-500 hover:text-slate-100 border-transparent'"
      @click="$emit('click', path)"
    >
      <span v-if="step" class="flex items-center gap-0.5 text-[10px] font-semibold uppercase tracking-wider" :class="active ? 'opacity-70' : completed ? 'text-emerald-500/70' : 'opacity-40'">
        <svg v-if="completed && !active" class="w-2.5 h-2.5" viewBox="0 0 20 20" fill="currentColor">
          <path fill-rule="evenodd" d="M16.704 4.153a.75.75 0 01.143 1.052l-8 10.5a.75.75 0 01-1.127.075l-4.5-4.5a.75.75 0 011.06-1.06l3.894 3.893 7.48-9.817a.75.75 0 011.05-.143z" clip-rule="evenodd" />
        </svg>
        {{ step }}
      </span>
      <span class="flex items-center gap-0.5">
        {{ label }}
        <svg v-if="submenu" class="inline w-3 h-3" viewBox="0 0 20 20" fill="currentColor">
          <path fill-rule="evenodd" d="M5.23 7.21a.75.75 0 011.06.02L10 11.168l3.71-3.938a.75.75 0 111.08 1.04l-4.25 4.5a.75.75 0 01-1.08 0l-4.25-4.5a.75.75 0 01.02-1.06z" />
        </svg>
      </span>
    </button>

    <!-- Dropdown submenu -->
    <div
      v-if="submenu && showSubmenu"
      class="absolute top-full left-0 mt-1 py-1 bg-slate-800 rounded-lg shadow-lg border border-slate-700 min-w-[160px] z-50"
    >
      <button
        v-for="item in submenu"
        :key="item.path"
        class="block w-full text-left px-4 py-2 text-xs text-slate-300 hover:text-white hover:bg-slate-700 transition-colors"
        @click="$emit('click', item.path); showSubmenu = false"
      >
        {{ item.label }}
      </button>
    </div>
  </div>
</template>
