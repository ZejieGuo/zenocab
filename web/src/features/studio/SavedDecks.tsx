import { useEffect, useRef, useState } from 'react'
import { ChevronDown, FolderOpen, Layers3, Play, Plus, Trash2 } from 'lucide-react'
import { speedChoices, type Session, type Speed } from '../decks/deck.ts'

const dateFormat = new Intl.DateTimeFormat(undefined, { month: 'short', day: 'numeric', year: 'numeric' })

type Props = {
  sessions: Session[]
  error: string
  onPlay: (session: Session) => void
  onSpeedChange: (id: string, speed: Speed) => Promise<void>
  onDelete: (id: string) => Promise<void>
  onCreate: () => void
}

export function SavedDecks({ sessions, error, onPlay, onSpeedChange, onDelete, onCreate }: Props) {
  const [deleting, setDeleting] = useState<Session | null>(null)
  const [deletingInProgress, setDeletingInProgress] = useState(false)
  const confirmation = useRef<HTMLDialogElement>(null)

  useEffect(() => {
    if (deleting) confirmation.current?.showModal()
  }, [deleting])

  async function deleteSession() {
    if (!deleting || deletingInProgress) return
    setDeletingInProgress(true)
    try {
      await onDelete(deleting.id)
    } finally {
      setDeletingInProgress(false)
      confirmation.current?.close()
    }
  }

  return (
    <>
      <section className="panel saved" aria-labelledby="saved-heading">
        <div className="panel-heading">
          <span className="icon-tile lavender"><Layers3 size={21} /></span>
          <div><h2 id="saved-heading" tabIndex={-1}>My decks</h2><p>{sessions.length} saved {sessions.length === 1 ? 'session' : 'sessions'}</p></div>
        </div>
        {error && <p role="alert" className="error">{error}</p>}
        {sessions.length ? (
          <ul className="session-list">
            {sessions.map(session => (
              <li key={session.id} className="session-item">
                <div className="session-title"><h3>{session.name}</h3><p>{session.cards.length} pairs · {dateFormat.format(session.updatedAt)}</p></div>
                <button className="icon-button play-icon" type="button" aria-label={`Play ${session.name}`} onClick={() => onPlay(session)}><Play size={17} /></button>
                <div className="session-options">
                  <div className="select-wrap">
                    <select aria-label={`Speed for ${session.name}`} value={session.speed} onChange={event => void onSpeedChange(session.id, event.target.value as Speed)}>
                      {speedChoices.map(([value, option]) => <option key={value} value={value}>{option.label}</option>)}
                    </select><ChevronDown size={14} />
                  </div>
                  <button className="icon-button delete-icon" type="button" aria-label={`Delete ${session.name}`} onClick={() => setDeleting(session)}><Trash2 size={16} /></button>
                </div>
              </li>
            ))}
          </ul>
        ) : (
          <div className="empty">
            <FolderOpen size={24} strokeWidth={1.5} />
            <strong>No saved decks yet</strong>
            <p>Your decks will appear here after you save them.</p>
            <button className="text-button" onClick={onCreate}><Plus size={16} /> Create your first deck</button>
          </div>
        )}
      </section>

      <dialog ref={confirmation} onClose={() => setDeleting(null)} aria-labelledby="delete-heading" className="confirmation">
        <h2 id="delete-heading">Delete this deck?</h2>
        <p>“{deleting?.name}” will be removed from My decks. Shared vocabulary stays in your other decks.</p>
        <div className="form-actions">
          <button className="button secondary" autoFocus disabled={deletingInProgress} onClick={() => confirmation.current?.close()}>Cancel</button>
          <button className="button danger" disabled={deletingInProgress} onClick={deleteSession}>Delete deck</button>
        </div>
      </dialog>
    </>
  )
}
