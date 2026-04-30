/**
 * Two-way bind a `ref<string>` to a single URL query parameter.
 *
 * - On mount, reads the param from `useRoute().query` and assigns it into the ref
 *   if it differs from the ref's current value (so the URL wins on first load).
 * - When the ref changes, pushes a `router.replace` so the URL reflects the new
 *   value without bloating browser history. Empty strings remove the param.
 *
 * Why a composable: every page that wants shareable state for groups, focus,
 * metric, etc. needs the same read-on-mount + write-on-change pattern. Inline
 * the watch and you end up with five copies of the same dance per page.
 *
 * Usage:
 *   const focusSp = ref<string>('')
 *   useQueryParam('focus', focusSp)
 *
 * Notes:
 * - Only string-valued query params are supported. For booleans / numbers,
 *   wrap in a computed setter outside this helper.
 * - Multiple calls in one component are fine — each one binds a different key.
 */
import { watch, type Ref } from 'vue'
import { useRoute, useRouter } from 'vue-router'

export function useQueryParam(name: string, target: Ref<string>): void {
  const route = useRoute()
  const router = useRouter()

  // Seed the ref from the URL on first call (the URL is the source of truth on
  // load — it's how shareable links work).
  const initial = route.query[name]
  if (typeof initial === 'string' && initial !== target.value) {
    target.value = initial
  }

  watch(target, (next) => {
    const current = route.query[name]
    if (current === next || (!current && !next)) return
    const query = { ...route.query }
    if (next) {
      query[name] = next
    } else {
      delete query[name]
    }
    void router.replace({ query })
  })
}
