export type Language = 'en' | 'de'
export type SourceLanguage = Language | 'auto'
export type Speed = 'easy' | 'medium' | 'hard'

export type Card = {
  id: string
  source_text: string
  target_text: string
  source_lang: Language
  target_lang: Language
  definition_en?: string | null
  definition_de?: string | null
  synonym_en?: string | null
  synonym_de?: string | null
}

export type Session = {
  id: string
  name: string
  cards: Card[]
  speed: Speed
  updatedAt: number
}

export const speeds = {
  easy: { label: 'Easy', interval: 2400, lifetime: 14000 },
  medium: { label: 'Medium', interval: 1700, lifetime: 10000 },
  hard: { label: 'Hard', interval: 1100, lifetime: 7000 },
} satisfies Record<Speed, { label: string; interval: number; lifetime: number }>

export const speedChoices = Object.entries(speeds) as [Speed, (typeof speeds)[Speed]][]

export function isSession(value: unknown): value is Session {
  if (typeof value !== 'object' || value === null) return false
  const session = value as Partial<Session>
  return typeof session.id === 'string' && typeof session.name === 'string'
    && typeof session.speed === 'string' && Object.hasOwn(speeds, session.speed)
    && typeof session.updatedAt === 'number' && Number.isFinite(session.updatedAt)
    && Array.isArray(session.cards) && session.cards.every(isCard)
}

export function isCard(value: unknown): value is Card {
  if (typeof value !== 'object' || value === null) return false
  const card = value as Partial<Card>
  return typeof card.id === 'string'
    && typeof card.source_text === 'string' && !!card.source_text.trim()
    && typeof card.target_text === 'string' && !!card.target_text.trim()
    && (card.source_lang === 'en' || card.source_lang === 'de')
    && (card.target_lang === 'en' || card.target_lang === 'de')
    && card.source_lang !== card.target_lang
    && [card.definition_en, card.definition_de, card.synonym_en, card.synonym_de]
      .every(clue => clue == null || typeof clue === 'string')
}

export function normalizeText(text: string) {
  return text.normalize('NFKC').trim().replace(/\s+/g, ' ').toLowerCase()
}

export function pairKey(card: Card) {
  const source = normalizeText(card.source_text)
  const target = normalizeText(card.target_text)
  return JSON.stringify(card.source_lang === 'en' ? [source, target] : [target, source])
}

export function fillMissingClues(card: Card, other: Card): Card {
  const result = { ...card }
  for (const key of ['definition_en', 'definition_de', 'synonym_en', 'synonym_de'] as const) {
    const clue = other[key]?.trim()
    if (!result[key]?.trim() && clue) result[key] = clue
  }
  return result
}

export function mergeCards(existing: Card[], incoming: Card[]): Card[] {
  const result = new Map(existing.map(card => [pairKey(card), card]))
  for (const card of incoming) {
    const key = pairKey(card)
    const existingCard = result.get(key)
    result.set(key, existingCard ? fillMissingClues(existingCard, card) : card)
  }
  return [...result.values()]
}

export function nextSessionName(sessions: Session[]) {
  const used = new Set(sessions.map(session => session.name.trim().toLowerCase()))
  let number = 1
  while (used.has(`session ${number}`)) number++
  return `Session ${number}`
}
