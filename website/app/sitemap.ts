import type { MetadataRoute } from 'next'
import { LATEST, SITE } from './site'

export default function sitemap(): MetadataRoute.Sitemap {
  const lastModified = LATEST.date
  return [{ url: SITE, lastModified, priority: 1 }, { url: `${SITE}/releases`, lastModified, priority: 0.8 }]
}
