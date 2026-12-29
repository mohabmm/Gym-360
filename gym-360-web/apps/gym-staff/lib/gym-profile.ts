import { westernDigits } from '@gym360/ui/lib/utils';
import { isEmail } from '@/lib/login-details';
import type { SettingsText } from '@/lib/settings-text';

/** A mobile, a landline or a hotline, with the spaces and dashes people write in it. The server decides by the same rule. */
export function isCallable(phone: string): boolean {
  const written = westernDigits(phone).trim();
  const count = written.replace(/\D/g, '').length;
  return count >= 5 && count <= 15 && /^[\d+() -]+$/.test(written);
}

/** What stands in the way of saving the gym's details, or null. */
export function gymProblem({ name, phone, email, website }: { name: string; phone: string; email: string; website: string }, t: SettingsText): string | null {
  if (!name.trim()) return t.needsName;
  // Nothing written about reaching the gym: those boxes are left as they are.
  if (!phone.trim() && !email.trim() && !website.trim()) return null;
  if (!isCallable(phone)) return t.badPhone;
  return isEmail(email) ? null : t.needsEmail;
}
