<script setup lang="ts">
import { computed } from 'vue'

const props = defineProps<{ password: string }>()

const strength = computed(() => {
  const p = props.password
  if (!p) return 0
  let score = 0
  if (p.length >= 8) score++
  if (p.length >= 12) score++
  if (/[A-Z]/.test(p) && /[a-z]/.test(p)) score++
  if (/\d/.test(p)) score++
  if (/[^A-Za-z0-9]/.test(p)) score++
  return Math.min(score, 4)
})

const label = computed(() => ['', 'Weak', 'Fair', 'Good', 'Strong'][strength.value])
const color = computed(() => ['bg-slate-200', 'bg-rose-500', 'bg-amber-500', 'bg-emerald-400', 'bg-emerald-500'][strength.value])
</script>

<template>
  <div v-if="password" class="mt-2 space-y-1">
    <div class="flex gap-1 h-1">
      <div
        v-for="i in 4"
        :key="i"
        class="flex-1 rounded-full transition-colors"
        :class="i <= strength ? color : 'bg-slate-200'"
      />
    </div>
    <p class="text-xs text-slate-500">{{ label }}</p>
  </div>
</template>
