import client from './client'
import type {
  AnalysisJob,
  AnalysisListItem,
  AnalysisResults,
  CrossCompareResponse,
  GeneConcordanceResponse,
  MembershipConcordanceResponse,
} from '@/types'

export async function getMembershipConcordance(
  jobXId: number,
  jobYId: number,
): Promise<MembershipConcordanceResponse> {
  const { data } = await client.post<MembershipConcordanceResponse>(
    '/analysis/gene-concordance/membership',
    { job_x_id: jobXId, job_y_id: jobYId },
  )
  return data
}

export async function listMyAnalyses(): Promise<AnalysisListItem[]> {
  const { data } = await client.get<AnalysisListItem[]>('/analysis/me')
  return data
}

export async function uploadFile(file: File): Promise<void> {
  const formData = new FormData()
  formData.append('file', file)
  // axios auto-sets Content-Type to multipart/form-data with a boundary when
  // given FormData; do NOT set the header manually or the boundary is lost.
  await client.post('/analysis/upload', formData)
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

export async function renameAnalysis(jobId: number, label: string | null): Promise<AnalysisListItem> {
  const { data } = await client.patch<AnalysisListItem>(`/analysis/${jobId}`, { label })
  return data
}

export async function deleteAnalysis(jobId: number): Promise<void> {
  await client.delete(`/analysis/${jobId}`)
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
  metric: 'afc' | 'agr' | 'gene_ratio' = 'afc',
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

// Auth-aware blob download: routes through the Axios client so the Bearer token
// from localStorage is attached. A plain <a href> would skip the interceptor and
// the request would 401 with `{detail: "missing authorization header"}`.
async function downloadCsvBlob(path: string, params: Record<string, string>, filename: string) {
  const { data } = await client.get<Blob>(path, { params, responseType: 'blob' })
  const url = URL.createObjectURL(data)
  const a = document.createElement('a')
  a.href = url
  a.download = filename
  document.body.appendChild(a)
  a.click()
  a.remove()
  URL.revokeObjectURL(url)
}

// Sanitize a group name so it is safe in a filename: alnum/dash/underscore only.
function slugifyGroup(name: string | undefined | null, fallback: string): string {
  const s = (name ?? '').trim().replace(/[^A-Za-z0-9_-]+/g, '_').replace(/^_+|_+$/g, '')
  return s || fallback
}

function todayStamp(): string {
  const d = new Date()
  const y = d.getFullYear()
  const m = String(d.getMonth() + 1).padStart(2, '0')
  const day = String(d.getDate()).padStart(2, '0')
  return `${y}-${m}-${day}`
}

export async function downloadCrossCompareCsv(
  jobXId: number,
  jobYId: number,
  metric: string,
  metricLabel: string,
  groupX?: string,
  groupY?: string,
): Promise<void> {
  const x = slugifyGroup(groupX, String(jobXId))
  const y = slugifyGroup(groupY, String(jobYId))
  await downloadCsvBlob(
    '/analysis/cross-compare/export.csv',
    {
      job_x_id: String(jobXId),
      job_y_id: String(jobYId),
      metric,
      metric_label: metricLabel,
    },
    `cross_compare_${x}_vs_${y}_${metric}_${todayStamp()}.csv`,
  )
}

export async function downloadGeneConcordanceCsv(
  jobXId: number,
  jobYId: number,
  groupX?: string,
  groupY?: string,
): Promise<void> {
  const x = slugifyGroup(groupX, String(jobXId))
  const y = slugifyGroup(groupY, String(jobYId))
  await downloadCsvBlob(
    '/analysis/gene-concordance/export.csv',
    { job_x_id: String(jobXId), job_y_id: String(jobYId) },
    `gene_concordance_${x}_vs_${y}_${todayStamp()}.csv`,
  )
}
