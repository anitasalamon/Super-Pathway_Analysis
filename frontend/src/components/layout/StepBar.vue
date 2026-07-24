<script setup lang="ts">
import { ref, watch } from 'vue'
import { useRouter, useRoute } from 'vue-router'
import { useAnalysisStore } from '@/stores/analysis'
import NavItem from './NavItem.vue'

const analysis = useAnalysisStore()
const router = useRouter()
const route = useRoute()

// Track which step paths the user has visited this session
const visitedPaths = ref(new Set<string>())

watch(() => route.path, (path) => {
  visitedPaths.value.add(path)
}, { immediate: true })

function isCompleted(path: string): boolean {
  if (!analysis.hasResults) return false
  // Step 1 is complete once results exist
  if (path === '/upload') return true
  // Other steps are complete once visited
  return visitedPaths.value.has(path)
}

function nav(path: string) {
  router.push(path)
}
</script>

<template>
  <header class="sticky top-14 z-40 bg-slate-900/95 backdrop-blur border-b border-white/5">
    <div class="max-w-[1600px] mx-auto px-4 flex items-center justify-center">
      <nav class="flex items-center gap-1 overflow-x-auto">
        <NavItem label="Upload & Analyze" step="Step 1" path="/upload" :active="route.path === '/upload'" :completed="isCompleted('/upload')" @click="nav('/upload')" />
        <NavItem v-if="analysis.hasResults" label="Overview" step="Story" path="/overview" :active="route.path === '/overview'" :completed="isCompleted('/overview')" @click="nav('/overview')" />
        <NavItem
          label="Gene Expression"
          step="Explore"
          path="/gene-expression"
          :active="route.path === '/gene-expression'"
          :completed="isCompleted('/gene-expression')"
          @click="nav('/gene-expression')"
        />
        <NavItem label="Pathway Change" step="Step 2" path="/pathway-change" :active="route.path === '/pathway-change'" :completed="isCompleted('/pathway-change')" @click="nav('/pathway-change')" />
        <NavItem
          label="Compare"
          step="2B"
          path="/cross-compare"
          :active="route.path === '/cross-compare'"
          :completed="isCompleted('/cross-compare')"
          @click="nav('/cross-compare')"
        />
        <NavItem label="Super-Pathways" step="Step 3" path="/super-pathways" :active="route.path === '/super-pathways'" :completed="isCompleted('/super-pathways')" @click="nav('/super-pathways')"
          :submenu="[
            { label: 'Faceted Strip', path: '/super-pathways?view=strip' },
            { label: 'Heatmap', path: '/super-pathways?view=heatmap' },
          ]"
        />
        <NavItem label="Sub-Pathways" step="Step 4" path="/sub-pathways" :active="route.path === '/sub-pathways'" :completed="isCompleted('/sub-pathways')" @click="nav('/sub-pathways')"
          :submenu="[
            { label: 'Faceted Strip', path: '/sub-pathways?view=strip' },
            { label: 'Heatmap', path: '/sub-pathways?view=heatmap' },
            { label: 'Grouped Lollipop', path: '/sub-pathways?view=lollipop' },
          ]"
        />
        <NavItem label="Lollipop" step="Step 5" path="/lollipop" :active="route.path === '/lollipop'" :completed="isCompleted('/lollipop')" @click="nav('/lollipop')" />
        <NavItem label="Download" step="Step 6" path="/download" :active="route.path === '/download'" :completed="isCompleted('/download')" @click="nav('/download')" />
      </nav>
    </div>
  </header>
</template>
