import { useQuery } from '@tanstack/react-query';
import { useSession } from 'next-auth/react';
import apiClient from '@/lib/api-client';
import type { MemberCheckIn } from '@gym360/ui';
import { listData } from './query-helpers';

/** The API calls the time `checkedInAt`. */
type RawCheckIn = Omit<MemberCheckIn, 'checkInTime'> & { checkedInAt?: string; checkInTime?: string };

export function useCheckIns(enabled = true) {
  const { data: session } = useSession();
  const gymId = session?.user?.gymId;
  return useQuery<MemberCheckIn[]>({
    queryKey: ['check-ins', gymId],
    enabled: enabled && !!gymId,
    queryFn: async () => {
      const res = await apiClient.get(`/gyms/${gymId}/check-ins`, { params: { page: 1, pageSize: 100 } });
      return listData<RawCheckIn>(res).map((c) => ({ ...c, checkInTime: c.checkedInAt ?? c.checkInTime ?? '' }));
    },
  });
}
