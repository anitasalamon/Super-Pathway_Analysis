<script setup lang="ts">
import { useRouter } from 'vue-router'
import { useAuthStore } from '@/stores/auth'
import AnimatedFunnel from './AnimatedFunnel.vue'

const router = useRouter()
const auth = useAuthStore()

function getStarted() {
  router.push(auth.isAuthenticated ? '/upload' : '/login')
}
</script>

<template>
  <section class="relative bg-[#0f172a] text-white overflow-hidden">
    <!-- Radial gradient overlays -->
    <div class="absolute inset-0">
      <div class="absolute top-[-10%] left-[-5%] w-[600px] h-[600px] bg-indigo-500/10 rounded-full blur-[120px]" />
      <div class="absolute bottom-[-15%] right-[-5%] w-[500px] h-[500px] bg-rose-500/8 rounded-full blur-[100px]" />
    </div>

    <div class="relative max-w-6xl mx-auto px-6 pt-24 pb-16 text-center">
      <!-- Eyebrow -->
      <p class="text-xs font-semibold uppercase tracking-[0.2em] text-blue-400 mb-4">
        Reactome Pathway Enrichment
      </p>

      <!-- Headline -->
      <h1 class="text-5xl md:text-6xl font-extrabold tracking-tight leading-tight mb-4">
        Super-Pathway<br />
        <span class="text-indigo-400">Analysis</span>
      </h1>

      <!-- Tagline -->
      <p class="text-lg text-slate-400 max-w-2xl mx-auto mb-10 leading-relaxed">
        Run differential expression on public or private RNA-seq — or bring your own results — and group
        thousands of genes into interpretable biological super-pathways.
      </p>

      <!-- CTA buttons -->
      <div class="flex items-center justify-center gap-4 mb-14">
        <button
          class="px-7 py-3.5 rounded-full bg-blue-600 text-white font-semibold text-sm hover:bg-blue-500 transition-all shadow-lg shadow-blue-600/25"
          @click="getStarted"
        >
          Get Started
        </button>
        <a
          href="https://github.com/anitasalamon/Super-Pathway_Analysis"
          target="_blank"
          class="px-7 py-3.5 rounded-full border border-slate-600 text-slate-300 font-medium text-sm hover:text-white hover:border-slate-400 transition-all"
        >
          GitHub
        </a>
      </div>

      <!-- Funnel -->
      <AnimatedFunnel />
    </div>
  </section>
</template>
