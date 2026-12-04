import { dateChrono, defineScheduler, Rating } from 'ts-fsrs'
import { FSRS7Model, FSRS7_DEFAULT_WEIGHTS } from 'ts-fsrs/models/fsrs-7'
import { pairKey, type Card } from '../decks/deck.ts'

const storageKey = 'zenocab.practice.fsrs7.v1'
const scheduler = defineScheduler({ model: FSRS7Model, chrono: dateChrono })
  .create({ config: { weights: FSRS7_DEFAULT_WEIGHTS } })

type ModelCard = ReturnType<typeof scheduler.newCard>
type Memory = Omit<ModelCard, 'dueAt' | 'lastReviewAt'> & { dueAt: string; lastReviewAt: string | null }
export type Match = { index: number; latency: number; missed: boolean }

function readMemory(store: Pick<Storage, 'getItem'>): Record<string, Memory> {
  const entries: unknown = JSON.parse(store.getItem(storageKey) ?? '{}')
  if (!entries || typeof entries !== 'object' || Array.isArray(entries)) throw new Error('Invalid practice history.')
  return entries as Record<string, Memory>
}

export function practicedIndices(cards: Card[], store: Pick<Storage, 'getItem'> = localStorage): number[] {
  const memory = readMemory(store)
  return cards.flatMap((card, index) => (memory[pairKey(card)]?.stability >= 5 ? [index] : []))
}

export function matchGrade(latency: number, missed: boolean) {
  if (missed || latency >= 5000) return Rating.Hard
  return latency < 2000 ? Rating.Easy : Rating.Good
}

export function saveMatch(card: Card, match: Match, store: Pick<Storage, 'getItem' | 'setItem'> = localStorage, at = new Date()) {
  const key = pairKey(card)
  const entries = readMemory(store)
  const existing = entries[key]
  const prior = existing ? {
    ...existing,
    dueAt: new Date(existing.dueAt),
    lastReviewAt: existing.lastReviewAt === null ? null : new Date(existing.lastReviewAt),
  } : scheduler.newCard({ now: at })
  const now = prior.lastReviewAt && prior.lastReviewAt > at ? prior.lastReviewAt : at
  const review = scheduler.review({ card: prior, grade: matchGrade(match.latency, match.missed), now })
  entries[key] = {
    ...review.card,
    dueAt: review.card.dueAt.toISOString(),
    lastReviewAt: review.card.lastReviewAt?.toISOString() ?? null,
  }
  store.setItem(storageKey, JSON.stringify(entries))
}
