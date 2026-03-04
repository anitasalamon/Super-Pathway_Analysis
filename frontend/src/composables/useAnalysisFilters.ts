import { computed } from 'vue'
import { useAnalysisStore } from '@/stores/analysis'
import type { PathwaySummaryRow } from '@/types'

export function useAnalysisFilters() {
  const store = useAnalysisStore()

  /** Stage 1: QC-passed data (from API — already quality-gated) */
  const qcData = computed<PathwaySummaryRow[]>(() => {
    return store.activeResults?.summary_filtered ?? []
  })

  /** Stage 2: Enriched (AGR/AFC floor thresholds) */
  const enrichedData = computed<PathwaySummaryRow[]>(() => {
    if (!qcData.value.length) return []
    return store.getEnrichedData(qcData.value)
  })

  /** Stage 3: Prioritized (per-group percentile filtering) */
  const prioritizedData = computed<PathwaySummaryRow[]>(() => {
    if (!enrichedData.value.length) return []
    return store.getPrioritizedData(enrichedData.value)
  })

  /** Percentile cutoff values for reference lines */
  const percentileCutoffs = computed<{ agr: number; afc: number }>(() => {
    return store.getPercentileCutoffs(enrichedData.value)
  })

  /** Final filtered data = Stage 3 prioritized */
  const filteredData = computed<PathwaySummaryRow[]>(() => {
    return prioritizedData.value
  })

  const superPathways = computed(() => {
    const unique = new Set(filteredData.value.map(r => r.super_pathway))
    return Array.from(unique).sort()
  })

  const subPathways = computed(() => {
    const unique = new Set(filteredData.value.map(r => r.sub_pathway))
    return Array.from(unique).sort()
  })

  const pathwayCountBySuperPathway = computed(() => {
    const counts: Record<string, number> = {}
    for (const row of filteredData.value) {
      counts[row.super_pathway] = (counts[row.super_pathway] || 0) + 1
    }
    return counts
  })

  function getDataByLevel(level: 'super' | 'sub'): PathwaySummaryRow[] {
    return filteredData.value
  }

  function getDataForSuperPathway(sp: string): PathwaySummaryRow[] {
    return filteredData.value.filter(r => r.super_pathway === sp)
  }

  return {
    qcData,
    enrichedData,
    prioritizedData,
    percentileCutoffs,
    filteredData,
    superPathways,
    subPathways,
    pathwayCountBySuperPathway,
    getDataByLevel,
    getDataForSuperPathway,
  }
}
