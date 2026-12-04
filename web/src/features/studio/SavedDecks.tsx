import { useEffect, useRef, useState, type FormEvent } from 'react'
import { ChevronDown, FolderOpen, Layers3, Merge, Play, Plus, Trash2 } from 'lucide-react'
import { speedChoices, type Session, type Speed } from '../decks/deck.ts'
import { errorMessage } from '../../shared/errorMessage.ts'

const dateFormat = new Intl.DateTimeFormat(undefined, { month: 'short', day: 'numeric', year: 'numeric' })

type Props = {
  dedicated: boolean
  sessions: Session[]
  error: string
  onPlay: (session: Session) => void
  onSpeedChange: (id: string, speed: Speed) => Promise<void>
  onDelete: (id: string) => Promise<void>
  onMerge: (ids: string[], name: string) => Promise<Session>
  onCreate: () => void
}

export function SavedDecks({ dedicated, sessions, error, onPlay, onSpeedChange, onDelete, onMerge, onCreate }: Props) {
  const Heading = dedicated ? 'h1' : 'h2'
  const [deleting, setDeleting] = useState<Session | null>(null)
  const [deletingInProgress, setDeletingInProgress] = useState(false)
  const confirmation = useRef<HTMLDialogElement>(null)
  const mergeDialog = useRef<HTMLDialogElement>(null)
  const [selected, setSelected] = useState<string[]>([])
  const [name, setName] = useState('')
  const [merging, setMerging] = useState(false)
  const [mergeError, setMergeError] = useState('')
  const [notice, setNotice] = useState('')
  const selectionIsStale = selected.some(id => !sessions.some(session => session.id === id))

  useEffect(() => {
    if (deleting) confirmation.current?.showModal()
  }, [deleting])

  useEffect(() => {
    if (!selectionIsStale) return
    setSelected([])
    setMergeError('A selected deck is no longer available. Choose your decks again.')
  }, [selectionIsStale])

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

  async function submitMerge(event: FormEvent<HTMLFormElement>) {
    event.preventDefault()
    if (selected.length < 2 || selectionIsStale || merging) return
    setMerging(true)
    setMergeError('')
    try {
      const merged = await onMerge(selected, name)
      setNotice(`Created ${merged.name} with ${merged.cards.length} vocabulary ${merged.cards.length === 1 ? 'pair' : 'pairs'}.`)
      mergeDialog.current?.close()
    } catch (error) {
      setMergeError(errorMessage(error))
    } finally {
      setMerging(false)
    }
  }

  return (
    <>
      <section className="panel saved" aria-labelledby="saved-heading">
        <div className="panel-heading">
          <span className="icon-tile lavender"><Layers3 size={21} /></span>
          <div><Heading id="saved-heading" tabIndex={-1}>My decks</Heading><p>{sessions.length} saved {sessions.length === 1 ? 'session' : 'sessions'}</p></div>
          {sessions.length >= 2 && (
            <button className="text-button merge-action" type="button" onClick={() => {
              setNotice('')
              mergeDialog.current?.showModal()
            }}><Merge size={16} /> Merge decks</button>
          )}
        </div>
        <p role="status" className={notice ? 'notice merge-notice' : undefined}>{notice}</p>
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

      <dialog ref={mergeDialog} aria-labelledby="merge-heading" className="confirmation" onCancel={event => {
        if (merging) event.preventDefault()
      }} onClose={() => {
        setSelected([])
        setName('')
        setMergeError('')
      }}>
        <h2 id="merge-heading">Merge decks</h2>
        <form onSubmit={submitMerge}>
          <fieldset className="merge-options" disabled={merging}>
            <legend>Choose at least two decks</legend>
            <div className="merge-deck-list">
              {sessions.map(session => (
                <label key={session.id}>
                  <input type="checkbox" checked={selected.includes(session.id)} onChange={event => {
                    const checked = event.target.checked
                    setSelected(current => checked ? [...current, session.id] : current.filter(id => id !== session.id))
                    setMergeError('')
                  }} />
                  <span>{session.name}</span>
                </label>
              ))}
            </div>
          </fieldset>
          <label className="field-label" htmlFor="merged-deck-name">New deck name <span className="optional">(optional)</span></label>
          <input className="text-input" id="merged-deck-name" value={name} onChange={event => setName(event.target.value)} disabled={merging} />
          {mergeError && <p role="alert" className="error">{mergeError}</p>}
          <div className="form-actions">
            <button className="button primary" type="submit" disabled={selected.length < 2 || selectionIsStale || merging}>{merging ? 'Merging…' : 'Create merged deck'}</button>
            <button className="button secondary" type="button" disabled={merging} onClick={() => mergeDialog.current?.close()}>Cancel</button>
          </div>
        </form>
      </dialog>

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
