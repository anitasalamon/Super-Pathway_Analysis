import { defineStore } from 'pinia'
import { ref } from 'vue'
import type { AuditLogEntry, Metrics, UserWithScans } from '@/types'
import * as scansApi from '@/api/scans'
import * as usersApi from '@/api/users'
import * as auditApi from '@/api/audit'

export const useAdminStore = defineStore('admin', () => {
  const metrics = ref<Metrics | null>(null)
  const users = ref<UserWithScans[]>([])
  const loading = ref(false)
  const error = ref<string | null>(null)

  // Audit log state
  const auditLogs = ref<AuditLogEntry[]>([])
  const auditLoading = ref(false)
  const auditHasMore = ref(true)
  const auditEventFilter = ref<string | null>(null)

  async function loadMetrics() {
    loading.value = true
    error.value = null
    try {
      metrics.value = await scansApi.getMetrics()
    } catch (e: any) {
      error.value = e.response?.data?.detail || 'Failed to load metrics'
    } finally {
      loading.value = false
    }
  }

  async function loadUsers() {
    loading.value = true
    error.value = null
    try {
      users.value = await usersApi.listUsers()
    } catch (e: any) {
      error.value = e.response?.data?.detail || 'Failed to load users'
    } finally {
      loading.value = false
    }
  }

  async function toggleRole(userId: number, newRole: string) {
    await usersApi.updateRole(userId, newRole)
    await loadUsers()
  }

  async function toggleActive(userId: number, isActive: boolean) {
    await usersApi.updateActive(userId, isActive)
    await loadUsers()
  }

  async function resetPassword(userId: number, newPassword: string) {
    await usersApi.adminResetPassword(userId, newPassword)
  }

  async function loadAuditLogs(reset = false) {
    if (reset) {
      auditLogs.value = []
      auditHasMore.value = true
    }
    auditLoading.value = true
    try {
      const params: { event?: string; offset?: number; limit?: number } = {
        offset: auditLogs.value.length,
        limit: 50,
      }
      if (auditEventFilter.value) {
        params.event = auditEventFilter.value
      }
      const results = await auditApi.getAuditLogs(params)
      auditLogs.value.push(...results)
      auditHasMore.value = results.length === 50
    } catch (e: any) {
      error.value = e.response?.data?.detail || 'Failed to load audit logs'
    } finally {
      auditLoading.value = false
    }
  }

  function setAuditEventFilter(event: string | null) {
    auditEventFilter.value = event
    loadAuditLogs(true)
  }

  return {
    metrics,
    users,
    loading,
    error,
    auditLogs,
    auditLoading,
    auditHasMore,
    auditEventFilter,
    loadMetrics,
    loadUsers,
    toggleRole,
    toggleActive,
    resetPassword,
    loadAuditLogs,
    setAuditEventFilter,
  }
})
