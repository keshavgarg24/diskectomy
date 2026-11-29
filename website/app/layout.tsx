import type { Metadata, Viewport } from 'next'
import './globals.css'

const SITE = 'https://diskectomy.keshavgarg.com'

export const viewport: Viewport = {
  themeColor: '#0F1716',
}

export const metadata: Metadata = {
  title: 'Diskectomy — Precision removal for Mac junk',
  description:
    'Outpatient storage surgery for macOS 13 and newer. Diskectomy finds caches, build artefacts and other buildup macOS cannot clean itself, tells you exactly what is safe to cut, and records every removal.',
  authors: [{ name: 'Keshav Garg', url: 'https://keshavgarg.com' }],
  keywords: ['macOS cleaner', 'disk cleanup', 'mac storage', 'cache cleaner', 'DerivedData', 'mac utilities'],
  openGraph: {
    title: 'Diskectomy — Precision removal for Mac junk',
    description: 'Outpatient storage surgery for macOS 13 and newer.',
    url: SITE,
    siteName: 'Diskectomy',
    type: 'website',
  },
  twitter: {
    card: 'summary_large_image',
    title: 'Diskectomy — Precision removal for Mac junk',
    description: 'Outpatient storage surgery for macOS 13 and newer.',
  },
  icons: { icon: '/favicon.svg', shortcut: '/favicon.svg' },
}

export default function RootLayout({ children }: { children: React.ReactNode }) {
  return (
    <html lang="en">
      <body>{children}</body>
    </html>
  )
}
