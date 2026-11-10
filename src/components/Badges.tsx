import React from 'react';

type BadgeKind = 'attendance' | 'warning' | 'drop' | 'shield' | 'rise' | 'helmet';

const PALETTE: Record<BadgeKind, { from: string; to: string; edge: string }> = {
  attendance: { from: '#58b878', to: '#2f8f55', edge: '#206b3f' },
  warning: { from: '#f0a04b', to: '#d9822b', edge: '#a85f19' },
  drop: { from: '#ef6a52', to: '#d4452f', edge: '#a32f1f' },
  shield: { from: '#5b85e0', to: '#3a5fc0', edge: '#274391' },
  rise: { from: '#4db6ac', to: '#2c8f86', edge: '#1d6a63' },
  helmet: { from: '#f7cb5b', to: '#e5a92c', edge: '#b88218' },
};

const Glyph: React.FC<{ kind: BadgeKind }> = ({ kind }) => {
  const white = { fill: 'none', stroke: '#fff', strokeWidth: 5, strokeLinecap: 'round' as const, strokeLinejoin: 'round' as const };
  switch (kind) {
    case 'attendance':
      return (
        <g>
          <rect x="22" y="26" width="56" height="52" rx="8" fill="#fff" />
          <rect x="22" y="26" width="56" height="14" rx="6" fill="#d9f0e1" />
          <path d="M36 52l10 10 18-18" {...white} stroke="#2f8f55" />
        </g>
      );
    case 'warning':
      return (
        <g>
          <path d="M50 22L80 74H20Z" fill="#fff" stroke="#fff" strokeWidth="6" strokeLinejoin="round" />
          <path d="M50 42v16" {...white} stroke="#d9822b" />
          <circle cx="50" cy="66" r="3.5" fill="#d9822b" />
        </g>
      );
    case 'drop':
      return <path d="M50 24v40M33 50l17 18 17-18" {...white} strokeWidth={9} />;
    case 'shield':
      return (
        <g>
          <path d="M50 20l26 9v20c0 15-11 27-26 32-15-5-26-17-26-32V29z" fill="#fff" />
          <path d="M50 38l4 9 10 1-7.5 6.5 2.5 10L50 59l-9 5.5 2.5-10L36 48l10-1z" fill="#3a5fc0" />
        </g>
      );
    case 'rise':
      return <path d="M50 76V36M33 50l17-18 17 18" {...white} strokeWidth={9} />;
    case 'helmet':
      return (
        <g>
          <path d="M24 60c0-18 11-30 26-30s26 12 26 30z" fill="#fff" />
          <rect x="45" y="30" width="10" height="30" rx="3" fill="#e5a92c" opacity="0.55" />
          <path d="M16 60h68a4 4 0 0 1 0 8H20a4 4 0 0 1-4-8z" fill="#fff" />
          <path d="M70 22l2.5 5 5 2.5-5 2.5-2.5 5-2.5-5-5-2.5 5-2.5z" fill="#fff" />
        </g>
      );
  }
};

export const Badge: React.FC<{ kind: BadgeKind; size?: number; label?: string }> = ({ kind, size = 72, label }) => {
  const c = PALETTE[kind];
  const id = `badge-${kind}`;
  return (
    <svg width={size} height={size} viewBox="0 0 100 100" role="img" aria-label={label || kind}>
      <defs>
        <linearGradient id={id} x1="0" y1="0" x2="0" y2="1">
          <stop offset="0" stopColor={c.from} />
          <stop offset="1" stopColor={c.to} />
        </linearGradient>
      </defs>
      <rect x="3" y="3" width="94" height="94" rx="24" fill={c.edge} />
      <rect x="6" y="6" width="88" height="88" rx="21" fill={`url(#${id})`} />
      <rect x="6" y="6" width="88" height="40" rx="21" fill="#fff" opacity="0.14" />
      <Glyph kind={kind} />
    </svg>
  );
};

export const ACHIEVEMENTS: Array<{ kind: BadgeKind; label: string }> = [
  { kind: 'attendance', label: 'Perfect attendance' },
  { kind: 'warning', label: 'Hazard spotter' },
  { kind: 'drop', label: 'Zero incidents' },
  { kind: 'shield', label: 'Safety champion' },
  { kind: 'rise', label: 'Streak climber' },
  { kind: 'helmet', label: 'Full PPE' },
];
