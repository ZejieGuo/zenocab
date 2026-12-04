import assert from 'node:assert/strict'
import { test } from 'node:test'
import { sample } from '../src/features/practice/sampleDeck.ts'
import { mergeSessions, readSessions, writeSessions } from '../src/features/decks/library.ts'

const card = sample.cards[0]
const reversed = {
  ...card,
  source_text: card.target_text,
  target_text: card.source_text,
  source_lang: card.target_lang,
  target_lang: card.source_lang,
}
const sessions = [
  { ...sample, id: 'first', cards: [card] },
  { ...sample, id: 'second', cards: [reversed] },
]

test('migrates existing saves and keeps a shared pair when one deck is deleted', () => {
  const data = new Map([['zenocab.sessions.v1', JSON.stringify(sessions)]])
  const store = {
    getItem: (key: string) => data.get(key) ?? null,
    setItem: (key: string, value: string) => data.set(key, value),
    removeItem: (key: string) => data.delete(key),
  } as Storage
  assert.deepEqual(writeSessions(current => current, store), sessions)
  assert.deepEqual(readSessions(store), sessions)
  const library = JSON.parse(data.get('zenocab.library.v2')!)
  assert.equal(Object.keys(library.vocabulary).length, 1)
  assert.deepEqual(writeSessions(current => current.slice(1), store), [sessions[1]])
  assert.deepEqual(readSessions(store), [sessions[1]])
  assert.equal(data.has('zenocab.sessions.v1'), false)
})

test('a failed write leaves the existing browser save intact', () => {
  const legacy = JSON.stringify(sessions)
  const store = {
    getItem: (key: string) => key === 'zenocab.sessions.v1' ? legacy : null,
    setItem: () => { throw new Error('Quota exceeded') },
    removeItem: () => assert.fail('Original data was removed'),
  } as Storage
  assert.throws(() => writeSessions(() => [], store), /Quota exceeded/)
  assert.deepEqual(readSessions(store), sessions)
})

test('merging three saved decks creates a new deck with unique pairs', () => {
  const originals = [
    ...sessions,
    { ...sample, id: 'third', cards: sample.cards.slice(1, 3) },
    { ...sample, id: 'unselected', cards: sample.cards.slice(3, 4) },
  ]
  const data = new Map([['zenocab.sessions.v1', JSON.stringify(originals)]])
  const store = {
    getItem: (key: string) => data.get(key) ?? null,
    setItem: (key: string, value: string) => data.set(key, value),
    removeItem: (key: string) => data.delete(key),
  } as Storage
  assert.throws(() => writeSessions(current => mergeSessions(current, ['first', 'first'], ''), store), /at least two decks/)
  assert.throws(() => writeSessions(current => mergeSessions(current, ['first', 'missing'], ''), store), /no longer available/)
  assert.deepEqual(readSessions(store), originals)

  writeSessions(current => mergeSessions(current, ['first', 'second', 'third'], '  Mixed practice  '), store)
  const [merged, ...remaining] = readSessions(store)
  assert.equal(merged.name, 'Mixed practice')
  assert.equal(merged.speed, 'easy')
  assert.ok(originals.every(deck => deck.id !== merged.id))
  assert.deepEqual(merged.cards, sample.cards.slice(0, 3))
  assert.deepEqual(remaining, originals)
})
