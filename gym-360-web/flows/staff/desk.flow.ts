import type { Page } from '@playwright/test';
import { button, card, dialog, field } from '../support/page';
import { expect, test } from '../support/staff';
import { GYM } from '../support/staff-data';

const CHECK_IN = `POST ${GYM}/check-in`;
const PIN = `${GYM}/kiosk-pin`;

test("the visits page counts only today's visits", async ({ page, enter }) => {
  await enter('receptionist', '/check-ins');
  await expect(card(page, 'Total Today')).toContainText('1');
  await expect(card(page, 'QR Scans')).toContainText('1');
  await expect(page.locator('main')).toContainText('Ali Hassan');
  await expect(page.locator('main')).not.toContainText('Mona Adel');
});

async function typeNumber(page: Page, digits: string) {
  await button(page, /Numpad/).click();
  const window = dialog(page, 'Enter member number');
  for (const digit of digits) await button(window, digit).click();
  await button(window, 'Check In').click();
  return window;
}

test('a member checks in by number', async ({ page, room, enter }) => {
  await room.answers({ [CHECK_IN]: 'c9' });
  await enter('receptionist', '/check-ins');
  await typeNumber(page, '101');
  await expect(page.getByText('Checked in (#101).')).toBeVisible();
  expect(await room.bodySent(CHECK_IN)).toEqual({ method: 'MemberNumber', memberNumber: '101', staffId: 'desk-1' });
});

test('a refused number shows why, next to the keys', async ({ page, room, enter }) => {
  await room.refuses(CHECK_IN, 'Membership ended on 1 December');
  await enter('receptionist', '/check-ins');
  await expect(await typeNumber(page, '102')).toContainText('Membership ended on 1 December');
});

const byName = async (page: Page, text: string) => {
  await button(page, /^Manual/).click();
  await page.getByPlaceholder('Name, member ID or phone…').fill(text);
  await button(page, 'Check In').click();
};

test('a member is checked in by the end of their phone number', async ({ page, room, enter }) => {
  await room.answers({ [CHECK_IN]: 'c9' });
  await enter('receptionist', '/check-ins');
  await byName(page, '4567');
  await expect(page.getByText('Ali Hassan checked in (MANUAL).')).toBeVisible();
  expect(await room.bodySent(CHECK_IN)).toEqual({ method: 'Manual', memberId: 'm1', staffId: 'desk-1' });
});

test('an expired member is stopped at the desk', async ({ page, room, enter }) => {
  await enter('receptionist', '/check-ins');
  await byName(page, 'Mona');
  await expect(page.getByText('Mona Adel — membership is expired.')).toBeVisible();
  expect(await room.calls(CHECK_IN)).toEqual([]);
});

test('the first kiosk PIN needs no old one', async ({ page, room, enter }) => {
  await room.answers({ [`GET ${PIN}`]: { isSet: false, hash: null }, [`PUT ${PIN}`]: {} });
  await enter('manager', '/kiosk-pin');
  await expect(page.getByText(/No PIN is set/)).toBeVisible();
  await field(page, 'New PIN').fill('2580');
  await expect(button(page, 'Save')).toBeDisabled();
  await field(page, 'Confirm new PIN').fill('2580');
  await button(page, 'Save').click();
  await expect(page.getByText('Kiosk PIN saved')).toBeVisible();
  expect(await room.bodySent(`PUT ${PIN}`)).toEqual({ newPin: '2580' });
});

test('a wrong current PIN cannot remove the lock', async ({ page, room, enter }) => {
  await room.answers({ [`GET ${PIN}`]: { isSet: true, hash: null } });
  await room.refuses(`DELETE ${PIN}`, 'Current PIN is wrong');
  await enter('manager', '/kiosk-pin');
  await field(page, 'Current PIN').fill('1111');
  await button(page, 'Remove PIN').click();
  await button(dialog(page, 'Remove Kiosk PIN'), 'Remove').click();
  await expect(page.getByText('Current PIN is wrong')).toBeVisible();
  await expect(page.getByText('A PIN is set. It will be required to exit kiosk mode.')).toBeVisible();
  expect(await room.bodySent(`DELETE ${PIN}`)).toEqual({ currentPin: '1111' });
});
