import { useEffect, useRef, useState } from 'react'
import { BookOpen, Play } from 'lucide-react'
import { mergeCards, nextSessionName, type Session, type Speed } from '../decks/deck.ts'
import { mergeSessions, readSessions, updateLibrary } from '../decks/library.ts'
import { sample } from '../practice/sampleDeck.ts'
import { errorMessage } from '../../shared/errorMessage.ts'
import { DeckEditor, type DeckDraft } from './DeckEditor.tsx'
import { SavedDecks } from './SavedDecks.tsx'
import { CatWalk } from './CatWalk.tsx'
import './studio.css'

type Props = { decksOnly: boolean; onShowStudio: () => void; onPlay: (session: Session) => void }

export function Studio({ decksOnly, onShowStudio, onPlay }: Props) {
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

  async function persistLibrary(update: (sessions: Session[]) => Session[]) {
    const updated = await updateLibrary(update)
    setSessions(updated)
    setSessionError('')
    return updated
  }

  async function saveDeck({ destination, name, cards, speed }: DeckDraft) {
    const [saved] = await persistLibrary(current => {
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
    return saved
  }

  async function mergeDecks(ids: string[], name: string) {
    const [merged] = await persistLibrary(current => mergeSessions(current, ids, name))
    return merged
  }

  async function changeLibrary(update: (sessions: Session[]) => Session[]) {
    try {
      await persistLibrary(update)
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

  function createFirstDeck() {
    onShowStudio()
    requestAnimationFrame(() => sourceInput.current?.focus())
  }

  return (
    <main className="layout">
      <section className="hero" aria-labelledby="hero-title" hidden={decksOnly}>
        <div className="hero-copy">
          <h1 id="hero-title" className="display-heading">Build your vocabulary,<br /><em>one match at a time.</em></h1>
          <p>Turn what you read into a German–English vocabulary deck, then learn the words by matching them.</p>
        </div>
        <CatWalk />
      </section>

      <div className={decksOnly ? 'dashboard decks-view' : 'dashboard'}>
        <div hidden={decksOnly}>
          <DeckEditor sessions={sessions} sourceInput={sourceInput} onSave={saveDeck} onPlay={onPlay} />
        </div>
        <div className="session-column">
          <SavedDecks
            dedicated={decksOnly}
            sessions={sessions}
            error={sessionError}
            onPlay={onPlay}
            onSpeedChange={setDeckSpeed}
            onDelete={removeDeck}
            onMerge={mergeDecks}
            onCreate={createFirstDeck}
          />
          <section className="sample" hidden={decksOnly}>
            <div className="sample-heading"><span className="sample-icon"><BookOpen size={20} /></span><h2>Try a sample deck</h2></div>
            <p>Practice eight German–English pairs about a walk outdoors.</p>
            <button className="button sample-button" onClick={() => onPlay(sample)}><Play size={15} /> Play sample</button>
          </section>
        </div>
      </div>
    </main>
  )
}
