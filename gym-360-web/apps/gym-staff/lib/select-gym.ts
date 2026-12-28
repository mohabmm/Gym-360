/** What the session keeps about the gym an owner opened. */
export interface OpenedGym {
  accessToken: string;
  refreshToken: string;
  gymId: string;
  gymName: string;
  schemaPrefix: string;
}

/** The server's own words for a refusal, never the raw answer around them. */
export function refusalText(body: string): string {
  try {
    return JSON.parse(body)?.errors?.[0]?.message ?? 'Could not open this gym. Please try again.';
  } catch {
    return 'Could not open this gym. Please try again.';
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
    throw new Error(data.error ?? refusalText(''));
  }
  return res.json();
}
