import client from './client'
import type { AnalysisJob, AnalysisResults } from '@/types'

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
