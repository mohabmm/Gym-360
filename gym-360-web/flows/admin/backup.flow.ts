import { expect, test } from '../support/admin';

const late = { 'GET /admin/backup-status': { state: 'late', lastGoodCopyAt: '2027-01-08T01:30:00Z' } };

test('a missing database copy is in front of the super admin on every page', async ({ page, room, enter }) => {
  await room.answers(late);
  for (const path of ['/', '/gyms']) {
    await enter(path);
    await expect(page.getByRole('alert').filter({ hasText: 'copy of the database was not taken' }), path).toContainText('8 Jan 2027');
  }
});

test('it is said in Arabic too, and only to the super admin', async ({ page, room, enter }) => {
  await room.answers(late);
  await enter('/', 'super_admin', 'ar');
  await expect(page.getByText('النسخة الاحتياطية بتاعة النهارده ما اتاخدتش')).toBeVisible();
  await enter('/', 'admin');
  await expect(page.getByRole('heading', { name: 'Dashboard' })).toBeVisible();
  await expect(page.getByText(/copy of the database/)).toHaveCount(0);
});

test('on a good day there is no word about it', async ({ page, enter }) => {
  await enter('/');
  await expect(page.getByRole('heading', { name: 'Dashboard' })).toBeVisible();
  await expect(page.getByText(/copy of the database/)).toHaveCount(0);
});
