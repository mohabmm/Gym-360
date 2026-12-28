import { expect, test } from '@playwright/test';
import { assignPackageBody } from '../assign-package';

const sale = { memberId: 'm-1', trainerId: 't-1', templateId: 'p-1' };

test('a package sale names the gym and the coach', () => {
  expect(assignPackageBody('g-1', { ...sale, paymentMethod: 'Cash' })).toEqual({ gymId: 'g-1', ...sale, paymentMethod: 'Cash' });
});

test('a package sold but not paid yet says no payment method, so no income is written', () => {
  expect(assignPackageBody('g-1', { ...sale, paymentMethod: '' }).paymentMethod).toBeUndefined();
  expect(assignPackageBody('g-1', { ...sale, paymentMethod: 'Card' }).paymentMethod).toBe('Card');
});

test('no sale is sent before a gym is selected', () => {
  expect(() => assignPackageBody(undefined, sale)).toThrow('No gym selected.');
});
