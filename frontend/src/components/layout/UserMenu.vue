<script setup lang="ts">
import { ref } from 'vue'
import { useRouter } from 'vue-router'
import { useAuthStore } from '@/stores/auth'

const auth = useAuthStore()
const router = useRouter()
const open = ref(false)

function navigate(path: string) {
  open.value = false
  router.push(path)
}
</script>

<template>
  <div class="relative">
    <button
      class="flex items-center gap-2 px-3 py-1.5 text-sm text-slate-300 hover:text-white rounded-lg hover:bg-slate-800 transition-colors"
      @click="open = !open"
    >
      <span
        class="w-7 h-7 rounded-full bg-indigo-500 flex items-center justify-center text-xs font-bold text-white uppercase"
      >
        {{ auth.user?.email?.charAt(0) || '?' }}
      </span>
      <span class="text-xs max-w-[120px] truncate">{{ auth.user?.display_name || auth.user?.email }}</span>
      <svg class="w-3 h-3" viewBox="0 0 20 20" fill="currentColor">
        <path fill-rule="evenodd" d="M5.23 7.21a.75.75 0 011.06.02L10 11.168l3.71-3.938a.75.75 0 111.08 1.04l-4.25 4.5a.75.75 0 01-1.08 0l-4.25-4.5a.75.75 0 01.02-1.06z" />
      </svg>
    </button>

    <div
      v-if="open"
      class="absolute right-0 top-full mt-1 w-48 py-1 bg-white rounded-lg shadow-lg border border-slate-200 z-50"
      @mouseleave="open = false"
    >
      <div class="px-4 py-2 border-b border-slate-100">
        <p class="text-xs font-medium text-slate-900 truncate">{{ auth.user?.email }}</p>
        <p class="text-xs text-slate-500 capitalize">{{ auth.user?.role }}</p>
      </div>
      <button
        class="w-full text-left px-4 py-2 text-sm text-slate-700 hover:bg-slate-50 transition-colors"
        @click="navigate('/profile')"
      >
        Profile
      </button>
      <button
        v-if="auth.isAdmin"
        class="w-full text-left px-4 py-2 text-sm text-slate-700 hover:bg-slate-50 transition-colors"
        @click="navigate('/admin')"
      >
        Admin Panel
      </button>
      <div class="border-t border-slate-100">
        <button
          class="w-full text-left px-4 py-2 text-sm text-rose-600 hover:bg-rose-50 transition-colors"
          @click="auth.logout(); open = false"
        >
          Sign Out
        </button>
      </div>
    </div>
  </div>
</template>
