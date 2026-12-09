import type { Metadata } from 'next'
import { Footer, Nav } from '../components/Chrome'
import Icon from '../components/Icon'
import { LATEST, RELEASES, REPO, downloadUrl, terminalInstall } from '../site'

export const metadata: Metadata = {
  title: 'Releases and version history',
  description: `Download Diskectomy ${LATEST.version} or an earlier version, and see what changed in each release.`,
  alternates: { canonical: '/releases' },
}

const date = (iso: string) => new Date(iso).toLocaleDateString('en-GB', { day: 'numeric', month: 'long', year: 'numeric', timeZone: 'UTC' })

function List({ title, items }: { title: string; items: string[] }) {
  if (!items.length) return null
  return (
    <>
      <h3 className="mt-6 text-lg font-extrabold">{title}</h3>
      <ul className="mt-2 grid gap-2">
        {items.map((item) => (
          <li key={item} className="flex gap-2.5"><Icon name="check" className="mt-1 h-4 w-4 shrink-0" />{item}</li>
        ))}
      </ul>
    </>
  )
}

export default function Releases() {
  return (
    <>
      <Nav />
      <main className="bg-paper py-16 sm:py-24">
        <div className="wrap max-w-3xl">
          <h1 className="title">Releases.</h1>
          <p className="mt-5 text-lg">Every version of Diskectomy, newest first, and what changed from the one before.</p>
          <div className="mt-12 grid gap-6">
            {RELEASES.map((r, i) => (
              <article key={r.version} id={`v${r.version}`} className={`rounded-3xl border-2 border-night p-6 sm:p-8 ${i === 0 ? 'bg-mint' : ''}`}>
                <div className="flex flex-wrap items-baseline justify-between gap-2">
                  <h2 className="text-3xl font-extrabold">Version {r.version}</h2>
                  <p className="font-semibold">{i === 0 ? 'Current release, ' : ''}<time dateTime={r.date}>{date(r.date)}</time></p>
                </div>
                <p className="mt-3 text-lg">{r.summary}</p>
                <List title={r.improved.length ? 'New' : 'Included'} items={r.added} />
                <List title="Improved from the previous version" items={r.improved} />
                <div className="mt-7 flex flex-wrap items-center gap-4">
                  <a href={downloadUrl(r.version)} className={`btn ${i === 0 ? 'bg-tangerine' : 'bg-paper'}`}>
                    <Icon name="download" className="h-5 w-5" />Download {r.version}
                  </a>
                  <a href={`${REPO}/releases/tag/v${r.version}`} className="font-bold underline underline-offset-4">View on GitHub</a>
                </div>
                <details className="mt-5">
                  <summary className="cursor-pointer font-bold">Install from Terminal, without the macOS warning</summary>
                  <pre className="mt-3 overflow-x-auto rounded-2xl bg-night p-4 text-sm text-paper"><code>{terminalInstall(r)}</code></pre>
                  <p className="mt-2 text-sm">This downloads into a private folder, checks the file against the checksum below, then replaces the app in Applications. A file that did not come through a browser is not marked by macOS, so it opens without the notarisation warning. Diskectomy is not notarised yet, so only use this if you trust this page and the GitHub release.</p>
                  <p className="mt-2 break-all text-sm">SHA-256: <code>{r.sha256}</code></p>
                </details>
              </article>
            ))}
          </div>
          <p className="mt-8">Version 1.0.0 cannot update itself. Download the newest version once and replace the old app.</p>
        </div>
      </main>
      <Footer />
    </>
  )
}
