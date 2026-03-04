import client from './client'
import type { Scan, Metrics } from '@/types'

export async function getMyScans(): Promise<Scan[]> {
  const { data } = await client.get<Scan[]>('/scans/me')
  return data
}

export async function getAllScans(): Promise<Scan[]> {
  const { data } = await client.get<Scan[]>('/scans')
  return data
}

export async function getMetrics(): Promise<Metrics> {
  const { data } = await client.get<Metrics>('/scans/metrics')
  return data
}
