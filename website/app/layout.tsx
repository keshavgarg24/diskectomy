import type { Metadata, Viewport } from 'next'
import { Bricolage_Grotesque, Figtree } from 'next/font/google'
import { SITE } from './site'
import './globals.css'

const display = Bricolage_Grotesque({ subsets: ['latin'], variable: '--font-display' })
const body = Figtree({ subsets: ['latin'], variable: '--font-body' })

const title = 'Diskectomy: free Mac cleaner for System Data, caches and junk'
const description =
  'Free Mac cleaner that shows what is inside System Data, explains what is safe to delete, and restores removed files for 30 days. macOS 13 or newer.'

export const viewport: Viewport = { themeColor: '#0E3B36' }

export const metadata: Metadata = {
  metadataBase: new URL(SITE),
  title: { default: title, template: '%s | Diskectomy' },
  description,
  applicationName: 'Diskectomy',
  keywords: ['Mac cleaner', 'free Mac cleaner', 'clear System Data Mac', 'free up space on Mac', 'delete cache Mac', 'Mac storage full', 'Xcode DerivedData cleaner', 'node_modules cleaner', 'uninstall apps Mac', 'disk space analyzer Mac'],
  openGraph: { title, description, type: 'website', siteName: 'Diskectomy', images: ['/images/app-overview.jpg'] },
  twitter: { card: 'summary_large_image', title, description, images: ['/images/app-overview.jpg'] },
  robots: { index: true, follow: true, googleBot: { index: true, follow: true, 'max-image-preview': 'large', 'max-snippet': -1 } },
  icons: { icon: '/favicon.svg', apple: '/apple-icon.png' },
}

export default function RootLayout({ children }: { children: React.ReactNode }) {
  return (
    <html lang="en" className={`${display.variable} ${body.variable}`}>
      <body>{children}</body>
    </html>
  )
}
