import { pageLocale } from '@gym360/ui/lib/locale';
import { refusalWords } from '@gym360/ui/lib/server-refusal';
import { loginWords } from '@/lib/login-text';

/** What the session keeps about the gym an owner opened. */
export interface OpenedGym {
  accessToken: string;
  refreshToken: string;
  gymId: string;
  gymName: string;
  schemaPrefix: string;
}

const NO_REASON = 'This gym could not be opened. Try again in a moment.';

/** The reason in the page's language: the route gives it as the server wrote it. */
const inPageWords = (reason: string | undefined) => refusalWords({ message: reason }, pageLocale()) ?? loginWords.of(pageLocale()).openFailed;

/** The server's own words for a refusal, never the raw answer around them. */
export function refusalText(body: string): string {
  try {
    return JSON.parse(body)?.errors?.[0]?.message ?? NO_REASON;
  } catch {
    return NO_REASON;
  }
}

/** Opens one of the owner's gyms: the sign-in page and the switcher at the top both come here. */
export async function openGym(gymId: string): Promise<OpenedGym> {
  const res = await fetch('/api/select-gym', {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ gymId }),
  });
  if (!res.ok) {
    const data = await res.json().catch(() => ({}));
    throw new Error(inPageWords(data.error));
  }
  return res.json();
}
