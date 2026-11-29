import type { Config } from 'tailwindcss'

const config: Config = {
  content: ['./app/**/*.{ts,tsx}', './components/**/*.{ts,tsx}'],
  theme: {
    extend: {
      colors: {
        canvas:  '#0F1716',
        surface: '#182422',
        raised:  '#1F2E2B',
        line:    '#2C3E3A',
        muted:   '#9DB1AC',
        ink:     '#E8F1EF',
        accent:  '#35C2A6',
        caution: '#F0A640',
        held:    '#9FB0E0',
        danger:  '#FF8A80',
      },
      fontFamily: {
        sans: ['system-ui', '-apple-system', 'BlinkMacSystemFont', 'Segoe UI', 'sans-serif'],
        mono: ['ui-monospace', 'SF Mono', 'Fira Code', 'Consolas', 'monospace'],
      },
      maxWidth: {
        content: '1100px',
      },
    },
  },
  plugins: [],
}

export default config
