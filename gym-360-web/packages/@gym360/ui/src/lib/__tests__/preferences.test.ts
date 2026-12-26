import { test, expect } from '@playwright/test';
import { readChangedCookie, readClientCookie } from '../client-cookie';
import { directionFor, isLocale, readLocaleFromCookie, writeLocaleCookie } from '../locale';
import { initialHtmlClass, isThemePref, readThemeFromCookie, writeThemeCookie } from '../theme';

const withPage = <T>(cookie: string, work: (page: { cookie: string }) => T): T => {
  const page = { cookie };
  Object.assign(globalThis, { document: page });
  try {
    return work(page);
  } finally {
    delete (globalThis as { document?: unknown }).document;
  }
};

test('the site opens in Arabic, right to left, until the person picks English', () => {
  for (const header of [null, undefined, '', 'other=en', 'gymapp_locale=fr', 'gymapp_locale=']) expect(readLocaleFromCookie(header)).toBe('ar');
  expect(readLocaleFromCookie('a=1; gymapp_locale=en; b=2')).toBe('en');
  expect([directionFor('ar'), directionFor('en')]).toEqual(['rtl', 'ltr']);
  expect(['ar', 'en', 'fr', null].map(isLocale)).toEqual([true, true, false, false]);
});

test('the language and the look are remembered for a year', () => {
  withPage('', (page) => {
    writeLocaleCookie('en');
    expect(page.cookie).toBe('gymapp_locale=en; path=/; max-age=31536000; SameSite=Lax');
    writeThemeCookie('dark');
    expect(page.cookie).toBe('gymapp_theme=dark; path=/; max-age=31536000; SameSite=Lax');
  });
  expect(() => { writeLocaleCookie('en'); writeThemeCookie('dark'); }).not.toThrow();
});

test('the look follows the device unless the person chose one', () => {
  for (const header of [null, '', 'other=dark', 'gymapp_theme=pink', 'gymapp_theme=']) expect(readThemeFromCookie(header)).toBe('system');
  expect([readThemeFromCookie('x=1; gymapp_theme=dark'), readThemeFromCookie('gymapp_theme=light')]).toEqual(['dark', 'light']);
  expect([initialHtmlClass('dark'), initialHtmlClass('light'), initialHtmlClass('system')]).toEqual(['dark', undefined, undefined]);
  expect(['light', 'dark', 'system', 'pink'].map(isThemePref)).toEqual([true, true, true, false]);
});

test('a saved choice is applied only when it is real and different', () => {
  withPage('a=1; gymapp_locale=en; empty=', () => {
    expect([readClientCookie('gymapp_locale'), readClientCookie('empty'), readClientCookie('gone')]).toEqual(['en', '', null]);
    expect(readChangedCookie('gymapp_locale', isLocale, 'ar')).toBe('en');
    expect(readChangedCookie('gymapp_locale', isLocale, 'en')).toBeNull();
    expect(readChangedCookie('a', isLocale, 'ar')).toBeNull();
    expect(readChangedCookie('gone', isLocale, 'ar')).toBeNull();
  });
  expect(readClientCookie('a')).toBeNull();
});
