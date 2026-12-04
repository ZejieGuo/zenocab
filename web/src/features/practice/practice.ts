import { normalizeText, type Card, type Language } from '../decks/deck.ts'

export const modes = {
  translation: 'Translations',
  definition: 'Definitions',
  synonym: 'Synonyms',
  image: 'Pictures',
} as const

export type Mode = keyof typeof modes
export type Clue = { text: string; language: Language; image?: string }
export type PracticeCard = { card: Card; clue: Clue }

const illustrations: Record<string, { icon: string; en: string; de: string }> = {
  bridge: { icon: '1F309', en: 'A structure crossing water at night', de: 'Ein Bauwerk über dem Wasser bei Nacht' },
  cloud: { icon: '2601', en: 'A white shape floating in the sky', de: 'Eine weiße Form am Himmel' },
  flower: { icon: '1F33C', en: 'A yellow bloom with petals', de: 'Eine gelbe Blüte mit Blütenblättern' },
  rain: { icon: '1F327', en: 'Water drops falling from the sky', de: 'Wassertropfen fallen vom Himmel' },
}

function clueFor(card: Card, mode: Mode): Clue | undefined {
  const language = card.target_lang
  if (mode === 'translation') return { text: card.target_text, language }
  if (mode === 'image') {
    const english = card.source_lang === 'en' ? card.source_text : card.target_text
    const key = normalizeText(english).replace(/^(?:the|a|an) /, '')
    const illustration = Object.hasOwn(illustrations, key) ? illustrations[key] : undefined
    if (illustration) return { text: illustration[language], language, image: `clues/${illustration.icon}.svg` }
    return { text: card.target_text, language }
  }
  const text = card[`${mode}_${language}`]?.trim()
  if (text && normalizeText(text) !== normalizeText(card.target_text)
    && normalizeText(text) !== normalizeText(card.source_text)) return { text, language }
}

export function practiceCards(cards: Card[], mode: Mode): PracticeCard[] {
  return cards.flatMap(card => {
    const clue = clueFor(card, mode)
    return clue ? [{ card, clue }] : []
  })
}
