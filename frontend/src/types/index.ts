export interface User {
  id: number
  email: string
  display_name: string | null
  role: 'user' | 'admin'
  is_active: boolean
  last_login: string | null
  created_at: string
}

export interface UserWithScans extends User {
  scan_count: number
}

export interface AuthResponse {
  token: string
  user: User
}

export interface Scan {
  id: number
  user_id: number
  filename: string
  species: string | null
  reactome_ver: string | null
  padj_thresh: number | null
  status: string
  pathway_count: number | null
  de_gene_count: number | null
  error_message: string | null
  created_at: string
  completed_at: string | null
}

export interface Metrics {
  total_users: number
  total_scans: number
  active_sessions: number
  scans_today: number
  signups_7d: number
  signups_30d: number
  daily_counts: { date: string; count: number }[]
  daily_signups: { date: string; count: number }[]
  top_users: { email: string; scan_count: number }[]
  scan_status_counts: { status: string; count: number }[]
}

export interface AuditLogEntry {
  id: number
  event: string
  actor_id: number | null
  actor_email: string | null
  target_id: number | null
  target_email: string | null
  detail: string | null
  ip_address: string | null
  created_at: string
}

export interface AnalysisJob {
  id: number
  status: 'pending' | 'running' | 'complete' | 'error'
  progress_pct: number
  error: string | null
  created_at: string
  completed_at: string | null
}

export interface AnalysisListItem {
  id: number
  filename: string
  label: string | null
  group_name: string
  species: string
  reactome_ver: string
  padj_thresh: number
  status: 'pending' | 'running' | 'complete' | 'error'
  n_pathways_quality_gate: number | null
  n_pathways_stage2: number | null
  n_input_genes_total: number | null
  has_de_genes: boolean
  created_at: string
  completed_at: string | null
}

export interface AnalysisResults {
  id: number
  filename: string
  species: string
  reactome_ver: string
  padj_thresh: number
  status: string
  results: AnalysisData | null
  created_at: string
  completed_at: string | null
}

// ---------------------------------------------------------------------------
// GEO import
// ---------------------------------------------------------------------------

export interface GeoSample {
  gsm: string
  title: string
  source_name: string
  characteristics: Record<string, string>
}

export interface GeoFetchResponse {
  accession: string
  species: string
  counts_available: boolean
  n_samples: number
  characteristic_keys: string[]
  samples: GeoSample[]
}

export interface CountPreviewResponse {
  filename: string
  gene_col: string
  gene_col_candidates: string[]
  sample_columns: string[]
  annotation_columns: string[]
  n_genes: number
  id_type: 'symbol' | 'entrez' | 'ensembl'
}

export interface SampleInfoPreviewResponse {
  filename: string
  id_col: string
  id_col_candidates: string[]
  columns: string[]
  values: Record<string, string[]>
  rows: Record<string, string>[] // each has sample_id + one entry per variable column
}

export interface GeneExpressionPoint {
  sample_id: string
  group: string
  value: number
}

export interface GeneExpressionSeries {
  gene: string
  points: GeneExpressionPoint[]
}

export interface GeneExpressionResponse {
  group_col: string
  groups: string[]
  series: GeneExpressionSeries[]
  not_found: string[]
}

export interface DemoDataset {
  id: string
  name: string
  description: string
  species: string
  reactome_ver: string
  gene_col: string | null
}

export interface DemoListResponse {
  available: boolean
  datasets: DemoDataset[]
}

export interface DemoStageResponse {
  dataset: DemoDataset
  counts_filename: string
  sample_info_filename: string
}

export interface AnalysisData {
  summary: AnalysisSummary
  enrichment_raw: PathwayDirectionRow[]
  summary_all: PathwaySummaryRow[]
  summary_filtered: PathwaySummaryRow[]
  summary_stage2: PathwaySummaryRow[]
  hierarchy: HierarchyRow[]
  de_genes?: { gene: string; log2FC: number; padj?: number }[]
}

// ---------------------------------------------------------------------------
// Cross-compare API responses (Phase 5)
// ---------------------------------------------------------------------------

export interface ComparisonRow {
  pathway: string
  super_pathway: string
  sub_pathway: string
  x_val: number | null
  y_val: number | null
  presence: 'both' | 'x_only' | 'y_only' | null
  difference: number | null
}

export interface CorrelationRow {
  super_pathway: string
  n_shared: number
  r: number | null
  ccc: number | null
  spearman: number | null
  p_value: number | null
}

export interface TopDifferenceRow {
  pathway: string
  super_pathway: string
  x_val: number
  y_val: number
  difference: number
  abs_difference: number
}

export interface CrossCompareResponse {
  group_x: string
  group_y: string
  metric: string
  comparison_table: ComparisonRow[]
  correlations: CorrelationRow[]
  top_differences: TopDifferenceRow[]
}

export type ConcordanceType = 'concordant' | 'discordant' | 'unique'

export interface GeneConcordanceRow {
  pathway: string
  super_pathway: string
  sub_pathway: string
  gene: string
  fc_g1: number
  fc_g2: number
  gcs: number
  concordance_type: ConcordanceType
  is_weak: boolean
}

export interface PathwayAggregateRow {
  pathway: string
  super_pathway: string
  sub_pathway: string
  pgcs_mean: number | null
  pgcs_median: number | null
  n_union: number
  n_shared_genes: number
  n_concordant: number
  n_discordant: number
  n_unique: number
  n_weak: number
  pct_concordant: number | null
  gene_overlap: number
}

export interface SpAggregateRow {
  super_pathway: string
  sp_pgcs_mean: number | null
  sp_pgcs_median: number | null
  n_pathways: number
  n_union: number
  n_shared_genes: number
  n_concordant: number
  n_discordant: number
  n_unique: number
  n_weak: number
  n_weak_concordant: number
  n_weak_discordant: number
  pct_concordant: number | null
  gene_overlap: number
}

// Membership-based (cross-dataset) concordance
export interface ConcordanceGene {
  super_pathway: string
  gene: string
  fc_g1: number
  fc_g2: number
  gcs: number
  concordance_type: ConcordanceType
}
export interface ConcordanceSuperPathway {
  super_pathway: string
  n_shared: number
  n_concordant: number
  n_discordant: number
  n_unique: number
  slope: number | null
  r2: number | null
  pct_concordant: number | null
  mean_gcs: number | null
}
export interface ConcordanceOverall {
  n_shared: number
  slope: number | null
  r2: number | null
  pct_concordant: number | null
  mean_gcs: number | null
}
export interface MembershipConcordanceResponse {
  group_x: string
  group_y: string
  reference_species: string
  reference_version: string
  cross_species: boolean
  cross_version: boolean
  overall: ConcordanceOverall
  super_pathways: ConcordanceSuperPathway[]
  genes: ConcordanceGene[]
}

export interface GeneConcordanceResponse {
  group_x: string
  group_y: string
  n_shared_pathways: number
  gene_concordance: GeneConcordanceRow[]
  pathway_aggregate: PathwayAggregateRow[]
  sp_aggregate: SpAggregateRow[]
}

export interface AnalysisSummary {
  species: string
  species_mismatch: boolean
  reactome_ver: string
  padj_thresh: number
  n_input_genes_up: number
  n_input_genes_down: number
  n_input_genes_total: number
  n_pathways_tested: number
  n_pathways_quality_gate: number
  n_pathways_stage2: number
}

export interface PathwayDirectionRow {
  group: string
  pathway: string
  super_pathway: string
  sub_pathway: string
  direction: 'up' | 'down'
  gene_ratio: number
  gene_ratio_signed: number
  n_de_genes: number
  n_pathway_genes: number
  sum_abs_fc: number
  overlapping_genes: string
}

export interface PathwaySummaryRow {
  group: string
  pathway: string
  super_pathway: string
  sub_pathway: string
  n_de_genes_up: number
  n_de_genes_down: number
  n_de_genes_total: number
  n_pathway_genes: number
  gene_ratio: number
  gene_ratio_up: number
  gene_ratio_down: number
  afc: number
  afc_up: number | null
  afc_down: number | null
  agr: number
  up_DE_genes: string | null
  down_DE_genes: string | null
  all_DE_genes: string | null
}

export interface HierarchyRow {
  [key: string]: string
}

export interface FileQueueItem {
  id: string
  file: File
  filename: string
  species: string
  reactomeVer: string
  padjThresh: number
  groupName: string
  status: 'pending' | 'uploading' | 'running' | 'complete' | 'error'
  progress: number
  jobId: number | null
  results: AnalysisData | null
  error: string | null
  ranSpecies: string | null
  ranVersion: string | null
  previewData: Record<string, string>[] | null
  // True while this file follows the global default settings. Flips to false
  // the moment the user edits species/reactomeVer/padjThresh on this row.
  usingDefaults: boolean
}

export interface LogEntry {
  id: string
  type: 'info' | 'processing' | 'success' | 'error'
  message: string
}
