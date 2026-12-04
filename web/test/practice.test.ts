import assert from 'node:assert/strict'
import { test } from 'node:test'
import { sample } from '../src/features/practice/sampleDeck.ts'
import { practiceCards } from '../src/features/practice/practice.ts'
import { matchGrade, practicedIndices, saveMatch } from '../src/features/practice/memory.ts'
import { advanceRound, chooseBubble, nextRoundEvent, startGuidedRound, startRound } from '../src/features/practice/round.ts'

test('each speed reveals clues one at a time after the opening words', () => {
  for (const [speed, interval] of [['easy', 4000], ['medium', 1700], ['hard', 1100]] as const) {
    let round = startRound([0, 1, 2, 3], speed, 0)
    assert.deepEqual(round.active.map(pair => pair.index), [0, 1, 2])
    assert.ok(round.active.every(pair => !pair.targetVisible))
    round = advanceRound(round, speed, interval - 1)
    assert.ok(round.active.every(pair => !pair.targetVisible))
    round = advanceRound(round, speed, interval)
    assert.deepEqual(round.active.filter(pair => pair.targetVisible).map(pair => pair.index), [0])
    round = advanceRound(round, speed, interval * 2)
    assert.deepEqual(round.active.filter(pair => pair.targetVisible).map(pair => pair.index), [0, 1])
  }
})

test('a source that expires before its translation is revealed can still be matched', () => {
  let round = startRound([0], 'hard', 0)
  round = chooseBubble(round, { index: 0, side: 'source' }, 'hard', 500)
  round = advanceRound(round, 'hard', 7000)
  assert.equal(round.active[0]?.targetVisible, false)
  assert.equal(round.selected, null)
  round = advanceRound(round, 'hard', 8100)
  round = chooseBubble(round, { index: 0, side: 'source' }, 'hard', 8200)
  round = chooseBubble(round, { index: 0, side: 'target' }, 'hard', 8300)
  assert.equal(round.matched, 1)
  assert.equal(round.active.length, 0)
})

test('FSRS state reloads across reviews and identifies a practiced pair', () => {
  const data = new Map<string, string>()
  const store = { getItem: (key: string) => data.get(key) ?? null, setItem: (key: string, value: string) => data.set(key, value) }
  const card = sample.cards[0]
  const match = { index: 0, latency: 100, missed: false }
  assert.deepEqual(practicedIndices([card], store), [])
  saveMatch(card, match, store, new Date('2026-12-01'))
  assert.deepEqual(practicedIndices([card], store), [0])
  saveMatch(card, match, store, new Date('2026-12-02'))
  assert.deepEqual(practicedIndices([card], store), [0])
  assert.ok(matchGrade(100, true) < matchGrade(100, false))
})

test('Easy gives 24 seconds to match a new pair and 12 for a practiced pair', () => {
  const normal = advanceRound(startRound([0], 'easy', 0), 'easy', 4000)
  const adaptive = advanceRound(startRound([0], 'easy', 0, [0]), 'easy', 4000)
  assert.equal(normal.active[0].expires, 28000)
  assert.equal(adaptive.active[0].expires, 16000)
})

test('the sample intro offers one complete, untimed match', () => {
  let round = startGuidedRound(0)
  assert.deepEqual(round.active.map(pair => pair.index), [0])
  assert.equal(round.active[0]?.targetVisible, true)
  assert.equal(nextRoundEvent(round), Infinity)
  round = chooseBubble(round, { index: 0, side: 'source' }, 'easy', 60000)
  round = chooseBubble(round, { index: 0, side: 'target' }, 'easy', 60100)
  assert.equal(round.matched, 1)
  assert.equal(round.active.length, 0)
})

test('identical source prompts wait their turn even when their clues differ', () => {
  const sourceGroups = ['en:bank', 'en:bank', 'en:forest']
  let round = startRound([0, 1, 2], 'hard', 0, [], sourceGroups)
  assert.deepEqual(round.active.map(pair => pair.index), [0, 2])
  round = advanceRound(round, 'hard', 1100)
  round = advanceRound(round, 'hard', 2200)
  round = advanceRound(round, 'hard', 3300)
  assert.deepEqual(round.active.map(pair => pair.index), [0, 2])
  round = chooseBubble(round, { side: 'source', index: 0 }, 'hard', 3400)
  round = chooseBubble(round, { side: 'target', index: 0 }, 'hard', 3500)
  assert.deepEqual(round.active.map(pair => pair.index), [2, 1])
})

test('a visible equivalent clue can match a source before its own clue appears', () => {
  let round = advanceRound(startRound([0, 1], 'hard', 0), 'hard', 1100)
  round = chooseBubble(round, { side: 'source', index: 1 }, 'hard', 1200)
  round = chooseBubble(round, { side: 'target', index: 0 }, 'hard', 1300, () => true)
  assert.equal(round.lastMatch?.index, 1)
  assert.equal(round.mistakes, 0)
  assert.deepEqual(round.active.map(pair => pair.index), [0])
})

test('picture practice keeps words without an illustration as text clues', () => {
  const [forest, bridge] = practiceCards(sample.cards.slice(0, 2), 'image')
  assert.deepEqual(forest.clue, { text: 'forest', language: 'en' })
  assert.equal(bridge.clue.image, 'clues/1F309.svg')
  assert.equal(bridge.clue.text, 'A structure crossing water at night')
})
