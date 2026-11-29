'use client'

import { useState } from 'react'
import Icon, { type IconName } from './Icon'

type Level = 0 | 1 | 2
type Step = { note: string; level: Level | null }

const VERDICTS = [
  { name: 'Safe to remove', color: '#78DEC2', icon: 'scissors' as IconName, line: 'Ticked for you. You still approve the list.' },
  { name: 'Check first', color: '#FFD25A', icon: 'eye' as IconName, line: 'Left unticked until you decide.' },
  { name: 'Keep', color: '#9DAEFF', icon: 'lock' as IconName, line: 'Left alone.' },
]

const GATES: { name: string; asks: string; icon: IconName; color: string }[] = [
  { name: 'Protected places', asks: 'May this ever be removed?', icon: 'shield', color: '#FF6F61' },
  { name: 'Known folders', asks: 'What is it, and does it grow back?', icon: 'book', color: '#78DEC2' },
  { name: 'Live check', asks: 'Is its app open? Anything personal inside?', icon: 'eye', color: '#FFD25A' },
  { name: 'Tiny AI model', asks: 'Does it look like junk or like your work?', icon: 'chip', color: '#9DAEFF' },
]

const SAMPLES: { label: string; icon: IconName; steps: Step[] }[] = [
  { label: 'Xcode build data', icon: 'hammer', steps: [
    { note: 'Not protected', level: null }, { note: 'Rebuilds itself', level: 0 },
    { note: 'Xcode is closed', level: 0 }, { note: 'Nothing to add', level: 0 } ] },
  { label: 'Same data, Xcode open', icon: 'window', steps: [
    { note: 'Not protected', level: null }, { note: 'Rebuilds itself', level: 0 },
    { note: 'Xcode is open', level: 1 }, { note: 'Nothing to add', level: 1 } ] },
  { label: 'Spotify cache', icon: 'drive', steps: [
    { note: 'Not protected', level: null }, { note: 'May hold offline music', level: 1 },
    { note: 'Nothing new', level: 1 }, { note: 'Nothing to add', level: 1 } ] },
  { label: 'Unfamiliar folder of photos', icon: 'folder', steps: [
    { note: 'Not protected', level: null }, { note: 'Not a folder it knows', level: 1 },
    { note: 'Mostly photos', level: 1 }, { note: 'Looks like your work', level: 2 } ] },
  { label: 'Latest iPhone backup', icon: 'phone', steps: [
    { note: 'Not protected', level: null }, { note: 'Your newest backup', level: 2 },
    { note: 'Nothing new', level: 2 }, { note: 'Nothing to add', level: 2 } ] },
  { label: 'SSH keys', icon: 'lock', steps: [
    { note: 'Locked. Stops here.', level: 2 }, { note: 'Skipped', level: null },
    { note: 'Skipped', level: null }, { note: 'Skipped', level: null } ] },
]

const X = [125, 375, 625, 875]
const Y = [190, 115, 40]

function Trail({ steps }: { steps: Step[] }) {
  const points = steps.flatMap((s, i) => (s.level === null ? [] : [{ x: X[i], y: Y[s.level], level: s.level }]))
  const d = points.map((p, i) => (i === 0 ? `M${p.x} ${p.y}` : `H${(points[i - 1].x + p.x) / 2} V${p.y} H${p.x}`)).join(' ')
  return (
    <svg viewBox="0 0 1000 230" className="w-full" aria-hidden="true">
      {VERDICTS.map((v, level) => (
        <g key={v.name}>
          <rect x="0" y={Y[level] - 33} width="1000" height="66" rx="14" fill={v.color} opacity="0.14" />
          <text x="14" y={Y[level] - 12} fill={v.color} fontSize="17" fontWeight="700">{v.name}</text>
        </g>
      ))}
      {X.map((x) => (
        <path key={x} d={`M${x} 8V222`} stroke="#EAF7F4" strokeOpacity="0.14" strokeWidth="2" strokeDasharray="3 7" />
      ))}
      <path className="climb" d={d} pathLength={1} fill="none" stroke="#EAF7F4" strokeWidth="7" strokeLinejoin="round" strokeLinecap="round" />
      {points.map((p, i) => (
        <circle key={p.x} className="pop" style={{ animationDelay: `${0.25 + i * 0.3}s` }}
          cx={p.x} cy={p.y} r={i === points.length - 1 ? 17 : 11}
          fill={VERDICTS[p.level].color} stroke="#082723" strokeWidth="5" />
      ))}
    </svg>
  )
}

export default function Decider() {
  const [active, setActive] = useState(0)
  const sample = SAMPLES[active]
  const final = Math.max(...sample.steps.map((s) => s.level ?? 0)) as Level
  const verdict = VERDICTS[final]

  return (
    <div>
      <div className="flex flex-wrap gap-2" role="group" aria-label="Pick an example">
        {SAMPLES.map((s, i) => (
          <button key={s.label} type="button" onClick={() => setActive(i)} aria-pressed={i === active}
            className={`flex items-center gap-1.5 rounded-full border-2 px-3 py-2 text-xs font-bold transition-colors sm:gap-2 sm:px-4 sm:py-2.5 sm:text-sm ${
              i === active ? 'border-tangerine bg-tangerine text-night' : 'border-paper/25 text-paper hover:border-paper/70'}`}>
            <Icon name={s.icon} className="h-4 w-4" />
            {s.label}
          </button>
        ))}
      </div>

      <div key={active} className="mt-6 rounded-[2rem] bg-deep p-4 sm:mt-8 sm:p-7">
        <ol className="grid gap-3 sm:grid-cols-2 lg:grid-cols-4">
          {GATES.map((gate, i) => {
            const step = sample.steps[i]
            const skipped = step.note === 'Skipped'
            return (
              <li key={gate.name} className={`flex flex-col rounded-3xl bg-theatre p-4 sm:p-5 ${skipped ? 'opacity-40' : ''}`}>
                <span className="grid h-11 w-11 place-items-center rounded-xl text-night sm:h-14 sm:w-14 sm:rounded-2xl" style={{ background: gate.color }}>
                  <Icon name={gate.icon} className="h-5 w-5 sm:h-7 sm:w-7" />
                </span>
                <h3 className="mt-3 text-base font-bold sm:mt-4 sm:text-xl">{gate.name}</h3>
                <p className="mt-1 text-xs text-paper/70 sm:text-sm">{gate.asks}</p>
                <div className="mt-auto pt-4">
                  <p className="pop rounded-xl bg-paper px-3 py-2 text-sm font-bold text-night" style={{ animationDelay: `${0.2 + i * 0.3}s` }}>
                    {step.note}
                  </p>
                </div>
              </li>
            )
          })}
        </ol>
        <div className="mt-6 hidden sm:block">
          <Trail steps={sample.steps} />
        </div>
        <div className="mt-5 flex flex-col items-start gap-3 rounded-3xl p-4 text-night sm:flex-row sm:items-center sm:gap-5 sm:p-5" style={{ background: verdict.color }} role="status">
          <span className="grid h-12 w-12 shrink-0 place-items-center rounded-full bg-night text-paper sm:h-14 sm:w-14">
            <Icon name={verdict.icon} className="h-6 w-6 sm:h-7 sm:w-7" />
          </span>
          <p className="font-display text-2xl font-extrabold sm:text-3xl">{verdict.name}</p>
          <p className="text-sm font-semibold sm:ml-auto sm:text-base">{sample.steps[0].level === 2 ? 'It cannot even be ticked.' : verdict.line}</p>
        </div>
      </div>
    </div>
  )
}
