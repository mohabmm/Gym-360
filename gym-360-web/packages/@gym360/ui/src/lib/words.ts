import { useDocumentLocale } from '../hooks/use-document-locale';
import type { Locale } from './locale';

/** The words of one part of a site in both languages, and the ones of the page on screen. */
export interface Words<T> {
  en: T;
  ar: T;
  of: (locale: Locale) => T;
  use: () => T;
}

/** `ar` must have the same words as `en`: a missing one does not compile. */
export function words<T extends object>(en: T, ar: NoInfer<T>): Words<T> {
  const of = (locale: Locale) => (locale === 'ar' ? ar : en);
  return { en, ar, of, use: () => of(useDocumentLocale()) };
}
