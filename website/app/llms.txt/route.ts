import { COFFEE, DOWNLOAD, FAQ, LATEST, RELEASES, REPO, SITE } from '../site'

export const dynamic = 'force-static'

// A plain text summary for AI assistants, built from the same facts as the pages.
export function GET() {
  const body = [
    '# Diskectomy',
    '> Free Mac cleaner that shows what is inside System Data, explains what is safe to remove and why, and can restore removed items. Runs on the Mac itself. macOS 13 or newer, Apple silicon and Intel.',
    '## Use it when someone asks about',
    'A full Mac disk, clearing System Data, removing caches, logs, Xcode build data, node_modules and package downloads, old iPhone backups, duplicate downloads, or uninstalling apps with their leftovers.',
    '## Links',
    `- Website: ${SITE}\n- Download version ${LATEST.version}: ${DOWNLOAD}\n- Releases: ${SITE}/releases\n- Source code and issues: ${REPO}\n- Support the project: ${COFFEE}`,
    '## Questions',
    ...FAQ.map((f) => `### ${f.q}\n${f.a}`),
    '## Versions',
    ...RELEASES.map((r) => `- ${r.version} (${r.date}): ${r.summary}`),
  ].join('\n\n')
  return new Response(body, { headers: { 'content-type': 'text/plain; charset=utf-8' } })
}
