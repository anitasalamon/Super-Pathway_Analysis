import client from './client'
import type { AuthResponse, User } from '@/types'

export async function login(email: string, password: string): Promise<AuthResponse> {
  const { data } = await client.post<AuthResponse>('/auth/login', { email, password })
  return data
}

export async function register(email: string, password: string): Promise<AuthResponse> {
  const { data } = await client.post<AuthResponse>('/auth/register', { email, password })
  return data
}

export async function logout(): Promise<void> {
  await client.post('/auth/logout')
}

export async function validateSession(): Promise<User> {
  const { data } = await client.get<User>('/auth/session')
  return data
}
