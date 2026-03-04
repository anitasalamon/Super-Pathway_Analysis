import client from './client'
import type { AuditLogEntry } from '@/types'

export async function getAuditLogs(params: {
  event?: string
  offset?: number
  limit?: number
} = {}): Promise<AuditLogEntry[]> {
  const { data } = await client.get<AuditLogEntry[]>('/audit', { params })
  return data
}
