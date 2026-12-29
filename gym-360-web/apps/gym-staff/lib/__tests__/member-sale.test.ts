import { test, expect } from '@playwright/test';
import { OTHER, TRIAL, saleProblem, saleRequest, startOfSale, type Offers, type SaleForm } from '../member-sale';
import { packageText } from '../package-text';
import { saleWords } from '../sale-text';

const TEN = { id: 'p10', name: 'باقة ١٠ حصص', sessionCount: 10, pricePerSession: 250, totalPrice: 2500, validityDays: null, isActive: true };
const FIVE = { ...TEN, id: 'p5', name: '5', sessionCount: 5, totalPrice: 1500 };
const offers = (extra: Partial<Offers> = {}): Offers => ({ templates: [FIVE, TEN], packages: true, trials: true, ...extra });
const asked = (extra: object) => ({ memberId: 'm1', trainerId: 't1', requestedSessions: 10, ...extra }) as never;
const sale = (extra: Partial<SaleForm> = {}): SaleForm => ({ ...startOfSale(offers()), trainerId: 't1', ...extra });
const problem = (form: SaleForm) => saleProblem(form, [FIVE, TEN], saleWords.en, packageText('en'));

test('the member who asked for the 10-session package is sold it: the window opens on it, with their coach', () => {
  const form = startOfSale(offers({ asked: asked({ requestedTemplateId: 'p10' }) }));
  expect(form).toMatchObject({ what: 'p10', trainerId: 't1' });
  expect(saleRequest(form, [FIVE, TEN], 'm1')).toEqual({ fromList: { memberId: 'm1', trainerId: 't1', templateId: 'p10', paymentMethod: 'Cash' } });
});

test('a number the gym has no package of opens on that number', () => {
  expect(startOfSale(offers({ asked: asked({ requestedSessions: 7 }) }))).toMatchObject({ what: OTHER, sessionCount: '7' });
});

test("without a request the gym's own packages come first; with none, any number; with packages off, the trial", () => {
  expect(startOfSale(offers()).what).toBe('p5');
  expect(startOfSale(offers({ templates: [] })).what).toBe(OTHER);
  expect(startOfSale(offers({ packages: false }))).toMatchObject({ what: TRIAL, sessionCount: '1' });
});

test('any number of sessions can be sold, with a part of the price paid now', () => {
  const form = sale({ what: OTHER, sessionCount: '7', totalPrice: '2100', received: '1000' });
  expect(problem(form)).toBeNull();
  expect(saleRequest(form, [], 'm1').ofAnySize).toMatchObject({ sessionCount: 7, totalPrice: 2100, paymentMethod: 'Cash', paidAmount: 1000, isTrial: false });
});

test('a trial carries no money, and nothing unclear is sent', () => {
  const trial = saleRequest(sale({ what: TRIAL, sessionCount: '2', totalPrice: '900' }), [], 'm1').ofAnySize;
  expect(trial).toMatchObject({ isTrial: true, sessionCount: 2, totalPrice: undefined });
  expect(trial).not.toHaveProperty('paymentMethod');
});

for (const [what, form] of Object.entries({
  'no coach is picked': sale({ trainerId: '' }),
  'half a session is typed': sale({ what: OTHER, sessionCount: '2.5' }),
  'nothing is typed for the number': sale({ what: OTHER, sessionCount: '' }),
  '101 sessions are typed': sale({ what: OTHER, sessionCount: '101' }),
  '21 trial sessions are typed': sale({ what: TRIAL, sessionCount: '21' }),
  'the price is below zero': sale({ what: OTHER, sessionCount: '5', totalPrice: '-5' }),
  'more was received than the price': sale({ received: '1501' }),
})) {
  test(`the sale waits, with a reason, while ${what}`, () => expect(problem(form)).toBeTruthy());
}
