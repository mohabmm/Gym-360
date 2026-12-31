/** How often an open page reads its lists again. */
export const EVERY_MINUTE = 60_000;

/**
 * The desk's page stands open all day: what it shows is read again when a page is opened, when somebody comes back
 * to the tab, and every minute. The few seconds keep cards that need the same list from asking twice.
 */
export const FRESH_QUERIES = {
  staleTime: 5_000,
  retry: 1,
  refetchOnMount: true,
  refetchOnWindowFocus: true,
  refetchInterval: EVERY_MINUTE,
} as const;

/**
 * Pressing Save with no net: React Query keeps the press for later by itself, so the button turned for ever and the
 * thing was saved minutes later, behind the back of whoever had given up. Here it fails at once and says why; what
 * was typed stays.
 */
export const SAVES = { networkMode: 'always' } as const;
