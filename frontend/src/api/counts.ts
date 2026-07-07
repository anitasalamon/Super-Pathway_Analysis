import client from './client'
import type { AnalysisJob, CountPreviewResponse } from '@/types'

/** Classify an already-uploaded count matrix's columns. Pass gene_col to re-classify. */
export async function previewCounts(
  filename: string,
  geneCol?: string,
): Promise<CountPreviewResponse> {
  const { data } = await client.post<CountPreviewResponse>('/counts/preview', {
    filename,
    gene_col: geneCol,
  })
  return data
}

/** Start a count-matrix analysis: DESeq2 between two sample-column groups → pipeline. */
export async function runCounts(params: {
  filename: string
  gene_col: string
  species: string
  reactome_ver: string
  padj_thresh: number
  group_name?: string
  case_samples: string[]
  control_samples: string[]
}): Promise<AnalysisJob> {
  const { data } = await client.post<AnalysisJob>('/counts/run', params)
  return data
}
