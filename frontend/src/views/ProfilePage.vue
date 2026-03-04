<script setup lang="ts">
import { ref, onMounted } from 'vue'
import { useAuthStore } from '@/stores/auth'
import * as usersApi from '@/api/users'
import * as scansApi from '@/api/scans'
import type { Scan } from '@/types'

const auth = useAuthStore()
const displayName = ref(auth.user?.display_name || '')
const currentPassword = ref('')
const newPassword = ref('')
const confirmPassword = ref('')
const profileMsg = ref<string | null>(null)
const passwordMsg = ref<string | null>(null)
const profileErr = ref<string | null>(null)
const passwordErr = ref<string | null>(null)
const scans = ref<Scan[]>([])
const loadingScans = ref(false)

onMounted(async () => {
  loadingScans.value = true
  try {
    scans.value = await scansApi.getMyScans()
  } catch { /* ignore */ }
  loadingScans.value = false
})

async function updateProfile() {
  profileMsg.value = null
  profileErr.value = null
  try {
    const user = await usersApi.updateProfile(displayName.value)
    if (auth.user) auth.user.display_name = user.display_name
    profileMsg.value = 'Profile updated'
  } catch (e: any) {
    profileErr.value = e.response?.data?.detail || 'Failed to update profile'
  }
}

async function changePassword() {
  passwordMsg.value = null
  passwordErr.value = null
  if (newPassword.value !== confirmPassword.value) {
    passwordErr.value = 'Passwords do not match'
    return
  }
  try {
    await usersApi.changePassword(currentPassword.value, newPassword.value)
    passwordMsg.value = 'Password updated'
    currentPassword.value = ''
    newPassword.value = ''
    confirmPassword.value = ''
  } catch (e: any) {
    passwordErr.value = e.response?.data?.detail || 'Failed to change password'
  }
}
</script>

<template>
  <div class="max-w-3xl mx-auto px-6 py-8">
    <h1 class="text-2xl font-bold text-slate-900 mb-6">Profile</h1>

    <!-- Account info -->
    <div class="card p-6 mb-6">
      <div class="flex items-center gap-4 mb-6">
        <div class="w-16 h-16 rounded-full bg-indigo-500 flex items-center justify-center text-2xl font-bold text-white uppercase">
          {{ auth.user?.email?.charAt(0) || '?' }}
        </div>
        <div>
          <p class="text-lg font-semibold text-slate-900">{{ auth.user?.display_name || auth.user?.email }}</p>
          <p class="text-sm text-slate-500">{{ auth.user?.email }}</p>
          <span
            class="inline-block mt-1 px-2 py-0.5 text-xs font-medium rounded-full"
            :class="auth.isAdmin ? 'bg-indigo-100 text-indigo-700' : 'bg-slate-100 text-slate-600'"
          >
            {{ auth.user?.role }}
          </span>
        </div>
      </div>

      <!-- Display Name -->
      <form @submit.prevent="updateProfile" class="space-y-3">
        <div>
          <label class="label">Display Name</label>
          <div class="flex gap-2">
            <input v-model="displayName" class="input" placeholder="Enter display name" />
            <button type="submit" class="btn btn-primary">Save</button>
          </div>
        </div>
        <p v-if="profileMsg" class="text-sm text-emerald-600">{{ profileMsg }}</p>
        <p v-if="profileErr" class="text-sm text-rose-600">{{ profileErr }}</p>
      </form>
    </div>

    <!-- Change Password -->
    <div class="card p-6 mb-6">
      <h2 class="text-lg font-semibold text-slate-900 mb-4">Change Password</h2>
      <form @submit.prevent="changePassword" class="space-y-3">
        <div>
          <label class="label">Current Password</label>
          <input v-model="currentPassword" type="password" class="input" required />
        </div>
        <div>
          <label class="label">New Password</label>
          <input v-model="newPassword" type="password" class="input" required minlength="8" />
        </div>
        <div>
          <label class="label">Confirm New Password</label>
          <input v-model="confirmPassword" type="password" class="input" required />
        </div>
        <p v-if="passwordMsg" class="text-sm text-emerald-600">{{ passwordMsg }}</p>
        <p v-if="passwordErr" class="text-sm text-rose-600">{{ passwordErr }}</p>
        <button type="submit" class="btn btn-primary">Update Password</button>
      </form>
    </div>

    <!-- Scan History -->
    <div class="card p-6">
      <h2 class="text-lg font-semibold text-slate-900 mb-4">
        Scan History
        <span class="text-sm font-normal text-slate-500">({{ scans.length }} total)</span>
      </h2>

      <div v-if="loadingScans" class="py-8 text-center text-sm text-slate-500">Loading...</div>
      <div v-else-if="scans.length === 0" class="py-8 text-center text-sm text-slate-500">No scans yet</div>
      <div v-else class="overflow-x-auto">
        <table class="w-full text-sm">
          <thead>
            <tr class="border-b border-slate-200 text-left text-xs text-slate-500 uppercase tracking-wider">
              <th class="pb-2 pr-4">File</th>
              <th class="pb-2 pr-4">Species</th>
              <th class="pb-2 pr-4">Version</th>
              <th class="pb-2 pr-4">Status</th>
              <th class="pb-2 pr-4">Pathways</th>
              <th class="pb-2">Date</th>
            </tr>
          </thead>
          <tbody>
            <tr v-for="scan in scans" :key="scan.id" class="border-b border-slate-100 hover:bg-slate-50">
              <td class="py-2 pr-4 font-medium truncate max-w-[200px]">{{ scan.filename }}</td>
              <td class="py-2 pr-4">{{ scan.species || '-' }}</td>
              <td class="py-2 pr-4">{{ scan.reactome_ver || '-' }}</td>
              <td class="py-2 pr-4">
                <span
                  class="inline-block px-2 py-0.5 text-xs font-medium rounded-full"
                  :class="{
                    'bg-emerald-100 text-emerald-700': scan.status === 'complete',
                    'bg-rose-100 text-rose-700': scan.status === 'error',
                    'bg-blue-100 text-blue-700': scan.status === 'running',
                  }"
                >
                  {{ scan.status }}
                </span>
              </td>
              <td class="py-2 pr-4">{{ scan.pathway_count ?? '-' }}</td>
              <td class="py-2 text-slate-500">{{ new Date(scan.created_at).toLocaleDateString() }}</td>
            </tr>
          </tbody>
        </table>
      </div>
    </div>
  </div>
</template>
