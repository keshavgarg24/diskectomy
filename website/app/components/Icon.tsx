const PATHS = {
  checks: 'M4 6h3l2 2 4-4M4 18h3l2 2 4-4M17 6h3M17 18h3M4 12h16',
  grid: 'M4 4h7v7H4zM13 4h7v7h-7zM4 13h7v7H4zM13 13h7v7h-7z',
  window: 'M3 5h18v14H3zM3 9h18M6 7h.01M9 7h.01',
  open: 'M5 12V5h14v14h-7M5 19l9-9M8 10h6v6',
  download: 'M12 3v12M7 10l5 5 5-5M4 20h16',
  shield: 'M12 3l8 3v6c0 5-3.5 8-8 9-4.500-1-8-4-8-9V6zM9 12l2 2 4-4',
  book: 'M4 5c3-1.500 6-1 8 1 2-2 5-2.500 8-1v13c-3-1.500-6-1-8 1-2-2-5-2.500-8-1zM12 6v13',
  eye: 'M2 12s4-7 10-7 10 7 10 7-4 7-10 7S2 12 2 12zM12 15a3 3 0 100-6 3 3 0 000 6z',
  chip: 'M7 7h10v10H7zM10 10h4v4h-4zM9 3v4M15 3v4M9 17v4M15 17v4M3 9h4M3 15h4M17 9h4M17 15h4',
  lock: 'M6 11h12v9H6zM8 11V8a4 4 0 018 0v3M12 14v3',
  check: 'M5 13l4 4L19 7',
  scissors: 'M6 9a3 3 0 100-6 3 3 0 000 6zM6 21a3 3 0 100-6 3 3 0 000 6zM8.500 7.500L20 19M8.500 16.500L20 5',
  hammer: 'M14 5l5 5-3 3-5-5zM12.500 9.500L4 18l2 2 8.500-8.500M12 4h5l3 3',
  box: 'M12 3l9 4.500v9L12 21l-9-4.500v-9zM3 7.500l9 4.500 9-4.500M12 12v9',
  drive: 'M4 5h16l1 9v5H3v-5zM3 14h18M7 17h.01M11 17h.01',
  wrench: 'M14 6a4 4 0 015-2l-3 3 1 3 3 1 3-3a4 4 0 01-6 5l-8 8-3-3 8-8a4 4 0 010-4z',
  sandbox: 'M4 8V4h4M16 4h4v4M20 16v4h-4M8 20H4v-4M8 12h8M12 8v8',
  hidden: 'M3 3l18 18M10 5.200c7-1 12 6.800 12 6.800a19 19 0 01-3 3.600M6 7C3.500 9 2 12 2 12s4 7 10 7a10 10 0 004-.8M10 10a3 3 0 004 4',
  log: 'M6 3h9l4 4v14H6zM15 3v4h4M9 12h7M9 16h7',
  clip: 'M19 11l-8 8a5 5 0 01-7-7l9-9a3.300 3.300 0 015 5l-9 9a1.700 1.700 0 01-2.500-2.500l8-8',
  installer: 'M12 8v8M8.500 13l3.500 3.500 3.500-3.500M12 22a10 10 0 100-20 10 10 0 000 20z',
  phone: 'M7 2h10v20H7zM11 18h2',
  folder: 'M3 6h6l2 2h10v11H3zM9 14h6M12 11v6',
  trash: 'M4 7h16M9 7V4h6v3M6 7l1 14h10l1-14M10 11v6M14 11v6',
  clock: 'M12 22a10 10 0 100-20 10 10 0 000 20zM12 7v5l4 2',
  offline: 'M3 3l18 18M8.500 16a5 5 0 017 0M5 12.500a10 10 0 015-2.700M14 9.600a10 10 0 015 2.900M2 9a15 15 0 014-2.700M10 5.100A15 15 0 0122 9M12 20h.01',
  list: 'M9 6h11M9 12h11M9 18h11M4 6h.01M4 12h.01M4 18h.01',
  chart: 'M4 20V10M10 20V4M16 20v-7M22 20H2',
  pie: 'M12 3a9 9 0 109 9h-9zM15 3.500V9h5.500A9 9 0 0015 3.500z',
  pulse: 'M2 12h5l2-6 4 12 3-9 2 3h4',
  name: 'M4 7V5h16v2M12 5v14M9 19h6',
  pin: 'M12 21s7-6.500 7-12a7 7 0 10-14 0c0 5.500 7 12 7 12zM12 11.500a2.500 2.500 0 100-5 2.500 2.500 0 000 5z',
  files: 'M8 3h8l4 4v11H8zM16 3v4h4M4 7v14h12',
  mail: 'M3 6h18v12H3zM3 7l9 7 9-7',
  coffee: 'M4 9h13v5a5 5 0 01-5 5H9a5 5 0 01-5-5zM17 10h1a3 3 0 010 6h-1.5M8 3v3M12 3v3M4 22h13',
} as const

export type IconName = keyof typeof PATHS

export default function Icon({ name, className = 'h-6 w-6' }: { name: IconName; className?: string }) {
  return (
    <svg viewBox="0 0 24 24" className={className} fill="none" stroke="currentColor" strokeWidth="2"
      strokeLinecap="round" strokeLinejoin="round" aria-hidden="true">
      <path d={PATHS[name]} />
    </svg>
  )
}

export function GitHubIcon({ className = 'h-6 w-6' }: { className?: string }) {
  return (
    <svg viewBox="0 0 16 16" className={className} fill="currentColor" aria-hidden="true">
      <path d="M8 0C3.58 0 0 3.58 0 8c0 3.54 2.29 6.53 5.47 7.59.4.07.55-.17.55-.38v-1.33c-2.23.48-2.7-1.07-2.7-1.07-.36-.93-.89-1.17-.89-1.17-.73-.5.05-.49.05-.49.8.06 1.23.82 1.23.82.72 1.23 1.88.87 2.34.67.07-.52.28-.87.5-1.07-1.78-.2-3.64-.89-3.64-3.95 0-.87.31-1.59.82-2.15-.08-.2-.36-1.02.08-2.12 0 0 .67-.21 2.2.82a7.6 7.6 0 014 0c1.53-1.04 2.2-.82 2.2-.82.44 1.1.16 1.92.08 2.12.51.56.82 1.27.82 2.15 0 3.07-1.87 3.75-3.65 3.95.29.25.54.73.54 1.48v2.2c0 .21.15.46.55.38A8.01 8.01 0 0016 8c0-4.42-3.58-8-8-8z" />
    </svg>
  )
}
