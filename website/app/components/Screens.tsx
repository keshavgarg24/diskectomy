'use client'

import Image from 'next/image'
import { useState } from 'react'
import Icon, { type IconName } from './Icon'

const SCREENS: { id: string; name: string; icon: IconName; caption: string }[] = [
  { id: 'overview', name: 'Overview', icon: 'pulse', caption: 'A check-up of your disk, with how much can safely come off.' },
  { id: 'clean', name: 'Clean up', icon: 'scissors', caption: 'Junk grouped by kind, each bar coloured by verdict.' },
  { id: 'detail', name: 'Item details', icon: 'name', caption: 'What each item is, and whether to remove it.' },
  { id: 'map', name: 'Storage map', icon: 'pie', caption: 'Rings or blocks. Bigger shape, more space.' },
  { id: 'reports', name: 'Reports', icon: 'chart', caption: 'Space by kind, age and size.' },
  { id: 'history', name: 'History', icon: 'clock', caption: 'Every removal, and what it freed.' },
]

export default function Screens() {
  const [active, setActive] = useState(SCREENS[0])

  return (
    <div>
      <div className="flex flex-wrap justify-center gap-2" role="group" aria-label="Choose a screen">
        {SCREENS.map((s) => (
          <button key={s.id} type="button" onClick={() => setActive(s)} aria-pressed={s.id === active.id}
            className={`flex items-center gap-1.5 rounded-full border-2 border-night px-3.5 py-2 text-xs font-bold transition-colors sm:gap-2 sm:px-5 sm:py-2.5 sm:text-sm ${
              s.id === active.id ? 'bg-night text-paper' : 'hover:bg-night/10'}`}>
            <Icon name={s.icon} className="h-4 w-4" />
            {s.name}
          </button>
        ))}
      </div>

      <figure className="mx-auto mt-8 max-w-5xl">
        <div className="overflow-hidden rounded-2xl border-2 border-night bg-night shadow-[0_14px_0_rgba(10,31,28,0.35)]">
          <div className="flex gap-1.5 px-4 py-3" aria-hidden="true">
            <span className="h-3 w-3 rounded-full bg-coral" />
            <span className="h-3 w-3 rounded-full bg-sun" />
            <span className="h-3 w-3 rounded-full bg-mint" />
          </div>
          <div className="relative aspect-[31/20]">
            {SCREENS.map((s, i) => (
              <Image key={s.id} src={`/images/app-${s.id}.jpg`} alt={`The ${s.name} screen in Diskectomy`}
                fill sizes="(max-width: 1100px) 100vw, 1024px" quality={90} priority={i === 0}
                className={s.id === active.id ? 'opacity-100' : 'opacity-0'} aria-hidden={s.id !== active.id} />
            ))}
          </div>
        </div>
        <figcaption className="mt-8 text-center text-lg font-semibold">{active.caption}</figcaption>
      </figure>
    </div>
  )
}
