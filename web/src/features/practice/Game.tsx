import { useEffect, useMemo, useRef, useState } from 'react'
import { ArrowLeft, Check, ChevronDown, CircleHelp, RotateCcw, Sparkles } from 'lucide-react'
import { BubbleButton } from './BubbleButton.tsx'
import { normalizeText, speeds, type Session } from '../decks/deck.ts'
import { practicedIndices, saveMatch } from './memory.ts'
import { modes, practiceCards, type Mode, type PracticeCard } from './practice.ts'
import { withStorageLock } from '../../shared/storageLock.ts'
import './practice.css'
import { advanceRound, chooseBubble, nextRoundEvent, sameBubble, startGuidedRound, startRound, type Bubble } from './round.ts'

const picturePreferenceKey = 'zenocab.practice.picture-clues'

function shuffle(length: number) {
  const indices = Array.from({ length }, (_, index) => index)
  for (let end = indices.length - 1; end > 0; end--) {
    const other = Math.floor(Math.random() * (end + 1))
    ;[indices[end], indices[other]] = [indices[other], indices[end]]
  }
  return indices
}

export function Game({ session, tutorial, backLabel, onExit, onPractice }: {
  session: Session; tutorial: boolean; backLabel: string; onExit: () => void; onPractice: () => void
}) {
  const [mode, setMode] = useState<Mode>('translation')
  const [attempt, setAttempt] = useState(0)
  const [adaptive, setAdaptive] = useState(true)
  const [picturesEnabled, setPicturesEnabled] = useState(() => {
    try {
      return localStorage.getItem(picturePreferenceKey) !== 'off'
    } catch {
      return true
    }
  })
  const available = useMemo(() => Object.fromEntries(
    (Object.keys(modes) as Mode[]).map(mode => [mode, practiceCards(session.cards, mode)]),
  ) as Record<Mode, PracticeCard[]>, [session.cards])
  const restart = () => setAttempt(current => current + 1)
  const title = useRef<HTMLHeadingElement>(null)
  useEffect(() => title.current?.focus({ preventScroll: true }), [])
  const items = tutorial ? available.translation.slice(0, 1) : available[mode]
  const clueModes = (Object.keys(modes) as Mode[]).filter(option => picturesEnabled || option !== 'image')

  function changePicturePreference(enabled: boolean) {
    setPicturesEnabled(enabled)
    if (!enabled && mode === 'image') setMode('translation')
    try {
      localStorage.setItem(picturePreferenceKey, enabled ? 'on' : 'off')
    } catch {
      // Keep the current setting usable when browser storage is unavailable.
    }
  }

  return (
    <main className="layout game-layout">
      <button type="button" className="text-button" onClick={onExit}><ArrowLeft size={17} /> {backLabel}</button>
      <div className="game-heading">
        <div>
          <h1 className="display-heading" tabIndex={-1} ref={title}>{tutorial ? 'Try a match' : session.name}</h1>
          <p>{tutorial ? 'Match this word to its translation. Take your time.' : `${speeds[session.speed].label} speed · Match each word to its clue.`}</p>
        </div>
        <button type="button" className="button secondary" onClick={restart}><RotateCcw size={16} /> Restart</button>
      </div>
      {!tutorial && <div className="practice-controls">
        <label className="practice-choice">
          Clue type
          <span className="select-wrap">
            <select value={mode} onChange={event => setMode(event.target.value as Mode)}>
              {clueModes.map(option => (
                <option key={option} value={option} disabled={!available[option].length}>
                  {modes[option]} · {available[option].length}
                </option>
              ))}
            </select>
            <ChevronDown size={16} />
          </span>
        </label>
        <label className="practice-toggle">
          <input type="checkbox" checked={adaptive} onChange={event => setAdaptive(event.target.checked)} />
          Adaptive difficulty
        </label>
        <label className="practice-toggle">
          <input type="checkbox" checked={picturesEnabled} onChange={event => changePicturePreference(event.target.checked)} />
          Picture clues
        </label>
      </div>}
      <MatchBoard
        key={`${mode}-${adaptive}-${attempt}`}
        items={items} speed={session.speed} mode={mode} adaptive={adaptive && !tutorial} restart={restart}
        tutorial={tutorial} onPractice={onPractice}
      />
      {mode === 'image' && items.some(({ clue }) => clue.image) && (
        <p className="game-credits">Image credits <a href={import.meta.env.BASE_URL + 'clues/CREDITS.txt'}>OpenMoji (CC BY-SA 4.0)</a></p>
      )}
    </main>
  )
}

function PictureClue({ image, text }: { image: string; text: string }) {
  const [status, setStatus] = useState<'loading' | 'ready' | 'failed'>('loading')

  return (
    <>
      {status !== 'ready' && text}
      {status !== 'failed' && (
        <img
          src={import.meta.env.BASE_URL + image}
          alt={text}
          hidden={status !== 'ready'}
          width="40"
          height="40"
          onLoad={() => setStatus('ready')}
          onError={() => setStatus('failed')}
        />
      )}
    </>
  )
}

function MatchBoard({ items, speed, mode, adaptive, restart, tutorial, onPractice }: {
  items: PracticeCard[]; speed: Session['speed']; mode: Mode; adaptive: boolean; restart: () => void
  tutorial: boolean; onPractice: () => void
}) {
  const [practice] = useState(() => {
    if (!adaptive) return { indices: [], error: '' }
    try {
      return { indices: practicedIndices(items.map(item => item.card)), error: '' }
    } catch {
      return { indices: [], error: 'Could not read your practice history.' }
    }
  })
  const [historyError, setHistoryError] = useState(practice.error)
  const [clueOrder] = useState(() => tutorial ? [0] : shuffle(items.length))
  const [round, setRound] = useState(() => tutorial
    ? startGuidedRound(performance.now())
    : startRound(shuffle(items.length), speed, performance.now(), practice.indices,
      items.map(({ card }) => `${card.source_lang}:${normalizeText(card.source_text)}`)))
  const done = round.matched === items.length
  const completion = useRef<HTMLHeadingElement>(null)
  const board = useRef<HTMLDivElement>(null)
  const lastFocusedBubble = useRef<HTMLElement | null>(null)

  useEffect(() => {
    if (done) completion.current?.focus({ preventScroll: true })
    else if (lastFocusedBubble.current && !lastFocusedBubble.current.isConnected
      && document.activeElement === document.body) {
      board.current?.querySelector('button')?.focus({ preventScroll: true })
    }
  }, [done, round])

  useEffect(() => {
    if (done) return
    const next = nextRoundEvent(round)
    if (!Number.isFinite(next)) return
    const timer = window.setTimeout(() => {
      setRound(current => advanceRound(current, speed, performance.now()))
    }, Math.max(0, next - performance.now()))
    return () => window.clearTimeout(timer)
  }, [round, speed, done])

  async function selectBubble(bubble: Bubble) {
    const next = chooseBubble(round, bubble, speed, performance.now(), (first, second) => {
      const one = items[first].clue
      const another = items[second].clue
      return one.language === another.language && one.image === another.image
        && normalizeText(one.text) === normalizeText(another.text)
    })
    setRound(next)
    if (next.lastMatch && next.lastMatch !== round.lastMatch) {
      navigator.vibrate?.(30)
      if (tutorial) return
      try {
        const match = next.lastMatch
        await withStorageLock('zenocab.practice', () => saveMatch(items[match.index].card, match))
        setHistoryError('')
      } catch {
        setHistoryError('Could not save your practice history.')
      }
    }
  }

  function renderBubble(bubble: Bubble) {
    const { card, clue } = items[bubble.index]
    const source = bubble.side === 'source'
    const selected = sameBubble(round.selected, bubble)
    const wrong = round.feedback?.bubbles.some(item => sameBubble(item, bubble))
    const velocity = tutorial ? 0 : round.practiced.includes(bubble.index) ? 11 : 5
    return (
      <BubbleButton
        key={bubble.index}
        velocity={velocity}
        lang={source ? card.source_lang : clue.language}
        aria-pressed={selected}
        className={`bubble ${source ? 'source-bubble' : 'target-bubble'}${wrong ? ' wrong' : ''}`}
        onFocus={event => { lastFocusedBubble.current = event.currentTarget }}
        onClick={() => void selectBubble(bubble)}
      >
        {source ? card.source_text : (
          clue.image ? <PictureClue key={clue.image} image={clue.image} text={clue.text} /> : clue.text
        )}
      </BubbleButton>
    )
  }

  const active = round.active.map(pair => pair.index)
  const visibleTargets = new Set(round.active.filter(pair => pair.targetVisible).map(pair => pair.index))
  const clues = clueOrder.filter(index => visibleTargets.has(index))
  let instruction = 'Words that disappear will come back.'
  if (tutorial) instruction = round.selected
    ? 'Now select its match from the other column.'
    : 'Select any word or translation to begin a pair.'
  if (round.feedback) instruction = 'Those words don’t match. Try another pair.'

  return (
    <div className="game-panel">
      <div className="game-progress">
        <span><Check size={17} /> {round.matched} of {items.length} matched</span>
        <span>{round.mistakes} {round.mistakes === 1 ? 'miss' : 'misses'}</span>
        <progress aria-label="Matched pairs" value={round.matched} max={Math.max(items.length, 1)} />
      </div>
      {historyError && <p className="game-note" role="status">{historyError}</p>}
      {done ? (
        <div className="round-complete">
          <span className="icon-tile"><Sparkles size={24} /></span>
          <h2 tabIndex={-1} ref={completion}>{tutorial ? 'Nice match!' : items.length ? 'Deck complete!' : 'No clues for this deck yet.'}</h2>
          {tutorial
            ? <button className="button primary" onClick={onPractice}>Start timed deck</button>
            : items.length > 0 && <button className="button primary" onClick={restart}><RotateCcw size={17} /> Play again</button>}
        </div>
      ) : (
        <>
          <div className="game-board" ref={board}>
            <div><h2>Source words</h2>{active.map(index => renderBubble({ index, side: 'source' }))}</div>
            <div><h2>{modes[mode]}</h2>{clues.map(index => renderBubble({ index, side: 'target' }))}</div>
          </div>
          <p className="game-note" role="status"><CircleHelp size={16} /> {instruction}</p>
        </>
      )}
    </div>
  )
}
