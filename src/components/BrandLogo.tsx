import React, { useId } from 'react';

export interface BrandLogoProps {
  size?: number;
  showWordmark?: boolean;
  subtitle?: string;
  className?: string;
}

export const BrandLogo: React.FC<BrandLogoProps> = ({
  size = 32,
  showWordmark = false,
  subtitle,
  className = '',
}) => {
  const uid = useId().replace(/:/g, '');
  const clipId = `samload-clip-${uid}`;
  const bgId = `samload-bg-${uid}`;
  const causticId = `samload-caustic-${uid}`;
  const sheenId = `samload-sheen-${uid}`;
  const rimId = `samload-rim-${uid}`;
  const glyphId = `samload-glyph-${uid}`;
  const shadowId = `samload-shadow-${uid}`;

  return (
    <div className={`inline-flex items-center gap-2.5 select-none ${className}`.trim()}>
      <svg
        width={size}
        height={size}
        viewBox="0 0 512 512"
        fill="none"
        xmlns="http://www.w3.org/2000/svg"
        className="shrink-0"
        aria-label="SamLoad"
        role="img"
      >
        <defs>
          <clipPath id={clipId}>
            <path d="M 256 24 C 386 24, 444 24, 466 46 C 488 68, 488 126, 488 256 C 488 386, 488 444, 466 466 C 444 488, 386 488, 256 488 C 126 488, 68 488, 46 466 C 24 444, 24 386, 24 256 C 24 126, 24 68, 46 46 C 68 24, 126 24, 256 24 Z" />
          </clipPath>

          <linearGradient id={bgId} x1="88" y1="32" x2="424" y2="488" gradientUnits="userSpaceOnUse">
            <stop offset="0%" stopColor="#38A3FF" />
            <stop offset="42%" stopColor="#0A84FF" />
            <stop offset="78%" stopColor="#007AFF" />
            <stop offset="100%" stopColor="#0055D4" />
          </linearGradient>

          <radialGradient id={causticId} cx="0.72" cy="0.88" r="0.62">
            <stop offset="0%" stopColor="#7AD1FF" stopOpacity="0.48" />
            <stop offset="55%" stopColor="#38A3FF" stopOpacity="0.14" />
            <stop offset="100%" stopColor="#007AFF" stopOpacity="0" />
          </radialGradient>

          <linearGradient id={sheenId} x1="256" y1="24" x2="256" y2="262" gradientUnits="userSpaceOnUse">
            <stop offset="0%" stopColor="#FFFFFF" stopOpacity="0.46" />
            <stop offset="45%" stopColor="#FFFFFF" stopOpacity="0.14" />
            <stop offset="100%" stopColor="#FFFFFF" stopOpacity="0" />
          </linearGradient>

          <linearGradient id={rimId} x1="256" y1="24" x2="256" y2="488" gradientUnits="userSpaceOnUse">
            <stop offset="0%" stopColor="#FFFFFF" stopOpacity="0.58" />
            <stop offset="32%" stopColor="#FFFFFF" stopOpacity="0.16" />
            <stop offset="75%" stopColor="#003D99" stopOpacity="0.12" />
            <stop offset="100%" stopColor="#7AD1FF" stopOpacity="0.34" />
          </linearGradient>

          <linearGradient id={glyphId} x1="256" y1="108" x2="256" y2="404" gradientUnits="userSpaceOnUse">
            <stop offset="0%" stopColor="#FFFFFF" />
            <stop offset="78%" stopColor="#F5FAFF" />
            <stop offset="100%" stopColor="#DCEEFF" />
          </linearGradient>

          <filter
            id={shadowId}
            x="110"
            y="76"
            width="292"
            height="368"
            filterUnits="userSpaceOnUse"
            colorInterpolationFilters="sRGB"
          >
            <feDropShadow dx="0" dy="10" stdDeviation="12" floodColor="#00358A" floodOpacity="0.34" />
          </filter>
        </defs>

        <g clipPath={`url(#${clipId})`}>
          <rect x="24" y="24" width="464" height="464" fill={`url(#${bgId})`} />
          <rect x="24" y="24" width="464" height="464" fill={`url(#${causticId})`} />
          <ellipse cx="256" cy="96" rx="268" ry="152" fill={`url(#${sheenId})`} />

          <g filter={`url(#${shadowId})`}>
            <path
              d="M 312 136 C 286 104, 208 104, 186 144 C 168 176, 198 202, 256 216 C 308 228, 326 254, 294 278 C 272 294, 256 304, 256 332 L 256 378"
              stroke={`url(#${glyphId})`}
              strokeWidth="34"
              strokeLinecap="round"
              strokeLinejoin="round"
            />
            <path
              d="M 198 334 L 256 392 L 314 334"
              stroke={`url(#${glyphId})`}
              strokeWidth="34"
              strokeLinecap="round"
              strokeLinejoin="round"
            />
          </g>
        </g>

        <path
          d="M 256 26 C 385 26, 442 26, 464 48 C 486 70, 486 127, 486 256 C 486 385, 486 442, 464 464 C 442 486, 385 486, 256 486 C 127 486, 70 486, 48 464 C 26 442, 26 385, 26 256 C 26 127, 26 70, 48 48 C 70 26, 127 26, 256 26 Z"
          stroke={`url(#${rimId})`}
          strokeWidth="4"
        />
      </svg>

      {showWordmark && (
        <div className="flex flex-col leading-none">
          <span
            className="font-semibold tracking-tight text-[var(--ink-primary)]"
            style={{
              fontFamily: "'Rubik', system-ui, -apple-system, sans-serif",
              fontSize: Math.max(15, Math.round(size * 0.56)),
            }}
          >
            SamLoad
          </span>
          {subtitle && (
            <span className="mt-0.5 text-[11px] font-medium tracking-normal text-[var(--ink-secondary)]">
              {subtitle}
            </span>
          )}
        </div>
      )}
    </div>
  );
};

export default BrandLogo;
