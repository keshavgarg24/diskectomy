export const SITE = 'https://diskectomy.keshavgarg.com'
export const REPO = 'https://github.com/keshavgarg24/diskectomy'
export const COFFEE = 'https://buymeacoffee.com/keshavgarg24'

export type Release = { version: string; date: string; summary: string; sha256: string; added: string[]; improved: string[] }

// Newest first. Add each new release at the top; the download buttons, the history page and the sitemap follow.
export const RELEASES: Release[] = [
  {
    version: '1.2.1',
    date: '2026-12-09',
    summary: 'A clearer menu bar item.',
    sha256: '5ffa7fbcadb97f1076905be7a94bd4b4c8016e39553e48e14f7537268d4b690f',
    added: [
      'The menu bar item shows the Diskectomy logo, how full the disk is and, once a check has run, how much can be cleaned',
      'It follows the light or dark menu bar, and the panel is more compact',
    ],
    improved: [
      'Replaces the large ring in the menu bar and its panel with a single split bar',
      'The command line tool fits an 80 column Terminal window',
    ],
  },
  {
    version: '1.2.0',
    date: '2026-12-09',
    summary: 'Similar photos, Siri, a command line tool and a menu bar.',
    sha256: 'c958b889b92fb03be113e72faf2c1577ac3f9af4ddeeac96a1d2f54dd0669972',
    added: [
      'Similar photos: finds pictures that look alike and suggests the sharpest copy to keep',
      'Messages attachments: large, old attachments are listed for you to look at one by one',
      'Menu bar: shows how full the disk is and how much can be cleaned, with a daily check and optional notifications',
      'The diskectomy command for Terminal, with colour, bars and --json',
      'Siri and Shortcuts: ask how full your Mac is, check what can be cleaned, clean safe items or undo the last clean',
      'Ask about your Mac with Apple Intelligence, answered on your Mac',
      'Optional reminder and iCloud Drive status file for your other Apple devices',
      'Storage map can be coloured by type, age or what can be cleaned',
    ],
    improved: [
      'Recovery can keep items for any number of days, from 1 to 365',
      'Caches and build folders that rebuild themselves take no space in Recovery, and other items are compressed',
      'Recovery checks a checksum before restoring anything',
    ],
  },
  {
    version: '1.1.0',
    date: '2026-12-05',
    summary: 'Know what everything is, and change your mind after removing it.',
    sha256: '5dcb267c3f5ca9c22195ceff421c2b371df99aeaf968cbff19d1d89e33c94fe1',
    added: [
      'Plain explanations for every item: what it is, when it last changed and whether to remove it',
      'Recovery: restore removed items for 30 days, change the period, or delete at once',
      'Always keep, for anything you never want suggested',
      'Update notices inside the app, which you can skip or turn off',
      'Finds emulators, device updates, AI models, duplicate and old downloads, unpacked archives and old screen captures',
    ],
    improved: [
      'Looks deeper inside folders and judges age by the newest file',
      'Notices running developer tools as well as open apps',
      'Checks safe items again just before removing them',
      'Overview explains the results and lists the biggest items and the apps using them',
    ],
  },
  {
    version: '1.0.0',
    date: '2026-11-29',
    summary: 'The first release.',
    sha256: '3d21940e958e15cbfd9d4f336252bfecedb650cefe9b9bc611bbb3a2a18fd1b0',
    added: [
      'Storage map, reports, large files and app uninstall',
      'Junk grouped by kind, each with a verdict and its reasons',
      'You approve the full list before anything is removed',
      'Time Machine local snapshot removal',
      'History of every removal, with charts and CSV export',
    ],
    improved: [],
  },
]

export const LATEST = RELEASES[0]
/** The command that installs a version without the notarisation warning, after checking the download against its published checksum. */
export const terminalInstall = (r: Release) =>
  `d=$(mktemp -d) && curl -fsSL -o "$d/Diskectomy.zip" ${downloadUrl(r.version)} && echo "${r.sha256}  $d/Diskectomy.zip" | shasum -a 256 -c - && ditto -x -k "$d/Diskectomy.zip" /Applications; rm -rf "$d"`

export const downloadUrl = (version: string) => `${REPO}/releases/download/v${version}/Diskectomy-${version}-universal.zip`
export const DOWNLOAD = downloadUrl(LATEST.version)

export const FAQ: { q: string; a: string }[] = [
  { q: 'What is System Data on a Mac, and can I delete it?', a: 'System Data is the macOS label for files that fit no other group, such as caches, logs, developer build files and old backups. Some of it is safe to remove and some is not. Diskectomy opens it up and says which is which before you remove anything.' },
  { q: 'Is Diskectomy free?', a: 'Yes. Diskectomy is free to download and use. If it helps, you can buy me a coffee.' },
  { q: 'Is it safe to use?', a: 'Keys, passwords, iCloud and cloud folders, Mail, Messages, media libraries and macOS itself can never be removed. Only items marked safe are ticked for you, and you approve the full list first.' },
  { q: 'Can I get a removed file back?', a: 'Yes. Removed items are kept in Recovery for 30 days by default. You can change the period or delete at once. Space is freed when they are deleted for good.' },
  { q: 'Does it upload my files?', a: 'No. Your files and history stay on your Mac. The app only asks GitHub whether a newer version exists, and you can turn that off.' },
  { q: 'Which Macs does it support?', a: 'macOS 13 or newer, on Apple silicon and Intel.' },
  { q: 'Why does macOS warn me the first time I open it?', a: 'The app is not notarised by Apple. The Releases page has a one line Terminal command that installs it without the warning. Otherwise, on macOS 15 or newer, open System Settings, then Privacy and Security, and choose Open Anyway. On macOS 13 or 14, right-click the app and choose Open.' },
]
