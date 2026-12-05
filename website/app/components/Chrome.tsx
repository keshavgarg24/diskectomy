import Image from 'next/image'
import { COFFEE, DOWNLOAD, REPO } from '../site'
import Icon, { GitHubIcon, type IconName } from './Icon'

const NAV: { href: string; label: string; icon: IconName }[] = [
  { href: '/#decides', label: 'How it decides', icon: 'checks' },
  { href: '/#finds', label: 'What it finds', icon: 'grid' },
  { href: '/#screens', label: 'See the app', icon: 'window' },
  { href: '/#install', label: 'How to install', icon: 'open' },
  { href: '/releases', label: 'Releases', icon: 'clock' },
]

function NavIcon({ href, label, children, className = '' }: { href: string; label: string; children: React.ReactNode; className?: string }) {
  return (
    <a href={href} aria-label={label}
      className={`group relative grid h-10 w-10 place-items-center rounded-full text-paper transition-colors hover:bg-paper hover:text-night sm:h-11 sm:w-11 ${className}`}>
      {children}
      <span className="pointer-events-none absolute top-full mt-2 whitespace-nowrap rounded-lg bg-night px-2.5 py-1 text-xs font-bold text-paper opacity-0 transition-opacity group-hover:opacity-100 group-focus-visible:opacity-100">
        {label}
      </span>
    </a>
  )
}

export function Nav() {
  return (
    <header className="sticky top-0 z-50 bg-theatre">
      <nav className="wrap flex h-16 items-center justify-between" aria-label="Main">
        <a href="/" className="flex items-center gap-2.5 font-display text-xl font-extrabold text-paper" aria-label="Diskectomy home">
          <Image src="/logo.svg" alt="" width={48} height={48} className="-mx-1 h-12 w-12" unoptimized />
          <span className="hidden min-[430px]:inline">Diskectomy</span>
        </a>
        <div className="flex items-center gap-0.5 sm:gap-1">
          {NAV.map((item) => (
            <NavIcon key={item.href} href={item.href} label={item.label} className="hidden min-[560px]:grid"><Icon name={item.icon} /></NavIcon>
          ))}
          <NavIcon href={REPO} label="GitHub" className="hidden min-[360px]:grid"><GitHubIcon /></NavIcon>
          <NavIcon href={COFFEE} label="Buy me a coffee"><Icon name="coffee" /></NavIcon>
          <a href={DOWNLOAD} aria-label="Download for Mac"
            className="ml-1.5 grid h-10 w-10 place-items-center rounded-full bg-tangerine text-night transition-transform hover:scale-110 sm:h-11 sm:w-11">
            <Icon name="download" />
          </a>
        </div>
      </nav>
    </header>
  )
}

export function Footer() {
  const link = 'flex items-center gap-2 rounded-full border-2 border-paper/30 px-5 py-2.5 font-bold transition-colors hover:border-tangerine hover:text-tangerine'
  return (
    <footer className="bg-night py-12 text-paper">
      <div className="wrap flex flex-col items-center justify-between gap-6 md:flex-row">
        <div className="flex items-center gap-3">
          <Image src="/logo.svg" alt="" width={64} height={64} className="h-16 w-16" unoptimized />
          <p>
            <strong className="block font-display text-xl">Diskectomy</strong>
            <span className="text-paper/70">Made by Keshav Garg. Say hello:</span>
          </p>
        </div>
        <div className="flex flex-wrap justify-center gap-3">
          <a href="https://keshavgarg.com" className={link}><Icon name="open" className="h-5 w-5" />keshavgarg.com</a>
          <a href="https://github.com/keshavgarg24" className={link}><GitHubIcon className="h-5 w-5" />keshavgarg24</a>
          <a href={COFFEE} className={link}><Icon name="coffee" className="h-5 w-5" />Buy me a coffee</a>
          <a href="/releases" className={link}><Icon name="clock" className="h-5 w-5" />Releases</a>
        </div>
      </div>
    </footer>
  )
}
