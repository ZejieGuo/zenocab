import { useState } from 'react'
import { Layers3 } from 'lucide-react'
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
      if (target === 'studio') window.scrollTo({ top: 0 })
      if (target === 'decks') document.getElementById('saved-heading')?.focus()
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
            <span className="brand-mark"><Layers3 size={19} strokeWidth={2.2} /></span> zenocab
          </button>
          <nav aria-label="Main navigation">
            <button className={section === 'studio' && !playing ? 'active' : ''} onClick={() => navigate('studio')}>Studio</button>
            <button className={section === 'decks' && !playing ? 'active' : ''} onClick={() => navigate('decks')}>My decks</button>
          </nav>
          <div className="language-pair"><span>DE</span><span className="pair-rule" /><span>EN</span></div>
        </div>
      </header>

      <div hidden={!!playing}>
        <Studio onPlay={play} />
      </div>
      {playing && (
        <Game
          key={`${playing.session.id}-${playing.tutorial}`}
          session={playing.session}
          tutorial={playing.tutorial}
          onExit={() => navigate(section)}
          onPractice={continueToTimedSample}
        />
      )}
    </>
  )
}
