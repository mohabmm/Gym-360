import { row } from '../support/page';
import { page as listPage } from '../support/pages';
import { expect, test } from '../support/staff';
import { ALI, GYM } from '../support/staff-data';

test('a long list of members is read page by page, and a search starts from its first page', async ({ page, room, enter }) => {
  const list = `GET ${GYM}/members` as const;
  await room.answers({ [list]: listPage(Array.from({ length: 45 }, (_, i) => ({ ...ALI, memberId: `n${i}`, firstName: `Member${i + 1}` }))) });
  const member = (n: number) => row(page, new RegExp(`Member${n} Hassan`));
  await enter('receptionist', '/members');
  await expect(member(1)).toBeVisible();
  const shownPage = page.locator('main').getByText(/^Page \d+ of \d+$/);
  const next = page.locator('main button:has(svg.lucide-chevron-right)');
  const asked = async () => (await room.calls(list)).at(-1)?.query;
  const first = await asked();
  await expect(shownPage).toHaveText(`Page 1 of ${Math.ceil(45 / Number(first?.pageSize))}`);
  await next.click();
  await expect(shownPage).toHaveText(/^Page 2 of/);
  await expect(member(Number(first?.pageSize) + 1)).toBeVisible();
  await expect(member(1)).toHaveCount(0);
  await page.getByPlaceholder(/Search by name, phone/).fill('Member');
  await expect.poll(asked).toMatchObject({ page: '1', search: 'Member' });
  await expect(shownPage).toHaveText(/^Page 1 of/);
});

// A press put an arrow on the heading as if the whole list were sorted, and moved nothing.
test('a list read page by page does not offer to sort itself', async ({ page, enter }) => {
  await enter('receptionist', '/members');
  await expect(row(page, 'Ali Hassan')).toBeVisible();
  await expect(page.getByRole('columnheader').first().locator('svg')).toHaveCount(0);
});
