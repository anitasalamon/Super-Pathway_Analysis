<script setup lang="ts">
import { ref, computed } from 'vue'
import { useAuthStore } from '@/stores/auth'
import PasswordStrength from './PasswordStrength.vue'

const emit = defineEmits<{ success: [] }>()

const auth = useAuthStore()
const email = ref('')
const password = ref('')
const confirmPassword = ref('')
const localError = ref<string | null>(null)

const passwordsMatch = computed(() => password.value === confirmPassword.value)

async function submit() {
  localError.value = null

  if (!passwordsMatch.value) {
    localError.value = 'Passwords do not match'
    return
  }

  try {
    await auth.register(email.value, password.value)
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
        minlength="8"
        class="input"
        placeholder="Minimum 8 characters"
        autocomplete="new-password"
      />
      <PasswordStrength :password="password" />
    </div>
    <div>
      <label class="label">Confirm Password</label>
      <input
        v-model="confirmPassword"
        type="password"
        required
        class="input"
        placeholder="Repeat password"
        autocomplete="new-password"
      />
    </div>
    <p v-if="localError" class="text-sm text-rose-600">{{ localError }}</p>
    <button
      type="submit"
      class="btn btn-primary w-full"
      :disabled="auth.loading || !passwordsMatch"
    >
      {{ auth.loading ? 'Creating account...' : 'Create Account' }}
    </button>
  </form>
</template>
