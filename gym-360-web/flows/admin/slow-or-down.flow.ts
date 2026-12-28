import type { Page } from '@playwright/test';
import { expect, test } from '../support/admin';
import { CHAT_FLAG, goldHousePage, PRESETS } from '../support/admin-data';
import { box, button, dialog, field, row, warning } from '../support/page';
import { ranOutToken } from '../support/room';
import { openedAnHourAgo } from '../support/site';

test('a page left open for an hour keeps working: nobody is thrown out to sign in', async ({ page, room, enter }) => {
  await room.answers(goldHousePage());
  await openedAnHourAgo(page, ranOutToken(room.name));
  await enter('/gyms');
  await expect(row(page, 'Gold House')).toBeVisible();
  await row(page, 'Gold House').click();
  await expect(page.getByText('Plan: Pro')).toBeVisible();
  await expect(page).toHaveURL(/\/gyms\/g1$/);
});

/** Holds a call back like a slow line, until `let go`. */
async function slow(page: Page, address: string) {
  let letGo = () => {};
  const free = new Promise<void>((resolve) => { letGo = resolve; });
  await page.route(address, async (route) => {
    if (route.request().method() === 'POST') await free;
    await route.fallback();
  });
  return letGo;
}

test('on a slow line a new plan and a new admin cannot be sent twice', async ({ page, room, enter }) => {
  await room.answers({ 'POST /admin/plans': 'new', 'POST /admin/users': 'a9' });
  const planArrives = await slow(page, '**/admin/plans');
  await enter('/plans');
  await button(page, /Create Plan/).click();
  const plan = dialog(page, 'Create Plan');
  await field(plan, 'Plan Name').fill('Mini');
  await field(plan, 'Plan Code').fill('mini');
  await plan.getByRole('button').last().click();
  await expect(plan.getByRole('button').last()).toBeDisabled();
  planArrives();
  await expect(plan).toHaveCount(0);

  const adminArrives = await slow(page, '**/admin/users');
  await enter('/settings');
  await button(page, 'Admin Team').click();
  await button(page, /Add Admin/).click();
  const admin = dialog(page, 'Add Admin User');
  for (const [label, value] of [['First Name', 'Rana'], ['Last Name', 'Said'], ['Email', 'rana@x.com'], ['Password', 'pass-word-1']]) await field(admin, label).fill(value);
  await admin.getByRole('button').last().click();
  await expect(admin.getByRole('button').last()).toBeDisabled();
  adminArrives();
  await expect(admin).toHaveCount(0);
});

// Every feature looked OFF with no exception, and "Add Override" then forced it ON against the plan.
for (const address of ['GET /admin/plans/feature-matrix', 'GET /admin/gyms/g1/feature-overrides'] as const) {
  test(`a gym's features cannot be changed without ${address}`, async ({ page, room, enter }) => {
    await room.answers(goldHousePage());
    await room.refuses(address, 'Down', 500);
    await enter('/gyms/g1');
    await button(page, 'Subscription & Features').click();
    await expect(warning(page, "Could not load this gym's features, so they cannot be changed now.")).toBeVisible();
    await expect(button(page, 'Add Override')).toHaveCount(0);
    await expect(button(page, 'Change Plan')).toBeVisible();
  });
}

test('gyms that cannot be read do not make every plan look unused', async ({ page, room, enter }) => {
  await room.refuses('GET /gyms', 'Down', 500);
  await enter('/subscriptions');
  await expect(warning(page, 'Could not load the gyms and what they pay.')).toBeVisible();
  await expect(box(page, 'Pro')).toContainText('Gyms—Revenue—');
  await expect(page.getByText('Active Subscriptions')).toHaveCount(0);
});

test('owners that cannot be read are not "no owner accounts"', async ({ page, room, enter }) => {
  await room.refuses('GET /admin/users', 'Down', 500);
  await enter('/gyms');
  await button(page, /Add Gym/).click();
  await expect(dialog(page, 'Add Gym')).toContainText('The gym owners could not be loaded.');
  await expect(dialog(page, 'Add Gym')).not.toContainText('Create an owner account first');
  await enter('/users');
  await expect(page.locator('main')).toContainText('Failed to load users');
  await expect(page.locator('main')).not.toContainText('0 users');
});

test('presets without the list of features say so', async ({ page, room, enter }) => {
  await room.refuses('GET /admin/feature-flags/catalog', 'Down', 500);
  await enter('/feature-flags/presets');
  await expect(page.locator('main')).toContainText(/could not load/i);
  await expect(button(page, 'Save')).toHaveCount(0);
});

const FLAG = '/admin/feature-flags/gyms/g1';
const NOTES_FLAG = { ...CHAT_FLAG, key: 'pt.notes', module: 'pt', nameEn: 'Coach notes' };
const switchedOff = (feature: typeof CHAT_FLAG) => ({ feature, enabled: false, source: 'preset', hasOverride: false, presetValue: false, reason: null, updatedAtUtc: null });
const GYM_FLAGS = { gymId: 'g1', name: 'Gold House', presetCode: 'business', flags: [switchedOff(CHAT_FLAG), switchedOff(NOTES_FLAG)] };

test("one gym is moved to another preset from its own page, and its features follow", async ({ page, room, enter }) => {
  await room.answers({ [`GET ${FLAG}`]: GYM_FLAGS, [`PUT ${FLAG}/preset`]: { affectedGyms: 1 } });
  await enter('/feature-flags/gyms/g1');
  await expect(page.locator('main').getByRole('switch')).toHaveCount(2);
  await expect(page.locator('main').getByRole('switch').first()).toHaveAttribute('aria-label', 'Coach notes');
  await page.locator('main select').selectOption('pt_module');
  const window = dialog(page, 'Change preset?');
  await expect(window).toContainText(`1 gym(s) will switch to “${PRESETS[1].nameEn}”`);
  await room.answers({ [`GET ${FLAG}`]: { ...GYM_FLAGS, presetCode: 'pt_module', flags: [switchedOff(CHAT_FLAG), { ...switchedOff(NOTES_FLAG), enabled: true }] } });
  await button(window, 'Confirm').click();
  await expect(page.getByRole('switch', { name: 'Coach notes' })).toHaveAttribute('aria-checked', 'true');
  await expect(page.locator('main select')).toHaveValue('pt_module');
  expect(await room.bodySent(`PUT ${FLAG}/preset`)).toEqual({ presetCode: 'pt_module' });
});

// The clock of the first message took the second one away with it, after a second.
test('a failure right after a success stays long enough to be read', async ({ page, room, enter }) => {
  const chat = `PUT ${FLAG}/overrides/communication.chat` as const;
  await room.answers({ [`GET ${FLAG}`]: GYM_FLAGS, [chat]: {} });
  await page.clock.install();
  await enter('/feature-flags/gyms/g1');
  const press = async () => {
    await page.getByRole('switch', { name: 'Chat' }).click();
    await button(dialog(page, 'Change this flag for this gym?'), 'Confirm').click();
  };
  const said = page.locator('main').getByRole('status');
  await press();
  await expect(said).toContainText('Saved.');
  await page.clock.runFor(4000);
  await room.refuses(chat, 'Down', 500);
  await press();
  await expect(said).toContainText('Down');
  await page.clock.runFor(3000);
  await page.waitForTimeout(300); // the page draws what the clock changed
  await expect(said).toContainText('Down');
  await page.clock.runFor(3000);
  await expect(said).toHaveCount(0);
});
