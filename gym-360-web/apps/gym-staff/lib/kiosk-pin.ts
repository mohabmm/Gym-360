import { westernDigits } from '@gym360/ui';
import type { KioskText } from '@/lib/check-in-text';

/** A box as it is typed. */
type Typed = string;

/** What is typed in the three boxes of the kiosk PIN. */
export interface TypedPins {
  current: string;
  next: string;
  again: string;
}

export const NOTHING_TYPED: TypedPins = { current: '', next: '', again: '' };

const PIN = /^\d{4,8}$/;
export const isPin = (typed: Typed) => PIN.test(typed);

/** What an Arabic keyboard types counts too. */
export const digitsOf = (typed: Typed) => westernDigits(typed).replace(/\D/g, '');

/** The new PIN is whole and typed the same twice. */
export const isTypedTwice = ({ next, again }: TypedPins) => isPin(next) && next === again;

/** What stands in the way of saving the new PIN, or null. */
export function pinProblem(typed: TypedPins, isSet: boolean, t: KioskText): string | null {
  if (!isPin(typed.next)) return t.digits;
  if (!isTypedTwice(typed)) return t.notSame;
  return isSet && !isPin(typed.current) ? t.enterCurrent : null;
}
