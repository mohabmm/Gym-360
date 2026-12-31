import { pageNet } from './net-page';
/**
 * "Choose a new password" at the first sign-in: for somebody whose password another person chose,
 * or who still has the one everybody starts with. The server says who, and whether it can be skipped.
 */
export const NEW_PASSWORD_PATH = '/new-password';

/** Who skipped it in this browser (user ids). It counts only while the server lets them skip. */
export const SKIPPED_COOKIE = 'new-password-skipped';

const ONE_YEAR_SECONDS = 365 * 24 * 60 * 60;

export interface PasswordStanding {
  onFirstPassword?: boolean;
  canSkipNewPassword?: boolean;
}

const skippedIds = (cookieValue: string | undefined) => (cookieValue ?? '').split('.').filter(Boolean);

/** True while the person must choose one before any page of the site. */
export function mustChoosePassword(person: PasswordStanding, userId: string | undefined, skippedCookie: string | undefined): boolean {
  if (!person.onFirstPassword) return false;
  return !(person.canSkipNewPassword && !!userId && skippedIds(skippedCookie).includes(userId));
}

/** The value of `name` in a `document.cookie` text. */
export const cookieValue = (cookies: string, name: string) =>
  cookies.split('; ').find((c) => c.startsWith(`${name}=`))?.slice(name.length + 1);

/** The `document.cookie` to write so this person is not asked again in this browser. */
export function skippedCookie(cookies: string, person: { id: string }): string {
  const ids = [...new Set([...skippedIds(cookieValue(cookies, SKIPPED_COOKIE)), person.id])];
  return `${SKIPPED_COOKIE}=${ids.join('.')}; path=/; max-age=${ONE_YEAR_SECONDS}; SameSite=Lax`;
}

// What was just typed on the sign-in form, so the next page does not ask for it again. Only in this
// page's memory: gone on a reload, and forgotten as soon as it was used or not needed.
let typed: string | null = null;

export const keepTypedPassword = (password: string) => { typed = password; };
export const typedPassword = () => typed;
export const forgetTypedPassword = () => { typed = null; };

/** Where somebody goes once signed in; the next page may need the password they just typed. */
export function firstPage(person: (PasswordStanding & { id: string }) | undefined, password: string): string {
  if (!person || !mustChoosePassword(person, person.id, cookieValue(document.cookie, SKIPPED_COOKIE))) return '/';
  keepTypedPassword(password);
  return NEW_PASSWORD_PATH;
}

export interface PasswordChange { current: string; next: string; again: string }

export type PasswordProblem = 'noCurrent' | 'short' | 'unchanged' | 'mismatch' | 'wrongCurrent' | 'shared' | 'weak' | 'signedOut' | 'noNet' | 'failed';

/** What is wrong with the form before anything is sent; null when it can go. */
export function formProblem({ current, next, again }: PasswordChange): PasswordProblem | null {
  if (!current) return 'noCurrent';
  if (next.length < 8) return 'short';
  if (next === current) return 'unchanged';
  return next === again ? null : 'mismatch';
}

const REFUSALS: Record<string, PasswordProblem> = {
  'User.InvalidCredentials': 'wrongCurrent',
  'User.PasswordNotChanged': 'unchanged',
  'User.PasswordIsTheSharedOne': 'shared',
  VALIDATION_ERROR: 'weak',
};

/** Why the server refused; `failed` also covers no answer at all. */
export const refusalProblem = (code: string | undefined, status: number): PasswordProblem =>
  REFUSALS[code ?? ''] ?? (status === 401 ? 'signedOut' : 'failed');

/** Sends the change through the site's own server, which knows this browser's session. Null once it is saved. */
export async function changePassword({ current, next }: PasswordChange): Promise<PasswordProblem | null> {
  try {
    const res = await fetch('/api/change-password', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ currentPassword: current, newPassword: next }),
    });
    if (res.ok) return null;
    const body = await res.json().catch(() => ({}));
    return refusalProblem(body.code, res.status);
  } catch {
    return ['noNetwork', 'noInternet'].includes(await pageNet.callFailed()) ? 'noNet' : 'failed';
  }
}
