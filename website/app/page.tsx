import Image from 'next/image'
import Decider from './components/Decider'
import HeroScene from './components/HeroScene'
import Icon, { GitHubIcon, type IconName } from './components/Icon'
import Screens from './components/Screens'

const REPO = 'https://github.com/keshavgarg24/diskectomy'
const DOWNLOAD = `${REPO}/releases/latest/download/Diskectomy-1.1.0-universal.zip`

const NAV: { href: string; label: string; icon: IconName }[] = [
  { href: '#decides', label: 'How it decides', icon: 'checks' },
  { href: '#finds', label: 'What it finds', icon: 'grid' },
  { href: '#screens', label: 'See the app', icon: 'window' },
  { href: '#install', label: 'How to install', icon: 'open' },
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

function Nav() {
  return (
    <header className="sticky top-0 z-50 bg-theatre">
      <nav className="wrap flex h-16 items-center justify-between" aria-label="Main">
        <a href="#top" className="flex items-center gap-2.5 font-display text-xl font-extrabold text-paper" aria-label="Diskectomy, back to top">
          <Image src="/logo.svg" alt="" width={48} height={48} className="-mx-1 h-12 w-12" unoptimized />
          <span className="hidden min-[430px]:inline">Diskectomy</span>
        </a>
        <div className="flex items-center gap-0.5 sm:gap-1">
          {NAV.map((item) => (
            <NavIcon key={item.href} href={item.href} label={item.label} className="hidden min-[400px]:grid"><Icon name={item.icon} /></NavIcon>
          ))}
          <NavIcon href={REPO} label="GitHub" className="hidden min-[360px]:grid"><GitHubIcon /></NavIcon>
          <a href={DOWNLOAD} aria-label="Download for Mac"
            className="ml-1.5 grid h-10 w-10 place-items-center rounded-full bg-tangerine text-night transition-transform hover:scale-110 sm:h-11 sm:w-11">
            <Icon name="download" />
          </a>
        </div>
      </nav>
    </header>
  )
}

function Hero() {
  return (
    <section id="top" className="overflow-hidden bg-theatre text-paper">
      <div className="wrap grid items-center gap-10 pb-16 pt-10 lg:grid-cols-[1fr_1.05fr] lg:pb-24 lg:pt-14">
        <div>
          <h1 className="text-4xl font-extrabold leading-[0.98] min-[480px]:text-5xl lg:text-7xl">A quick snip for your Mac&rsquo;s junk.</h1>
          <p className="mt-6 max-w-md text-xl leading-relaxed text-paper/80">
            Diskectomy finds the buildup on your Mac, tells you what is safe to cut, and writes down everything it removes.
          </p>
          <div className="mt-9">
            <a href={DOWNLOAD} className="btn bg-tangerine text-night">
              <Icon name="download" className="h-5 w-5" />
              Download for Mac
            </a>
          </div>
          <p className="mt-6 text-sm font-semibold text-mint">macOS 13 or newer, on Apple silicon and Intel</p>
        </div>
        <HeroScene />
      </div>
    </section>
  )
}

const SLICES = [
  { label: 'App caches', color: '#FF6F61', grow: 22 },
  { label: 'Build data', color: '#FF8A3D', grow: 20 },
  { label: 'Package downloads', color: '#FFD25A', grow: 15 },
  { label: 'Old backups', color: '#9DAEFF', grow: 18 },
  { label: 'Logs', color: '#7FD4F0', grow: 9 },
  { label: 'Hidden app data', color: '#FFA8C5', grow: 16 },
]

function Opened() {
  return (
    <section className="bg-paper py-20 sm:py-28" aria-labelledby="opened">
      <div className="wrap">
        <h2 id="opened" className="title max-w-3xl">We open up &ldquo;System Data&rdquo;.</h2>
        <p className="mt-5 max-w-xl text-lg">macOS shows it as one grey lump. Here is the kind of thing that can be inside.</p>

        <div className="mt-12" aria-hidden="true">
          <div className="grid h-20 place-items-center rounded-2xl border-2 border-night bg-[#C3CCCA] font-display text-2xl font-extrabold">
            System Data
          </div>
          <svg viewBox="0 0 100 14" preserveAspectRatio="none" className="h-14 w-full">
            <path d="M0 0 L2 14 M100 0 L98 14 M50 0 V14" stroke="#0A1F1C" strokeWidth="2" strokeDasharray="4 5" fill="none" vectorEffect="non-scaling-stroke" />
          </svg>
        </div>
        <ul className="flex flex-col gap-2 lg:flex-row">
          {SLICES.map((s) => (
            <li key={s.label} style={{ flexGrow: s.grow, background: s.color }}
              className="flex min-h-16 items-center justify-center rounded-2xl border-2 border-night px-3 text-center font-bold lg:h-40 lg:basis-0 lg:items-end lg:pb-4">
              {s.label}
            </li>
          ))}
        </ul>
        <p className="mt-4 text-sm font-semibold text-night/60">An illustration. The mix on your Mac will differ.</p>
      </div>
    </section>
  )
}

const SIGNALS: { label: string; hint: string; icon: IconName; color: string }[] = [
  { label: 'Name', hint: 'cache, backup, config', icon: 'name', color: '#FF6F61' },
  { label: 'Place', hint: 'Caches or Documents', icon: 'pin', color: '#FFD25A' },
  { label: 'File types', hint: 'temp files or photos', icon: 'files', color: '#78DEC2' },
  { label: 'Age', hint: 'untouched or fresh', icon: 'clock', color: '#FFA8C5' },
]

function ModelGraphic() {
  return (
    <div className="mt-6 grid items-center gap-5 rounded-[2rem] bg-deep p-5 sm:gap-6 sm:p-10 lg:grid-cols-[1fr_auto_1fr]">
      <ul className="grid gap-3">
        {SIGNALS.map((s) => (
          <li key={s.label} className="flex items-center gap-4 rounded-2xl bg-theatre p-3">
            <span className="grid h-12 w-12 shrink-0 place-items-center rounded-xl text-night" style={{ background: s.color }}>
              <Icon name={s.icon} />
            </span>
            <span><strong className="block text-lg">{s.label}</strong><span className="text-sm text-paper/70">{s.hint}</span></span>
          </li>
        ))}
      </ul>
      <svg viewBox="0 0 90 260" className="mx-auto hidden h-64 w-24 lg:block" aria-hidden="true">
        {[[30, '#FF6F61'], [96, '#FFD25A'], [164, '#78DEC2'], [230, '#FFA8C5']].map(([y, c]) => (
          <path key={y} d={`M0 ${y} C50 ${y} 40 130 88 130`} stroke={String(c)} strokeWidth="5" fill="none" strokeLinecap="round" />
        ))}
      </svg>
      <div className="text-center">
        <svg viewBox="0 0 300 175" className="mx-auto w-full max-w-sm" role="img" aria-label="A dial running from looks like your work to looks like junk">
          <path d="M30 150 A120 120 0 0 1 90 46" stroke="#9DAEFF" strokeWidth="30" fill="none" />
          <path d="M96 43 A120 120 0 0 1 204 43" stroke="#FFD25A" strokeWidth="30" fill="none" />
          <path d="M210 46 A120 120 0 0 1 270 150" stroke="#78DEC2" strokeWidth="30" fill="none" />
          <path d="M150 150 L90 82" stroke="#EAF7F4" strokeWidth="9" strokeLinecap="round" />
          <circle cx="150" cy="150" r="17" fill="#FF8A3D" />
        </svg>
        <p className="mx-auto flex max-w-sm justify-between text-sm font-bold">
          <span className="text-iris">Looks like your work</span>
          <span className="text-mint">Looks like junk</span>
        </p>
        <p className="mx-auto mt-5 max-w-sm text-paper/80">
          A very small model that runs on your Mac. It can raise caution, but it never ticks anything for you.
        </p>
      </div>
    </div>
  )
}

function Decides() {
  return (
    <section id="decides" className="bg-theatre py-20 text-paper sm:py-28">
      <div className="wrap">
        <h2 className="title max-w-3xl">Four checks before the cut.</h2>
        <p className="mt-5 max-w-2xl text-lg text-paper/80">
          Pick something and follow it through. The line can climb toward <strong className="text-iris">Keep</strong>, but a later check never brings it back down.
        </p>
        <div className="mt-10"><Decider /></div>
        <h3 className="mt-16 text-2xl font-extrabold sm:text-3xl lg:text-4xl">What the tiny model looks at</h3>
        <ModelGraphic />
      </div>
    </section>
  )
}

const FINDS: { name: string; icon: IconName; color: string }[] = [
  { name: 'App caches', icon: 'drive', color: '#FF6F61' },
  { name: 'Xcode and Simulator', icon: 'hammer', color: '#9DAEFF' },
  { name: 'Package downloads', icon: 'box', color: '#FFD25A' },
  { name: 'Caches hidden in app data', icon: 'hidden', color: '#78DEC2' },
  { name: 'Sandboxed app caches', icon: 'sandbox', color: '#FFA8C5' },
  { name: 'Other tool caches', icon: 'wrench', color: '#7FD4F0' },
  { name: 'Logs', icon: 'log', color: '#78DEC2' },
  { name: 'Mail attachment copies', icon: 'mail', color: '#FF8A3D' },
  { name: 'Installers in Downloads', icon: 'installer', color: '#9DAEFF' },
  { name: 'iPhone and iPad backups', icon: 'phone', color: '#FF6F61' },
  { name: 'Project build folders', icon: 'folder', color: '#FFD25A' },
  { name: 'Device updates and emulators', icon: 'phone', color: '#7FD4F0' },
  { name: 'Local AI models', icon: 'drive', color: '#78DEC2' },
  { name: 'Old and duplicate downloads', icon: 'files', color: '#FF8A3D' },
  { name: 'Unpacked archives', icon: 'box', color: '#9DAEFF' },
  { name: 'Old screen captures', icon: 'window', color: '#FF6F61' },
  { name: 'Trash', icon: 'trash', color: '#FFA8C5' },
]

const KNOWS: { title: string; body: string; icon: IconName; color: string }[] = [
  { title: 'What it is', body: 'A plain name and description for each item, and why it is on your Mac.', icon: 'name', color: '#FFD25A' },
  { title: 'When it was used', body: 'When it last changed, and which app it belongs to. If macOS did not record something, the app says so.', icon: 'clock', color: '#78DEC2' },
  { title: 'Should it go', body: 'What happens if you remove it, how to get it back, and when to keep it.', icon: 'check', color: '#FFA8C5' },
]

function Knows() {
  return (
    <section id="knows" className="bg-paper py-20 sm:py-28" aria-labelledby="knows-title">
      <div className="wrap">
        <h2 id="knows-title" className="title max-w-3xl">Know it before you cut it.</h2>
        <ul className="mt-12 grid gap-4 lg:grid-cols-3">
          {KNOWS.map((k) => (
            <li key={k.title} className="rounded-3xl border-2 border-night p-6" style={{ background: k.color }}>
              <span className="grid h-16 w-16 place-items-center rounded-2xl bg-night text-paper"><Icon name={k.icon} className="h-8 w-8" /></span>
              <h3 className="mt-6 text-2xl font-extrabold">{k.title}</h3>
              <p className="mt-2 font-medium">{k.body}</p>
            </li>
          ))}
        </ul>
      </div>
    </section>
  )
}

function Finds() {
  return (
    <section id="finds" className="bg-sun py-20 sm:py-28">
      <div className="wrap">
        <h2 className="title">What goes under the lamp.</h2>
        <ul className="mt-12 grid grid-cols-2 gap-3 sm:grid-cols-3 sm:gap-4 lg:grid-cols-4">
          {FINDS.map((f) => (
            <li key={f.name} className="flex flex-col items-center gap-3 rounded-3xl border-2 border-night bg-paper px-2 py-5 text-center sm:gap-4 sm:px-3 sm:py-7">
              <span className="grid h-16 w-16 place-items-center rounded-full border-2 border-night sm:h-20 sm:w-20" style={{ background: f.color }}>
                <Icon name={f.icon} className="h-7 w-7 sm:h-9 sm:w-9" />
              </span>
              <span className="text-sm font-bold leading-tight sm:text-base lg:text-lg">{f.name}</span>
            </li>
          ))}
        </ul>
      </div>
    </section>
  )
}

function AppScreens() {
  return (
    <section id="screens" className="bg-tangerine py-20 sm:py-28">
      <div className="wrap">
        <h2 className="title mb-10 text-center">Look around the theatre.</h2>
        <Screens />
      </div>
    </section>
  )
}

const PROMISES: { title: string; body: string; icon: IconName; color: string }[] = [
  { title: 'You sign first', body: 'You see the full list before anything is removed.', icon: 'list', color: '#78DEC2' },
  { title: 'Change your mind', body: 'Removed items can be restored for 30 days. Pick another period, or delete at once. Space is freed when they are deleted for good.', icon: 'trash', color: '#FFD25A' },
  { title: 'Stays on your Mac', body: 'Your files and history are never sent anywhere. It only asks GitHub whether a new version exists, and you can turn that off.', icon: 'offline', color: '#FFA8C5' },
  { title: 'Keeps notes', body: 'Search, chart and export everything that was removed.', icon: 'clock', color: '#9DAEFF' },
]

function Promises() {
  return (
    <section className="bg-paper py-20 sm:py-28" aria-labelledby="promises">
      <div className="wrap">
        <h2 id="promises" className="title">Good bedside manner.</h2>
        <ul className="mt-12 grid gap-4 sm:grid-cols-2 lg:grid-cols-4">
          {PROMISES.map((p) => (
            <li key={p.title} className="rounded-3xl border-2 border-night p-5 sm:p-6" style={{ background: p.color }}>
              <span className="grid h-14 w-14 place-items-center rounded-2xl bg-night text-paper sm:h-16 sm:w-16">
                <Icon name={p.icon} className="h-7 w-7 sm:h-8 sm:w-8" />
              </span>
              <h3 className="mt-6 text-xl font-extrabold leading-tight sm:mt-8 sm:text-2xl">{p.title}</h3>
              <p className="mt-2 text-sm font-medium sm:text-base">{p.body}</p>
            </li>
          ))}
        </ul>
      </div>
    </section>
  )
}

const STEPS: { title: string; body: string; icon: IconName }[] = [
  { title: 'Download and unzip', body: 'Get the zip and open it.', icon: 'download' },
  { title: 'Move to Applications', body: 'Drag Diskectomy into your Applications folder.', icon: 'folder' },
  { title: 'Allow the first open', body: 'The app is not notarised by Apple, so macOS stops it once. On macOS 15 or newer, go to System Settings, Privacy & Security, then Open Anyway. On macOS 13 or 14, right-click the app and choose Open.', icon: 'check' },
]

function Install() {
  return (
    <section id="install" className="bg-mint py-20 sm:py-28">
      <div className="wrap">
        <h2 className="title text-center">Book your Mac in.</h2>
        <ol className="mt-12 grid gap-5 lg:grid-cols-3">
          {STEPS.map((step, i) => (
            <li key={step.title} className="relative rounded-3xl border-2 border-night bg-paper p-5 sm:p-7">
              <div className="flex items-center justify-between">
                <span className="grid h-14 w-14 place-items-center rounded-2xl border-2 border-night bg-sun sm:h-16 sm:w-16">
                  <Icon name={step.icon} className="h-7 w-7 sm:h-8 sm:w-8" />
                </span>
                <span className="font-display text-5xl font-extrabold text-scrub sm:text-6xl" aria-hidden="true">{i + 1}</span>
              </div>
              <h3 className="mt-5 text-xl font-extrabold sm:mt-6 sm:text-2xl">{step.title}</h3>
              <p className="mt-2 text-sm leading-relaxed sm:text-base">{step.body}</p>
            </li>
          ))}
        </ol>
        <div className="mt-14 text-center">
          <a href={DOWNLOAD} className="btn bg-tangerine px-7 py-4 sm:px-10 sm:py-5 sm:text-xl">
            <Icon name="download" className="h-6 w-6" />
            Download for Mac
          </a>
        </div>
      </div>
    </section>
  )
}

function Footer() {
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
        </div>
      </div>
    </footer>
  )
}

export default function Home() {
  return (
    <>
      <Nav />
      <main>
        <Hero />
        <Opened />
        <Knows />
        <Decides />
        <Finds />
        <AppScreens />
        <Promises />
        <Install />
      </main>
      <Footer />
    </>
  )
}
