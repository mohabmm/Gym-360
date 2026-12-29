import type { Name, Phone } from '@gym360/ui/lib/said';
import { westernDigits } from '@gym360/ui/lib/utils';

export interface Findable {
  name: Name;
  phone?: Phone | null;
}

/** أحمد and احمد, منى and مني, فاطمة and فاطمه are the same to whoever types them. */
const SAME_LETTERS: [RegExp, string][] = [[/[أإآ]/g, 'ا'], [/ى/g, 'ي'], [/ة/g, 'ه']];

const plain = (text: Name) => SAME_LETTERS.reduce((said, [from, to]) => said.replace(from, to), westernDigits(text).trim().toLowerCase());
const digits = (text: Name) => westernDigits(text).replace(/\D/g, '');

/** Fewer digits than this fit half the phones of the gym. */
const ENOUGH_DIGITS = 3;

const isPhone = (typed: Name) => digits(typed).length >= ENOUGH_DIGITS && !/[^\d\s+()-]/.test(westernDigits(typed));

/** The people whose name or phone holds what was typed; everybody while nothing is. */
export function peopleMatching<P extends Findable>(people: P[], typed: Name): P[] {
  if (isPhone(typed)) return people.filter(({ phone }) => digits(phone ?? '').includes(digits(typed)));
  const parts = plain(typed).split(/\s+/);
  return people.filter(({ name }) => parts.every((part) => plain(name).includes(part)));
}
