'use client';

import * as React from 'react';
import { Monitor, Moon, Sun } from 'lucide-react';
import { useTheme } from '../hooks/use-theme';
import type { ThemePref } from '../lib/theme';

const ORDER: ThemePref[] = ['light', 'dark', 'system'];
const ICONS: Record<ThemePref, React.ComponentType<{ className?: string }>> = {
  light: Sun,
  dark: Moon,
  system: Monitor,
};
const LABELS: Record<ThemePref, string> = {
  light: 'Light',
  dark: 'Dark',
  system: 'System',
};

/** One round button: light, then dark, then as the computer is set. */
export function ThemeToggle() {
  const { theme, setTheme } = useTheme();
  const Icon = ICONS[theme];
  const next = ORDER[(ORDER.indexOf(theme) + 1) % ORDER.length]!;
  return (
    <button
      type="button"
      onClick={() => setTheme(next)}
      className="inline-flex h-9 w-9 items-center justify-center rounded-full border border-border bg-background text-foreground transition-colors hover:bg-accent hover:text-accent-foreground"
      aria-label={`Theme: ${LABELS[theme]} (click for ${LABELS[next]})`}
      title={`Theme: ${LABELS[theme]}`}
    >
      <Icon className="h-4 w-4" />
    </button>
  );
}
