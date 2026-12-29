/** Runs `work` as on a page in this language: the sites read it from <html lang>. */
export function onPage<T>(lang: 'ar' | 'en', work: () => T): T {
  const before = Object.getOwnPropertyDescriptor(globalThis, 'document');
  Object.defineProperty(globalThis, 'document', { value: { documentElement: { lang } }, configurable: true });
  try {
    return work();
  } finally {
    if (before) Object.defineProperty(globalThis, 'document', before);
    else Reflect.deleteProperty(globalThis, 'document');
  }
}
