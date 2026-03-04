<script setup lang="ts">
import { useRouter } from 'vue-router'
import { useAuthStore } from '@/stores/auth'

const router = useRouter()
const auth = useAuthStore()

function getStarted() {
  router.push(auth.isAuthenticated ? '/upload' : '/login')
}
</script>

<template>
  <section class="max-w-6xl mx-auto px-6 py-20">
    <div class="reveal text-center p-12 bg-white rounded-2xl border border-slate-200 shadow-sm">
      <h3 class="text-2xl font-extrabold text-slate-900 tracking-tight mb-3">
        Your data has a story. Let's find it.
      </h3>
      <p class="text-slate-500 text-sm max-w-md mx-auto mb-6">
        Upload your differential expression results and discover the biological themes
        driving your transcriptomic changes.
      </p>
      <button
        class="px-8 py-3.5 rounded-full bg-blue-600 text-white font-semibold text-sm hover:bg-blue-500 transition-all shadow-lg shadow-blue-600/20"
        @click="getStarted"
      >
        Get Started
      </button>
    </div>
  </section>
</template>
