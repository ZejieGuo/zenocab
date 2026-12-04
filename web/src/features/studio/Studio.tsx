import { useEffect, useRef, useState } from 'react'
import { BookOpen, Play } from 'lucide-react'
import { mergeCards, nextSessionName, type Session, type Speed } from '../decks/deck.ts'
import { readSessions, updateLibrary } from '../decks/library.ts'
import { sample } from '../practice/sampleDeck.ts'
import { errorMessage } from '../../shared/errorMessage.ts'
import { DeckEditor, type DeckDraft } from './DeckEditor.tsx'
import { SavedDecks } from './SavedDecks.tsx'
import './studio.css'

export function Studio({ onPlay }: { onPlay: (session: Session) => void }) {
  const [initial] = useState(() => {
    try {
      return { sessions: readSessions(), error: '' }
    } catch (error) {
      return { sessions: [], error: `Could not load sessions. ${errorMessage(error)}` }
    }
  })
  const [sessions, setSessions] = useState<Session[]>(initial.sessions)
  const [sessionError, setSessionError] = useState(initial.error)
  const sourceInput = useRef<HTMLTextAreaElement>(null)

  useEffect(() => {
    function refresh() {
      try {
        setSessions(readSessions())
        setSessionError('')
      } catch (error) {
        setSessionError(errorMessage(error))
      }
    }
    window.addEventListener('storage', refresh)
    return () => window.removeEventListener('storage', refresh)
  }, [])

  async function saveDeck({ destination, name, cards, speed }: DeckDraft) {
    const updated = await updateLibrary(current => {
      const existing = current.find(session => session.id === destination)
      if (destination && !existing) throw new Error('That session is no longer available.')
      const session = {
        id: existing?.id ?? crypto.randomUUID(),
        name: existing?.name ?? (name.trim() || nextSessionName(current)),
        cards: mergeCards(existing?.cards ?? [], cards),
        speed,
        updatedAt: Date.now(),
      }
      return [session, ...current.filter(item => item.id !== session.id)]
    })
    const [saved] = updated
    setSessions(updated)
    setSessionError('')
    return saved
  }

  async function changeLibrary(update: (sessions: Session[]) => Session[]) {
    try {
      setSessions(await updateLibrary(update))
      setSessionError('')
    } catch (error) {
      setSessionError(errorMessage(error))
    }
  }

  function setDeckSpeed(id: string, speed: Speed) {
    return changeLibrary(current => current.map(session => session.id === id ? { ...session, speed } : session))
  }

  function removeDeck(id: string) {
    return changeLibrary(current => current.filter(session => session.id !== id))
  }

  return (
    <main className="layout">
      <section className="hero" aria-labelledby="hero-title">
        <div className="hero-copy">
          <h1 id="hero-title" className="display-heading">Build your vocabulary,<br /><em>one match at a time.</em></h1>
          <p>Turn what you read into a German–English vocabulary deck, then learn the words by matching them.</p>
        </div>
        <div className="hero-art" aria-hidden="true">
          <img src="/landing.svg" alt="" />
        </div>
      </section>

      <div className="dashboard">
        <DeckEditor sessions={sessions} sourceInput={sourceInput} onSave={saveDeck} onPlay={onPlay} />
        <aside className="session-column">
          <SavedDecks
            sessions={sessions}
            error={sessionError}
            onPlay={onPlay}
            onSpeedChange={setDeckSpeed}
            onDelete={removeDeck}
            onCreate={() => sourceInput.current?.focus()}
          />
          <section className="sample">
            <div className="sample-heading"><span className="sample-icon"><BookOpen size={20} /></span><h2>Try a sample deck</h2></div>
            <p>Practice eight German–English pairs about a walk outdoors.</p>
            <button className="button sample-button" onClick={() => onPlay(sample)}><Play size={15} /> Play sample</button>
          </section>
        </aside>
      </div>
    </main>
  )
}
