'use client'

import { useState } from 'react'

export default function HeroScene() {
  const [snipped, setSnipped] = useState(false)

  return (
    <figure className="flex flex-col items-center gap-4">
      <svg
        viewBox="0 0 640 540"
        className={`w-full max-w-lg${snipped ? ' snipped' : ''}`}
        role="img"
        aria-labelledby="scene-title scene-desc"
      >
        <title id="scene-title">An operating theatre</title>
        <desc id="scene-desc">
          A nervous laptop lies on an operating table under a green surgical drape. Through a round opening you can see
          its disk. A cheerful surgeon holds scissors over it.
        </desc>

        {/* lamp light cone */}
        <path d="M262 122 L388 122 L470 392 L196 392 Z" fill="#FFF3C4" opacity=".09" />
        <path d="M325 0 V54" stroke="#A9C6C0" strokeWidth="12" />
        <path d="M244 122 C250 66 400 66 406 122 Z" fill="#D5E5E2" />
        <rect x="244" y="118" width="162" height="12" rx="6" fill="#A9C6C0" />
        <g fill="#FFF3C4">
          <circle cx="284" cy="132" r="10" />
          <circle cx="325" cy="134" r="12" />
          <circle cx="366" cy="132" r="10" />
        </g>

        {/* monitor */}
        <g transform="translate(26 96)">
          <path d="M70 92 V318" stroke="#A9C6C0" strokeWidth="8" />
          <rect width="150" height="98" rx="10" fill="#D5E5E2" />
          <rect x="9" y="9" width="132" height="80" rx="5" fill="#061A17" />
          <path
            className="pulse"
            d="M14 62 H42 L50 62 56 44 66 80 74 62 H96 L102 52 108 70 113 62 H136"
            fill="none"
            stroke="#78DEC2"
            strokeWidth="3"
            strokeLinejoin="round"
          />
          <text x="18" y="29" fontFamily="ui-monospace,monospace" fontSize="11" fill="#9DB1AC">
            {snipped ? 'clean  ✓' : 'junk 1.2 GB'}
          </text>
        </g>

        {/* wall sign */}
        <g transform="translate(482 44)">
          <rect width="132" height="58" rx="6" fill="#EAF7F4" />
          <text x="66" y="25" fontSize="13" fontWeight="600" fill="#0E3B36" textAnchor="middle">Theatre 1</text>
          <text x="66" y="43" fontSize="11" fill="#2FA58C" textAnchor="middle">Junk surgery today</text>
        </g>

        {/* surgeon body */}
        <path d="M398 396 C398 300 420 262 462 262 C512 262 536 304 538 396 Z" fill="#2FA58C" />
        <path d="M444 264 L462 292 L481 264 Z" fill="#E8B998" />
        <circle cx="462" cy="214" r="49" fill="#E8B998" />
        <path d="M411 207 C406 148 518 148 513 207 C482 190 442 190 411 207 Z" fill="#78DEC2" />
        <circle cx="506" cy="178" r="13" fill="#78DEC2" />
        <g fill="none" stroke="#0A1F1C" strokeWidth="3.5">
          <circle cx="442" cy="214" r="13" />
          <circle cx="480" cy="214" r="13" />
          <path d="M455 213 H467" />
        </g>
        <g fill="none" stroke="#0A1F1C" strokeWidth="3.5" strokeLinecap="round">
          <path d="M436 215 q6 -7 12 0" />
          <path d="M474 215 q6 -7 12 0" />
        </g>
        <path d="M425 233 C445 224 479 224 499 233 L492 258 C476 272 448 272 432 258 Z" fill="#CDEBF2" />
        <g stroke="#CDEBF2" strokeWidth="3" fill="none">
          <path d="M425 235 L414 215" />
          <path d="M499 235 L510 215" />
          <path d="M436 243 H488" stroke="#8FC4D1" />
          <path d="M439 253 H485" stroke="#8FC4D1" />
        </g>

        {/* operating table */}
        <g fill="#8FAEA8">
          <rect x="150" y="420" width="16" height="104" />
          <rect x="452" y="420" width="16" height="104" />
          <rect x="128" y="518" width="62" height="10" rx="5" />
          <rect x="430" y="518" width="62" height="10" rx="5" />
        </g>
        <rect x="72" y="406" width="476" height="22" rx="8" fill="#D5E5E2" />

        {/* patient laptop */}
        <g transform="rotate(-6 150 340)">
          <rect x="86" y="268" width="132" height="112" rx="12" fill="#B9C4C7" />
          <rect x="95" y="277" width="114" height="94" rx="6" fill="#10211F" />
          <g fill="#EAF7F4">
            <circle cx="130" cy="312" r="12" />
            <circle cx="174" cy="312" r="12" />
          </g>
          <g fill="#10211F">
            <circle cx="135" cy="314" r="5" />
            <circle cx="179" cy="314" r="5" />
          </g>
          <g className="worried" fill="none" stroke="#EAF7F4" strokeWidth="4" strokeLinecap="round">
            <path d="M118 296 L138 290" />
            <path d="M166 290 L186 296" />
            <path d="M134 350 q9 -9 18 0 t18 0" />
          </g>
          <g className="relieved" fill="none" stroke="#EAF7F4" strokeWidth="4" strokeLinecap="round">
            <path d="M119 292 L139 294" />
            <path d="M165 294 L185 292" />
            <path d="M132 343 q20 20 40 0" />
          </g>
          <path className="worried" d="M203 286 q11 17 0 21 q-11 -4 0 -21 Z" fill="#7FD4F0" />
        </g>

        {/* surgical drape */}
        <path
          d="M190 366 C250 350 440 350 520 372 L540 408 L548 466 L514 450 L482 470 L446 450 L408 472 L368 452 L330 472 L292 450 L254 470 L216 450 L184 462 L182 408 Z"
          fill="#1E8470"
        />
        <g stroke="#176B5B" strokeWidth="3" fill="none">
          <path d="M236 412 L226 456" />
          <path d="M420 414 L430 458" />
          <path d="M500 396 L520 444" />
        </g>

        {/* disk aperture */}
        <ellipse cx="338" cy="388" rx="76" ry="27" fill="#78DEC2" />
        <ellipse cx="338" cy="388" rx="66" ry="21" fill="#0A1F1C" />
        <ellipse cx="338" cy="388" rx="54" ry="16" fill="#EAF7F4" />
        <ellipse cx="338" cy="388" rx="34" ry="9" fill="none" stroke="#A9C6C0" strokeWidth="2" />
        <ellipse cx="338" cy="388" rx="12" ry="4.5" fill="#0E3B36" />
        <path className="hole" d="M342 387 L380 377 C392 382 393 392 386 396 Z" fill="#0A1F1C" />

        {/* the slice being removed */}
        <g className="slice">
          <path d="M342 387 L380 377 C392 382 393 392 386 396 Z" fill="#FF8A3D" />
        </g>

        {/* instrument tray */}
        <path d="M596 392 V520" stroke="#A9C6C0" strokeWidth="8" />
        <rect x="566" y="516" width="60" height="10" rx="5" fill="#8FAEA8" />
        <rect x="554" y="384" width="84" height="10" rx="4" fill="#D5E5E2" />
        <path
          d="M562 362 C562 392 630 392 630 362 C615 372 600 354 585 366 C578 372 568 369 562 362 Z"
          fill="#C9D3D6"
          stroke="#8FAEA8"
          strokeWidth="3"
        />

        {/* arm and scissors */}
        <path
          d="M426 300 C396 304 400 330 400 338"
          fill="none"
          stroke="#2FA58C"
          strokeWidth="28"
          strokeLinecap="round"
        />
        <g>
          <path d="M392 342 L346 372" stroke="#E3EAEC" strokeWidth="8" strokeLinecap="round" />
          <path d="M392 342 L414 326" stroke="#E3EAEC" strokeWidth="6" />
          <ellipse cx="424" cy="317" rx="15" ry="11" fill="none" stroke="#FF8A3D" strokeWidth="6" />
        </g>
        <g>
          <path d="M392 342 L364 389" stroke="#B9C4C7" strokeWidth="8" strokeLinecap="round" />
          <path d="M392 342 L408 356" stroke="#B9C4C7" strokeWidth="6" />
          <ellipse cx="420" cy="366" rx="14" ry="11" fill="none" stroke="#FF8A3D" strokeWidth="6" />
        </g>
        <circle cx="392" cy="342" r="5" fill="#0A1F1C" />
        <circle cx="402" cy="338" r="15" fill="#CDEBF2" />
      </svg>

      <figcaption className="flex flex-col items-center gap-2 text-center">
        <button
          type="button"
          onClick={() => setSnipped(true)}
          disabled={snipped}
          className="btn-primary disabled:opacity-40 disabled:cursor-default"
          aria-label="Animate the surgery"
        >
          {snipped ? 'Procedure complete' : 'Make the snip'}
        </button>
        <span className="text-sm text-muted" role="status">
          {snipped ? 'The patient is relieved.' : 'The patient is a little nervous.'}
        </span>
      </figcaption>
    </figure>
  )
}
