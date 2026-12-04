import { useEffect, useRef, useState, type FormEvent, type RefObject } from 'react'
import { Check, ChevronDown, FileText, Layers3, Pencil, Play, Sparkles, Upload, X } from 'lucide-react'
import { nextSessionName, pairKey, speedChoices, type Card, type Session, type SourceLanguage, type Speed } from '../decks/deck.ts'
import { errorMessage } from '../../shared/errorMessage.ts'
import { generateDeck } from './deckApi.ts'

const languages = [
  ['auto', 'Auto-detect'],
  ['de', 'German'],
  ['en', 'English'],
] as const

export type DeckDraft = { cards: Card[]; destination: string; name: string; speed: Speed }

type Props = {
  sessions: Session[]
  sourceInput: RefObject<HTMLTextAreaElement | null>
  onSave: (draft: DeckDraft) => Promise<Session>
  onPlay: (session: Session) => void
}

export function DeckEditor({ sessions, sourceInput, onSave, onPlay }: Props) {
  const [input, setInput] = useState('')
  const [language, setLanguage] = useState<SourceLanguage>('auto')
  const [cards, setCards] = useState<Card[]>([])
  const [editing, setEditing] = useState<number | null>(null)
  const [editError, setEditError] = useState('')
  const [loading, setLoading] = useState(false)
  const [importing, setImporting] = useState(false)
  const [error, setError] = useState('')
  const [saving, setSaving] = useState(false)
  const [notice, setNotice] = useState('')
  const [destination, setDestination] = useState('')
  const [name, setName] = useState('')
  const [speed, setSpeed] = useState<Speed>('easy')
  const importer = useRef<HTMLInputElement>(null)
  const review = useRef<HTMLElement>(null)
  const cardCount = cards.length

  useEffect(() => {
    if (cardCount) review.current?.focus()
  }, [cardCount])

  function clearCards() {
    setCards([])
    setEditing(null)
    setEditError('')
  }

  function finishEdit(index: number) {
    setEditing(null)
    setEditError('')
    requestAnimationFrame(() => review.current?.querySelector<HTMLButtonElement>(`[data-edit-pair="${index}"]`)?.focus())
  }

  function applyEdit(event: FormEvent<HTMLFormElement>, index: number) {
    event.preventDefault()
    const fields = new FormData(event.currentTarget)
    const source = fields.get('source')?.toString().trim()
    const target = fields.get('target')?.toString().trim()
    if (!source || !target) return

    const card = cards[index]
    const { id, source_lang, target_lang } = card
    const edited = { id, source_lang, target_lang, source_text: source, target_text: target }
    const key = pairKey(edited)
    if (cards.some((other, position) => position !== index && pairKey(other) === key)) {
      setEditError('This vocabulary pair is already in the deck.')
      return
    }
    const updated = pairKey(card) === key ? { ...card, ...edited } : edited
    setCards(current => current.map((other, position) => position === index ? updated : other))
    finishEdit(index)
  }

  async function importFile(file?: File) {
    if (!file) return
    setImporting(true)
    try {
      const text = await file.text()
      setInput(text)
      setError('')
      clearCards()
      setNotice(`Imported ${file.name}`)
      requestAnimationFrame(() => sourceInput.current?.focus())
    } catch {
      setError('Could not read this file. Try importing it again.')
    } finally {
      setImporting(false)
    }
  }

  async function generate(event: FormEvent<HTMLFormElement>) {
    event.preventDefault()
    if (!input.trim() || loading || importing || saving) return
    setLoading(true)
    setError('')
    setNotice('')
    clearCards()
    try {
      setCards(await generateDeck(input, language))
      setName('')
      setDestination('')
      setSpeed('easy')
    } catch (error) {
      setError(errorMessage(error))
    } finally {
      setLoading(false)
    }
  }

  async function save(event: FormEvent<HTMLFormElement>) {
    event.preventDefault()
    if (!cards.length || editing !== null || saving) return
    setSaving(true)
    setError('')
    try {
      const saved = await onSave({ cards, destination, name, speed })
      setNotice(`Saved ${saved.name} with ${saved.cards.length} pairs.`)
      clearCards()
      setInput('')
      onPlay(saved)
    } catch (error) {
      setError(`Could not save the deck. ${errorMessage(error)}`)
    } finally {
      setSaving(false)
    }
  }

  return (
    <div className="creation">
      <section className="panel compose">
        <div className="panel-heading">
          <span className="icon-tile"><FileText size={21} /></span>
          <div><h2>Create a deck</h2><p>Start with something you want to read.</p></div>
        </div>
        <form onSubmit={generate}>
          <fieldset className="language-options" disabled={loading || importing || saving}>
            <legend>Source language</legend>
            <div className="segmented">
              {languages.map(([value, label]) => (
                <label key={value}>
                  <input type="radio" name="language" value={value} checked={language === value} onChange={() => {
                    setLanguage(value)
                    clearCards()
                    setError('')
                  }} />
                  <span>{label}</span>
                </label>
              ))}
            </div>
          </fieldset>
          <label className="field-label" htmlFor="source-text">Source text or webpage link</label>
          <div className="textarea-wrap">
            <textarea id="source-text" ref={sourceInput} placeholder="Paste a paragraph, an article, or a link…" rows={6} value={input} disabled={loading || importing || saving} onChange={event => {
              setInput(event.target.value)
              clearCards()
              setError('')
              setNotice('')
            }} />
            <span className="character-count">{input.length.toLocaleString()} characters</span>
          </div>
          <div className="form-actions">
            <button className="button primary" disabled={!input.trim() || loading || importing || saving} type="submit"><Sparkles size={18} /> {loading ? 'Generating…' : 'Generate deck'}</button>
            <button className="button secondary" type="button" disabled={loading || importing || saving} onClick={() => importer.current?.click()}><Upload size={17} /> Import file</button>
            <input ref={importer} type="file" hidden accept=".txt,.csv,text/plain,text/csv" onChange={event => {
              void importFile(event.target.files?.[0])
              event.target.value = ''
            }} />
          </div>
          {notice && <p role="status" className="notice"><Check size={16} /> {notice}</p>}
          {error && !cards.length && <p role="alert" className="error">{error}</p>}
        </form>
      </section>

      {!!cards.length && (
        <section className="panel review" ref={review} tabIndex={-1} aria-labelledby="review-heading">
          <div className="panel-heading">
            <span className="icon-tile"><Layers3 size={21} /></span>
            <div><h2 id="review-heading">Review your deck</h2><p>{cards.length} vocabulary {cards.length === 1 ? 'pair' : 'pairs'} ready to save.</p></div>
          </div>
          <ul className="card-preview">
            {cards.map((card, index) => (
              <li key={index}>
                {editing === index ? (
                  <form className="pair-edit" aria-label={`Edit pair ${index + 1}`} onChange={() => setEditError('')} onSubmit={event => applyEdit(event, index)} onKeyDown={event => {
                    if (event.key === 'Escape') finishEdit(index)
                  }}>
                    <input className="text-input" name="source" lang={card.source_lang} aria-label="Source word or phrase" defaultValue={card.source_text} required pattern={String.raw`.*\S.*`} autoFocus />
                    <input className="text-input" name="target" lang={card.target_lang} aria-label="Translation" defaultValue={card.target_text} required pattern={String.raw`.*\S.*`} />
                    <div className="pair-actions">
                      <button className="icon-button" type="submit" aria-label="Apply edits" title="Apply edits"><Check size={15} /></button>
                      <button className="icon-button" type="button" aria-label="Cancel editing" title="Cancel editing" onClick={() => finishEdit(index)}><X size={15} /></button>
                    </div>
                    {editError && <p role="alert" className="error">{editError}</p>}
                  </form>
                ) : (
                  <>
                    <strong lang={card.source_lang}>{card.source_text}</strong>
                    <span lang={card.target_lang}>{card.target_text}</span>
                    <button className="icon-button pair-pencil" type="button" aria-label={`Edit ${card.source_text} – ${card.target_text}`} title="Edit pair" data-edit-pair={index} disabled={saving || editing !== null} onClick={() => setEditing(index)}><Pencil size={15} /></button>
                  </>
                )}
              </li>
            ))}
          </ul>
          <form onSubmit={save}>
            <label className="field-label" htmlFor="destination">Save to</label>
            <div className="select-wrap">
              <select id="destination" value={destination} onChange={event => {
                setDestination(event.target.value)
                setSpeed(sessions.find(item => item.id === event.target.value)?.speed ?? 'easy')
              }}>
                <option value="">New session</option>
                {sessions.map(item => <option key={item.id} value={item.id}>{item.name}</option>)}
              </select><ChevronDown size={16} />
            </div>
            {!destination && <>
              <label className="field-label" htmlFor="session-name">Session name <span className="optional">(optional)</span></label>
              <input id="session-name" className="text-input" value={name} placeholder={nextSessionName(sessions)} onChange={event => setName(event.target.value)} />
            </>}
            <label className="field-label" htmlFor="new-speed">Game speed</label>
            <div className="select-wrap">
              <select id="new-speed" value={speed} onChange={event => setSpeed(event.target.value as Speed)}>
                {speedChoices.map(([value, option]) => <option key={value} value={value}>{option.label}</option>)}
              </select><ChevronDown size={16} />
            </div>
            <button className="button primary save-button" type="submit" disabled={saving || editing !== null}><Play size={16} /> {destination ? 'Add to session and play' : 'Save and play'}</button>
            {error && <p role="alert" className="error">{error}</p>}
          </form>
        </section>
      )}
    </div>
  )
}
