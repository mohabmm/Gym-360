import type { Locale } from '@gym360/ui/lib/locale';
import { SITE_AWAY, SIGN_IN_CLOSED } from '@gym360/ui/lib/log-in';
import { refusalWords } from '@gym360/ui/lib/server-refusal';
import type { LoginText } from '@/lib/login-text';

/** The right password of an account this site is not for (a member, a coach, the platform's own team). */
export const NOT_STAFF = 'NotStaff';

/** Why the sign-in was refused, for the person: next-auth passes one word or sentence on. */
export function signInReason(error: string, t: LoginText, locale: Locale): string {
  const own: Record<string, string> = { CredentialsSignin: t.wrong, [NOT_STAFF]: t.notStaff, [SITE_AWAY]: t.away, [SIGN_IN_CLOSED]: t.closed };
  return own[error] ?? refusalWords({ message: error, status: 403 }, locale) ?? t.closed;
}
