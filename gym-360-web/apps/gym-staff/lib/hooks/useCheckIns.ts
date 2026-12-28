import { useQuery } from '@tanstack/react-query';
import apiClient from '@/lib/api-client';
import type { MemberCheckIn } from '@gym360/ui';
import { startOfGymDay } from '@/lib/gym-day';
import { listData, useGymId } from './query-helpers';

/** The API calls the time `checkedInAt`. */
type RawCheckIn = Omit<MemberCheckIn, 'checkInTime'> & { checkedInAt?: string; checkInTime?: string };

const PAGE_SIZE = 100;

/** Every visit since `from`, newest first. The server gives them page by page. */
async function visitsSince(gymId: string | undefined, from: string) {
  // By id: a visit recorded while we read pushes the others down, so one can come twice.
  const visits = new Map<string, RawCheckIn>();
  for (let page = 1, pages = 1; page <= pages; page++) {
    const res = await apiClient.get(`/gyms/${gymId}/check-ins`, { params: { from, page, pageSize: PAGE_SIZE } });
    listData<RawCheckIn>(res).forEach((visit) => visits.set(visit.id, visit));
    pages = res.data.data?.totalPages ?? 1;
  }
  return [...visits.values()];
}

/** Members come in through the door's tablet while the desk's page stays open. */
const LOOK_AGAIN_MS = 60_000;

/** Today's visits on the gym's clock; `daysBack` = 1 adds yesterday's. */
export function useCheckIns(enabled = true, daysBack = 0) {
  const gymId = useGymId();
  const from = startOfGymDay(new Date(), daysBack).toISOString();
  return useQuery<MemberCheckIn[]>({
    queryKey: ['check-ins', gymId, from],
    enabled: enabled && !!gymId,
    refetchInterval: LOOK_AGAIN_MS,
    queryFn: async () => (await visitsSince(gymId, from)).map((c) => ({ ...c, checkInTime: c.checkedInAt ?? c.checkInTime ?? '' })),
  });
}
