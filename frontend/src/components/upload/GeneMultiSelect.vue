<script setup lang="ts">
import { ref, computed } from 'vue'

/**
 * Chip-based multi-gene picker with typeahead over a known gene list.
 * Type to filter, Enter/click to add a chip, Backspace to remove the last,
 * comma/paste to add several at once.
 */
const props = defineProps<{
  modelValue: string[]
  options: string[]
  max?: number
}>()
const emit = defineEmits<{ (e: 'update:modelValue', v: string[]): void }>()

const query = ref('')
const open = ref(false)
const activeIdx = ref(0)

const lowerSet = computed(() => new Set(props.modelValue.map(g => g.toLowerCase())))

// Prefix matches first, then substring; cap the dropdown.
const suggestions = computed(() => {
  const q = query.value.trim().toLowerCase()
  if (!q) return []
  const pre: string[] = []
  const sub: string[] = []
  for (const g of props.options) {
    const gl = g.toLowerCase()
    if (lowerSet.value.has(gl)) continue
    if (gl.startsWith(q)) pre.push(g)
    else if (gl.includes(q)) sub.push(g)
    if (pre.length >= 12) break
  }
  return [...pre, ...sub].slice(0, 12)
})

function add(gene: string) {
  const g = gene.trim()
  if (!g) return
  if (props.max && props.modelValue.length >= props.max) return
  if (lowerSet.value.has(g.toLowerCase())) return
  // Map to the canonical option casing if we know it.
  const canonical = props.options.find(o => o.toLowerCase() === g.toLowerCase()) ?? g
  emit('update:modelValue', [...props.modelValue, canonical])
  query.value = ''
  activeIdx.value = 0
}

function remove(gene: string) {
  emit('update:modelValue', props.modelValue.filter(g => g !== gene))
}

function onInput() {
  // Paste/type of comma- or space-separated lists commits each token.
  if (/[,\s]/.test(query.value)) {
    const tokens = query.value.split(/[,\s]+/).filter(Boolean)
    const last = /[,\s]$/.test(query.value) ? '' : tokens.pop() ?? ''
    tokens.forEach(add)
    query.value = last
  }
  open.value = true
  activeIdx.value = 0
}

function onEnter() {
  if (suggestions.value.length) add(suggestions.value[activeIdx.value] ?? suggestions.value[0])
  else if (query.value.trim()) add(query.value)
}

function onBackspace() {
  if (!query.value && props.modelValue.length) remove(props.modelValue[props.modelValue.length - 1])
}

function move(delta: number) {
  const n = suggestions.value.length
  if (!n) return
  activeIdx.value = (activeIdx.value + delta + n) % n
}
</script>

<template>
  <div class="relative">
    <div class="flex flex-wrap items-center gap-1 input min-h-[38px] py-1">
      <span
        v-for="g in modelValue"
        :key="g"
        class="inline-flex items-center gap-1 px-1.5 py-0.5 rounded bg-indigo-50 border border-indigo-200 text-indigo-700 text-xs"
      >
        {{ g }}
        <button class="text-indigo-400 hover:text-indigo-700" @click="remove(g)">&times;</button>
      </span>
      <input
        v-model="query"
        type="text"
        class="flex-1 min-w-[120px] outline-none bg-transparent text-sm py-0.5"
        :placeholder="modelValue.length ? '' : 'Type a gene, e.g. Fn1'"
        @input="onInput"
        @focus="open = true"
        @blur="open = false"
        @keydown.enter.prevent="onEnter"
        @keydown.delete="onBackspace"
        @keydown.down.prevent="move(1)"
        @keydown.up.prevent="move(-1)"
      />
    </div>

    <ul
      v-if="open && suggestions.length"
      class="absolute z-20 mt-1 w-full max-h-60 overflow-y-auto bg-white border border-slate-200 rounded-md shadow-lg text-sm"
    >
      <li
        v-for="(s, i) in suggestions"
        :key="s"
        class="px-3 py-1.5 cursor-pointer font-mono"
        :class="i === activeIdx ? 'bg-indigo-50 text-indigo-700' : 'text-slate-700 hover:bg-slate-50'"
        @mousedown.prevent="add(s)"
        @mouseenter="activeIdx = i"
      >{{ s }}</li>
    </ul>
  </div>
</template>
