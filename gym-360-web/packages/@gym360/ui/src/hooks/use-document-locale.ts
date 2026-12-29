'use client';

import { createContext, useContext, useSyncExternalStore } from 'react';
import { DEFAULT_LOCALE, pageLocale, type Locale } from '../lib/locale';

/** The language the server drew <html> in; the root layout hands it over, so the first paint is already right. */
export const ServerLocale = createContext<Locale>(DEFAULT_LOCALE);

function onLanguageChange(tell: () => void) {
  const observer = new MutationObserver(tell);
  observer.observe(document.documentElement, { attributes: true, attributeFilter: ['lang'] });
  return () => observer.disconnect();
}

/**
 * Current locale from <html lang>, kept in sync when the header LocaleToggle switches it
 * (the toggle rewrites lang/dir on <html> without remounting client components).
 */
export function useDocumentLocale(): Locale {
  const drawnIn = useContext(ServerLocale);
  return useSyncExternalStore(onLanguageChange, pageLocale, () => drawnIn);
}
