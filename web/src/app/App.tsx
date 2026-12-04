import { useState } from 'react'
import type { Session } from '../features/decks/deck.ts'
import { Game } from '../features/practice/Game.tsx'
import { sample } from '../features/practice/sampleDeck.ts'
import { Studio } from '../features/studio/Studio.tsx'

type StudioSection = 'studio' | 'decks'

const sampleIntroKey = 'zenocab.practice.sample-intro-seen'

export function App() {
  const [section, setSection] = useState<StudioSection>('studio')
  const [sampleIntroSeen, setSampleIntroSeen] = useState(() => {
    try {
      return localStorage.getItem(sampleIntroKey) === 'yes'
    } catch {
      return false
    }
  })
  const [playing, setPlaying] = useState<{ session: Session; tutorial: boolean } | null>(null)

  function navigate(target: StudioSection) {
    setSection(target)
    setPlaying(null)
    requestAnimationFrame(() => {
      window.scrollTo({ top: 0 })
      if (target === 'decks') document.getElementById('saved-heading')?.focus({ preventScroll: true })
    })
  }

  function play(session: Session, tutorial = session.id === sample.id && !sampleIntroSeen) {
    setPlaying({ session, tutorial })
    window.scrollTo({ top: 0 })
  }

  function continueToTimedSample() {
    setSampleIntroSeen(true)
    try {
      localStorage.setItem(sampleIntroKey, 'yes')
    } catch {
      // Keep the shortcut to timed play for this visit if storage is unavailable.
    }
    play(sample, false)
  }

  return (
    <>
      <header className="site-header">
        <div className="header-inner">
          <button className="brand" onClick={() => navigate('studio')}>
            <img className="brand-mark" src={import.meta.env.BASE_URL + 'cat-head.svg'} alt="" width={36} height={36} /> zenocab
          </button>
          <nav aria-label="Main navigation">
            <button aria-current={section === 'studio' && !playing ? 'page' : undefined} onClick={() => navigate('studio')}>Studio</button>
            <button aria-current={section === 'decks' && !playing ? 'page' : undefined} onClick={() => navigate('decks')}>My decks</button>
          </nav>
        </div>
      </header>

      <div hidden={!!playing}>
        <Studio decksOnly={section === 'decks'} onShowStudio={() => setSection('studio')} onPlay={play} />
      </div>
      {playing && (
        <Game
          key={`${playing.session.id}-${playing.tutorial}`}
          session={playing.session}
          tutorial={playing.tutorial}
          backLabel={section === 'decks' ? 'My decks' : 'Studio'}
          onExit={() => navigate(section)}
          onPractice={continueToTimedSample}
        />
      )}
    </>
  )
}
