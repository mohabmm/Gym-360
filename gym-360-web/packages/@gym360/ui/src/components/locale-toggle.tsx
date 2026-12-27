'use client';

import { useLocale } from '../hooks/use-locale';
import type { Locale } from '../lib/locale';
import { cn } from '../lib/utils';

interface LocaleToggleProps {
  /** Called once the page's language and direction have changed: pass `router.refresh` to re-render server components. */
  onAfterChange: () => void;
}

/** "AR | EN": writes the language cookie, turns the page around, and lets the site refresh. */
export function LocaleToggle({ onAfterChange }: LocaleToggleProps) {
  const { locale, setLocale } = useLocale();

  const change = (next: Locale) => {
    if (next === locale) return;
    setLocale(next);
    onAfterChange();
  };

  return (
    <div role="group" className="inline-flex items-center rounded-full border border-border bg-background p-0.5 text-xs font-semibold">
      {(['ar', 'en'] as const).map((code) => (
        <button
          key={code}
          type="button"
          onClick={() => change(code)}
          aria-pressed={locale === code}
          className={cn(
            'rounded-full px-2.5 py-1 uppercase transition-colors',
            locale === code ? 'bg-primary text-primary-foreground shadow-sm' : 'text-muted-foreground hover:text-foreground',
          )}
        >
          {code.toUpperCase()}
        </button>
      ))}
    </div>
  );
}
