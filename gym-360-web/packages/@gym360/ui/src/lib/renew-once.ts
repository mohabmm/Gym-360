/** Long enough for every call that left before the new cookie arrived. */
const KEEP_MS = 60_000;

const renewals = new Map<string, Promise<unknown>>();

/**
 * Renews a session once per refresh token. A page that wakes up asks for its session many times at the same
 * moment, each with the same old token, and the server takes a refresh token once: without this, the calls
 * that came second were refused and signed the person out. They get the pair the first one brought instead.
 */
export function renewOnce<T>(refreshToken: string, renew: () => Promise<T | null>): Promise<T | null> {
  const known = renewals.get(refreshToken) as Promise<T | null> | undefined;
  if (known) return known;
  const renewal = renew();
  renewals.set(refreshToken, renewal);
  void renewal.then((pair) => {
    if (!pair) renewals.delete(refreshToken); // a refusal may only be the network: the next call tries again
    else setTimeout(() => renewals.delete(refreshToken), KEEP_MS).unref?.();
  });
  return renewal;
}

/** For tests: as after a restart. */
export const forgetRenewals = () => renewals.clear();
