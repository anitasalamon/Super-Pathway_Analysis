/**
 * Shared super-pathway color palette + indexing.
 *
 * Why a composable: both PathwayChangePage and CrossComparePage colour their
 * scatters by super-pathway, but each was indexing against its own local SP
 * list. That made the same super-pathway show up in different colours on the
 * two tabs (e.g. "Signal Transduction" was teal on one and rose on the other),
 * which is confusing when comparing across views.
 *
 * Resolution: index against the *union* of super-pathways present in any
 * loaded analysis. As long as the user is in the same browser session, every
 * tab gets the same SP → colour mapping.
 */
import { computed } from 'vue'
import { useAnalysisStore } from '@/stores/analysis'

const SP_COLORS = [
  '#6366f1', '#8b5cf6', '#a855f7', '#d946ef', '#ec4899',
  '#f43f5e', '#ef4444', '#f97316', '#f59e0b', '#eab308',
  '#84cc16', '#22c55e', '#10b981', '#14b8a6', '#06b6d4',
  '#0ea5e9', '#3b82f6', '#2563eb', '#4f46e5', '#7c3aed',
  '#9333ea', '#c026d3', '#db2777', '#e11d48', '#dc2626',
  '#ea580c', '#d97706', '#ca8a04', '#65a30d',
]

export function useSpColors() {
  const store = useAnalysisStore()

  // Canonical SP list — union across all completed analyses, sorted so the
  // index is stable for the session.
  const canonicalSps = computed<string[]>(() => {
    const all = new Set<string>()
    for (const data of store.combinedResults.values()) {
      for (const row of data.summary_filtered ?? []) {
        if (row.super_pathway) all.add(row.super_pathway)
      }
    }
    return Array.from(all).sort()
  })

  function colorFor(sp: string): string {
    const i = canonicalSps.value.indexOf(sp)
    return SP_COLORS[(i >= 0 ? i : 0) % SP_COLORS.length]
  }

  return { canonicalSps, colorFor, palette: SP_COLORS }
}
