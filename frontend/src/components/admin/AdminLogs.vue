<script setup lang="ts">
import { onMounted } from 'vue'
import { useAdminStore } from '@/stores/admin'

const admin = useAdminStore()

const eventTypes = [
  { value: null, label: 'All Events' },
  { value: 'login', label: 'Login' },
  { value: 'logout', label: 'Logout' },
  { value: 'scan_started', label: 'Scan Started' },
  { value: 'scan_completed', label: 'Scan Completed' },
  { value: 'password_change', label: 'Password Change' },
  { value: 'password_reset', label: 'Password Reset' },
  { value: 'user_promoted', label: 'User Promoted' },
  { value: 'user_demoted', label: 'User Demoted' },
  { value: 'user_activated', label: 'User Activated' },
  { value: 'user_deactivated', label: 'User Deactivated' },
]

const badgeColors: Record<string, string> = {
  login: 'bg-blue-100 text-blue-700',
  logout: 'bg-blue-100 text-blue-700',
  scan_started: 'bg-emerald-100 text-emerald-700',
  scan_completed: 'bg-emerald-100 text-emerald-700',
  password_change: 'bg-amber-100 text-amber-700',
  password_reset: 'bg-amber-100 text-amber-700',
  user_promoted: 'bg-indigo-100 text-indigo-700',
  user_demoted: 'bg-indigo-100 text-indigo-700',
  user_activated: 'bg-rose-100 text-rose-700',
  user_deactivated: 'bg-rose-100 text-rose-700',
}

function getBadgeClass(event: string) {
  return badgeColors[event] || 'bg-slate-100 text-slate-600'
}

function formatTimestamp(ts: string) {
  return new Date(ts).toLocaleString()
}

onMounted(() => {
  admin.loadAuditLogs(true)
})
</script>

<template>
  <div>
    <!-- Filter -->
    <div class="mb-4">
      <select
        class="px-3 py-2 border border-slate-300 rounded-lg text-sm focus:outline-none focus:ring-2 focus:ring-indigo-500"
        :value="admin.auditEventFilter ?? ''"
        @change="admin.setAuditEventFilter(($event.target as HTMLSelectElement).value || null)"
      >
        <option v-for="et in eventTypes" :key="et.label" :value="et.value ?? ''">
          {{ et.label }}
        </option>
      </select>
    </div>

    <!-- Logs Table -->
    <div class="card p-6">
      <div class="overflow-x-auto">
        <table class="w-full text-sm">
          <thead>
            <tr class="border-b border-slate-200 text-left text-xs text-slate-500 uppercase tracking-wider">
              <th class="pb-2 pr-4">Timestamp</th>
              <th class="pb-2 pr-4">Event</th>
              <th class="pb-2 pr-4">Actor</th>
              <th class="pb-2 pr-4">Target</th>
              <th class="pb-2 pr-4">Detail</th>
              <th class="pb-2">IP Address</th>
            </tr>
          </thead>
          <tbody>
            <tr v-for="log in admin.auditLogs" :key="log.id" class="border-b border-slate-100 hover:bg-slate-50">
              <td class="py-2 pr-4 text-slate-500 whitespace-nowrap">{{ formatTimestamp(log.created_at) }}</td>
              <td class="py-2 pr-4">
                <span
                  class="inline-block px-2 py-0.5 text-xs font-medium rounded-full"
                  :class="getBadgeClass(log.event)"
                >
                  {{ log.event }}
                </span>
              </td>
              <td class="py-2 pr-4">{{ log.actor_email || '-' }}</td>
              <td class="py-2 pr-4">{{ log.target_email || '-' }}</td>
              <td class="py-2 pr-4 text-slate-500 max-w-xs truncate">{{ log.detail || '-' }}</td>
              <td class="py-2 text-slate-400 font-mono text-xs">{{ log.ip_address || '-' }}</td>
            </tr>
            <tr v-if="admin.auditLogs.length === 0 && !admin.auditLoading">
              <td colspan="6" class="py-8 text-center text-slate-400">No audit logs found</td>
            </tr>
          </tbody>
        </table>
      </div>

      <!-- Load More -->
      <div v-if="admin.auditHasMore" class="mt-4 text-center">
        <button
          class="btn btn-ghost btn-sm"
          :disabled="admin.auditLoading"
          @click="admin.loadAuditLogs()"
        >
          {{ admin.auditLoading ? 'Loading...' : 'Load More' }}
        </button>
      </div>
    </div>
  </div>
</template>
