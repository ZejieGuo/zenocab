import { isCard, mergeCards, type SourceLanguage } from '../decks/deck.ts'

export function deckRequest(input: string, language: SourceLanguage) {
  const text = input.trim()
  const options = { source_language: language, max_cards: 12 }
  if (/^https?:\/\/\S+$/i.test(text) && URL.canParse(text)) {
    return { path: '/api/deck/from-url', body: { url: text, ...options } }
  }
  return { path: '/api/deck/from-text', body: { text, ...options } }
}

export async function generateDeck(input: string, language: SourceLanguage) {
  const { path, body } = deckRequest(input, language)
  const base = (import.meta.env.VITE_ZENOCAB_API_BASE || '').replace(/\/$/, '')
  let response: Response
  try {
    response = await fetch(base + path, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify(body),
      signal: AbortSignal.timeout(90000),
    })
  } catch (error) {
    if (error instanceof DOMException && error.name === 'TimeoutError') {
      throw new Error('Deck generation timed out. Try again.')
    }
    throw new Error('Could not reach the Zenocab API. Check that the backend is running.')
  }

  const data = await response.json().catch(() => null)
  if (!response.ok) {
    throw new Error(typeof data?.detail === 'string'
      ? data.detail
      : `The Zenocab API returned an error (${response.status}).`)
  }
  if (!Array.isArray(data?.cards) || !data.cards.every(isCard)) {
    throw new Error('The Zenocab API returned an invalid deck.')
  }
  const cards = mergeCards([], data.cards)
  if (!cards.length) throw new Error('No vocabulary pairs found. Try a longer passage or a different link.')
  return cards
}
