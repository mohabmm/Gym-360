import type { Page } from '@playwright/test';
import { STAFF_URL } from '../support/addresses';
import { fitsAcross } from '../support/fits';
import { movesPageDown, netLine, NO_INTERNET, NO_NETWORK, SERVER_DOWN, SERVER_PROBLEM, SOON, troubles, TRY_AGAIN } from '../support/net';
import { button, dialog, field, row, warning } from '../support/page';
import { accessToken, type Room } from '../support/room';
import { expect, GOLD_HOUSE, test } from '../support/staff';
import { GYM } from '../support/staff-data';

const MEMBERS = `GET ${GYM}/members`;
const CREATE = 'POST /identity/users/staff-create';
const SARA = { 'First name': 'Sara', 'Last name': 'Magdy Nabil', Phone: '01005556667', Email: 'sara@x.com' };

async function typeNewMember(page: Page) {
  await button(page, /Add Member/).click();
  for (const [label, value] of Object.entries(SARA)) await field(dialog(page, 'Add Member'), label).fill(value);
}
const add = (page: Page) => button(dialog(page, 'Add Member'), 'Add Member').click();

for (const width of [320, 1280]) {
  test(`at ${width} wide: the net drops on an open page, and the page says so, keeps what it shows, and is read again when it is back`, async ({ page, room, enter }) => {
    await page.setViewportSize({ width, height: 844 });
    await enter('receptionist', '/members', { lang: 'ar' });
    const ali = page.getByText('Ali Hassan').filter({ visible: true }); // a table, or cards on a phone
    await expect(ali).toBeVisible();
    await expect(netLine(page, 'نت')).toHaveCount(0);
    const back = await troubles.noNetwork(page);
    await expect(netLine(page, 'مفيش نت. افتح الواي فاي أو الداتا.')).toBeVisible();
    await movesPageDown(page, 'مفيش نت. افتح الواي فاي أو الداتا.');
    await expect(ali).toBeVisible();
    await fitsAcross(page);

    const asked = (await room.calls(MEMBERS)).length;
    await back();
    await expect(netLine(page, 'النت رجع.')).toBeVisible();
    await expect.poll(async () => (await room.calls(MEMBERS)).length).toBeGreaterThan(asked);
    await expect(netLine(page, 'النت رجع.')).toHaveCount(0);
  });
}

const INSTEAD_OF_SAVING = [['noNetwork', NO_NETWORK, TRY_AGAIN], ['noInternet', NO_INTERNET, TRY_AGAIN], ['serverDown', SERVER_DOWN, SERVER_PROBLEM]] as const;

// The button turned for ever, and the member was added minutes later by itself.
for (const [trouble, line, refusal] of INSTEAD_OF_SAVING) {
  test(`${trouble}: a new member is not saved, the desk is told why, what was typed stays, and one press saves it later`, async ({ page, room, enter }) => {
    await room.answers({ [CREATE]: { userId: 'm9', initialPassword: 'first-pass', memberNumber: '0043' } });
    await enter('receptionist', '/members');
    await typeNewMember(page);
    const back = await troubles[trouble](page);
    await add(page);
    const window = dialog(page, 'Add Member');
    await expect(window.getByText(refusal)).toBeVisible(SOON);
    await expect(netLine(page, line)).toBeVisible();
    for (const [label, value] of Object.entries(SARA)) await expect(field(window, label)).toHaveValue(value);

    await back();
    await expect(netLine(page, line)).toHaveCount(0);
    await expect(window).toBeVisible();
    expect(await room.calls(CREATE)).toHaveLength(0);
    await add(page);
    await expect(page.getByText('first-pass')).toBeVisible();
    expect(await room.calls(CREATE)).toHaveLength(1);
  });
}

// Next left the site for the browser's own "no internet" page.
test('a page pressed with no net opens by itself when the net is back; until then the one on screen stays', async ({ page, enter }) => {
  await enter('receptionist', '/members');
  await expect(row(page, 'Ali Hassan')).toBeVisible();
  const back = await troubles.noNetwork(page);
  await page.locator('aside').getByRole('link', { name: 'Check-Ins' }).click();
  await expect(netLine(page, NO_NETWORK)).toBeVisible();
  await expect(row(page, 'Ali Hassan')).toBeVisible();
  await back();
  await expect(page).toHaveURL(/\/check-ins$/);
});

async function typeSignIn(page: Page, room: Room) {
  await page.context().addCookies([{ name: 'gymapp_locale', value: 'en', url: STAFF_URL }]);
  await room.answers({ 'POST /identity/login': { accessToken: accessToken(room.name, { staffSubRole: 'Receptionist' }), refreshToken: 'r1', user: { id: 'u1', firstName: 'Nada', lastName: 'Ali', email: 'n@x.com', role: 'staff', gymId: 'gym-1', gymName: 'Gold House' } } });
  await page.goto('/login');
  await page.getByPlaceholder('you@firstgym.com').fill(`desk+${room.name}@x.com`);
  await page.getByPlaceholder('Enter your password').fill('right-password');
}

// The browser's own "no internet" page came instead, and the email and password were gone.
for (const trouble of ['noNetwork', 'noInternet'] as const) {
  test(`signing in with ${trouble} says so and keeps what was typed`, async ({ page, room }) => {
    await typeSignIn(page, room);
    const back = await troubles[trouble](page);
    await button(page, 'Sign In').click();
    await expect(page.getByText(TRY_AGAIN)).toBeVisible(SOON);
    await expect(page.getByPlaceholder('Enter your password')).toHaveValue('right-password');
    await back();
    await button(page, 'Sign In').click();
    await expect(page.getByText('Here is what is happening at Gold House today.')).toBeVisible();
  });
}

const SECOND = { gymId: 'gym-2', name: 'Silver House', slug: 'silver', schemaPrefix: 'g2_' };

// "Failed to fetch", in English on an Arabic page.
test('an owner who opens a gym with no net is told in words', async ({ page, enter }) => {
  await enter('owner', '/select-gym', { lang: 'ar', session: { ownedGyms: [GOLD_HOUSE, SECOND], gymId: '' } });
  await expect(button(page, /Silver House/)).toBeVisible();
  await troubles.noNetwork(page);
  await button(page, /Silver House/).click();
  await expect(warning(page, 'مفيش نت. جرّب تاني لما يرجع.')).toBeVisible();
  await expect(button(page, /Silver House/)).toBeEnabled();
});
