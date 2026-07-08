<script setup lang="ts">
/**
 * My Analyses — server-backed history of every analysis the user has run.
 *
 * Why this page exists: the Pinia analysis store is in-memory only, so a
 * browser refresh used to wipe access to completed jobs even though the data
 * lives in the database. This page lists them by querying GET /analysis/me on
 * mount, and each row's "Open" button lazily hydrates that job into the
 * store before navigating to the analysis pages.
 */
import { ref, computed, onMounted, nextTick } from 'vue'
import { useRouter } from 'vue-router'
import { useAnalysisStore } from '@/stores/analysis'
import { renameAnalysis, deleteAnalysis } from '@/api/analysis'
import type { AnalysisListItem } from '@/types'

const store = useAnalysisStore()
const router = useRouter()

const search = ref('')
const opening = ref<number | null>(null)
const loadingAll = ref(false)

// Inline rename
const editingId = ref<number | null>(null)
const editLabel = ref('')
const renameInput = ref<HTMLInputElement>()

function displayName(job: AnalysisListItem): string {
  return job.label || job.group_name
}

async function startRename(job: AnalysisListItem) {
  editingId.value = job.id
  editLabel.value = job.label || ''
  await nextTick()
  renameInput.value?.focus()
  renameInput.value?.select()
}

async function commitRename() {
  const id = editingId.value
  if (id == null) return
  const label = editLabel.value.trim()
  editingId.value = null
  try {
    const updated = await renameAnalysis(id, label || null)
    store.applyJobLabel(id, updated.label)
  } catch { /* leave the old label on failure */ }
}

function cancelRename() {
  editingId.value = null
}

// Delete
const deletingId = ref<number | null>(null)
const confirmDeleteId = ref<number | null>(null)

async function doDelete(job: AnalysisListItem) {
  deletingId.value = job.id
  try {
    await deleteAnalysis(job.id)
    store.removeAvailableJob(job.id)
  } finally {
    deletingId.value = null
    confirmDeleteId.value = null
  }
}

onMounted(() => {
  // Boot already calls this in App.vue, but force a refresh in case the user
  // navigated here after running new analyses in the same session.
  void store.hydrateFromBackend()
})

const filtered = computed<AnalysisListItem[]>(() => {
  const q = search.value.trim().toLowerCase()
  if (!q) return store.availableJobs
  return store.availableJobs.filter(j =>
    j.filename.toLowerCase().includes(q)
    || j.group_name.toLowerCase().includes(q)
    || (j.label ?? '').toLowerCase().includes(q)
    || j.species.toLowerCase().includes(q),
  )
})

const completedCount = computed(() => store.availableJobs.filter(j => j.status === 'complete').length)
const loadedCount = computed(() => store.loadedJobIds.size)

function statusBadge(s: AnalysisListItem['status']) {
  if (s === 'complete') return 'bg-emerald-100 text-emerald-700'
  if (s === 'running') return 'bg-blue-100 text-blue-700'
  if (s === 'pending') return 'bg-slate-100 text-slate-600'
  return 'bg-rose-100 text-rose-700'
}

function fmtDate(iso: string | null): string {
  if (!iso) return '—'
  const d = new Date(iso)
  return d.toLocaleString(undefined, { dateStyle: 'medium', timeStyle: 'short' })
}

async function openInExplorer(job: AnalysisListItem) {
  if (job.status !== 'complete') return
  opening.value = job.id
  try {
    const groupName = await store.loadJobIntoStore(job.id)
    if (groupName) {
      store.selectedGroup = groupName
      router.push({ name: 'pathway-change', query: { group: groupName } })
    }
  } finally {
    opening.value = null
  }
}

async function loadAll() {
  loadingAll.value = true
  try {
    await store.loadAllCompletedIntoStore()
  } finally {
    loadingAll.value = false
  }
}
</script>

<template>
  <div class="max-w-7xl mx-auto px-6 py-8">
    <div class="flex items-start justify-between gap-4 mb-1">
      <div>
        <h1 class="text-2xl font-bold text-slate-900">My Analyses</h1>
        <p class="text-sm text-slate-500">
          Every analysis you've run. Click <span class="font-medium">Open</span> to load one back into the explorer.
        </p>
      </div>
      <router-link
        to="/upload"
        class="inline-flex items-center gap-1.5 px-4 py-2 bg-blue-600 text-white text-sm rounded-lg hover:bg-blue-500 transition-colors flex-shrink-0"
      >
        + New Analysis
      </router-link>
    </div>

    <!-- Stats strip -->
    <div class="flex flex-wrap items-center gap-4 mt-4 mb-4 text-xs text-slate-600">
      <div><span class="font-bold text-slate-900">{{ store.availableJobs.length }}</span> total</div>
      <div class="w-px h-4 bg-slate-200" />
      <div><span class="font-bold text-emerald-600">{{ completedCount }}</span> complete</div>
      <div class="w-px h-4 bg-slate-200" />
      <div><span class="font-bold text-blue-600">{{ loadedCount }}</span> loaded into explorer</div>
      <div class="flex-1" />
      <button
        v-if="completedCount > loadedCount"
        class="btn btn-sm btn-ghost text-xs"
        :disabled="loadingAll"
        @click="loadAll"
      >
        {{ loadingAll ? 'Loading…' : `Load all ${completedCount - loadedCount} into explorer` }}
      </button>
    </div>

    <!-- Search -->
    <div class="relative mb-4">
      <svg class="absolute left-3 top-1/2 -translate-y-1/2 w-4 h-4 text-slate-400" fill="none" viewBox="0 0 24 24" stroke="currentColor" stroke-width="1.5">
        <path stroke-linecap="round" stroke-linejoin="round" d="M21 21l-5.197-5.197m0 0A7.5 7.5 0 105.196 5.196a7.5 7.5 0 0010.607 10.607z" />
      </svg>
      <input
        v-model="search"
        type="text"
        class="input pl-9 w-full text-sm"
        placeholder="Search by filename, group, or species…"
      />
    </div>

    <!-- Loading state -->
    <div v-if="store.hydrating && !store.availableJobs.length" class="card p-8 text-center text-sm text-slate-500">
      Loading your analyses…
    </div>

    <!-- Error -->
    <div v-else-if="store.hydrateError" class="card p-4 border-rose-200 bg-rose-50 text-sm text-rose-700">
      {{ store.hydrateError }}
    </div>

    <!-- Empty -->
    <div v-else-if="!store.availableJobs.length" class="card p-12 text-center">
      <p class="text-slate-700 font-medium mb-1">No analyses yet</p>
      <p class="text-sm text-slate-500 mb-4">Upload a DE-results file to get started.</p>
      <router-link to="/upload" class="inline-flex items-center gap-1.5 px-4 py-2 bg-blue-600 text-white text-sm rounded-lg hover:bg-blue-500 transition-colors">
        Upload & Analyze
      </router-link>
    </div>

    <!-- Table -->
    <div v-else class="card overflow-hidden">
      <div class="overflow-x-auto">
        <table class="w-full text-xs">
          <thead class="bg-slate-50">
            <tr class="text-left text-slate-500 border-b border-slate-200">
              <th class="px-3 py-2.5 font-medium">Group</th>
              <th class="px-3 py-2.5 font-medium">Filename</th>
              <th class="px-3 py-2.5 font-medium">Species</th>
              <th class="px-3 py-2.5 font-medium">Reactome</th>
              <th class="px-3 py-2.5 font-medium text-right">padj &lt;</th>
              <th class="px-3 py-2.5 font-medium text-right">QC pw</th>
              <th class="px-3 py-2.5 font-medium text-right">Stage 2</th>
              <th class="px-3 py-2.5 font-medium">Status</th>
              <th class="px-3 py-2.5 font-medium">Created</th>
              <th class="px-3 py-2.5 font-medium text-right">Action</th>
            </tr>
          </thead>
          <tbody>
            <tr
              v-for="job in filtered"
              :key="job.id"
              class="border-b border-slate-100 hover:bg-slate-50/50"
            >
              <td class="px-3 py-2 font-medium text-slate-800 max-w-[220px]">
                <div v-if="editingId === job.id" class="flex items-center gap-1">
                  <input
                    ref="renameInput"
                    v-model="editLabel"
                    type="text"
                    class="input py-0.5 text-xs w-40"
                    :placeholder="job.group_name"
                    @keyup.enter="commitRename"
                    @keyup.esc="cancelRename"
                    @blur="commitRename"
                  />
                </div>
                <span v-else class="inline-flex items-center gap-1.5 group/name">
                  <span
                    v-if="store.loadedJobIds.has(job.id)"
                    class="w-1.5 h-1.5 rounded-full bg-emerald-500 flex-shrink-0"
                    title="Loaded into explorer"
                  />
                  <span class="truncate" :title="displayName(job)">{{ displayName(job) }}</span>
                  <button
                    class="opacity-0 group-hover/name:opacity-100 text-slate-400 hover:text-slate-600 flex-shrink-0"
                    title="Rename"
                    @click="startRename(job)"
                  >
                    <svg class="w-3 h-3" fill="none" viewBox="0 0 24 24" stroke="currentColor" stroke-width="2">
                      <path stroke-linecap="round" stroke-linejoin="round" d="M16.862 4.487l1.687-1.688a1.875 1.875 0 112.652 2.652L10.582 16.07a4.5 4.5 0 01-1.897 1.13L6 18l.8-2.685a4.5 4.5 0 011.13-1.897l8.932-8.931z" />
                    </svg>
                  </button>
                </span>
              </td>
              <td class="px-3 py-2 text-slate-500 max-w-[220px] truncate" :title="job.filename">{{ job.filename }}</td>
              <td class="px-3 py-2 text-slate-600">{{ job.species }}</td>
              <td class="px-3 py-2 font-mono text-slate-500">{{ job.reactome_ver }}</td>
              <td class="px-3 py-2 font-mono text-right text-slate-500">{{ job.padj_thresh }}</td>
              <td class="px-3 py-2 font-mono text-right text-slate-700">{{ job.n_pathways_quality_gate ?? '—' }}</td>
              <td class="px-3 py-2 font-mono text-right text-slate-700">{{ job.n_pathways_stage2 ?? '—' }}</td>
              <td class="px-3 py-2">
                <span class="inline-block text-[10px] px-1.5 py-0.5 rounded font-medium" :class="statusBadge(job.status)">
                  {{ job.status }}
                </span>
              </td>
              <td class="px-3 py-2 text-slate-500 whitespace-nowrap">{{ fmtDate(job.created_at) }}</td>
              <td class="px-3 py-2 text-right whitespace-nowrap">
                <button
                  class="btn btn-sm btn-ghost text-xs"
                  :disabled="job.status !== 'complete' || opening === job.id"
                  @click="openInExplorer(job)"
                >
                  {{ opening === job.id ? 'Opening…' : (store.loadedJobIds.has(job.id) ? 'Re-open' : 'Open') }}
                </button>
                <template v-if="confirmDeleteId === job.id">
                  <button class="btn btn-sm text-xs text-rose-600 hover:bg-rose-50" :disabled="deletingId === job.id" @click="doDelete(job)">
                    {{ deletingId === job.id ? 'Deleting…' : 'Confirm' }}
                  </button>
                  <button class="btn btn-sm btn-ghost text-xs" @click="confirmDeleteId = null">Cancel</button>
                </template>
                <button
                  v-else
                  class="btn btn-sm btn-ghost text-xs text-slate-400 hover:text-rose-600"
                  title="Delete analysis"
                  @click="confirmDeleteId = job.id"
                >
                  <svg class="w-3.5 h-3.5" fill="none" viewBox="0 0 24 24" stroke="currentColor" stroke-width="1.8">
                    <path stroke-linecap="round" stroke-linejoin="round" d="M14.74 9l-.346 9m-4.788 0L9.26 9m9.968-3.21c.342.052.682.107 1.022.166m-1.022-.165L18.16 19.673a2.25 2.25 0 01-2.244 2.077H8.084a2.25 2.25 0 01-2.244-2.077L4.772 5.79m14.456 0a48.108 48.108 0 00-3.478-.397m-12 .562c.34-.059.68-.114 1.022-.165m0 0a48.11 48.11 0 013.478-.397m7.5 0v-.916c0-1.18-.91-2.164-2.09-2.201a51.964 51.964 0 00-3.32 0c-1.18.037-2.09 1.022-2.09 2.201v.916m7.5 0a48.667 48.667 0 00-7.5 0" />
                  </svg>
                </button>
              </td>
            </tr>
          </tbody>
        </table>
      </div>
    </div>

    <p v-if="filtered.length && filtered.length !== store.availableJobs.length" class="text-[11px] text-slate-400 mt-2 px-1">
      Showing {{ filtered.length }} of {{ store.availableJobs.length }} analyses (filtered by search).
    </p>
  </div>
</template>
