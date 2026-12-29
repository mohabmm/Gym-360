import { test, expect } from '@playwright/test';
import { checkInWords } from '../check-in-text';
import { memberToCheckIn, membersMatching } from '../check-in';

const T = checkInWords.en;
const ALI = { id: 'M1', name: 'Ali Hassan', phone: '+201001234567', status: 'active' };
const OTHER_ALI = { id: 'm2', name: 'Ali Hassan', phone: '+201112223334', status: 'active' };
const MONA = { id: 'm3', name: 'Mona Ali', status: 'frozen' };
const EVERYONE = [ALI, OTHER_ALI, MONA];

test('the desk finds a member by part of the name, the exact id, or the end of the phone', () => {
  expect(membersMatching(EVERYONE, ' ali ')).toEqual(EVERYONE);
  expect(membersMatching(EVERYONE, 'm1')).toEqual([ALI]);
  expect(membersMatching(EVERYONE, '01112223334')).toEqual([OTHER_ALI]);
  expect(membersMatching(EVERYONE, '0100')).toEqual([]);
  expect(membersMatching(EVERYONE, '  ')).toEqual([]);
});

test('two members with one name: nobody is checked in until the desk picks one', () => {
  expect(memberToCheckIn(membersMatching(EVERYONE, 'Ali Hassan'), 'Ali Hassan', T)).toBe('2 members match "Ali Hassan". Pick one from the list.');
  expect(memberToCheckIn([OTHER_ALI], 'Ali Hassan', T)).toBe(OTHER_ALI);
});

test('a frozen member and an unknown name are refused with the reason', () => {
  expect(memberToCheckIn([MONA], 'mona', T)).toBe('Mona Ali — membership is frozen.');
  expect(memberToCheckIn([], ' Samir ', T)).toBe('No match for "Samir".');
});
