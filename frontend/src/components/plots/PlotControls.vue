<script setup lang="ts">
import { useColorSystem } from '@/composables/useColorSystem'
import type { ColorMode } from '@/composables/useColorSystem'

const colors = useColorSystem()

const emit = defineEmits<{ exportPng: [] }>()
</script>

<template>
  <div class="flex items-center gap-3">
    <!-- Color mode -->
    <div class="flex items-center gap-2">
      <label class="text-xs font-medium text-slate-600">Colors:</label>
      <select
        class="input w-auto text-xs"
        :value="colors.mode.value"
        @change="colors.setMode(($event.target as HTMLSelectElement).value as ColorMode)"
      >
        <option value="default">Default</option>
        <option value="direction">Direction</option>
        <option value="custom">Custom</option>
      </select>
    </div>

    <!-- Custom color pickers -->
    <template v-if="colors.mode.value === 'custom'">
      <div class="flex items-center gap-1">
        <label class="text-xs text-slate-500">UP:</label>
        <input type="color" class="w-6 h-6 border-0 cursor-pointer" v-model="colors.customUpColor.value" />
      </div>
      <div class="flex items-center gap-1">
        <label class="text-xs text-slate-500">DOWN:</label>
        <input type="color" class="w-6 h-6 border-0 cursor-pointer" v-model="colors.customDownColor.value" />
      </div>
    </template>

    <!-- Export -->
    <button class="btn btn-sm btn-ghost" @click="emit('exportPng')">
      <svg class="w-4 h-4 mr-1" viewBox="0 0 20 20" fill="currentColor">
        <path d="M13.75 7h-3v5.296l1.943-2.048a.75.75 0 011.114 1.004l-3.25 3.5a.75.75 0 01-1.114 0l-3.25-3.5a.75.75 0 111.114-1.004l1.943 2.048V7h-3A2.25 2.25 0 004 9.25v7.5A2.25 2.25 0 006.25 19h7.5A2.25 2.25 0 0016 16.75v-7.5A2.25 2.25 0 0013.75 7z" />
      </svg>
      PNG
    </button>
  </div>
</template>
