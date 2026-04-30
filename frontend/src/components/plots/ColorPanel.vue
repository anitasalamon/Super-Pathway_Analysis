<script setup lang="ts">
import { ref, computed, watch } from 'vue'

const props = defineProps<{
  superPathways: string[]
}>()

const emit = defineEmits<{
  'update:colorMap': [map: Record<string, string>]
}>()

// Mode: default (use the shared canonical palette from useSpColors — same
// colors as the Cross-Compare scatter) | palette | highlight | custom
const mode = ref<'default' | 'palette' | 'highlight' | 'custom'>('default')

// --- Palette Mode ---
const palettes: Record<string, string[]> = {
  Set2: ['#66c2a5', '#fc8d62', '#8da0cb', '#e78ac3', '#a6d854', '#ffd92f', '#e5c494', '#b3b3b3'],
  Paired: ['#a6cee3', '#1f78b4', '#b2df8a', '#33a02c', '#fb9a99', '#e31a1c', '#fdbf6f', '#ff7f00', '#cab2d6', '#6a3d9a', '#ffff99', '#b15928'],
  Dark2: ['#1b9e77', '#d95f02', '#7570b3', '#e7298a', '#66a61e', '#e6ab02', '#a6761d', '#666666'],
  Set1: ['#e41a1c', '#377eb8', '#4daf4a', '#984ea3', '#ff7f00', '#ffff33', '#a65628', '#f781bf', '#999999'],
  Set3: ['#8dd3c7', '#ffffb3', '#bebada', '#fb8072', '#80b1d3', '#fdb462', '#b3de69', '#fccde5', '#d9d9d9', '#bc80bd', '#ccebc5', '#ffed6f'],
  Pastel1: ['#fbb4ae', '#b3cde3', '#ccebc5', '#decbe4', '#fed9a6', '#ffffcc', '#e5d8bd', '#fddaec', '#f2f2f2'],
}
const activePalette = ref('Set2')

// --- Highlight Mode ---
const baseColor = ref('#cbd5e1')
const highlightSp = ref('')
const highlightColor = ref('#2563eb')
const highlightOpacity = ref(30)

// Initialize highlight SP when super-pathways change
watch(() => props.superPathways, (sps) => {
  if (sps.length && (!highlightSp.value || !sps.includes(highlightSp.value))) {
    highlightSp.value = sps[0]
  }
}, { immediate: true })

// --- Custom Mode ---
const customColors = ref<Record<string, string>>({})

// Initialize custom colors from active palette
watch([() => props.superPathways, activePalette], ([sps, pal]) => {
  const colors = palettes[pal]
  const newCustom: Record<string, string> = {}
  sps.forEach((sp, i) => {
    newCustom[sp] = customColors.value[sp] || colors[i % colors.length]
  })
  customColors.value = newCustom
}, { immediate: true })

// Computed color map based on current mode. In "default" mode we emit an
// empty map so the consumer (AfcScatterPlot) falls back to useSpColors —
// same canonical colors as the Cross-Compare scatter.
const colorMap = computed<Record<string, string>>(() => {
  const sps = props.superPathways
  const map: Record<string, string> = {}

  if (mode.value === 'default') {
    return map
  }

  if (mode.value === 'palette') {
    const colors = palettes[activePalette.value]
    sps.forEach((sp, i) => {
      map[sp] = colors[i % colors.length]
    })
  } else if (mode.value === 'highlight') {
    const opacity = highlightOpacity.value / 100
    // Convert hex to rgba for base
    const r = parseInt(baseColor.value.slice(1, 3), 16)
    const g = parseInt(baseColor.value.slice(3, 5), 16)
    const b = parseInt(baseColor.value.slice(5, 7), 16)
    const baseRgba = `rgba(${r},${g},${b},${opacity})`
    sps.forEach(sp => {
      map[sp] = sp === highlightSp.value ? highlightColor.value : baseRgba
    })
  } else {
    // Custom
    sps.forEach((sp, i) => {
      map[sp] = customColors.value[sp] || palettes[activePalette.value][i % palettes[activePalette.value].length]
    })
  }

  return map
})

// Emit color map whenever it changes
watch(colorMap, (m) => {
  emit('update:colorMap', m)
}, { immediate: true })

function resetCustom() {
  const colors = palettes[activePalette.value]
  const newCustom: Record<string, string> = {}
  props.superPathways.forEach((sp, i) => {
    newCustom[sp] = colors[i % colors.length]
  })
  customColors.value = newCustom
}

// Panel visibility
const isOpen = ref(false)
</script>

<template>
  <div class="relative inline-block">
    <button
      class="btn btn-sm btn-ghost flex items-center gap-1.5"
      @click="isOpen = !isOpen"
    >
      <svg class="w-4 h-4 text-slate-500" fill="none" viewBox="0 0 24 24" stroke="currentColor" stroke-width="1.5">
        <path stroke-linecap="round" stroke-linejoin="round" d="M4.098 19.902a3.75 3.75 0 005.304 0l6.401-6.402M6.75 21A3.75 3.75 0 013 17.25V4.125C3 3.504 3.504 3 4.125 3h5.25c.621 0 1.125.504 1.125 1.125v4.072M6.75 21a3.75 3.75 0 003.75-3.75V8.197M6.75 21h13.125c.621 0 1.125-.504 1.125-1.125v-5.25c0-.621-.504-1.125-1.125-1.125h-4.072M10.5 8.197l2.88-2.88c.438-.439 1.15-.439 1.59 0l3.712 3.713c.44.44.44 1.152 0 1.59l-2.879 2.88M6.75 17.25h.008v.008H6.75v-.008z" />
      </svg>
      <span class="text-xs">Colors</span>
    </button>

    <!-- Dropdown Panel -->
    <div
      v-if="isOpen"
      class="absolute right-0 top-full mt-1 z-50 w-[360px] bg-white rounded-xl border border-slate-200 shadow-xl p-4"
    >
      <!-- Mode tabs -->
      <div class="flex gap-1 bg-slate-100 rounded-lg p-1 mb-4">
        <button
          v-for="m in (['default', 'palette', 'highlight', 'custom'] as const)"
          :key="m"
          class="flex-1 px-2 py-1.5 text-xs font-medium rounded-md transition-colors"
          :class="mode === m ? 'bg-white text-slate-900 shadow-sm' : 'text-slate-500 hover:text-slate-700'"
          @click="mode = m"
        >
          {{ m === 'default' ? 'Default' : m === 'palette' ? 'Palette' : m === 'highlight' ? 'Highlight' : 'Custom' }}
        </button>
      </div>

      <!-- Default Mode -->
      <div v-if="mode === 'default'" class="text-xs text-slate-500 leading-relaxed">
        Using the standard super-pathway palette — the same colors as the Cross-Compare scatter.
        Switch to another mode to override.
      </div>

      <!-- Palette Mode -->
      <div v-if="mode === 'palette'">
        <div class="grid grid-cols-3 gap-2">
          <button
            v-for="(colors, name) in palettes"
            :key="name"
            class="flex flex-col items-center gap-1.5 p-2 rounded-lg border transition-colors"
            :class="activePalette === name ? 'border-blue-400 bg-blue-50' : 'border-slate-200 hover:border-slate-300'"
            @click="activePalette = name"
          >
            <div class="flex gap-0.5">
              <div
                v-for="(c, i) in colors.slice(0, 6)"
                :key="i"
                class="w-3 h-3 rounded-full"
                :style="{ backgroundColor: c }"
              />
            </div>
            <span class="text-[10px] font-medium text-slate-600">{{ name }}</span>
          </button>
        </div>
      </div>

      <!-- Highlight Mode -->
      <div v-if="mode === 'highlight'" class="space-y-3">
        <div class="flex items-center gap-3">
          <label class="text-xs font-medium text-slate-600 w-20">Base color</label>
          <input type="color" v-model="baseColor" class="w-8 h-7 rounded border border-slate-300 cursor-pointer p-0" />
        </div>
        <div class="flex items-center gap-3">
          <label class="text-xs font-medium text-slate-600 w-20">Highlight</label>
          <select v-model="highlightSp" class="input w-auto text-xs flex-1">
            <option v-for="sp in superPathways" :key="sp" :value="sp">{{ sp }}</option>
          </select>
        </div>
        <div class="flex items-center gap-3">
          <label class="text-xs font-medium text-slate-600 w-20">Color</label>
          <input type="color" v-model="highlightColor" class="w-8 h-7 rounded border border-slate-300 cursor-pointer p-0" />
        </div>
        <div class="flex items-center gap-3">
          <label class="text-xs font-medium text-slate-600 w-20">Opacity</label>
          <input type="range" v-model.number="highlightOpacity" min="10" max="100" step="5" class="flex-1" />
          <span class="text-xs font-mono text-slate-500 w-8 text-right">{{ highlightOpacity }}%</span>
        </div>
      </div>

      <!-- Custom Mode -->
      <div v-if="mode === 'custom'" class="space-y-2">
        <div class="max-h-[240px] overflow-y-auto space-y-1.5 pr-1">
          <div
            v-for="sp in superPathways"
            :key="sp"
            class="flex items-center gap-2"
          >
            <input
              type="color"
              :value="customColors[sp] || '#94a3b8'"
              class="w-7 h-6 rounded border border-slate-300 cursor-pointer p-0 flex-shrink-0"
              @input="(e: Event) => customColors[sp] = (e.target as HTMLInputElement).value"
            />
            <span class="text-xs text-slate-700 truncate" :title="sp">{{ sp }}</span>
          </div>
        </div>
        <div class="flex justify-end pt-2 border-t border-slate-100">
          <button
            class="text-xs text-slate-500 hover:text-slate-700 px-2 py-1 rounded hover:bg-slate-100 transition-colors"
            @click="resetCustom"
          >
            Reset to palette
          </button>
        </div>
      </div>

      <!-- Close button -->
      <button
        class="absolute top-2 right-2 p-1 rounded hover:bg-slate-100 transition-colors"
        @click="isOpen = false"
      >
        <svg class="w-4 h-4 text-slate-400" fill="none" viewBox="0 0 24 24" stroke="currentColor" stroke-width="2">
          <path stroke-linecap="round" stroke-linejoin="round" d="M6 18L18 6M6 6l12 12" />
        </svg>
      </button>
    </div>
  </div>
</template>
