<script setup lang="ts">
import { ref } from 'vue'
import { useAuthStore } from '@/stores/auth'

const emit = defineEmits<{ success: [] }>()

const auth = useAuthStore()
const email = ref('')
const password = ref('')
const localError = ref<string | null>(null)

async function submit() {
  localError.value = null
  try {
    await auth.login(email.value, password.value)
    emit('success')
  } catch {
    localError.value = auth.error
  }
}
</script>

<template>
  <form @submit.prevent="submit" class="space-y-4">
    <div>
      <label class="label">Email</label>
      <input
        v-model="email"
        type="email"
        required
        class="input"
        placeholder="you@example.com"
        autocomplete="email"
      />
    </div>
    <div>
      <label class="label">Password</label>
      <input
        v-model="password"
        type="password"
        required
        class="input"
        placeholder="Enter password"
        autocomplete="current-password"
      />
    </div>
    <p v-if="localError" class="text-sm text-rose-600">{{ localError }}</p>
    <button
      type="submit"
      class="btn btn-primary w-full"
      :disabled="auth.loading"
    >
      {{ auth.loading ? 'Signing in...' : 'Sign In' }}
    </button>
  </form>
</template>
