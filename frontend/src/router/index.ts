import { createRouter, createWebHistory } from 'vue-router'
import { useAuthStore } from '@/stores/auth'

const router = createRouter({
  history: createWebHistory(),
  routes: [
    {
      path: '/',
      name: 'home',
      component: () => import('@/views/HomePage.vue'),
    },
    {
      path: '/upload',
      name: 'upload',
      component: () => import('@/views/UploadPage.vue'),
      meta: { requiresAuth: true },
    },
    {
      path: '/analyses',
      name: 'analyses',
      component: () => import('@/views/AnalysesPage.vue'),
      meta: { requiresAuth: true },
    },
    {
      path: '/gene-expression',
      name: 'gene-expression',
      component: () => import('@/views/GeneExpressionPage.vue'),
      meta: { requiresAuth: true },
    },
    {
      path: '/overview',
      name: 'overview',
      component: () => import('@/views/OverviewPage.vue'),
      meta: { requiresAuth: true },
    },
    {
      path: '/pathway-change',
      name: 'pathway-change',
      component: () => import('@/views/PathwayChangePage.vue'),
      meta: { requiresAuth: true },
    },
    {
      path: '/cross-compare',
      name: 'cross-compare',
      component: () => import('@/views/CrossComparePage.vue'),
      meta: { requiresAuth: true },
    },
    {
      path: '/super-pathways',
      name: 'super-pathways',
      component: () => import('@/views/SuperPathwaysPage.vue'),
      meta: { requiresAuth: true },
    },
    {
      path: '/sub-pathways',
      name: 'sub-pathways',
      component: () => import('@/views/SubPathwaysPage.vue'),
      meta: { requiresAuth: true },
    },
    {
      path: '/lollipop',
      name: 'lollipop',
      component: () => import('@/views/LollipopPage.vue'),
      meta: { requiresAuth: true },
    },
    {
      path: '/download',
      name: 'download',
      component: () => import('@/views/DownloadPage.vue'),
      meta: { requiresAuth: true },
    },
    {
      path: '/profile',
      name: 'profile',
      component: () => import('@/views/ProfilePage.vue'),
      meta: { requiresAuth: true },
    },
    {
      path: '/docs',
      name: 'docs',
      component: () => import('@/views/DocsPage.vue'),
    },
    {
      path: '/login',
      name: 'login',
      component: () => import('@/views/LoginPage.vue'),
    },
    {
      path: '/admin',
      name: 'admin',
      component: () => import('@/views/AdminPage.vue'),
      meta: { requiresAuth: true, requiresAdmin: true },
    },
  ],
})

router.beforeEach((to) => {
  const auth = useAuthStore()

  if (to.meta.requiresAuth && !auth.isAuthenticated) {
    return { name: 'login', query: { redirect: to.fullPath } }
  }

  if (to.meta.requiresAdmin && !auth.isAdmin) {
    return { name: 'home' }
  }
})

export default router
