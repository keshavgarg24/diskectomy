import HeroScene from './components/HeroScene'

const REPO = 'https://github.com/keshavgarg24/diskectomy'
const DOWNLOAD = 'https://github.com/keshavgarg24/diskectomy/releases/latest/download/Diskectomy-1.0.0-universal.zip'

// ─── Nav ────────────────────────────────────────────────────────────────────

function Nav() {
  return (
    <nav className="sticky top-0 z-50 border-b border-line bg-canvas/95 backdrop-blur-sm">
      <div className="wrap flex items-center justify-between h-14">
        <a href="#top" className="flex items-center gap-2 text-ink font-semibold hover:no-underline">
          <svg viewBox="0 0 36 36" className="w-7 h-7" aria-hidden="true">
            <circle cx="18" cy="18" r="16" fill="#182422" stroke="#2C3E3A" strokeWidth="1.5" />
            <path d="M18 18 L30 14 C33 17 33 22 29 24 Z" fill="#35C2A6" opacity=".9" />
            <circle cx="18" cy="18" r="6" fill="#0F1716" stroke="#2C3E3A" strokeWidth="1.5" />
            <circle cx="18" cy="18" r="2.5" fill="#35C2A6" />
          </svg>
          Diskectomy
        </a>
        <div className="hidden sm:flex items-center gap-6 text-sm text-muted">
          <a href="#how-it-works" className="hover:text-ink transition-colors">How it works</a>
          <a href="#the-algorithm" className="hover:text-ink transition-colors">The algorithm</a>
          <a href="#download" className="hover:text-ink transition-colors">Download</a>
          <a href={REPO} className="hover:text-ink transition-colors" target="_blank" rel="noopener">GitHub</a>
          <a href={DOWNLOAD} className="btn-primary text-xs py-2 px-4">
            Download for Mac
          </a>
        </div>
        <a href={DOWNLOAD} className="sm:hidden btn-primary text-xs py-2 px-4">Download</a>
      </div>
    </nav>
  )
}

// ─── Hero ────────────────────────────────────────────────────────────────────

function Hero() {
  return (
    <section id="top" className="py-20 border-b border-line">
      <div className="wrap grid lg:grid-cols-2 gap-12 items-center">
        <div>
          <p className="section-label">macOS storage surgery</p>
          <h1 className="text-5xl font-bold text-ink mb-5 leading-tight">
            A quick snip for your&nbsp;Mac&rsquo;s junk.
          </h1>
          <p className="text-lg text-muted leading-relaxed mb-8 max-w-lg">
            Diskectomy is outpatient storage surgery for macOS. It finds the caches, build artefacts and other debris
            macOS cannot clean itself, tells you exactly what is safe to cut, and writes down everything it removes.
          </p>
          <div className="flex flex-wrap gap-3 mb-6">
            <a href={DOWNLOAD} className="btn-primary">
              <svg viewBox="0 0 20 20" className="w-4 h-4" fill="currentColor" aria-hidden="true">
                <path d="M10 2a1 1 0 011 1v8.586l2.293-2.293a1 1 0 111.414 1.414l-4 4a1 1 0 01-1.414 0l-4-4a1 1 0 111.414-1.414L9 11.586V3a1 1 0 011-1z"/>
                <path d="M3 15a1 1 0 011-1h12a1 1 0 110 2H4a1 1 0 01-1-1z"/>
              </svg>
              Download for Mac
            </a>
            <a href="#how-it-works" className="btn-ghost">See how it works</a>
          </div>
          <p className="text-xs text-muted">
            macOS 13 Ventura or newer &middot; Universal build (Apple silicon + Intel) &middot; 1.5&thinsp;MB
          </p>
        </div>
        <div>
          <HeroScene />
        </div>
      </div>
    </section>
  )
}

// ─── Problem ─────────────────────────────────────────────────────────────────

function Problem() {
  const items = [
    {
      title: 'System Data is a black box',
      body: 'macOS System Information shows gigabytes marked "System Data" with no breakdown and no way in. Most of it is caches, build artefacts and old backups. The OS won’t tell you that.',
    },
    {
      title: 'Build tools pile up quietly',
      body: 'Xcode’s DerivedData, node_modules, Python virtualenvs and Rust target/ directories grow every build. They’re safe to delete but scattered across your disk with no single tool to track them.',
    },
    {
      title: 'App caches go unnoticed',
      body: 'Media apps, browsers and cloud-sync clients cache gigabytes that are never cleared by default. Individually each is small. Add them up and you’re looking at 5–20 GB on most active machines.',
    },
  ]

  return (
    <section className="py-16 border-b border-line">
      <div className="wrap">
        <p className="section-label">The problem</p>
        <h2 className="text-3xl font-bold text-ink mb-10">
          macOS doesn&rsquo;t clean up after itself.
        </h2>
        <div className="grid md:grid-cols-3 gap-6">
          {items.map((item) => (
            <div key={item.title} className="bg-surface border border-line rounded-xl p-6">
              <h3 className="text-base font-semibold text-ink mb-2">{item.title}</h3>
              <p className="text-sm text-muted leading-relaxed">{item.body}</p>
            </div>
          ))}
        </div>
      </div>
    </section>
  )
}

// ─── How it works ─────────────────────────────────────────────────────────────

const LAYERS = [
  {
    num: '01',
    name: 'Protection Wall',
    sub: 'PathGuard',
    color: '#FF8A80',
    bg: 'rgba(255,138,128,.12)',
    output: 'Blocked — cannot be selected',
    body: 'A hard blocklist seals the paths that must never be touched — your Keychain, SSH keys, iCloud Drive, Messages history, Calendars, contacts and macOS’s privacy database. These are locked out before the scan starts. No other layer can override a wall block.',
  },
  {
    num: '02',
    name: 'Known Locations',
    sub: 'Catalogue',
    color: '#35C2A6',
    bg: 'rgba(53,194,166,.12)',
    output: 'Initial verdict (remove / review / keep)',
    body: 'Forty-plus macOS and third-party paths are catalogued with their expected content, their default verdict and what happens when you delete them. Xcode’s DerivedData grows back when you next build. Homebrew’s download cache is safe to clear. The catalogue knows.',
  },
  {
    num: '03',
    name: 'Live Evidence',
    sub: 'ContentProfile',
    color: '#F0A640',
    bg: 'rgba(240,166,64,.12)',
    output: 'May escalate verdict toward ‘check first’',
    ratchet: true,
    body: 'The app samples each folder’s contents and checks the running system: is the owning app open right now? Are there credential files, SSH keys or Git repositories inside? Is more than 40 % of the folder documents, photos or media? Any match escalates the verdict.',
  },
  {
    num: '04',
    name: 'The Model',
    sub: 'JunkModel',
    color: '#9FB0E0',
    bg: 'rgba(159,176,224,.12)',
    output: 'May escalate verdict — advisory only',
    ratchet: true,
    body: 'A tiny offline classifier — 26 numerical features, one logistic regression, runs in microseconds, needs no network. It reads the path name, folder location, content breakdown and modification age to estimate whether this looks like disposable data or something you created.',
  },
]

function HowItWorks() {
  return (
    <section id="how-it-works" className="py-20 border-b border-line">
      <div className="wrap">
        <p className="section-label">The operation</p>
        <h2 className="text-3xl font-bold text-ink mb-3">Four checks. One direction.</h2>
        <p className="text-muted text-lg mb-12 max-w-2xl">
          Every file and folder passes through four layers in order. Each layer can only make a verdict{' '}
          <em className="not-italic text-ink">more cautious</em> — never less.
        </p>

        <div className="grid lg:grid-cols-[1fr_320px] gap-12 items-start">
          {/* Pipeline */}
          <div>
            {LAYERS.map((layer, i) => (
              <div key={layer.num}>
                {layer.ratchet && (
                  <div className="flex items-center gap-3 my-1 ml-6">
                    <div className="w-px h-8 bg-line" />
                    <span className="text-xs text-muted font-mono">↑ can only escalate</span>
                  </div>
                )}
                {!layer.ratchet && i > 0 && <div className="pipeline-connector ml-6 my-0" />}
                <div className="layer-card" style={{ borderLeftColor: layer.color, borderLeftWidth: 3 }}>
                  <div className="flex items-start gap-4">
                    <span
                      className="shrink-0 w-9 h-9 rounded-lg flex items-center justify-center text-xs font-mono font-bold"
                      style={{ background: layer.bg, color: layer.color }}
                    >
                      {layer.num}
                    </span>
                    <div className="flex-1 min-w-0">
                      <div className="flex items-center gap-2 mb-1">
                        <h3 className="text-base font-semibold text-ink">{layer.name}</h3>
                        <code className="text-xs text-muted bg-raised px-1.5 py-0.5 rounded">{layer.sub}</code>
                      </div>
                      <p className="text-sm text-muted leading-relaxed mb-3">{layer.body}</p>
                      <div
                        className="inline-flex items-center gap-1.5 text-xs font-mono px-2.5 py-1 rounded-full"
                        style={{ background: layer.bg, color: layer.color }}
                      >
                        {layer.output}
                      </div>
                    </div>
                  </div>
                </div>
              </div>
            ))}
            <div className="pipeline-connector ml-6 my-0" />
            <div className="bg-surface border border-line rounded-xl p-5 ml-0">
              <p className="text-sm font-semibold text-ink mb-1">Final verdict</p>
              <p className="text-xs text-muted">The most cautious result from all four layers is what you see.</p>
            </div>
          </div>

          {/* Safety guarantee callout */}
          <div className="lg:sticky lg:top-20">
            <div className="bg-surface border border-line rounded-xl p-6">
              <p className="section-label mb-3">The one-way ratchet</p>
              <div className="flex flex-col gap-2 mb-5">
                {[
                  { label: 'Safe to remove', color: '#35C2A6', bg: 'rgba(53,194,166,.15)' },
                  { label: 'Check first', color: '#F0A640', bg: 'rgba(240,166,64,.15)' },
                  { label: 'Keep', color: '#9FB0E0', bg: 'rgba(159,176,224,.15)' },
                ].map((v, i) => (
                  <div key={v.label} className="flex items-center gap-2">
                    {i > 0 && (
                      <div className="absolute ml-2.5 -mt-5 h-5 w-px bg-line" />
                    )}
                    <span
                      className="text-xs font-semibold px-2.5 py-1 rounded-full"
                      style={{ background: v.bg, color: v.color }}
                    >
                      {v.label}
                    </span>
                    {i < 2 && <span className="text-line text-xs ml-auto">↓ only</span>}
                  </div>
                ))}
              </div>
              <p className="text-xs text-muted leading-relaxed">
                Layers 3 and 4 can only move a verdict <strong className="text-ink">toward Keep</strong>, never toward
                Remove. No model guess can pre-select a file. Only catalogue entries the app knows with certainty grow
                back are ever pre-selected.
              </p>
            </div>

            <div className="mt-4 bg-surface border border-line rounded-xl p-6">
              <p className="section-label mb-3">About the model</p>
              <p className="text-xs text-muted leading-relaxed">
                26 features &rarr; one logistic regression &rarr; a probability score. Runs in{' '}
                <strong className="text-ink">microseconds</strong>, offline, no network, no framework. Every feature
                contribution is a number you can inspect. Trained on synthetic archetypes, so it&rsquo;s advisory only
                — the catalogue and evidence layers do the heavy lifting.
              </p>
            </div>
          </div>
        </div>
      </div>
    </section>
  )
}

// ─── Algorithm detail ─────────────────────────────────────────────────────────

function TheAlgorithm() {
  const features = [
    { group: 'Name signals', items: ['cache', 'log', 'tmp / temp', 'build / dist / derived', 'backup / archive', 'document / project / photo', 'profile / storage / database', 'config / preference / settings'] },
    { group: 'Location signals', items: ['parent folder is Caches or .cache', 'parent folder is Logs', 'inside Downloads', 'inside Documents / Desktop / Pictures', 'inside Library/Application Support', 'name starts with a dot (hidden)'] },
    { group: 'Content signals', items: ['share of cache-like files', 'share of documents', 'share of media', 'share of source code', 'share of databases', 'share of installers', 'contains credential-named files', 'contains a Git repository', 'has macOS Cache xattr tag'] },
    { group: 'Age signals', items: ['modified more than 90 days ago', 'modified in the last 7 days'] },
  ]

  return (
    <section id="the-algorithm" className="py-20 border-b border-line bg-surface/30">
      <div className="wrap">
        <p className="section-label">The model</p>
        <h2 className="text-3xl font-bold text-ink mb-3">26 features. One equation.</h2>
        <p className="text-muted text-lg mb-12 max-w-2xl">
          The logistic regression reads these signals to estimate whether a folder looks like disposable data or
          something you created. It runs in microseconds with no network access.
        </p>

        <div className="grid sm:grid-cols-2 lg:grid-cols-4 gap-6 mb-12">
          {features.map((group) => (
            <div key={group.group} className="bg-surface border border-line rounded-xl p-5">
              <p className="text-xs font-semibold text-muted uppercase tracking-wider mb-3">{group.group}</p>
              <ul className="space-y-1.5">
                {group.items.map((item) => (
                  <li key={item} className="text-xs text-muted flex items-start gap-2">
                    <span className="text-line mt-0.5 shrink-0">—</span>
                    <span>{item}</span>
                  </li>
                ))}
              </ul>
            </div>
          ))}
        </div>

        {/* Verdict types */}
        <p className="section-label mb-6">The three outcomes</p>
        <div className="grid md:grid-cols-3 gap-6">
          {[
            {
              verdict: 'Safe to remove',
              color: '#35C2A6',
              bg: 'rgba(53,194,166,.12)',
              border: 'rgba(53,194,166,.3)',
              selected: true,
              desc: 'Pre-selected for you. This matches a catalogue entry the app knows with certainty grows back — Xcode build data, app caches, Homebrew downloads. No live check raised a concern and the app is not running.',
              example: 'Xcode DerivedData: 4.2 GB',
            },
            {
              verdict: 'Check first',
              color: '#F0A640',
              bg: 'rgba(240,166,64,.12)',
              border: 'rgba(240,166,64,.3)',
              selected: false,
              desc: 'Worth reviewing before you cut. The app found the owning app is open, the content looks unusual, or no catalogue entry exists and the evidence layer escalated the verdict.',
              example: 'Spotify cache: 4.1 GB (app open)',
            },
            {
              verdict: 'Keep',
              color: '#9FB0E0',
              bg: 'rgba(159,176,224,.12)',
              border: 'rgba(159,176,224,.3)',
              selected: false,
              desc: 'Protected. Either the path is in the hard wall, or the evidence found a Git repository, documents, media, or credential files inside — anything that suggests real, non-regenerable content.',
              example: '~/Projects: Git repo inside',
            },
          ].map((v) => (
            <div
              key={v.verdict}
              className="rounded-xl p-6"
              style={{ background: v.bg, border: `1px solid ${v.border}` }}
            >
              <div className="flex items-center justify-between mb-3">
                <span className="text-sm font-semibold" style={{ color: v.color }}>{v.verdict}</span>
                {v.selected && (
                  <span className="text-xs text-muted bg-surface/50 px-2 py-0.5 rounded">pre-selected</span>
                )}
              </div>
              <p className="text-sm text-muted leading-relaxed mb-4">{v.desc}</p>
              <code className="text-xs text-muted font-mono">{v.example}</code>
            </div>
          ))}
        </div>
      </div>
    </section>
  )
}

// ─── What it finds ────────────────────────────────────────────────────────────

function WhatItFinds() {
  const categories = [
    { icon: '⚙', label: 'App caches', desc: '~/Library/Caches' },
    { icon: '⬡', label: 'Xcode DerivedData', desc: 'can reach 20+ GB' },
    { icon: '⬢', label: 'node_modules', desc: 'per project' },
    { icon: '⬣', label: 'Python envs', desc: '__pycache__, .venv' },
    { icon: '⬡', label: 'Rust target/', desc: 'per project' },
    { icon: '⬢', label: 'System logs', desc: '~/Library/Logs' },
    { icon: '⬣', label: 'App leftovers', desc: 'deleted apps' },
    { icon: '⬡', label: 'Old backups', desc: 'per device' },
    { icon: '⬢', label: 'Time Machine snapshots', desc: 'local only' },
    { icon: '⬣', label: 'Homebrew cache', desc: 'download cache' },
    { icon: '⬡', label: 'Browser caches', desc: 'Safari, Chrome, etc.' },
    { icon: '⬢', label: 'Large files', desc: 'anywhere on disk' },
  ]

  return (
    <section className="py-16 border-b border-line">
      <div className="wrap">
        <p className="section-label">Coverage</p>
        <h2 className="text-3xl font-bold text-ink mb-10">What it finds</h2>
        <div className="grid grid-cols-2 sm:grid-cols-3 lg:grid-cols-4 gap-3">
          {categories.map((c) => (
            <div key={c.label} className="chip">
              <span className="text-accent text-base w-5 text-center" aria-hidden="true">
                <svg viewBox="0 0 16 16" className="w-4 h-4 shrink-0" fill="#35C2A6">
                  <circle cx="8" cy="8" r="3" />
                </svg>
              </span>
              <div>
                <div className="text-sm font-medium text-ink">{c.label}</div>
                <div className="text-xs text-muted">{c.desc}</div>
              </div>
            </div>
          ))}
        </div>
      </div>
    </section>
  )
}

// ─── App screenshots ──────────────────────────────────────────────────────────

function Screenshots() {
  const screens = [
    { src: '/images/app-clean.jpg', label: 'Junk scan' },
    { src: '/images/app-map.jpg', label: 'Storage map' },
    { src: '/images/app-reports.jpg', label: 'Reports' },
    { src: '/images/app-history.jpg', label: 'History' },
  ]

  return (
    <section className="py-16 border-b border-line bg-surface/20">
      <div className="wrap">
        <p className="section-label">Inside the app</p>
        <h2 className="text-3xl font-bold text-ink mb-10">The full picture</h2>
        <div className="grid sm:grid-cols-2 lg:grid-cols-4 gap-4">
          {screens.map((s) => (
            <figure key={s.src} className="rounded-xl overflow-hidden border border-line">
              {/* eslint-disable-next-line @next/next/no-img-element */}
              <img src={s.src} alt={s.label} className="w-full object-cover aspect-[4/3] bg-raised" />
              <figcaption className="text-xs text-muted px-3 py-2 bg-surface">{s.label}</figcaption>
            </figure>
          ))}
        </div>
      </div>
    </section>
  )
}

// ─── Download ─────────────────────────────────────────────────────────────────

function Download() {
  return (
    <section id="download" className="py-24 border-b border-line">
      <div className="wrap text-center max-w-xl mx-auto">
        <p className="section-label mb-4">Get it</p>
        <h2 className="text-4xl font-bold text-ink mb-4">Download Diskectomy</h2>
        <p className="text-muted mb-8">
          macOS 13 Ventura or newer &middot; Universal build &middot; Apple silicon + Intel &middot; 1.5&thinsp;MB
        </p>
        <a href={DOWNLOAD} className="btn-primary text-base px-8 py-4 inline-flex">
          <svg viewBox="0 0 20 20" className="w-5 h-5" fill="currentColor" aria-hidden="true">
            <path d="M10 2a1 1 0 011 1v8.586l2.293-2.293a1 1 0 111.414 1.414l-4 4a1 1 0 01-1.414 0l-4-4a1 1 0 111.414-1.414L9 11.586V3a1 1 0 011-1z"/>
            <path d="M3 15a1 1 0 011-1h12a1 1 0 110 2H4a1 1 0 01-1-1z"/>
          </svg>
          Download (.zip)
        </a>
        <p className="text-xs text-muted mt-6 max-w-sm mx-auto leading-relaxed">
          macOS will warn you on first open because the app is not notarised. Right-click &rarr; Open, or go to{' '}
          <strong className="text-ink">System Settings &rarr; Privacy &amp; Security</strong> after trying to open it
          normally.
        </p>
        <div className="mt-10 flex justify-center gap-6 text-sm">
          <a href={REPO} className="text-muted hover:text-ink transition-colors" target="_blank" rel="noopener">
            View on GitHub
          </a>
          <a href={`${REPO}/releases`} className="text-muted hover:text-ink transition-colors" target="_blank" rel="noopener">
            All releases
          </a>
        </div>
      </div>
    </section>
  )
}

// ─── About ────────────────────────────────────────────────────────────────────

function About() {
  return (
    <section className="py-16 border-b border-line">
      <div className="wrap max-w-2xl">
        <p className="section-label">The surgeon</p>
        <h2 className="text-2xl font-bold text-ink mb-4">Built by Keshav Garg</h2>
        <p className="text-muted leading-relaxed mb-6">
          It started as a personal tool for cleaning up dev machines and ended up with a proper advisory system because
          guessing wrong with file deletion is not fun. The hybrid approach — a protection wall, a catalogue, live
          evidence checks, and a tiny offline model — came from wanting to be confident about every verdict, not just
          most of them.
        </p>
        <div className="flex gap-4 text-sm">
          <a href="https://keshavgarg.com" className="text-accent hover:underline" target="_blank" rel="noopener">
            keshavgarg.com
          </a>
          <a href="https://github.com/keshavgarg24" className="text-accent hover:underline" target="_blank" rel="noopener">
            github.com/keshavgarg24
          </a>
        </div>
      </div>
    </section>
  )
}

// ─── Footer ───────────────────────────────────────────────────────────────────

function Footer() {
  return (
    <footer className="py-8">
      <div className="wrap flex flex-col sm:flex-row items-center justify-between gap-4 text-xs text-muted">
        <p>
          &copy; {new Date().getFullYear()} Keshav Garg &middot;{' '}
          <a href="https://keshavgarg.com" className="hover:text-ink">keshavgarg.com</a>
        </p>
        <div className="flex gap-5">
          <a href={REPO} className="hover:text-ink" target="_blank" rel="noopener">GitHub</a>
          <a href={`${REPO}/releases`} className="hover:text-ink" target="_blank" rel="noopener">Releases</a>
          <a href={`${REPO}/blob/main/THIRD_PARTY_LICENSES.md`} className="hover:text-ink" target="_blank" rel="noopener">Licences</a>
        </div>
      </div>
    </footer>
  )
}

// ─── Page ─────────────────────────────────────────────────────────────────────

export default function Home() {
  return (
    <>
      <Nav />
      <main>
        <Hero />
        <Problem />
        <HowItWorks />
        <TheAlgorithm />
        <WhatItFinds />
        <Screenshots />
        <Download />
        <About />
      </main>
      <Footer />
    </>
  )
}
