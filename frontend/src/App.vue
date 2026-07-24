<script setup lang="ts">
import { onMounted, watch } from 'vue'
import { useAuthStore } from '@/stores/auth'
import { useAnalysisStore } from '@/stores/analysis'
import AppHeader from '@/components/layout/AppHeader.vue'
import StepBar from '@/components/layout/StepBar.vue'

const auth = useAuthStore()
const analysis = useAnalysisStore()

onMounted(async () => {
  await auth.checkSession()
  // Hydrate the analysis catalog from the backend once we know who the user is
  // This restores the My Analyses listing across page refreshes.
  if (auth.isAuthenticated) {
    void analysis.hydrateFromBackend()
  }
})

// Re-hydrate when the user signs in mid-session.
watch(
  () => auth.isAuthenticated,
  (isAuthed, was) => {
    if (isAuthed && !was) void analysis.hydrateFromBackend()
    if (!isAuthed && was) analysis.clearResults()
  },
)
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
