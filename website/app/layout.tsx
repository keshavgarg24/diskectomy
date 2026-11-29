import type { Metadata, Viewport } from 'next'
import { Bricolage_Grotesque, Figtree } from 'next/font/google'
import './globals.css'

const display = Bricolage_Grotesque({ subsets: ['latin'], variable: '--font-display' })
const body = Figtree({ subsets: ['latin'], variable: '--font-body' })

const title = 'Diskectomy: precision removal for Mac junk'
const description =
  'A Mac cleaner that finds caches, build data and other buildup, tells you what is safe to remove and why, and records every removal.'
const host = process.env.VERCEL_PROJECT_PRODUCTION_URL

export const viewport: Viewport = { themeColor: '#0E3B36' }

export const metadata: Metadata = {
  metadataBase: new URL(host ? `https://${host}` : 'http://localhost:3000'),
  title,
  description,
  openGraph: { title, description, type: 'website', images: ['/images/app-overview.jpg'] },
  twitter: { card: 'summary_large_image', title, description, images: ['/images/app-overview.jpg'] },
  icons: { icon: '/favicon.svg', apple: '/apple-icon.png' },
}

export default function RootLayout({ children }: { children: React.ReactNode }) {
  return (
    <html lang="en" className={`${display.variable} ${body.variable}`}>
      <body>{children}</body>
    </html>
  )
}
