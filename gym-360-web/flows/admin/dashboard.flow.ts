import { expect, test } from '../support/admin';
import { ANALYTICS, GOLD, SILVER } from '../support/admin-data';
import { page as listPage } from '../support/pages';
import { box, button, card, dialog, row, warning } from '../support/page';

const LATE = { ...GOLD, id: 'g4', name: 'Late House', paymentStatus: 'GracePeriod', memberCount: 5 };
const GONE = { ...GOLD, id: 'g5', name: 'Gone House', status: 'Terminated', paymentStatus: 'Paid', createdAt: '2026-12-25T10:00:00Z' };

const PLANS = [
  { plan: 'Pro', count: 3, percentage: 75, color: '#3b82f6' }, { plan: 'Starter', count: 1, percentage: 25, color: 'green' }, { plan: 'QA plan', count: 0, percentage: 0, color: '#94a3b8' },
];

test('the dashboard shows the price of each gym\'s plan, the biggest first, and no growth it did not measure', async ({ page, room, enter }) => {
  await room.answers({
    'GET /gyms': listPage([{ ...SILVER, status: 'Active' }, GOLD, GONE]),
    'GET /admin/analytics': { ...ANALYTICS, kpis: { ...ANALYTICS.kpis, trainerGrowthRate: 0 }, planDistribution: PLANS },
  });
  await enter('/');
  const best = box(page, 'Top Performing Gyms').getByRole('row');
  await expect(best.nth(1)).toContainText(/Gold House.*Pro.*1,500/);
  await expect(best.nth(2)).toContainText(/Silver House.*Starter.*700/);
  await expect(card(page, 'Total Gyms')).toContainText('2');
  await expect(card(page, 'Plan Prices per Month')).toContainText('+5%');
  await expect(card(page, 'Total Trainers')).not.toContainText('%');
  await expect(box(page, 'Revenue Trend')).toContainText('Not measured yet.');
  await expect(box(page, 'Plan Distribution').getByRole('listitem')).toHaveText(['Pro375%', 'Starter125%']);
  await expect(box(page, 'Recent Registrations')).not.toContainText('Gone House');
});

test('overdue gyms are suspended together after a question, and one that failed is said', async ({ page, room, enter }) => {
  await room.answers({ 'GET /gyms': listPage([GOLD, { ...GOLD, id: 'g6', name: 'Other House' }, LATE, { ...SILVER, paymentStatus: 'Overdue' }]), 'POST /admin/gyms/g1/suspend': {} });
  await room.refuses('POST /admin/gyms/g6/suspend', 'Paid an hour ago');
  await enter('/');
  await expect(page.locator('main')).toContainText('4 gyms with payment issues — 3 overdue, 1 in warning');
  await button(page, 'Bulk Suspend Overdue (2)').click();
  const window = dialog(page, 'Bulk Suspend Overdue Gyms');
  await expect(window).toContainText('Suspend 2 gyms whose payment is overdue?');
  await button(window, 'Cancel').click();
  await button(page, 'Bulk Suspend Overdue (2)').click();
  await button(window, 'Suspend all overdue').click();
  await expect(page.getByText('Suspended 1 gym. 1 failed: they are still open.')).toBeVisible();
  await expect(window).toHaveCount(0);
  expect(await room.bodySent('POST /admin/gyms/g1/suspend')).toEqual({ reason: 'Bulk suspend — payment overdue' });
  expect(await room.calls('POST /admin/gyms/g2/suspend')).toEqual([]);
});

test('"View All" of the payment warning opens the overdue gyms, not every gym', async ({ page, enter }) => {
  await enter('/');
  await page.getByRole('link', { name: 'View All' }).click();
  await expect(row(page, 'Gold House')).toBeVisible();
  await expect(row(page, 'Silver House')).toHaveCount(0);
});

for (const address of ['GET /admin/analytics', 'GET /gyms', 'GET /admin/gyms/plans']) {
  test(`a dashboard without ${address} says so instead of showing zeros, and can be tried again`, async ({ page, room, enter }) => {
    await room.refuses(address, 'Down', 500);
    await enter('/');
    await expect(warning(page, 'Could not load the dashboard.')).toBeVisible();
    await expect(card(page, 'Total Gyms')).toHaveCount(0);
    const good: Record<string, unknown> = { 'GET /admin/analytics': ANALYTICS, 'GET /gyms': listPage([GOLD]), 'GET /admin/gyms/plans': [] };
    await room.answers({ [address]: good[address] });
    await button(page, 'Try again').click();
    await expect(card(page, 'Total Gyms')).toBeVisible();
  });
}

test('each kind of admin sees only the pages they may open', async ({ page, enter }) => {
  const menu = page.locator('aside nav').getByRole('link');
  await enter('/', 'analyst');
  await expect(menu).toHaveText(['Dashboard', 'Platform Analytics', 'Churn Analytics']);
  await enter('/', 'support');
  await expect(menu).toHaveText(['Dashboard', 'Gyms', 'Users', 'Platform Analytics', 'Churn Analytics', 'Reports']);
  await enter('/', 'super_admin');
  await expect(menu).toHaveCount(12);
  await expect(menu.filter({ hasText: 'Gym Onboarding' })).toContainText('1');
});
