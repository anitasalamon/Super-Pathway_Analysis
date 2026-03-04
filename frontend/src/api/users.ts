import client from './client'
import type { User, UserWithScans } from '@/types'

export async function getProfile(): Promise<User> {
  const { data } = await client.get<User>('/users/me')
  return data
}

export async function updateProfile(displayName: string): Promise<User> {
  const { data } = await client.put<User>('/users/me', { display_name: displayName })
  return data
}

export async function changePassword(currentPassword: string, newPassword: string): Promise<void> {
  await client.put('/users/me/password', {
    current_password: currentPassword,
    new_password: newPassword,
  })
}

export async function listUsers(): Promise<UserWithScans[]> {
  const { data } = await client.get<UserWithScans[]>('/users')
  return data
}

export async function updateRole(userId: number, role: string): Promise<User> {
  const { data } = await client.put<User>(`/users/${userId}/role`, { role })
  return data
}

export async function updateActive(userId: number, isActive: boolean): Promise<User> {
  const { data } = await client.put<User>(`/users/${userId}/active`, { is_active: isActive })
  return data
}

export async function adminResetPassword(userId: number, newPassword: string): Promise<void> {
  await client.put(`/users/${userId}/reset-password`, { new_password: newPassword })
}
