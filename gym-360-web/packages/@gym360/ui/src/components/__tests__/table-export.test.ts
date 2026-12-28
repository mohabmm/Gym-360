import { test, expect } from '@playwright/test';
import { createTable, getCoreRowModel, getFilteredRowModel, getPaginationRowModel, getSortedRowModel, type Table } from '@tanstack/react-table';
import { displayedRowCount, exportRowsToCsv, searchBinding, serverPageCount, type SearchBindingOptions } from '../data-table-utils';

type Person = Record<string, unknown>;

const table = (columns: string[], shown = 0) =>
  ({ getVisibleLeafColumns: () => columns.map((id) => ({ id })), getFilteredRowModel: () => ({ rows: Array.from({ length: shown }) }) }) as unknown as Table<Person>;

/** The real table behind the lists of the sites, ten rows a page. */
const listOf = (columns: string[], people: Person[]) =>
  createTable<Person>({
    data: people, columns: columns.map((id) => ({ id, accessorFn: (person: Person) => person[id] })), state: { pagination: { pageIndex: 0, pageSize: 10 }, columnFilters: [], sorting: [] },
    onStateChange: () => {}, renderFallbackValue: null, getCoreRowModel: getCoreRowModel(), getFilteredRowModel: getFilteredRowModel(), getSortedRowModel: getSortedRowModel(), getPaginationRowModel: getPaginationRowModel(),
  });

/** The file the Export button saves. */
async function exported(columns: string[], people: Person[]) {
  let file: Blob | undefined;
  const link = { href: '', download: '', click() {} };
  const realUrl = globalThis.URL;
  Object.assign(globalThis, { document: { createElement: () => link }, URL: { createObjectURL: (b: Blob) => { file = b; return 'blob:x'; }, revokeObjectURL() {} } });
  try {
    exportRowsToCsv(listOf(columns, people));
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

// The list showed ten people a page, and Export saved those ten without a word.
test('the exported file holds everyone in the list, not only the page on screen', async () => {
  const { lines } = await exported(['name'], Array.from({ length: 12 }, (_, i) => ({ name: `Member ${i + 1}` })));
  expect(lines).toHaveLength(13);
  expect(lines.at(-1)).toBe('Member 12');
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
