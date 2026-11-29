import type { Config } from 'tailwindcss'

const config: Config = {
  content: ['./app/**/*.{ts,tsx}'],
  theme: {
    extend: {
      colors: {
        theatre: '#0E3B36',
        deep: '#082723',
        night: '#0A1F1C',
        scrub: '#1E8470',
        mint: '#78DEC2',
        paper: '#EAF7F4',
        tangerine: '#FF8A3D',
        sun: '#FFD25A',
        coral: '#FF6F61',
        iris: '#9DAEFF',
        rose: '#FFA8C5',
        sky: '#7FD4F0',
      },
      fontFamily: {
        display: ['var(--font-display)', 'system-ui', 'sans-serif'],
        sans: ['var(--font-body)', 'system-ui', 'sans-serif'],
      },
    },
  },
  plugins: [],
}

export default config
