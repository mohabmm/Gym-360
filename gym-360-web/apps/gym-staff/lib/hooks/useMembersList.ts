import { useEffect, useMemo, useState } from 'react';
import { usePathname, useRouter, useSearchParams } from 'next/navigation';
import { FEATURE_FLAG_KEYS as K, type MemberListItem } from '@gym360/ui';
import { useStaffFlags } from '@/lib/feature-flags';
import { filterRoster, trainingByMember, type RosterFilters, type TrainingFilter } from '@/lib/member-training';
import { useActivePackages, useOwedPackages } from './useBilling';
import { useMembers, useMembersPaged } from './useMembers';

export const PAGE_SIZE = 20;

export interface ListPlace extends RosterFilters {
  page: number;
}

const START: ListPlace = { page: 1, search: '', status: 'all', section: 'all', training: 'all' };

/** Where the desk was in the list, as the address says it: coming back from a member's page finds the same place. */
export function placeFrom(address: URLSearchParams): ListPlace {
  const read = (name: string, otherwise: string) => address.get(name) || otherwise;
  return {
    page: Math.max(1, Math.floor(Number(address.get('page'))) || 1),
    search: read('search', START.search),
    status: read('status', START.status),
    section: read('section', START.section),
    training: read('training', START.training) as TrainingFilter,
  };
}

/** Only what differs from the plain list is written down. */
export function addressOf(place: ListPlace): string {
  const said = Object.entries(place).filter(([name, value]) => value !== START[name as keyof ListPlace]);
  return new URLSearchParams(said.map(([name, value]) => [name, String(value)])).toString();
}

/** The place in the list, kept in the page's address. */
function usePlace() {
  const router = useRouter();
  const pathname = usePathname();
  const place = placeFrom(new URLSearchParams(useSearchParams()?.toString()));
  const go = (changed: Partial<ListPlace>) => {
    // Another search or filter starts again from the first page.
    const next = addressOf({ ...place, page: 1, ...changed });
    router.replace(next ? `${pathname}?${next}` : pathname, { scroll: false });
  };
  return { place, go };
}

/** What is typed in the search box; the list follows once the typing rests. */
function useSearchBox(search: string, go: (changed: Partial<ListPlace>) => void) {
  const [typed, setTyped] = useState(search);
  useEffect(() => {
    if (typed === search) return;
    const rest = setTimeout(() => go({ search: typed }), 400);
    return () => clearTimeout(rest);
    // `go` is new on every render and only carries the place of that render.
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [typed, search]);
  return [typed, setTyped] as const;
}

/** Each member's coach, sessions left and money still to come; empty while the gym sells no packages. */
export function useTraining() {
  const on = useStaffFlags().isEnabled(K.PT_PACKAGES);
  const { data: active } = useActivePackages(on);
  const { data: owed } = useOwedPackages(on);
  const training = useMemo(() => trainingByMember(active ?? [], owed ?? []), [active, owed]);
  return { on, training };
}

type Training = ReturnType<typeof trainingByMember>;

/** What stands in the list now, and how many there are on all its pages. */
interface Found {
  members: MemberListItem[];
  totalCount: number;
  loading: boolean;
}

/** The server searches and turns the pages. */
function useFoundByServer({ page, search, status, section }: ListPlace, enabled: boolean): Found {
  const { data, isLoading, isPlaceholderData } = useMembersPaged({ page, pageSize: PAGE_SIZE, search, status, section }, enabled);
  // A list read again in the background stays on screen; only another page or search shows as loading.
  return { members: data?.items ?? [], totalCount: data?.totalCount ?? 0, loading: isLoading || isPlaceholderData };
}

/** The server knows nothing of packages, so with a training filter the whole roster is read and filtered here. */
function useFoundByTraining(place: ListPlace, training: Training, enabled: boolean): Found {
  const roster = useMembers(enabled);
  const members = enabled ? filterRoster(roster.data ?? [], training, place) : [];
  return { members, totalCount: members.length, loading: roster.isLoading };
}

/** The page of members the desk is looking at. */
export function useMembersList() {
  const { place, go } = usePlace();
  const [typed, setTyped] = useSearchBox(place.search, go);
  const { on: withTraining, training } = useTraining();
  const byTraining = withTraining && place.training !== 'all';
  const paged = useFoundByServer(place, !byTraining);
  const filtered = useFoundByTraining(place, training, byTraining);
  return { place, go, typed, setTyped, withTraining, training, byTraining, ...(byTraining ? filtered : paged) };
}

export type MembersList = ReturnType<typeof useMembersList>;
