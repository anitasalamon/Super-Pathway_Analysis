import client from './client'
import type {
  AnalysisJob,
  AnalysisListItem,
  AnalysisResults,
  CrossCompareResponse,
  GeneConcordanceResponse,
} from '@/types'

export async function listMyAnalyses(): Promise<AnalysisListItem[]> {
  const { data } = await client.get<AnalysisListItem[]>('/analysis/me')
  return data
}

export async function uploadFile(file: File): Promise<void> {
  const formData = new FormData()
  formData.append('file', file)
  await client.post('/analysis/upload', formData, {
    headers: { 'Content-Type': 'multipart/form-data' },
  })
}

export async function runAnalysis(
  filename: string,
  params: {
    species: string
    reactome_ver: string
    padj_thresh: number
    group_name?: string
  }
): Promise<AnalysisJob> {
  const { data } = await client.post<AnalysisJob>(
    `/analysis/run?filename=${encodeURIComponent(filename)}`,
    params
  )
  return data
}

export async function getJobStatus(jobId: number): Promise<AnalysisJob> {
  const { data } = await client.get<AnalysisJob>(`/analysis/${jobId}/status`)
  return data
}

export async function getJobResults(jobId: number): Promise<AnalysisResults> {
  const { data } = await client.get<AnalysisResults>(`/analysis/${jobId}/results`)
  return data
}

// ---------------------------------------------------------------------------
// Cross-compare (Phase 5)
// ---------------------------------------------------------------------------

export async function getCrossCompare(
  jobXId: number,
  jobYId: number,
  metric: 'afc' | 'agr' | 'pis' | 'gene_ratio' = 'afc',
  nTop: number = 15,
): Promise<CrossCompareResponse> {
  const { data } = await client.post<CrossCompareResponse>('/analysis/cross-compare', {
    job_x_id: jobXId,
    job_y_id: jobYId,
    metric,
    n_top: nTop,
  })
  return data
}

export async function getGeneConcordance(
  jobXId: number,
  jobYId: number,
): Promise<GeneConcordanceResponse> {
  const { data } = await client.post<GeneConcordanceResponse>('/analysis/gene-concordance', {
    job_x_id: jobXId,
    job_y_id: jobYId,
  })
  return data
}

export function crossCompareCsvUrl(
  jobXId: number,
  jobYId: number,
  metric: string,
  metricLabel: string,
): string {
  const q = new URLSearchParams({
    job_x_id: String(jobXId),
    job_y_id: String(jobYId),
    metric,
    metric_label: metricLabel,
  })
  return `/api/analysis/cross-compare/export.csv?${q.toString()}`
}

export function geneConcordanceCsvUrl(jobXId: number, jobYId: number): string {
  const q = new URLSearchParams({
    job_x_id: String(jobXId),
    job_y_id: String(jobYId),
  })
  return `/api/analysis/gene-concordance/export.csv?${q.toString()}`
}
