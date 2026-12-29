import { useQueryClient } from '@tanstack/react-query';

/** Taking a session back is answered at once, and its package moves a moment later. */
const UNTIL_IT_MOVED = [2_000, 6_000];

/** The first word of a list's key: every list under it is read again. */
type ListKey = 'member-sessions' | 'packages' | 'pt-review' | 'trainer-sessions';

/** Reads lists again: now, or once the server had time to finish what it answered. */
export function useRefresh() {
  const qc = useQueryClient();
  const now = (lists: ListKey[]) => {
    for (const list of lists) void qc.invalidateQueries({ queryKey: [list] });
  };
  const soon = (lists: ListKey[]) => {
    for (const wait of UNTIL_IT_MOVED) setTimeout(() => now(lists), wait);
  };
  return { now, soon };
}

/** A package as the lists keep it: the member's own says `remainingSessions`, the gym's `remaining`. */
interface KeptPackage { id: string; status: string; remaining?: number; remainingSessions?: number }

const oneMore = (count: number | undefined) => (count === undefined ? undefined : count + 1);

const withOneMore = (pkg: KeptPackage): KeptPackage => ({ ...pkg, remaining: oneMore(pkg.remaining), remainingSessions: oneMore(pkg.remainingSessions) });

/** The session that came back, in the numbers on the screen, before the server is asked again. A cancelled package gets none. */
export function giveSessionBack<T>(list: T, packageId: string): T {
  if (!Array.isArray(list)) return list;
  return (list as KeptPackage[]).map((pkg) => (pkg.id === packageId && pkg.status !== 'Cancelled' ? withOneMore(pkg) : pkg)) as T;
}
