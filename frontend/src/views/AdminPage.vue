<script setup lang="ts">
import { onMounted, ref } from 'vue'
import { useAuthStore } from '@/stores/auth'
import { useAdminStore } from '@/stores/admin'
import AdminOverview from '@/components/admin/AdminOverview.vue'
import AdminUsers from '@/components/admin/AdminUsers.vue'
import AdminLogs from '@/components/admin/AdminLogs.vue'

const auth = useAuthStore()
const admin = useAdminStore()

const activeTab = ref<'overview' | 'users' | 'logs'>('overview')

const tabs = [
  { key: 'overview' as const, label: 'Overview' },
  { key: 'users' as const, label: 'Users' },
  { key: 'logs' as const, label: 'Logs' },
]

onMounted(async () => {
  if (auth.isAdmin) {
    await Promise.all([admin.loadMetrics(), admin.loadUsers()])
  }
})
</script>

<template>
  <div class="max-w-7xl mx-auto px-6 py-8">
    <div class="flex items-center justify-between mb-6">
      <h1 class="text-2xl font-bold text-slate-900">Admin Panel</h1>
      <button class="btn btn-ghost btn-sm" @click="admin.loadMetrics(); admin.loadUsers()">
        Refresh
      </button>
    </div>

    <template v-if="auth.isAdmin">
      <!-- Tab Bar -->
      <div class="border-b border-slate-200 mb-6">
        <nav class="flex gap-6">
          <button
            v-for="tab in tabs"
            :key="tab.key"
            class="pb-3 text-sm font-medium transition-colors"
            :class="activeTab === tab.key
              ? 'text-indigo-600 border-b-2 border-indigo-600'
              : 'text-slate-500 hover:text-slate-700'"
            @click="activeTab = tab.key"
          >
            {{ tab.label }}
          </button>
        </nav>
      </div>

      <!-- Tab Content -->
      <AdminOverview v-if="activeTab === 'overview'" />
      <AdminUsers v-else-if="activeTab === 'users'" />
      <AdminLogs v-else-if="activeTab === 'logs'" />
    </template>

    <!-- Access Denied -->
    <div v-else class="card p-12 text-center">
      <svg class="w-12 h-12 text-slate-300 mx-auto mb-4" viewBox="0 0 20 20" fill="currentColor">
        <path fill-rule="evenodd" d="M10 1a4.5 4.5 0 00-4.5 4.5V9H5a2 2 0 00-2 2v6a2 2 0 002 2h10a2 2 0 002-2v-6a2 2 0 00-2-2h-.5V5.5A4.5 4.5 0 0010 1zm3 8V5.5a3 3 0 10-6 0V9h6z" />
      </svg>
      <h2 class="text-lg font-semibold text-slate-700">Access Denied</h2>
      <p class="text-sm text-slate-500 mt-1">Admin privileges required.</p>
    </div>
  </div>
</template>
