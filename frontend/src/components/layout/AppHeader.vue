<script setup lang="ts">
import { useRouter, useRoute } from 'vue-router'
import { useAuthStore } from '@/stores/auth'
import NavItem from './NavItem.vue'
import UserMenu from './UserMenu.vue'

const auth = useAuthStore()
const router = useRouter()
const route = useRoute()

function nav(path: string) {
  router.push(path)
}
</script>

<template>
  <header class="sticky top-0 z-50 bg-slate-900 border-b border-slate-800">
    <div class="max-w-[1600px] mx-auto px-4 h-14 flex items-center">
      <!-- Logo (left) -->
      <button
        class="flex items-center gap-2 text-white font-bold text-lg tracking-tight hover:opacity-90 transition-opacity"
        @click="router.push('/')"
      >
        <svg class="w-6 h-6 text-purple-400" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round">
          <path d="M8 2 C8 7 16 7 16 12 C16 17 8 17 8 22" />
          <path d="M16 2 C16 7 8 7 8 12 C8 17 16 17 16 22" />
          <line x1="9" y1="4" x2="15" y2="4" />
          <line x1="8" y1="12" x2="16" y2="12" />
          <line x1="9" y1="20" x2="15" y2="20" />
        </svg>
        SuperPathway
      </button>

      <!-- Spacer pushes nav to the right -->
      <div class="flex-1" />

      <!-- Right-aligned nav -->
      <nav class="flex items-center gap-0.5">
        <NavItem label="Home" path="/" :active="route.path === '/'" @click="nav('/')" />
        <NavItem
          v-if="auth.isAuthenticated"
          label="My Analyses"
          path="/analyses"
          :active="route.path === '/analyses'"
          @click="nav('/analyses')"
        />
        <NavItem label="Docs" path="/docs" :active="route.path === '/docs'" @click="nav('/docs')" />
      </nav>

      <!-- Auth area -->
      <div class="ml-2">
        <UserMenu v-if="auth.isAuthenticated" />
        <NavItem
          v-else
          label="Login"
          path="/login"
          :active="route.path === '/login'"
          @click="nav('/login')"
        />
      </div>
    </div>
  </header>
</template>
