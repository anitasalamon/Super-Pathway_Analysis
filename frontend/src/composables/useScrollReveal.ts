import { onMounted, onUnmounted, type Ref } from 'vue'

export function useScrollReveal(containerRef: Ref<HTMLElement | undefined>) {
  let observer: IntersectionObserver | null = null

  onMounted(() => {
    observer = new IntersectionObserver(
      (entries) => {
        for (const entry of entries) {
          if (entry.isIntersecting) {
            entry.target.classList.add('revealed')
            observer?.unobserve(entry.target)
          }
        }
      },
      { threshold: 0.15, rootMargin: '0px 0px -40px 0px' }
    )

    if (containerRef.value) {
      const targets = containerRef.value.querySelectorAll('.reveal, .reveal-left, .reveal-right')
      targets.forEach((el) => observer?.observe(el))
    }
  })

  onUnmounted(() => {
    observer?.disconnect()
  })
}
