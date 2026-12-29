import { readdirSync } from 'node:fs';
import { join } from 'node:path';

interface Table { name: string; en: object; ar: object }

const isTable = (value: unknown): value is { en: object; ar: object } => typeof (value as Table | null)?.en === 'object' && typeof (value as Table | null)?.ar === 'object';

/** `ptText('ar')` and its like give one language of a table. */
const askedFor = (say: (lang: string) => unknown) => {
  const [en, ar] = [say('en'), say('ar')];
  return isTable({ en, ar }) ? { en: en as object, ar: ar as object } : null;
};

/** Every table of words in a folder's "…-text.ts" files. Call it while the tests are collected. */
export function wordTables(folder: string, others: string[] = []): Table[] {
  const files = [...readdirSync(folder).filter((name) => name.endsWith('-text.ts')), ...others];
  return files.flatMap((file) =>
    // eslint-disable-next-line @typescript-eslint/no-require-imports
    Object.entries(require(join(folder, file)) as Record<string, unknown>).flatMap(([name, value]) => {
      const table = isTable(value) ? value : typeof value === 'function' && value.length === 1 && /Text$/.test(name) && !name.startsWith('use') ? askedFor(value as never) : null;
      return table ? [{ name: `${file} ${name}`, en: table.en, ar: table.ar }] : [];
    }),
  );
}

/** Each word by its path; a sentence made of parts is said with example parts. */
export function flatWords(table: object, path = ''): [string, string][] {
  return Object.entries(table).flatMap(([key, value]): [string, string][] => {
    const at = path ? `${path}.${key}` : key;
    if (typeof value === 'function') return [[at, sayWithExamples(value as never)]];
    return typeof value === 'object' && value !== null ? flatWords(value, at) : [[at, String(value)]];
  });
}

const EXAMPLE = { remaining: 3, total: 10 };
function sayWithExamples(say: (...parts: unknown[]) => string): string {
  return say(...Array.from({ length: say.length }, () => Object.assign(new String('3'), EXAMPLE)));
}
