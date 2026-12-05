import type { MetadataRoute } from 'next'
import { SITE } from './site'

// Everything is public. AI search crawlers are named so a stricter default elsewhere cannot shut them out.
export default function robots(): MetadataRoute.Robots {
  const ai = ['OAI-SearchBot', 'ChatGPT-User', 'GPTBot', 'ClaudeBot', 'Claude-User', 'Claude-SearchBot', 'PerplexityBot', 'Perplexity-User', 'Google-Extended', 'Applebot-Extended', 'Bingbot']
  return { rules: [{ userAgent: '*', allow: '/' }, { userAgent: ai, allow: '/' }], sitemap: `${SITE}/sitemap.xml` }
}
