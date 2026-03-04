<script setup lang="ts">
import { ref, computed } from 'vue'

const props = defineProps<{
  userEmail: string
}>()

const emit = defineEmits<{
  confirm: [password: string]
  cancel: []
}>()

const password = ref('')

const isValid = computed(() => password.value.length >= 8)

function generatePassword() {
  const charset = 'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789!@#$%^&*'
  const array = new Uint32Array(15)
  crypto.getRandomValues(array)
  password.value = Array.from(array, (v) => charset[v % charset.length]).join('')
}

function handleConfirm() {
  if (isValid.value) {
    emit('confirm', password.value)
  }
}
</script>

<template>
  <div class="fixed inset-0 z-50 flex items-center justify-center bg-black/50" @click.self="emit('cancel')">
    <div class="bg-white rounded-xl shadow-xl w-full max-w-md p-6">
      <h3 class="text-lg font-semibold text-slate-900 mb-1">Reset Password</h3>
      <p class="text-sm text-slate-500 mb-4">Set a new password for <span class="font-medium text-slate-700">{{ props.userEmail }}</span></p>

      <div class="space-y-3">
        <div>
          <label class="block text-sm font-medium text-slate-700 mb-1">New Password</label>
          <div class="flex gap-2">
            <input
              v-model="password"
              type="text"
              class="flex-1 px-3 py-2 border border-slate-300 rounded-lg text-sm focus:outline-none focus:ring-2 focus:ring-indigo-500 focus:border-transparent font-mono"
              placeholder="Min 8 characters"
            />
            <button
              type="button"
              class="px-3 py-2 text-sm font-medium text-indigo-600 bg-indigo-50 rounded-lg hover:bg-indigo-100 transition-colors"
              @click="generatePassword"
            >
              Generate
            </button>
          </div>
          <p v-if="password.length > 0 && !isValid" class="text-xs text-rose-500 mt-1">
            Password must be at least 8 characters
          </p>
        </div>
      </div>

      <div class="flex justify-end gap-2 mt-6">
        <button
          class="px-4 py-2 text-sm font-medium text-slate-700 bg-slate-100 rounded-lg hover:bg-slate-200 transition-colors"
          @click="emit('cancel')"
        >
          Cancel
        </button>
        <button
          class="px-4 py-2 text-sm font-medium text-white bg-indigo-600 rounded-lg hover:bg-indigo-700 transition-colors disabled:opacity-50 disabled:cursor-not-allowed"
          :disabled="!isValid"
          @click="handleConfirm"
        >
          Reset Password
        </button>
      </div>
    </div>
  </div>
</template>
