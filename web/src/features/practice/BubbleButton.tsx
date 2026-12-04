import { useEffect, useRef, type ComponentProps } from 'react'

type Props = ComponentProps<'button'> & { velocity: number }

function bounce(position: number, velocity: number, limit: number, seconds: number) {
  const next = position + velocity * seconds
  if (next > limit) return [limit, -Math.abs(velocity)]
  if (next < -limit) return [-limit, Math.abs(velocity)]
  return [next, velocity]
}

export function BubbleButton({ velocity, children, ...props }: Props) {
  const button = useRef<HTMLButtonElement>(null)

  useEffect(() => {
    const element = button.current
    const lane = element?.parentElement
    if (!element || !lane || velocity === 0 || !window.matchMedia) return
    const preference = window.matchMedia('(prefers-reduced-motion: reduce)')
    let frame = 0
    let previous = 0
    let x = 0
    let y = 0
    let driftX = velocity * (props.lang === 'de' ? -1 : 1)
    let driftY = velocity / 2

    const step = (time: number) => {
      const seconds = Math.min((time - (previous || time)) / 1000, 0.05)
      previous = time
      const pinned = element.matches(':hover, :focus') || element.getAttribute('aria-pressed') === 'true'
      if (!pinned) {
        const xLimit = Math.max(0, Math.min(11, (lane.clientWidth - element.offsetWidth) / 2))
        ;[x, driftX] = bounce(x, driftX, xLimit, seconds)
        ;[y, driftY] = bounce(y, driftY, 4, seconds)
        element.style.transform = `translate(${x}px, ${y}px)`
      }
      frame = window.requestAnimationFrame(step)
    }

    function updateMotion() {
      window.cancelAnimationFrame(frame)
      if (preference.matches) {
        element!.style.removeProperty('transform')
      } else {
        frame = window.requestAnimationFrame(step)
      }
    }

    updateMotion()
    preference.addEventListener('change', updateMotion)
    return () => {
      window.cancelAnimationFrame(frame)
      preference.removeEventListener('change', updateMotion)
      element.style.removeProperty('transform')
    }
  }, [velocity, props.lang])

  return <div className="bubble-lane"><button type="button" ref={button} {...props}>{children}</button></div>
}
