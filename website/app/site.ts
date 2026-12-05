export const SITE = 'https://diskectomy.keshavgarg.com'
export const REPO = 'https://github.com/keshavgarg24/diskectomy'
export const COFFEE = 'https://buymeacoffee.com/keshavgarg24'

export type Release = { version: string; date: string; summary: string; added: string[]; improved: string[] }

// Newest first. Add each new release at the top; the download buttons, the history page and the sitemap follow.
export const RELEASES: Release[] = [
  {
    version: '1.1.0',
    date: '2026-12-05',
    summary: 'Know what everything is, and change your mind after removing it.',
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
export const downloadUrl = (version: string) => `${REPO}/releases/download/v${version}/Diskectomy-${version}-universal.zip`
export const DOWNLOAD = downloadUrl(LATEST.version)

export const FAQ: { q: string; a: string }[] = [
  { q: 'What is System Data on a Mac, and can I delete it?', a: 'System Data is the macOS label for files that fit no other group, such as caches, logs, developer build files and old backups. Some of it is safe to remove and some is not. Diskectomy opens it up and says which is which before you remove anything.' },
  { q: 'Is Diskectomy free?', a: 'Yes. Diskectomy is free to download and use. If it helps, you can buy me a coffee.' },
  { q: 'Is it safe to use?', a: 'Keys, passwords, iCloud and cloud folders, Mail, Messages, media libraries and macOS itself can never be removed. Only items marked safe are ticked for you, and you approve the full list first.' },
  { q: 'Can I get a removed file back?', a: 'Yes. Removed items are kept in Recovery for 30 days by default. You can change the period or delete at once. Space is freed when they are deleted for good.' },
  { q: 'Does it upload my files?', a: 'No. Your files and history stay on your Mac. The app only asks GitHub whether a newer version exists, and you can turn that off.' },
  { q: 'Which Macs does it support?', a: 'macOS 13 or newer, on Apple silicon and Intel.' },
  { q: 'Why does macOS warn me the first time I open it?', a: 'The app is not notarised by Apple. On macOS 15 or newer, open System Settings, then Privacy and Security, and choose Open Anyway. On macOS 13 or 14, right-click the app and choose Open.' },
]
