import { defineStore } from 'pinia'
import { ref, computed } from 'vue'
import type { User } from '@/types'
import * as authApi from '@/api/auth'
import router from '@/router'

export const useAuthStore = defineStore('auth', () => {
  const user = ref<User | null>(null)
  const token = ref<string | null>(localStorage.getItem('sp_token'))
  const loading = ref(false)
  const error = ref<string | null>(null)

  const isAuthenticated = computed(() => !!user.value && !!token.value)
  const isAdmin = computed(() => user.value?.role === 'admin')

  function setSession(newToken: string, newUser: User) {
    token.value = newToken
    user.value = newUser
    localStorage.setItem('sp_token', newToken)
    error.value = null
  }

  function clearSession() {
    token.value = null
    user.value = null
    localStorage.removeItem('sp_token')
  }

  async function login(email: string, password: string) {
    loading.value = true
    error.value = null
    try {
      const res = await authApi.login(email, password)
      setSession(res.token, res.user)
    } catch (e: any) {
      const status = e.response?.status
      if (status === 429) {
        error.value = e.response?.data?.detail || 'Too many attempts. Try again later.'
      } else {
        error.value = 'Login failed. Please check your credentials and try again.'
      }
      throw e
    } finally {
      loading.value = false
    }
  }

  async function register(email: string, password: string) {
    loading.value = true
    error.value = null
    try {
      const res = await authApi.register(email, password)
      setSession(res.token, res.user)
    } catch (e: any) {
      error.value = e.response?.data?.detail || 'Registration failed'
      throw e
    } finally {
      loading.value = false
    }
  }

  async function logout() {
    try {
      await authApi.logout()
    } catch {
      // Logout even if API call fails
    }
    clearSession()
    router.push('/')
  }

  async function checkSession() {
    if (!token.value) return
    loading.value = true
    try {
      const userData = await authApi.validateSession()
      user.value = userData
    } catch {
      clearSession()
    } finally {
      loading.value = false
    }
  }

  // Listen for 401 events from axios interceptor
  window.addEventListener('auth:expired', () => {
    clearSession()
    router.push('/')
  })

  return {
    user,
    token,
    loading,
    error,
    isAuthenticated,
    isAdmin,
    login,
    register,
    logout,
    checkSession,
  }
})
