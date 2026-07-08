import client from './client'
import type {
  AnalysisJob,
  CountPreviewResponse,
  GeneExpressionResponse,
  SampleInfoPreviewResponse,
} from '@/types'

/** Genes' DESeq2-normalized counts across a sample-info grouping, for plotting. */
export async function getGeneExpression(params: {
  counts_filename: string
  gene_col: string
  sample_info_filename: string
  sample_id_col?: string
  group_col: string
  genes: string[]
}): Promise<GeneExpressionResponse> {
  const { data } = await client.post<GeneExpressionResponse>('/counts/gene-expression', params)
  return data
}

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

/** All gene identifiers in a count matrix, for autocomplete. */
export async function getGenes(filename: string, geneCol: string): Promise<string[]> {
  const { data } = await client.post<{ genes: string[] }>('/counts/genes', {
    counts_filename: filename,
    gene_col: geneCol,
  })
  return data.genes
}

/** Parse an uploaded sample-info table. Pass sampleIdCol to override the id column. */
export async function previewSampleInfo(
  filename: string,
  sampleIdCol?: string,
): Promise<SampleInfoPreviewResponse> {
  const { data } = await client.post<SampleInfoPreviewResponse>('/counts/sample-info/preview', {
    filename,
    sample_id_col: sampleIdCol,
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
  sample_info_filename?: string
  sample_id_col?: string
  covariates?: string[]
}): Promise<AnalysisJob> {
  const { data } = await client.post<AnalysisJob>('/counts/run', params)
  return data
}
