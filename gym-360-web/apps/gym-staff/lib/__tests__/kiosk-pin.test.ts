import { expect, test } from '@playwright/test';
import { drawPage, wordsOn } from '../../../../test-support/page';
import KioskPinPage from '../../app/(dashboard)/kiosk-pin/page';
import apiClient from '../api-client';
import { kioskWords } from '../check-in-text';
import { useKioskPin } from '../hooks/useKioskPin';
import { NOTHING_TYPED, digitsOf, pinProblem } from '../kiosk-pin';
import { ApiFailure, GYM, fakeNetwork, renderHook } from './support';

const { en: EN } = kioskWords;
const PIN = `/gyms/${GYM}/kiosk-pin`;
const wordsWith = async (answer: unknown) => {
  fakeNetwork(apiClient, { [`GET ${PIN}`]: answer });
  return wordsOn(await drawPage(KioskPinPage, {}, { lang: 'en' }));
};

test('a new PIN is 4 to 8 digits typed twice, and changing one needs the old one', () => {
  const typed = { ...NOTHING_TYPED, next: '2580', again: '2580' };
  expect(pinProblem({ ...typed, next: '25' }, false, EN)).toBe(EN.digits);
  expect(pinProblem({ ...typed, again: '2581' }, false, EN)).toBe(EN.notSame);
  expect([pinProblem(typed, false, EN), pinProblem(typed, true, EN), pinProblem({ ...typed, current: '1234' }, true, EN)]).toEqual([null, EN.enterCurrent, null]);
  expect(digitsOf('١٢a٣٤')).toBe('1234');
});

test('the page asks for the old PIN and offers to remove it only where there is one', async () => {
  const withPin = await wordsWith({ isSet: true, hash: null });
  expect(withPin).toEqual(expect.arrayContaining([EN.isSet, EN.current, EN.remove]));
  const without = await wordsWith({ isSet: false, hash: null });
  expect(without).toEqual(expect.arrayContaining([EN.notSet, EN.next]));
  expect(without).not.toContain(EN.current);
});

test('when it could not be read the page says so, and not that there is no PIN', async () => {
  const words = await wordsWith(new ApiFailure(500));
  expect(words).toContain(EN.loadFailed);
  expect(words).not.toContain(EN.notSet);
});

test('the PIN is saved with the old one and removed with it', async () => {
  const sent = fakeNetwork(apiClient);
  const { result } = renderHook(useKioskPin);
  await result.save.mutateAsync({ newPin: '2580', currentPin: '1234' });
  await result.remove.mutateAsync('2580');
  expect(sent.filter((s) => s.method !== 'GET').map((s) => [s.method, s.url, s.body])).toEqual([
    ['PUT', PIN, { newPin: '2580', currentPin: '1234' }],
    ['DELETE', PIN, { currentPin: '2580' }],
  ]);
});
