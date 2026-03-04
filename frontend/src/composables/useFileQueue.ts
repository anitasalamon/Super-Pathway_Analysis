import { computed } from 'vue'
import { useAnalysisStore } from '@/stores/analysis'

export function useFileQueue() {
  const store = useAnalysisStore()

  const pendingFiles = computed(() => store.queue.filter(f => f.status === 'pending'))
  const runningFiles = computed(() => store.queue.filter(f => f.status === 'running' || f.status === 'uploading'))
  const completeFiles = computed(() => store.queue.filter(f => f.status === 'complete'))
  const errorFiles = computed(() => store.queue.filter(f => f.status === 'error'))

  const isRunning = computed(() => runningFiles.value.length > 0)
  const allComplete = computed(() =>
    store.queue.length > 0 && store.queue.every(f => f.status === 'complete')
  )

  return {
    pendingFiles,
    runningFiles,
    completeFiles,
    errorFiles,
    isRunning,
    allComplete,
  }
}
