'use client';

import { useSiteText } from '@/lib/site-text';

function logoWords(gymName: string): { top: string; bottom: string } {
  const words = (gymName || 'Gym').trim().split(/\s+/).filter(Boolean);
  const top = (words[0] ?? 'GYM').toUpperCase().slice(0, 6);
  const bottom = (words.slice(1).join(' ') || '').toUpperCase().slice(0, 6);
  return { top, bottom };
}

function logoInitials(gymName: string): string {
  const initials = (gymName || 'Gym')
    .split(/\s+/)
    .filter(Boolean)
    .map((w) => w[0] ?? '')
    .join('')
    .slice(0, 2)
    .toUpperCase();
  return initials || 'GY';
}

export function GymLogo({ gymName }: { gymName: string }) {
  const { portal } = useSiteText();
  const { top, bottom } = logoWords(gymName);
  return (
    <div className="flex items-center gap-3">
      <div className="h-10 w-10 shrink-0 flex flex-col items-center justify-center rounded-xl bg-[#C41E3A] text-white font-heading font-extrabold leading-none">
        <span className="text-[10px] tracking-tight">{top}</span>
        {bottom && <span className="text-[8px] tracking-wide text-[#D4AF37]">{bottom}</span>}
      </div>
      <div>
        <div className="font-heading font-bold text-sm leading-tight">{gymName}</div>
        <p className="text-xs text-muted-foreground">{portal}</p>
      </div>
    </div>
  );
}

export function GymLogoCollapsed({ gymName }: { gymName: string }) {
  return (
    <div className="h-10 w-10 shrink-0 flex flex-col items-center justify-center rounded-xl bg-[#C41E3A] text-white font-heading font-extrabold leading-none">
      <span className="text-[10px] tracking-tight">{logoInitials(gymName)}</span>
    </div>
  );
}
