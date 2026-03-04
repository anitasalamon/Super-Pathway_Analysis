import { ref, computed } from 'vue'

export type ColorMode = 'default' | 'direction' | 'custom'

export function useColorSystem() {
  const mode = ref<ColorMode>('default')
  const customUpColor = ref('#e11d48')    // rose-600
  const customDownColor = ref('#6366f1')  // indigo-500
  const customNeutralColor = ref('#94a3b8') // slate-400

  const upColor = computed(() => {
    if (mode.value === 'custom') return customUpColor.value
    return '#e11d48'
  })

  const downColor = computed(() => {
    if (mode.value === 'custom') return customDownColor.value
    return '#6366f1'
  })

  const neutralColor = computed(() => {
    if (mode.value === 'custom') return customNeutralColor.value
    return '#94a3b8'
  })

  // For heatmap color scale: down (indigo) -> neutral (white) -> up (rose)
  const heatmapColorscale = computed(() => [
    [0, downColor.value],
    [0.5, '#ffffff'],
    [1, upColor.value],
  ])

  function setMode(newMode: ColorMode) {
    mode.value = newMode
  }

  return {
    mode,
    upColor,
    downColor,
    neutralColor,
    customUpColor,
    customDownColor,
    customNeutralColor,
    heatmapColorscale,
    setMode,
  }
}
