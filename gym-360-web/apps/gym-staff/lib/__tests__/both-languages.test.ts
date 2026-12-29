import { test, expect } from '@playwright/test';
import { join } from 'node:path';
import { rawWords } from '../../../../test-support/raw-words';
import { flatWords, wordTables } from '../../../../test-support/word-tables';

const site = join(__dirname, '../..');

/** Names and units that are the same in both languages. */
const SAME_IN_BOTH = /Gym 360|WhatsApp|https?:\/\/\S+|\S+@\S+|\b(EGP|InBody|Excel|Odoo|CSV|PIN|QR|RPE|HIIT|Pro|Business|xlsx?|https)\b/g;

test('no page of the staff site has English words written into it: each has its Arabic', () => {
  expect(rawWords(site, ['app', 'components'], SAME_IN_BOTH)).toEqual([]);
});

/** The names of states and features are looked up by the server's word: English shows that word itself. */
const LOOKED_UP = /^(states|featureNames|amenityNames)\./;

const tables = [...wordTables(join(site, 'lib'), ['starter-plan.ts']), ...wordTables(join(site, '../../packages/@gym360/ui/src/lib'))];

test('the tables of words were found', () => expect(tables.length).toBeGreaterThan(20));

for (const { name, en, ar } of tables) {
  test(`${name}: every English word has its Arabic, and none was left in English`, () => {
    const [english, arabic] = [flatWords(en), flatWords(ar)].map((all) => all.filter(([path]) => !LOOKED_UP.test(path)));
    expect(arabic.map(([path]) => path).sort()).toEqual(english.map(([path]) => path).sort());
    // «English / Arabic» names of boxes and the digits are said the same.
    const left = arabic.filter(([, said]) => /[A-Za-z]{2,}/.test(said.replace(SAME_IN_BOTH, ' ')));
    expect(left).toEqual([]);
  });
}
