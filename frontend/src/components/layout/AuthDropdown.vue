<script setup lang="ts">
import LoginForm from '@/components/auth/LoginForm.vue'
import RegisterForm from '@/components/auth/RegisterForm.vue'

defineProps<{
  mode: 'login' | 'register'
}>()

defineEmits<{
  close: []
  switchMode: [mode: 'login' | 'register']
  success: []
}>()
</script>

<template>
  <div class="fixed inset-0 z-[100]" @click.self="$emit('close')">
    <div class="absolute right-4 top-16 w-96 bg-white rounded-xl shadow-2xl border border-slate-200 overflow-hidden">
      <!-- Tabs -->
      <div class="flex border-b border-slate-200">
        <button
          class="flex-1 py-3 text-sm font-medium transition-colors"
          :class="mode === 'login' ? 'text-slate-900 border-b-2 border-indigo-500' : 'text-slate-500 hover:text-slate-700'"
          @click="$emit('switchMode', 'login')"
        >
          Sign In
        </button>
        <button
          class="flex-1 py-3 text-sm font-medium transition-colors"
          :class="mode === 'register' ? 'text-slate-900 border-b-2 border-indigo-500' : 'text-slate-500 hover:text-slate-700'"
          @click="$emit('switchMode', 'register')"
        >
          Create Account
        </button>
      </div>

      <!-- Forms -->
      <div class="p-6">
        <LoginForm v-if="mode === 'login'" @success="$emit('success')" />
        <RegisterForm v-else @success="$emit('success')" />
      </div>
    </div>
  </div>
</template>
