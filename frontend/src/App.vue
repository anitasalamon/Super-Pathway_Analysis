<script setup lang="ts">
import { onMounted } from 'vue'
import { useAuthStore } from '@/stores/auth'
import AppHeader from '@/components/layout/AppHeader.vue'
import StepBar from '@/components/layout/StepBar.vue'

const auth = useAuthStore()

onMounted(() => {
  auth.checkSession()
})
</script>

<template>
  <div class="min-h-screen flex flex-col">
    <AppHeader />
    <StepBar v-if="auth.isAuthenticated" />
    <main class="flex-1">
      <router-view />
    </main>
  </div>
</template>
