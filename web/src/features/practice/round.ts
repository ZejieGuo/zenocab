import { speeds, type Speed } from '../decks/deck.ts'
import type { Match } from './memory.ts'

type Side = 'source' | 'target'
export type Bubble = { index: number; side: Side }
type Pair = { index: number; expires: number; targetVisible: boolean; revealedAt?: number }
export type Round = {
  active: Pair[]
  pending: number[]
  matched: number
  mistakes: number
  selected: Bubble | null
  feedback: { bubbles: Bubble[]; until: number } | null
  nextSpawn: number
  sourceGroups: string[]
  practiced: number[]
  misses: number[]
  lastMatch: Match | null
}

const sourcePair = (index: number, expires: number): Pair => ({ index, expires, targetVisible: false })

function nextSourceIndex(pending: number[], active: Pair[], groups: string[]) {
  return pending.findIndex(index => groups[index] === undefined
    || active.every(pair => groups[pair.index] !== groups[index]))
}

export function startRound(order: number[], speed: Speed, now: number, practiced: number[] = [], sourceGroups: string[] = []): Round {
  const { interval, lifetime } = speeds[speed]
  const active: Pair[] = []
  const pending = [...order]
  while (active.length < 3) {
    const next = nextSourceIndex(pending, active, sourceGroups)
    if (next === -1) break
    const [index] = pending.splice(next, 1)
    active.push(sourcePair(index, now + lifetime))
  }
  return {
    active,
    pending,
    matched: 0,
    mistakes: 0,
    selected: null,
    feedback: null,
    nextSpawn: now + interval,
    sourceGroups,
    practiced,
    misses: [],
    lastMatch: null,
  }
}

export function startGuidedRound(now: number): Round {
  const round = startRound([0], 'easy', now)
  return {
    ...round,
    nextSpawn: Infinity,
    active: round.active.map(pair => ({ ...pair, expires: Infinity, targetVisible: true, revealedAt: now })),
  }
}

export function nextRoundEvent(round: Round) {
  const expires = Math.min(...round.active.map(pair => pair.expires))
  const canSpawn = round.active.length < 4 && nextSourceIndex(round.pending, round.active, round.sourceGroups) !== -1
  const hasHiddenTarget = round.active.some(pair => !pair.targetVisible)
  return Math.min(expires, canSpawn || hasHiddenTarget ? round.nextSpawn : Infinity, round.feedback?.until ?? Infinity)
}

export function advanceRound(round: Round, speed: Speed, now: number): Round {
  const { interval, lifetime } = speeds[speed]
  const expired = round.active.filter(pair => pair.expires <= now)
  const active = round.active.filter(pair => pair.expires > now)
  const pending = [...round.pending, ...expired.map(pair => pair.index)]
  const selected = active.some(pair => pair.index === round.selected?.index) ? round.selected : null
  let nextSpawn = round.nextSpawn

  if (!active.length && pending.length) {
    active.push(sourcePair(pending.shift()!, now + lifetime))
    nextSpawn = now + interval
  } else if (now >= nextSpawn) {
    const hiddenTarget = active.findIndex(pair => !pair.targetVisible)
    if (hiddenTarget !== -1) {
      const pair = active[hiddenTarget]
      const matchTime = lifetime * (round.practiced.includes(pair.index) ? 0.5 : 1)
      active[hiddenTarget] = {
        ...pair,
        expires: now + matchTime,
        targetVisible: true,
        revealedAt: now,
      }
      nextSpawn = now + interval
    } else if (active.length < 4) {
      const next = nextSourceIndex(pending, active, round.sourceGroups)
      if (next !== -1) {
        const [index] = pending.splice(next, 1)
        active.push(sourcePair(index, now + lifetime))
        nextSpawn = now + interval
      }
    }
  }

  return { ...round, active, pending, selected, nextSpawn, feedback: round.feedback && round.feedback.until > now ? round.feedback : null }
}

export function sameBubble(first: Bubble | null, second: Bubble) {
  return first?.index === second.index && first.side === second.side
}

export function chooseBubble(
  round: Round,
  bubble: Bubble,
  speed: Speed,
  now: number,
  equivalentClues: (first: number, second: number) => boolean = () => false,
): Round {
  const current = advanceRound(round, speed, now)
  const wasVisible = round.active.some(pair => pair.index === bubble.index && pair.expires > now
    && (bubble.side === 'source' || pair.targetVisible))
  if (!wasVisible) return current
  const first = current.selected
  if (sameBubble(first, bubble)) return { ...current, selected: null }
  if (!first || first.side === bubble.side) return { ...current, selected: bubble, feedback: null }

  const source = first.side === 'source' ? first : bubble
  const target = first.side === 'target' ? first : bubble
  if (source.index !== target.index && !equivalentClues(source.index, target.index)) {
    return {
      ...current, selected: null, mistakes: current.mistakes + 1,
      misses: [...current.misses, source.index],
      feedback: { bubbles: [first, bubble], until: now + 650 },
    }
  }

  const clue = current.active.find(pair => pair.index === target.index)
  return advanceRound({
    ...current,
    active: current.active.filter(pair => pair.index !== source.index),
    selected: null,
    matched: current.matched + 1,
    feedback: null,
    lastMatch: { index: source.index, latency: now - (clue?.revealedAt ?? now), missed: current.misses.includes(source.index) },
  }, speed, now)
}
