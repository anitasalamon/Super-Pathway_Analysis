import client from './client'
import type { DemoListResponse, DemoStageResponse } from '@/types'

/** List bundled demo datasets (available=false when none are installed). */
export async function listDemos(): Promise<DemoListResponse> {
  const { data } = await client.get<DemoListResponse>('/demo')
  return data
}

/** Stage a demo dataset's files into the user's upload area for analysis. */
export async function stageDemo(datasetId: string): Promise<DemoStageResponse> {
  const { data } = await client.post<DemoStageResponse>('/demo/stage', {
    dataset_id: datasetId,
  })
  return data
}
