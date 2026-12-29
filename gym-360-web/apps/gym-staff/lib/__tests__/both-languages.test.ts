import { test, expect } from '@playwright/test';
import { join } from 'node:path';
import { rawWords } from '../../../../test-support/raw-words';

/** Names and units that are the same in both languages. */
const SAME_IN_BOTH = /Gym 360|WhatsApp|https?:\/\/\S+|\S+@\S+|\b(EGP|InBody|Excel|CSV|PIN|QR|RPE)\b/g;

test('no page of the staff site has English words written into it: each has its Arabic', () => {
  expect(rawWords(join(__dirname, '../..'), ['app', 'components'], SAME_IN_BOTH)).toEqual([]);
});
