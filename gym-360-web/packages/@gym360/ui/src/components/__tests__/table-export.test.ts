import { test, expect } from '@playwright/test';
import type { Row, Table } from '@tanstack/react-table';
import { displayedRowCount, exportRowsToCsv, searchBinding, serverPageCount, type SearchBindingOptions } from '../data-table-utils';

type Person = Record<string, unknown>;

const table = (columns: string[], shown = 0) =>
  ({ getVisibleLeafColumns: () => columns.map((id) => ({ id })), getFilteredRowModel: () => ({ rows: Array.from({ length: shown }) }) }) as unknown as Table<Person>;
const row = (person: Person) =>
  ({ getAllCells: () => Object.entries(person).map(([id, value]) => ({ column: { id }, getValue: () => value })) }) as unknown as Row<Person>;

/** The file the Export button saves. */
async function exported(columns: string[], people: Person[]) {
  let file: Blob | undefined;
  const link = { href: '', download: '', click() {} };
  const realUrl = globalThis.URL;
  Object.assign(globalThis, { document: { createElement: () => link }, URL: { createObjectURL: (b: Blob) => { file = b; return 'blob:x'; }, revokeObjectURL() {} } });
  try {
    exportRowsToCsv(table(columns), people.map(row));
    return { name: link.download, lines: new TextDecoder().decode(await file!.arrayBuffer()).split('\n') };
  } finally {
    globalThis.URL = realUrl;
    delete (globalThis as { document?: unknown }).document;
  }
}

test('exporting members keeps every value in its own column, even a name with a comma', async () => {
  const { name, lines } = await exported(['name', 'phone', 'section'], [{ name: 'Hassan, Ali', phone: '0100' }, { name: 'منى', phone: null, section: 'Womens' }]);
  expect(name).toBe('export.csv');
  expect(lines).toEqual(['name,phone,section', '"Hassan, Ali",0100,', 'منى,,Womens']);
});

const search = (extra: Partial<SearchBindingOptions>) => {
  const calls: unknown[] = [];
  const options: SearchBindingOptions = {
    columnFilters: [{ id: 'name', value: 'ali' }, { id: 'status', value: 'active' }], globalFilter: 'all',
    setColumnFilters: (update) => calls.push(update(options.columnFilters)), setGlobalFilter: (v) => calls.push(v), ...extra,
  };
  return { ...searchBinding(options), calls };
};

test('the search box asks the server when the page searches on the server', () => {
  const typed: string[] = [];
  const box = search({ onSearchChange: (v) => typed.push(v), searchValue: 'mo', searchColumn: 'name' });
  box.onChange('mona');
  expect([box.value, typed, box.calls]).toEqual(['mo', ['mona'], []]);
  expect(search({ onSearchChange: () => {} }).value).toBe('');
});

test('searching one column replaces that column\'s search and keeps the other filters', () => {
  const box = search({ searchColumn: 'name' });
  box.onChange('mona');
  expect([box.value, box.calls]).toEqual(['ali', [[{ id: 'status', value: 'active' }, { id: 'name', value: 'mona' }]]]);
  expect(search({ searchColumn: 'phone' }).value).toBe('');
});

test('without a column the search looks everywhere', () => {
  const box = search({});
  box.onChange('mona');
  expect([box.value, box.calls]).toEqual(['all', ['mona']]);
});

test('"Showing X of Y" uses the gym\'s total when pages come from the server', () => {
  expect([displayedRowCount(table([], 3), true, 41, 20), displayedRowCount(table([], 3), true, undefined, 20), displayedRowCount(table([], 3), false, 41, 20)]).toEqual([41, 20, 3]);
  expect([serverPageCount(true, 41, 20), serverPageCount(true, 40, 20), serverPageCount(true, 0, 20), serverPageCount(false, 41, 20)]).toEqual([3, 2, undefined, undefined]);
});
