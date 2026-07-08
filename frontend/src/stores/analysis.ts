import { defineStore } from 'pinia'
import { ref, computed, watch } from 'vue'
import type {
  FileQueueItem,
  AnalysisData,
  AnalysisListItem,
  PathwaySummaryRow,
  LogEntry,
  SampleInfoPreviewResponse,
} from '@/types'

/** A count-matrix dataset (with sample info) currently loaded for gene exploration. */
export interface CountDataset {
  label: string
  countsFilename: string
  geneCol: string
  sampleInfoFilename: string
  sampleIdCol: string
  sampleInfo: SampleInfoPreviewResponse
}
import * as analysisApi from '@/api/analysis'
import { parseFilePreview } from '@/utils/filePreview'

let nextId = 1

/** R's Type 7 quantile (default in R) */
function quantile(values: number[], p: number): number {
  if (values.length === 0) return 0
  const sorted = [...values].sort((a, b) => a - b)
  const n = sorted.length
  const h = (n - 1) * p
  const lo = Math.floor(h)
  const hi = Math.ceil(h)
  if (lo === hi) return sorted[lo]
  return sorted[lo] + (h - lo) * (sorted[hi] - sorted[lo])
}

export const useAnalysisStore = defineStore('analysis', () => {
  const queue = ref<FileQueueItem[]>([])
  const combinedResults = ref<Map<string, AnalysisData>>(new Map())
  const logEntries = ref<LogEntry[]>([])
  // Server-side analysis catalog (slim metadata). Populated by hydrateFromBackend()
  // on app boot — backs the My Analyses page and lets the analysis pages survive
  // a browser refresh by lazily loading a job's full results when the user opens it.
  const availableJobs = ref<AnalysisListItem[]>([])
  // Tracks which job IDs have been loaded into combinedResults so we don't refetch.
  const loadedJobIds = ref<Set<number>>(new Set())
  const hydrating = ref(false)
  const hydrateError = ref<string | null>(null)

  // Last count-matrix dataset loaded (with sample info) — backs the Gene
  // Expression tab so it can plot without re-uploading.
  const countDataset = ref<CountDataset | null>(null)
  function setCountDataset(d: CountDataset | null) {
    countDataset.value = d
  }

  // Defaults for new uploads
  const defaultSpecies = ref('human')
  const defaultReactomeVer = ref('V95')
  const defaultPadjThresh = ref(0.05)

  // Stage 2/3 filter state (client-side re-filtering)
  const agrThreshold = ref(0.2)
  const afcThreshold = ref(0.5)
  const percentile = ref(75)
  const selectedGroup = ref<string | null>(null)

  let logId = 0
  function addLogEntry(type: LogEntry['type'], message: string) {
    logEntries.value.push({ id: `log_${logId++}`, type, message })
  }

  const hasResults = computed(() => combinedResults.value.size > 0)
  const groups = computed(() => Array.from(combinedResults.value.keys()))

  const activeResults = computed<AnalysisData | null>(() => {
    if (!selectedGroup.value) {
      const first = combinedResults.value.values().next()
      return first.done ? null : first.value
    }
    return combinedResults.value.get(selectedGroup.value) || null
  })

  function addFile(file: File) {
    const item: FileQueueItem = {
      id: `file_${nextId++}`,
      file,
      filename: file.name,
      species: defaultSpecies.value,
      reactomeVer: defaultReactomeVer.value,
      padjThresh: defaultPadjThresh.value,
      groupName: file.name.replace(/\.[^.]+$/, ''),
      status: 'pending',
      progress: 0,
      jobId: null,
      results: null,
      error: null,
      ranSpecies: null,
      ranVersion: null,
      previewData: null,
      usingDefaults: true,
    }
    queue.value.push(item)
    addLogEntry('info', `File added: ${file.name}`)
    // Parse preview in background
    parseFilePreview(file).then(data => {
      item.previewData = data
    })
    return item
  }

  function updateFileSettings(
    id: string,
    settings: Partial<Pick<FileQueueItem, 'species' | 'reactomeVer' | 'padjThresh' | 'groupName'>>
  ) {
    const item = queue.value.find(f => f.id === id)
    if (!item) return
    Object.assign(item, settings)
    // Editing species/reactomeVer/padjThresh detaches this file from live defaults.
    // groupName is per-file by nature (derived from filename) — does not affect the flag.
    if ('species' in settings || 'reactomeVer' in settings || 'padjThresh' in settings) {
      item.usingDefaults = false
    }
  }

  // Re-link a file to live defaults and re-apply current default values.
  function resetFileToDefaults(id: string) {
    const item = queue.value.find(f => f.id === id)
    if (!item) return
    item.species = defaultSpecies.value
    item.reactomeVer = defaultReactomeVer.value
    item.padjThresh = defaultPadjThresh.value
    item.usingDefaults = true
  }

  // Propagate default changes to any pending file still using defaults.
  // Files that already ran (or are running) keep the settings they ran with.
  watch([defaultSpecies, defaultReactomeVer, defaultPadjThresh], () => {
    for (const item of queue.value) {
      if (item.status !== 'pending') continue
      if (!item.usingDefaults) continue
      item.species = defaultSpecies.value
      item.reactomeVer = defaultReactomeVer.value
      item.padjThresh = defaultPadjThresh.value
    }
  })

  function removeFile(id: string) {
    queue.value = queue.value.filter(f => f.id !== id)
  }

  async function runFile(id: string) {
    const item = queue.value.find(f => f.id === id)
    if (!item) return

    try {
      // Upload
      item.status = 'uploading'
      item.progress = 0
      item.error = null
      addLogEntry('processing', `Uploading ${item.filename}...`)
      await analysisApi.uploadFile(item.file)

      // Start analysis
      item.status = 'running'
      item.progress = 10
      addLogEntry('processing', `Running analysis: ${item.filename} (${item.species}, ${item.reactomeVer}, padj < ${item.padjThresh})`)
      const job = await analysisApi.runAnalysis(item.filename, {
        species: item.species,
        reactome_ver: item.reactomeVer,
        padj_thresh: item.padjThresh,
        group_name: item.groupName,
      })
      item.jobId = job.id

      // Poll for completion
      await pollJob(item)

    } catch (e: any) {
      item.status = 'error'
      item.error = e.response?.data?.detail || e.message || 'Analysis failed'
      addLogEntry('error', `Error analyzing ${item.filename}: ${item.error}`)
    }
  }

  async function pollJob(item: FileQueueItem) {
    if (!item.jobId) return

    while (true) {
      await new Promise(r => setTimeout(r, 1500))
      const status = await analysisApi.getJobStatus(item.jobId)
      item.progress = Math.max(item.progress, status.progress_pct)

      if (status.status === 'complete') {
        const results = await analysisApi.getJobResults(item.jobId)
        item.results = results.results
        item.status = 'complete'
        item.ranSpecies = item.species
        item.ranVersion = item.reactomeVer
        if (results.results) {
          combinedResults.value.set(item.groupName, results.results)
          const s = results.results.summary
          addLogEntry('success', `Complete: ${item.filename} — ${s.n_input_genes_total} DE genes (${s.n_input_genes_up} up, ${s.n_input_genes_down} down), ${s.n_pathways_stage2} significant pathways`)
        } else {
          addLogEntry('success', `Complete: ${item.filename}`)
        }
        break
      }

      if (status.status === 'error') {
        item.status = 'error'
        item.error = status.error || 'Analysis failed'
        addLogEntry('error', `Error analyzing ${item.filename}: ${item.error}`)
        break
      }
    }
  }

  async function runAll() {
    const pending = queue.value.filter(f => f.status === 'pending')
    for (const item of pending) {
      await runFile(item.id)
    }
  }

  function clearResults() {
    queue.value = []
    combinedResults.value.clear()
    loadedJobIds.value.clear()
    selectedGroup.value = null
  }

  /**
   * Register a completed analysis that did not come through the file queue
   * (e.g. a GEO import). Mirrors pollJob's success path: makes the result
   * available to every analysis page, logs it, and refreshes the My Analyses
   * catalog so the new job shows up there too.
   */
  function registerResult(groupName: string, results: AnalysisData, label: string) {
    combinedResults.value.set(groupName, results)
    const s = results.summary
    addLogEntry(
      'success',
      `Complete: ${label} — ${s.n_input_genes_total} DE genes (${s.n_input_genes_up} up, ${s.n_input_genes_down} down), ${s.n_pathways_stage2} significant pathways`,
    )
    // Fire-and-forget: keep the My Analyses catalog in sync.
    void hydrateFromBackend()
  }

  // ---------------------------------------------------------------------------
  // Server-side hydration (state survives browser refresh)
  // ---------------------------------------------------------------------------

  /** Pull the catalog of the user's analysis jobs from the backend (no result_json). */
  async function hydrateFromBackend(): Promise<void> {
    hydrating.value = true
    hydrateError.value = null
    try {
      availableJobs.value = await analysisApi.listMyAnalyses()
    } catch (e: any) {
      hydrateError.value = e?.response?.data?.detail || e?.message || 'Failed to load analyses'
    } finally {
      hydrating.value = false
    }
  }

  /**
   * Lazily load a single job's full results into combinedResults so the analysis
   * pages can render it. Idempotent — re-calling for an already-loaded id is a no-op.
   */
  async function loadJobIntoStore(jobId: number): Promise<string | null> {
    if (loadedJobIds.value.has(jobId)) {
      const meta = availableJobs.value.find(j => j.id === jobId)
      return meta?.group_name ?? null
    }
    const meta = availableJobs.value.find(j => j.id === jobId)
    if (!meta || meta.status !== 'complete') return null

    const full = await analysisApi.getJobResults(jobId)
    if (!full.results) return null
    combinedResults.value.set(meta.group_name, full.results)
    loadedJobIds.value.add(jobId)
    return meta.group_name
  }

  /** Remove a deleted job from the catalog (and any hydrated results/loaded flag). */
  function removeAvailableJob(jobId: number): void {
    const meta = availableJobs.value.find(j => j.id === jobId)
    availableJobs.value = availableJobs.value.filter(j => j.id !== jobId)
    loadedJobIds.value.delete(jobId)
    if (meta) combinedResults.value.delete(meta.group_name)
  }

  /** Update a job's label in the catalog after a rename. */
  function applyJobLabel(jobId: number, label: string | null): void {
    const job = availableJobs.value.find(j => j.id === jobId)
    if (job) job.label = label
  }

  /** Bulk-hydrate every completed job. Used by "Load all" on My Analyses. */
  async function loadAllCompletedIntoStore(): Promise<void> {
    const completed = availableJobs.value.filter(j => j.status === 'complete')
    await Promise.all(completed.map(j => loadJobIntoStore(j.id)))
  }

  /** Stage 2: AGR/AFC floor thresholds */
  function getEnrichedData(data: PathwaySummaryRow[]): PathwaySummaryRow[] {
    return data.filter(row => {
      if (row.agr < agrThreshold.value) return false
      if (Math.abs(row.afc) < afcThreshold.value) return false
      return true
    })
  }

  /** Stage 3: Per-group percentile filtering on AGR and AFC */
  function getPrioritizedData(enrichedRows: PathwaySummaryRow[]): PathwaySummaryRow[] {
    if (enrichedRows.length === 0) return []
    const p = percentile.value / 100

    // Group rows by group name
    const byGroup = new Map<string, PathwaySummaryRow[]>()
    for (const row of enrichedRows) {
      const key = row.group
      if (!byGroup.has(key)) byGroup.set(key, [])
      byGroup.get(key)!.push(row)
    }

    const result: PathwaySummaryRow[] = []
    for (const [, rows] of byGroup) {
      const agrValues = rows.map(r => r.agr)
      const afcValues = rows.map(r => Math.abs(r.afc))
      const agrCutoff = quantile(agrValues, p)
      const afcCutoff = quantile(afcValues, p)

      for (const row of rows) {
        if (row.agr >= agrCutoff && Math.abs(row.afc) >= afcCutoff) {
          result.push(row)
        }
      }
    }
    return result
  }

  /** Compute per-group percentile cutoffs for reference lines */
  function getPercentileCutoffs(enrichedRows: PathwaySummaryRow[]): { agr: number; afc: number } {
    if (enrichedRows.length === 0) return { agr: 0, afc: 0 }
    const p = percentile.value / 100
    const agrValues = enrichedRows.map(r => r.agr)
    const afcValues = enrichedRows.map(r => Math.abs(r.afc))
    return {
      agr: quantile(agrValues, p),
      afc: quantile(afcValues, p),
    }
  }

  // Backwards-compatible: full 3-stage pipeline
  function getFilteredData(data: PathwaySummaryRow[]): PathwaySummaryRow[] {
    const enriched = getEnrichedData(data)
    return getPrioritizedData(enriched)
  }

  return {
    queue,
    combinedResults,
    logEntries,
    availableJobs,
    loadedJobIds,
    hydrating,
    hydrateError,
    defaultSpecies,
    defaultReactomeVer,
    defaultPadjThresh,
    agrThreshold,
    afcThreshold,
    percentile,
    selectedGroup,
    hasResults,
    groups,
    activeResults,
    addFile,
    addLogEntry,
    updateFileSettings,
    resetFileToDefaults,
    removeFile,
    runFile,
    runAll,
    clearResults,
    registerResult,
    countDataset,
    setCountDataset,
    getEnrichedData,
    getPrioritizedData,
    getPercentileCutoffs,
    getFilteredData,
    hydrateFromBackend,
    loadJobIntoStore,
    loadAllCompletedIntoStore,
    removeAvailableJob,
    applyJobLabel,
  }
})
