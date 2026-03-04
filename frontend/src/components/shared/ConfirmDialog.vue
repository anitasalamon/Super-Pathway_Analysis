<script setup lang="ts">
defineProps<{
  title: string
  message: string
  confirmLabel?: string
  danger?: boolean
}>()

defineEmits<{
  confirm: []
  cancel: []
}>()
</script>

<template>
  <div class="fixed inset-0 z-[200] flex items-center justify-center bg-black/50" @click.self="$emit('cancel')">
    <div class="bg-white rounded-xl shadow-xl max-w-md w-full mx-4 p-6">
      <h3 class="text-lg font-semibold text-slate-900">{{ title }}</h3>
      <p class="mt-2 text-sm text-slate-600">{{ message }}</p>
      <div class="flex justify-end gap-3 mt-6">
        <button class="btn btn-ghost" @click="$emit('cancel')">Cancel</button>
        <button
          :class="danger ? 'btn btn-danger' : 'btn btn-primary'"
          @click="$emit('confirm')"
        >
          {{ confirmLabel || 'Confirm' }}
        </button>
      </div>
    </div>
  </div>
</template>
