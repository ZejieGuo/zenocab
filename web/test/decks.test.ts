import assert from 'node:assert/strict'
import { test } from 'node:test'
import { mergeCards } from '../src/features/decks/deck.ts'
import { deckRequest } from '../src/features/studio/deckApi.ts'
import { sample } from '../src/features/practice/sampleDeck.ts'

test('routes a lone webpage URL separately from pasted text', () => {
  assert.deepEqual(deckRequest('  https://example.com/article  ', 'de'), {
    path: '/api/deck/from-url',
    body: { url: 'https://example.com/article', source_language: 'de', max_cards: 12 },
  })
  assert.equal(deckRequest('Read https://example.com', 'auto').path, '/api/deck/from-text')
})

test('appending skips equivalent pairs in either language direction', () => {
  const [first, second] = sample.cards
  assert.deepEqual(mergeCards([first], [
    { ...first, id: 'another', source_text: ' DER   WALD ' },
    { ...first, id: 'reverse', source_text: first.target_text, target_text: first.source_text, source_lang: 'en', target_lang: 'de' },
    second,
    second,
  ]), [first, second])
})
