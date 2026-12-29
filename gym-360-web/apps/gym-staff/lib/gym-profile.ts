import type { Phone } from '@gym360/ui/lib/said';
import { westernDigits } from '@gym360/ui/lib/utils';
import { isEmail } from '@/lib/login-details';
import type { SettingsText } from '@/lib/settings-text';

/** A mobile, a landline or a hotline, with the spaces and dashes people write in it. The server decides by the same rule. */
export function isCallable(phone: Phone): boolean {
  const written = westernDigits(phone).trim();
  const digits = written.replace(/\D/g, '');
  return /^\d{5,15}$/.test(digits) && /^[\d+() -]+$/.test(written);
}

/** The gym's details as they are typed; only the name is always there. */
interface TypedGym {
  name: string;
  phone: string;
  email: string;
  website: string;
  street?: string;
  city?: string;
}

const isEmpty = (...boxes: (string | undefined)[]) => boxes.every((typed) => !typed?.trim());

/** What stands in the way of saving the gym's details, or null. */
export function gymProblem({ name, phone, email, website, street, city }: TypedGym, t: SettingsText): string | null {
  if (isEmpty(name)) return t.needsName;
  if (isEmpty(street) !== isEmpty(city)) return t.needsAddress;
  // Nothing written about reaching the gym: those boxes are left as they are.
  if (isEmpty(phone, email, website)) return null;
  if (!isCallable(phone)) return t.badPhone;
  return isEmail(email) ? null : t.needsEmail;
}
