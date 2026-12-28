import type { Page } from '@playwright/test';
import { button, card, dialog, field } from '../support/page';
import { expect, test } from '../support/staff';
import { page as listPage } from '../support/pages';
import { ALI, GYM, visit } from '../support/staff-data';

const CHECK_IN = `POST ${GYM}/check-in`;
const CHECKED_IN = { success: true, checkInId: 'c9', memberName: 'Ali Hassan', memberPhotoUrl: null, gymName: 'Gold House', errorCode: null, errorMessage: null };
const PIN = `${GYM}/kiosk-pin`;

test("the visits page counts only today's visits", async ({ page, enter }) => {
  await enter('receptionist', '/check-ins');
  await expect(card(page, 'Total Today')).toContainText('1');
  await expect(card(page, 'QR Scans')).toContainText('1');
  await expect(page.locator('main')).toContainText('Ali Hassan');
  await expect(page.locator('main')).not.toContainText('Mona Adel');
});

test('on a busy day every visit is counted, not only the last hundred', async ({ page, room, enter }) => {
  await room.answers({ [`GET ${GYM}/check-ins`]: listPage(Array.from({ length: 130 }, (_, i) => visit(`v${i}`, ALI, i % 13 ? 'QR' : 'MemberNumber'))) });
  await enter('receptionist', '/check-ins');
  await expect(card(page, 'Total Today')).toContainText('130');
  await expect(card(page, 'QR Scans')).toContainText('120');
  await expect(card(page, 'Numpad')).toContainText('10');
});

async function typeNumber(page: Page, digits: string) {
  await button(page, /Numpad/).click();
  const window = dialog(page, 'Enter member number');
  for (const digit of digits) await button(window, digit).click();
  await button(window, 'Check In').click();
  return window;
}

test('a member checks in by number', async ({ page, room, enter }) => {
  await room.answers({ [CHECK_IN]: CHECKED_IN });
  await enter('receptionist', '/check-ins');
  await typeNumber(page, '101');
  await expect(page.getByText('Checked in (#101).')).toBeVisible();
  expect(await room.bodySent(CHECK_IN)).toEqual({ method: 'MemberNumber', memberNumber: '101', staffId: 'desk-1' });
});

test('a refused number shows why, next to the keys', async ({ page, room, enter }) => {
  await room.refuses(CHECK_IN, "The member's membership is frozen and cannot check in.", 400, 'Gyms.MemberFrozen');
  await enter('receptionist', '/check-ins');
  await expect(await typeNumber(page, '102')).toContainText("The member's membership is frozen and cannot check in.");
});

const byName = async (page: Page, text: string) => {
  await button(page, /^Manual/).click();
  await page.getByPlaceholder('Name, member ID or phone…').fill(text);
  await button(page, 'Check In').click();
};

test('a member is checked in by the end of their phone number', async ({ page, room, enter }) => {
  await room.answers({ [CHECK_IN]: CHECKED_IN });
  await enter('receptionist', '/check-ins');
  await button(page, /^Manual/).click();
  await page.getByPlaceholder('Name, member ID or phone…').fill('4567');
  await page.keyboard.press('Enter');
  await expect(page.getByText('Ali Hassan checked in (MANUAL).')).toBeVisible();
  expect(await room.bodySent(CHECK_IN)).toEqual({ method: 'Manual', memberId: 'm1', staffId: 'desk-1' });
});

test('a frozen member is stopped at the desk', async ({ page, room, enter }) => {
  await enter('receptionist', '/check-ins');
  await byName(page, 'Mona');
  await expect(page.getByText('Mona Adel — membership is frozen.')).toBeVisible();
  expect(await room.calls(CHECK_IN)).toEqual([]);
});

const NAMESAKE = { ...ALI, memberId: 'm3', phoneNumber: '01229998887' };

test('two members with one name: the one the desk picks comes in, never simply the first', async ({ page, room, enter }) => {
  await room.answers({ [CHECK_IN]: CHECKED_IN, [`GET ${GYM}/members`]: listPage([ALI, NAMESAKE]) });
  await enter('receptionist', '/check-ins');
  await byName(page, 'Ali Hassan');
  await expect(page.getByRole('alert').filter({ hasText: '2 members match "Ali Hassan". Pick one from the list.' })).toBeVisible();
  expect(await room.calls(CHECK_IN)).toEqual([]);
  await page.getByRole('listitem').filter({ hasText: '01229998887' }).click();
  await button(page, 'Check In').click();
  await expect(page.getByText('Ali Hassan checked in (MANUAL).')).toBeVisible();
  expect(await room.bodySent(CHECK_IN)).toMatchObject({ memberId: 'm3' });
});

test('a wrong digit is taken back on the number keys', async ({ page, enter }) => {
  await enter('receptionist', '/check-ins');
  await button(page, /Numpad/).click();
  const window = dialog(page, 'Enter member number');
  const shown = window.getByTestId('member-number');
  await expect(button(window, 'Check In')).toBeDisabled();
  for (const digit of '1234567') await button(window, digit).click();
  await expect(shown).toHaveText('123456');
  await button(window, 'Delete last digit').click();
  await expect(shown).toHaveText('12345');
  await button(window, 'Clear').click();
  await button(window, '0').click();
  await expect(shown).toHaveText('0');
});

test('a computer without a camera says so, and the page still works after closing', async ({ page, enter }) => {
  await enter('receptionist', '/check-ins');
  await button(page, /Scan QR/).click();
  const window = dialog(page, 'Scan Member QR');
  await expect(window).toContainText(/camera|device|permission/i);
  await expect(window.locator('.text-red-600')).toBeVisible();
  await window.getByRole('button').first().click();
  await expect(window).toHaveCount(0);
  await expect(card(page, 'Total Today')).toContainText('1');
});

test("visits that cannot be loaded are not shown as a day without visits", async ({ page, room, enter }) => {
  await room.refuses(`GET ${GYM}/check-ins`, 'Down', 500);
  await enter('receptionist', '/check-ins');
  await expect(page.getByText("Today's visits could not be loaded.")).toBeVisible();
  await expect(page.getByText('No check-ins recorded today.')).toHaveCount(0);
  await expect(page.getByText(/Some information could not be loaded/)).toBeVisible();
});

test('changing the kiosk PIN needs the old one and the new one twice', async ({ page, room, enter }) => {
  await room.answers({ [`GET ${PIN}`]: { isSet: true, hash: null }, [`PUT ${PIN}`]: {} });
  await enter('manager', '/kiosk-pin');
  await field(page, 'New PIN').fill('12a34');
  await expect(field(page, 'New PIN')).toHaveValue('1234');
  await field(page, 'Confirm new PIN').fill('1235');
  await expect(button(page, 'Save')).toBeDisabled();
  await field(page, 'Confirm new PIN').fill('1234');
  await button(page, 'Save').click();
  await expect(page.getByText('Enter the current PIN.')).toBeVisible();
  expect(await room.calls(`PUT ${PIN}`)).toEqual([]);
  await field(page, 'Current PIN').fill('9999');
  await button(page, 'Save').click();
  await expect(page.getByText('Kiosk PIN saved')).toBeVisible();
  expect(await room.bodySent(`PUT ${PIN}`)).toEqual({ currentPin: '9999', newPin: '1234' });
  await expect(field(page, 'Current PIN')).toHaveValue('');
});

test('with the right PIN the lock is removed', async ({ page, room, enter }) => {
  await room.answers({ [`GET ${PIN}`]: { isSet: true, hash: null }, [`DELETE ${PIN}`]: {} });
  await enter('manager', '/kiosk-pin');
  await field(page, 'Current PIN').fill('12');
  await button(page, 'Remove PIN').click();
  await expect(page.getByText('Enter the current PIN to remove it.')).toBeVisible();
  await field(page, 'Current PIN').fill('1234');
  await button(page, 'Remove PIN').click();
  await button(dialog(page, 'Remove Kiosk PIN'), 'Remove').click();
  await expect(page.getByText('Kiosk PIN removed')).toBeVisible();
  await expect(page.getByText(/No PIN is set/)).toBeVisible();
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
