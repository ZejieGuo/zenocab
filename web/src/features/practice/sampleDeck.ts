import type { Session } from '../decks/deck.ts'

export const sample: Session = {
  id: 'sample',
  name: 'Out for a walk',
  speed: 'easy',
  updatedAt: 0,
  cards: [
    ['der Wald', 'forest', 'A large area covered with trees.', 'woodland'],
    ['die Brücke', 'bridge', 'A structure for crossing a river or road.', ''],
    ['der Weg', 'path', 'A track made for walking along.', 'trail'],
    ['der See', 'lake', 'A large body of water surrounded by land.', ''],
    ['spazieren gehen', 'to go for a walk', 'To walk for pleasure.', 'to take a stroll'],
    ['die Wolke', 'cloud', 'A visible mass of tiny water droplets in the sky.', ''],
    ['die Blume', 'flower', 'The part of a plant that often has colorful petals.', 'blossom'],
    ['der Regen', 'rain', 'Water that falls in drops from the sky.', 'rainfall'],
  ].map(([source_text, target_text, definition_en, synonym_en], index) => ({
    id: `sample-${index}`, source_text, target_text, source_lang: 'de', target_lang: 'en', definition_en, synonym_en,
  })),
}
