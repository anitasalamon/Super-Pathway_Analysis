<script setup lang="ts">
import { ref } from 'vue'
import { useScrollReveal } from '@/composables/useScrollReveal'
import HeroSection from '@/components/home/HeroSection.vue'
import PipelineSteps from '@/components/home/PipelineSteps.vue'
import SuperPathwayExplorer from '@/components/home/SuperPathwayExplorer.vue'
import CtaSection from '@/components/home/CtaSection.vue'
import MethodologySection from '@/components/home/MethodologySection.vue'

const container = ref<HTMLElement>()

useScrollReveal(container)
</script>

<template>
  <div ref="container">
    <HeroSection />
    <PipelineSteps />
    <SuperPathwayExplorer />
    <CtaSection />
    <MethodologySection />

    <!-- Footer -->
    <footer class="bg-white border-t border-slate-200 py-8">
      <div class="max-w-6xl mx-auto px-6 text-center text-sm text-slate-500">
        <p>Super-Pathway Analysis &mdash; Gary K. Owens Laboratory, University of Virginia</p>
      </div>
    </footer>
  </div>
</template>
