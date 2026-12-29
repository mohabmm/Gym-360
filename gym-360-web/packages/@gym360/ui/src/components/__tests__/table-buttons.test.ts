import { test, expect } from '@playwright/test';
import { drawPage } from '../../../../../../test-support/page';
import { DataTable } from '../data-table';

const ROWS = [{ name: 'Ali' }];
const COLUMNS = [
  { accessorKey: 'name', header: 'Name' },
  { id: 'actions', header: '', cell: () => 'Suspend' },
];

const classOf = (html: string, tag: 'td' | 'th' | 'div', text: string) => [...html.matchAll(new RegExp(`<${tag}[^>]*class="([^"]*)"[^>]*>(?:<div[^>]*>)?${text}<`, 'g'))].map((m) => m[1].split(' '));

// WA-2: on a normal laptop the buttons of the Users table stood outside it, and nothing said that it slides.
test("a row's buttons stay in sight while the rest of a wide table slides under them", async () => {
  const [buttons] = classOf(await drawPage(DataTable, { data: ROWS, columns: COLUMNS } as never), 'td', 'Suspend');
  expect(buttons).toEqual(expect.arrayContaining(['sticky', 'end-0']));
});

test('on a phone the buttons have a whole line of the card, never cut', async () => {
  const [line] = classOf(await drawPage(DataTable, { data: ROWS, columns: COLUMNS } as never), 'div', 'Suspend');
  expect(line).toContain('col-span-2');
  expect(line).not.toContain('truncate');
});
