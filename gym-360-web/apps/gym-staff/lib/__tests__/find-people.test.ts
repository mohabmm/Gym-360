import { expect, test } from '@playwright/test';
import { peopleMatching } from '../find-people';

const AHMED = { name: 'أحمد علي', phone: '+201001234567' };
const FATMA = { name: 'فاطمة منى', phone: '01223334445' };
const GONE = { name: 'Omar Adel', phone: null };
const ALL = [AHMED, FATMA, GONE];
const found = (typed: string) => peopleMatching(ALL, typed);

test('a member is found by a part of the name, however its letters are typed', () => {
  expect(found('احمد')).toEqual([AHMED]);
  expect(found('فاطمه مني')).toEqual([FATMA]);
  expect(found('علي أحمد'), 'the names in any order').toEqual([AHMED]);
  expect(found('omar')).toEqual([GONE]);
});

test('or by a part of the phone, with the digits of any keyboard', () => {
  expect(found('0100123')).toEqual([AHMED]);
  expect(found('٠١٢٢ ٣٣٣')).toEqual([FATMA]);
  expect(found('4567')).toEqual([AHMED]);
});

test('nothing typed leaves everybody; something nobody has leaves nobody', () => {
  expect(found('  ')).toEqual(ALL);
  expect(found('سعاد')).toEqual([]);
  expect(found('0999')).toEqual([]);
});
