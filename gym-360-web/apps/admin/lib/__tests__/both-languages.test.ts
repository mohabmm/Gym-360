import { test, expect } from '@playwright/test';
import { join } from 'node:path';
import { rawWords } from '../../../../test-support/raw-words';
import { flatWords, wordTables } from '../../../../test-support/word-tables';

const site = join(__dirname, '../..');
const SAME_IN_BOTH = /Gym 360|https?:\/\/\S+|\S+@\S+|\b(EGP|InBody|Excel|CSV|PIN|QR|Starter|Pro|Business)\b/g;

/** Pages for the platform's own numbers and prices, opened rarely: still in English. Take one out once it is translated. */
const LEFT_IN_ENGLISH = /^(app\/\(dashboard\)\/(analytics|content|plans|reports|subscriptions)|components\/(plans|subscriptions))\//;

test('the menu, the gyms, the people, the features and the security pages have no English words written into them', () => {
  expect(rawWords(site, ['app', 'components'], SAME_IN_BOTH).filter((found) => !LEFT_IN_ENGLISH.test(found))).toEqual([]);
});

const tables = wordTables(join(site, 'lib'));

test('the tables of words were found', () => expect(tables.length).toBeGreaterThan(4));

for (const { name, en, ar } of tables) {
  test(`${name}: every English word has its Arabic, and none was left in English`, () => {
    const [english, arabic] = [flatWords(en), flatWords(ar)];
    expect(arabic.map(([path]) => path).sort()).toEqual(english.map(([path]) => path).sort());
    expect(arabic.filter(([, said]) => /[A-Za-z]{2,}/.test(said.replace(SAME_IN_BOTH, ' ')))).toEqual([]);
  });
}
