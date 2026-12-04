import { useEffect, useRef, useState } from 'react'
import { interpolate } from 'remotion/no-react'

const catArtwork = import.meta.env.BASE_URL + 'landing.svg'
const artworkWidth = 263
const artworkHeight = 277

type Point = { x: number; y: number }
type Pose = {
  cat: Point
  yarn: Point
  scale: number
  direction: number
  phase: number
  stride: number
}

function clamp(value: number, min: number, max: number) {
  return Math.max(min, Math.min(value, max))
}

export function CatWalk() {
  const art = useRef<SVGSVGElement>(null)
  const [pose, setPose] = useState<Pose | null>(null)

  useEffect(() => {
    const parent = art.current?.parentElement
    if (!parent) return
    const hero = parent
    const preference = window.matchMedia('(prefers-reduced-motion: reduce)')
    let width = 0
    let height = 0
    let current: Pose
    let rest: Pose
    let pointer: Point | null = null
    let frame = 0
    let lastTime = 0

    function reset() {
      cancelAnimationFrame(frame)
      frame = 0
      pointer = null
      width = hero.clientWidth
      height = hero.clientHeight
      if (!width || !height) return

      const scale = Math.min(.65, width / 910)
      const yarn = { x: width - Math.max(24, width * .045), y: height * .62 }
      const cat = { x: yarn.x - artworkWidth * scale * .68, y: height * .56 }
      rest = { cat, yarn, scale, direction: 1, phase: 0, stride: 0 }
      current = rest
      setPose(rest)
    }

    function animate(time: number) {
      frame = 0
      const elapsed = clamp(time - lastTime, 1, 32)
      lastTime = time
      const { cat, scale } = current
      const target = pointer ?? rest.cat
      const dx = target.x - cat.x
      const dy = target.y - cat.y
      const distance = Math.hypot(dx, dy)
      const reach = pointer ? artworkWidth * scale * .55 + 8 : 0
      const travel = Math.min(Math.max(0, distance - reach), elapsed * .26)
      const halfWidth = artworkWidth * scale / 2
      const halfHeight = artworkHeight * scale / 2
      const next = travel > 0 ? {
        x: clamp(cat.x + dx / distance * travel, halfWidth, width - halfWidth),
        y: clamp(cat.y + dy / distance * travel, halfHeight, height - halfHeight),
      } : cat
      const moved = Math.hypot(next.x - cat.x, next.y - cat.y)
      const direction = !pointer && distance < 3 ? 1 : Math.abs(dx) > 8 ? Math.sign(dx) : current.direction
      current = {
        cat: next,
        yarn: pointer ?? rest.yarn,
        scale,
        direction,
        phase: current.phase + moved * .17,
        stride: interpolate(moved, [0, 3], [0, 1], { extrapolateRight: 'clamp' }),
      }
      setPose(current)
      if (moved > .1) frame = requestAnimationFrame(animate)
    }

    function wake() {
      if (frame) return
      lastTime = performance.now()
      frame = requestAnimationFrame(animate)
    }

    function follow(event: PointerEvent) {
      if (!rest || preference.matches || event.pointerType === 'touch') return
      const rect = hero.getBoundingClientRect()
      const inset = 29 * current.scale
      pointer = {
        x: clamp(event.clientX - rect.left, inset, width - inset),
        y: clamp(event.clientY - rect.top, inset, height - inset),
      }
      wake()
    }

    function leave() {
      if (!pointer) return
      pointer = null
      wake()
    }

    const observer = new ResizeObserver(reset)
    observer.observe(hero)
    reset()
    hero.addEventListener('pointermove', follow)
    hero.addEventListener('pointerleave', leave)
    preference.addEventListener('change', reset)
    return () => {
      cancelAnimationFrame(frame)
      observer.disconnect()
      hero.removeEventListener('pointermove', follow)
      hero.removeEventListener('pointerleave', leave)
      preference.removeEventListener('change', reset)
    }
  }, [])

  const step = pose ? Math.sin(pose.phase) : 0
  return (
    <svg ref={art} className="cat-walk" aria-hidden="true">
      {pose && (
        <>
          <ellipse cx={pose.cat.x} cy={pose.cat.y + 61 * pose.scale}
            rx={75 * pose.scale} ry={8 * pose.scale} fill="#354d32" opacity=".12" />
          <g data-cat-position transform={`translate(${pose.cat.x} ${pose.cat.y + Math.cos(pose.phase * 2) * 3 * pose.stride}) scale(${pose.scale * pose.direction} ${pose.scale}) translate(-131.5 -138.5)`}>
            <use href={`${catArtwork}#cat-tail`} transform={`rotate(${pose.stride * (15 + step * 8)} 32 121)`} />
            <use href={`${catArtwork}#cat-body`} />
            <use href={`${catArtwork}#cat-front-paw`} transform={`translate(${step * 14 * pose.stride} ${-Math.max(0, step) * 12 * pose.stride})`} />
            <use href={`${catArtwork}#cat-back-paw`} transform={`translate(${-step * 13 * pose.stride} ${-Math.max(0, -step) * 12 * pose.stride})`} />
            <use href={`${catArtwork}#cat-head`} />
          </g>

          <g data-yarn-position transform={`translate(${pose.yarn.x} ${pose.yarn.y}) scale(${pose.scale * 1.35})`}>
            <path d="M 12 15 C 20 24 26 19 22 16 C 17 13 16 29 30 26"
              fill="none" stroke="#a93143" strokeWidth="2.4" strokeLinecap="round" />
            <g transform={`rotate(${pose.yarn.x * .8 % 360})`}>
              <circle r="21" fill="#d24b58" />
              <path d="M -17 -8 C -13 2 -2 13 14 15 M -12 -15 C -10 -2 1 7 19 9 M -4 -19 C -1 -8 8 0 19 2"
                fill="none" stroke="#a93143" strokeWidth="2.1" strokeLinecap="round" />
              <path d="M -17 6 C -9 -8 2 -15 12 -15 M -11 14 C -4 3 10 -6 18 -6 M -3 18 C 3 11 11 6 19 4"
                fill="none" stroke="#f08088" strokeWidth="1.9" strokeLinecap="round" />
            </g>
          </g>
        </>
      )}
    </svg>
  )
}
