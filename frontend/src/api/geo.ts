import client from './client'
import type { AnalysisJob, GeoFetchResponse } from '@/types'

/** Look up a GEO series: counts availability + sample table for group assignment. */
export async function fetchGeoSeries(
  accession: string,
  species: string,
): Promise<GeoFetchResponse> {
  const { data } = await client.post<GeoFetchResponse>('/geo/fetch', {
    accession,
    species,
  })
  return data
}

/** Start a GEO-based analysis: DESeq2 between two sample groups → standard pipeline. */
export async function runGeoAnalysis(params: {
  accession: string
  species: string
  reactome_ver: string
  padj_thresh: number
  group_name?: string
  case_samples: string[]
  control_samples: string[]
  covariates?: string[]
}): Promise<AnalysisJob> {
  const { data } = await client.post<AnalysisJob>('/geo/run', params)
  return data
}
