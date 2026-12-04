import { fillMissingClues, isCard, isSession, mergeCards, nextSessionName, pairKey, type Card, type Language, type Session } from './deck.ts'
import { withStorageLock } from '../../shared/storageLock.ts'

const legacyKey = 'zenocab.sessions.v1'
const storageKey = 'zenocab.library.v2'

type Membership = { key: string; source: Language }
type Library = {
  vocabulary: Record<string, Card>
  sessions: (Omit<Session, 'cards'> & { cards: Membership[] })[]
}

function encodeLibrary(sessions: Session[]): Library {
  const vocabulary: Record<string, Card> = {}
  const records = sessions.map(session => ({
    ...session,
    cards: session.cards.map(card => {
      const key = pairKey(card)
      const entry = vocabulary[key]
      vocabulary[key] = entry ? fillMissingClues(entry, card) : card
      return { key, source: card.source_lang }
    }),
  }))
  return { vocabulary, sessions: records }
}

function decodeLibrary(data: unknown): Session[] {
  const invalid = () => new Error('Saved sessions could not be read.')
  if (!data || typeof data !== 'object') throw invalid()
  const { vocabulary, sessions } = data as Partial<Library>
  if (!vocabulary || typeof vocabulary !== 'object' || !Array.isArray(sessions)) throw invalid()

  return sessions.map(session => {
    if (!session || !Array.isArray(session.cards)) throw invalid()
    const cards = session.cards.map(member => {
      if (!member || typeof member.key !== 'string'
        || (member.source !== 'en' && member.source !== 'de')
        || !Object.hasOwn(vocabulary, member.key)) throw invalid()
      const pair = vocabulary[member.key]
      if (!isCard(pair) || pairKey(pair) !== member.key) throw invalid()
      if (pair.source_lang === member.source) return pair
      return {
        ...pair,
        source_text: pair.target_text,
        source_lang: pair.target_lang,
        target_text: pair.source_text,
        target_lang: pair.source_lang,
      }
    })
    const record = { ...session, cards }
    if (!isSession(record)) throw invalid()
    return record
  })
}

export function readSessions(store: Storage = localStorage): Session[] {
  const raw = store.getItem(storageKey)
  if (raw !== null) return decodeLibrary(JSON.parse(raw))
  const legacy = store.getItem(legacyKey)
  const sessions: unknown = legacy === null ? [] : JSON.parse(legacy)
  if (!Array.isArray(sessions) || !sessions.every(isSession)) {
    throw new Error('Saved sessions could not be read.')
  }
  return sessions
}

export function writeSessions(update: (sessions: Session[]) => Session[], store: Storage = localStorage) {
  const library = encodeLibrary(update(readSessions(store)))
  store.setItem(storageKey, JSON.stringify(library))
  // Retire the old copy only after the replacement has been saved.
  store.removeItem(legacyKey)
  return decodeLibrary(library)
}

export function updateLibrary(update: (sessions: Session[]) => Session[]) {
  return withStorageLock(storageKey, () => writeSessions(update))
}

export function mergeSessions(sessions: Session[], ids: string[], name: string): Session[] {
  const selectedIds = new Set(ids)
  if (selectedIds.size < 2) throw new Error('Choose at least two decks to merge.')
  const selected = sessions.filter(session => selectedIds.has(session.id))
  if (selected.length !== selectedIds.size) throw new Error('A selected deck is no longer available. Choose your decks again.')
  const cards = mergeCards([], selected.flatMap(session => session.cards))
  if (!cards.length) throw new Error('The selected decks have no vocabulary pairs.')

  return [{ id: crypto.randomUUID(), name: name.trim() || nextSessionName(sessions), cards, speed: 'easy', updatedAt: Date.now() }, ...sessions]
}
