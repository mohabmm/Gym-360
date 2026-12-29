import { expect, test } from '@playwright/test';
import apiClient from '../api-client';
import { page as listPage } from '../../../../flows/support/pages';
import { ALI, GYM, MONA, PACKAGE, quietGym } from '../../../../flows/support/staff-data';
import { drawPage, movedTo, wordsOn } from '../../../../test-support/page';
import { PackageMoneyModal } from '../../components/billing/PackageMoneyModal';
import { PackagesPanel, useSaleWindow } from '../../components/billing/PackagesPanel';
import { MemberPick } from '../../components/members/MemberPick';
import { pageOf } from '../../components/Pages';
import { correctionWords } from '../corrections-text';
import { memberWords } from '../members-text';
import { useCorrectPackagePayment, useReceivePackageMoney } from '../hooks/usePackageMoney';
import { useGivePackageMoneyBack } from '../hooks/usePackageCorrections';
import { useCreateMember } from '../hooks/useMembers';
import { asItIsNow } from '../open-package';
import type { CorrectablePackage } from '../package-corrections';
import { packageText } from '../package-text';
import { ApiFailure, fakeNetwork, renderHook } from './support';

const AR = packageText('ar');
const WRONG_SALE = correctionWords.ar.wrongSale;
const PRIMARY = 'bg-primary';

const packagesPage = async (more: Record<string, unknown> = {}, props: object = {}) => {
  fakeNetwork(apiClient, { ...quietGym(), ...more });
  return drawPage(PackagesPanel, props);
};
/** The tags of the buttons that say this. */
const buttonsSaying = (html: string, words: string) => [...html.matchAll(/<button[^>]*>(?:<svg[\s\S]*?<\/svg>)?\s*([^<]*)<\/button>/g)].filter((m) => m[1].trim() === words).map((m) => m[0]);

// WA-9: ten members of the test gym had one name, and every row had two red buttons.
test('each package shows whose it is by name and phone, and only "sell" is a red button', async () => {
  const html = await packagesPage();
  expect(wordsOn(html)).toContain(ALI.phoneNumber);
  const red = [...html.matchAll(/<button[^>]*class="([^"]*)"/g)].filter((m) => m[1].split(' ').some((c) => c === PRIMARY || c === 'text-primary'));
  expect(red).toHaveLength(1);
});

test('a wrong sale is still found by its words, quietly', async () => {
  const [button] = buttonsSaying(await packagesPage(), WRONG_SALE);
  expect(button).toContain('text-xs text-muted-foreground');
});

test('more packages than fit are turned page by page', async () => {
  const many = Array.from({ length: 45 }, (_, i) => ({ ...PACKAGE, id: `k${i}` }));
  const html = await packagesPage({ 'GET /billing/packages': many });
  expect(html.match(new RegExp(WRONG_SALE.slice(0, 8), 'g'))).toHaveLength(20);
  for (const said of ['صفحة 1 من 3', `${AR.active} (45)`]) expect(wordsOn(html).join(' ')).toContain(said);
});

test('the page past the end of a shorter list is its last page', () => {
  expect(pageOf([1, 2, 3], { page: 5, size: 2 })).toEqual({ rows: [3], page: 2, pages: 2, total: 3 });
  expect(pageOf([], { page: 1, size: 2 })).toEqual({ rows: [], page: 1, pages: 1, total: 0 });
});

test('a gym that has just started is told to add its prices, and reads no "(0)"', async () => {
  const words = wordsOn(await packagesPage({ 'GET /billing/packages': [], 'GET /billing/package-templates': [] }));
  expect(words).toEqual(expect.arrayContaining([AR.pricesFirst, AR.noneActive]));
  expect(words.join(' ')).not.toContain('(0)');
});

// WA-8: the address kept the member and the package, so a reload opened the filled sale again.
test('a sale that a request filled in leaves the address with its window', async () => {
  let sale: ReturnType<typeof useSaleWindow> | undefined;
  const Probe = () => {
    sale = useSaleWindow({ memberId: 'm1' });
    return null;
  };
  await drawPage(Probe, {}, { path: '/packages', search: 'memberId=m1' });
  expect(sale?.sale).toEqual({ memberId: 'm1' });
  sale?.close();
  expect(movedTo.at(-1)).toBe('/packages');
});

const member = (id: string, more: object = {}) => ({ id, name: 'أحمد علي', nameAr: '', email: '', phone: `0100000000${id}`, status: 'active', joinDate: '', expiryDate: '', section: '', ...more });
const pick = async (members: object[], value = '') => wordsOn(await drawPage(MemberPick, { label: 'العضو', members, value, onPick: () => {} } as never));

test('the member of a sale is picked by name and phone, so a namesake is not sold to', async () => {
  expect(await pick([member('1'), member('2')])).toEqual(expect.arrayContaining(['01000000001', '01000000002']));
  expect(await pick([member('1'), member('2')], '2')).toEqual(expect.arrayContaining(['01000000002', memberWords.ar.pickAnother]));
});

test('who deleted their account is not offered; of a long list the first five, and how many more', async () => {
  expect(await pick([member('1', { status: 'deleted' })])).toContain(memberWords.ar.empty);
  const words = await pick([1, 2, 3, 4, 5, 6, 7].map((n) => member(String(n))));
  expect(words).toContain(memberWords.ar.moreFound(2));
  expect(words).not.toContain('01000000006');
});

const owed: CorrectablePackage = { id: 'k1', memberName: 'علي', status: 'Active', totalSessions: 10, remainingSessions: 7, totalPrice: 2000, amountDue: 2000, paidAmount: 500, moneyState: 'PartPaid' };

// WA-5: the other desk took the last 200, and the open window went on asking for it.
test('an open window follows the package, also when the other desk took the last of its money', () => {
  const more = { ...owed, paidAmount: 700 };
  expect(asItIsNow(owed, { packages: [more] })).toBe(more);
  expect(asItIsNow(owed, { packages: [], onlyOwed: true })).toMatchObject({ moneyState: 'Paid', paidAmount: 2000 });
  expect(asItIsNow(owed, { packages: [] })).toBe(owed);
});

test('the money of a cancelled package says what the member is still owed, not "0 left"', async () => {
  fakeNetwork(apiClient, quietGym());
  const cancelled = { ...owed, id: 'pk1', status: 'Cancelled', amountDue: 600, paidAmount: 1000, moneyState: 'Paid' };
  const words = wordsOn(await drawPage(PackageMoneyModal, { pkg: cancelled, onClose: () => {} } as never));
  expect(words).toContain(correctionWords.ar.forMember);
  expect(words.join(' ')).toContain('400');
  expect(words).not.toContain(AR.left);
});

test('the phone of a member further down the list is there too', async () => {
  const html = await packagesPage({ [`GET ${GYM}/members`]: listPage([ALI, MONA]), 'GET /billing/packages': [{ ...PACKAGE, memberId: 'm2', memberName: 'Mona Adel' }] });
  expect(wordsOn(html)).toContain(MONA.phoneNumber);
});

/** What the page reads again after the server refused, or never answered. */
async function readAgainAfter(failure: Error, useIt: () => { mutateAsync: (typed: never) => Promise<unknown> }, typed: object) {
  fakeNetwork(apiClient, new Proxy({}, { get: () => failure }));
  const { result, client } = renderHook(useIt);
  const lists: unknown[] = [];
  client.invalidateQueries = (async (filters: { queryKey: unknown[] }) => void lists.push(filters.queryKey[0])) as never;
  await expect(result.mutateAsync(typed as never)).rejects.toBeTruthy();
  return lists;
}

test('refused because the other desk wrote money down first: the numbers are read again at once', async () => {
  const money = { amount: 200, paymentMethod: 'Cash' };
  const refused = new ApiFailure(409);
  expect(await readAgainAfter(refused, () => useReceivePackageMoney('k1') as never, { ...money, paidBefore: 0 })).toContain('packages');
  expect(await readAgainAfter(refused, () => useCorrectPackagePayment('k1') as never, { paymentId: 'p1', reason: 'x', instead: money })).toContain('packages');
  expect(await readAgainAfter(refused, () => useGivePackageMoneyBack('k1') as never, money)).toContain('packages');
});

// WA-7: the net dropped after the press: they were added, and the list behind the window did not have them.
test('a member added while the answer was lost shows in the list', async () => {
  const typed = { firstName: 'Mona', lastName: '', email: 'm@x.com', phone: '01001234567' };
  expect(await readAgainAfter(new ApiFailure(504), () => useCreateMember() as never, typed)).toEqual(['members']);
});
