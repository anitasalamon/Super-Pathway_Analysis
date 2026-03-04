<script setup lang="ts">
import { ref } from 'vue'
import { useAuthStore } from '@/stores/auth'
import { useAdminStore } from '@/stores/admin'
import PasswordResetModal from './PasswordResetModal.vue'

const auth = useAuthStore()
const admin = useAdminStore()

const resetModalOpen = ref(false)
const resetTargetUser = ref<{ id: number; email: string } | null>(null)
const toastMessage = ref<string | null>(null)
const toastType = ref<'success' | 'error'>('success')

function showToast(message: string, type: 'success' | 'error' = 'success') {
  toastMessage.value = message
  toastType.value = type
  setTimeout(() => { toastMessage.value = null }, 3000)
}

async function handleToggleRole(userId: number, currentRole: string) {
  try {
    await admin.toggleRole(userId, currentRole === 'admin' ? 'user' : 'admin')
    showToast('Role updated successfully')
  } catch (e: any) {
    showToast(e.response?.data?.detail || 'Failed to update role', 'error')
  }
}

async function handleToggleActive(userId: number, isActive: boolean) {
  try {
    await admin.toggleActive(userId, !isActive)
    showToast(`User ${isActive ? 'deactivated' : 'activated'} successfully`)
  } catch (e: any) {
    showToast(e.response?.data?.detail || 'Failed to update status', 'error')
  }
}

function openResetModal(userId: number, email: string) {
  resetTargetUser.value = { id: userId, email }
  resetModalOpen.value = true
}

async function handlePasswordReset(newPassword: string) {
  if (!resetTargetUser.value) return
  try {
    await admin.resetPassword(resetTargetUser.value.id, newPassword)
    showToast(`Password reset for ${resetTargetUser.value.email}`)
    resetModalOpen.value = false
  } catch (e: any) {
    showToast(e.response?.data?.detail || 'Failed to reset password', 'error')
  }
}
</script>

<template>
  <div>
    <!-- Toast -->
    <Transition name="fade">
      <div
        v-if="toastMessage"
        class="fixed top-4 right-4 z-50 px-4 py-2 rounded-lg text-sm font-medium shadow-lg"
        :class="toastType === 'success' ? 'bg-emerald-500 text-white' : 'bg-rose-500 text-white'"
      >
        {{ toastMessage }}
      </div>
    </Transition>

    <div class="card p-6">
      <h2 class="text-lg font-semibold text-slate-900 mb-4">User Management</h2>
      <div class="overflow-x-auto">
        <table class="w-full text-sm">
          <thead>
            <tr class="border-b border-slate-200 text-left text-xs text-slate-500 uppercase tracking-wider">
              <th class="pb-2 pr-4">ID</th>
              <th class="pb-2 pr-4">Email</th>
              <th class="pb-2 pr-4">Display Name</th>
              <th class="pb-2 pr-4">Role</th>
              <th class="pb-2 pr-4">Active</th>
              <th class="pb-2 pr-4">Scans</th>
              <th class="pb-2 pr-4">Last Login</th>
              <th class="pb-2">Actions</th>
            </tr>
          </thead>
          <tbody>
            <tr v-for="user in admin.users" :key="user.id" class="border-b border-slate-100 hover:bg-slate-50">
              <td class="py-2 pr-4 text-slate-500">{{ user.id }}</td>
              <td class="py-2 pr-4 font-medium">{{ user.email }}</td>
              <td class="py-2 pr-4">{{ user.display_name || '-' }}</td>
              <td class="py-2 pr-4">
                <span
                  class="inline-block px-2 py-0.5 text-xs font-medium rounded-full"
                  :class="user.role === 'admin' ? 'bg-indigo-100 text-indigo-700' : 'bg-slate-100 text-slate-600'"
                >
                  {{ user.role }}
                </span>
              </td>
              <td class="py-2 pr-4">
                <span
                  class="inline-block w-2 h-2 rounded-full"
                  :class="user.is_active ? 'bg-emerald-500' : 'bg-slate-300'"
                />
              </td>
              <td class="py-2 pr-4">{{ user.scan_count }}</td>
              <td class="py-2 pr-4 text-slate-500">
                {{ user.last_login ? new Date(user.last_login).toLocaleDateString() : 'Never' }}
              </td>
              <td class="py-2">
                <div class="flex gap-2">
                  <button
                    class="btn btn-sm btn-ghost text-xs"
                    @click="handleToggleRole(user.id, user.role)"
                  >
                    {{ user.role === 'admin' ? 'Demote' : 'Promote' }}
                  </button>
                  <button
                    class="btn btn-sm btn-ghost text-xs"
                    :class="user.is_active ? 'text-rose-600' : 'text-emerald-600'"
                    @click="handleToggleActive(user.id, user.is_active)"
                  >
                    {{ user.is_active ? 'Deactivate' : 'Activate' }}
                  </button>
                  <button
                    class="btn btn-sm btn-ghost text-xs text-amber-600"
                    :disabled="user.id === auth.user?.id"
                    @click="openResetModal(user.id, user.email)"
                  >
                    Reset Password
                  </button>
                </div>
              </td>
            </tr>
          </tbody>
        </table>
      </div>
    </div>

    <PasswordResetModal
      v-if="resetModalOpen"
      :user-email="resetTargetUser?.email ?? ''"
      @confirm="handlePasswordReset"
      @cancel="resetModalOpen = false"
    />
  </div>
</template>

<style scoped>
.fade-enter-active, .fade-leave-active { transition: opacity 0.3s; }
.fade-enter-from, .fade-leave-to { opacity: 0; }
</style>
