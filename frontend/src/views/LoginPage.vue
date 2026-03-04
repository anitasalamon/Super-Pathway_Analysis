<script setup lang="ts">
import { ref } from 'vue'
import { useRouter, useRoute } from 'vue-router'
import { useAuthStore } from '@/stores/auth'
import LoginForm from '@/components/auth/LoginForm.vue'
import RegisterForm from '@/components/auth/RegisterForm.vue'

const router = useRouter()
const route = useRoute()
const auth = useAuthStore()
const mode = ref<'login' | 'register'>('login')

function onSuccess() {
  const redirect = (route.query.redirect as string) || '/upload'
  router.push(redirect)
}
</script>

<template>
  <div class="min-h-[calc(100vh-3.5rem)] flex items-center justify-center bg-slate-50 px-4">
    <div class="w-full max-w-md">
      <!-- Logo / heading -->
      <div class="text-center mb-8">
        <div class="flex items-center justify-center gap-2 mb-3">
          <svg class="w-8 h-8 text-purple-500" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round">
            <path d="M8 2 C8 7 16 7 16 12 C16 17 8 17 8 22" />
            <path d="M16 2 C16 7 8 7 8 12 C8 17 16 17 16 22" />
            <line x1="9" y1="4" x2="15" y2="4" />
            <line x1="8" y1="12" x2="16" y2="12" />
            <line x1="9" y1="20" x2="15" y2="20" />
          </svg>
          <span class="text-2xl font-bold text-slate-900 tracking-tight">SuperPathway</span>
        </div>
        <p class="text-sm text-slate-500">Sign in to analyze your RNA-seq data</p>
      </div>

      <!-- Card -->
      <div class="bg-white rounded-xl shadow-sm border border-slate-200 overflow-hidden">
        <!-- Tabs -->
        <div class="flex border-b border-slate-200">
          <button
            class="flex-1 py-3 text-sm font-medium transition-colors"
            :class="mode === 'login' ? 'text-slate-900 border-b-2 border-indigo-500' : 'text-slate-500 hover:text-slate-700'"
            @click="mode = 'login'"
          >
            Sign In
          </button>
          <button
            class="flex-1 py-3 text-sm font-medium transition-colors"
            :class="mode === 'register' ? 'text-slate-900 border-b-2 border-indigo-500' : 'text-slate-500 hover:text-slate-700'"
            @click="mode = 'register'"
          >
            Create Account
          </button>
        </div>

        <!-- Forms -->
        <div class="p-6">
          <LoginForm v-if="mode === 'login'" @success="onSuccess" />
          <RegisterForm v-else @success="onSuccess" />
        </div>
      </div>

      <p class="text-center text-xs text-slate-400 mt-6">
        <router-link to="/" class="hover:text-slate-600">&larr; Back to home</router-link>
      </p>
    </div>
  </div>
</template>
