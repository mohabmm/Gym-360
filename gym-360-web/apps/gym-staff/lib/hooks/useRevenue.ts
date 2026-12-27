import { useQuery } from '@tanstack/react-query';
import apiClient from '@/lib/api-client';
import { useSession } from 'next-auth/react';
import { toIsoDay } from '@gym360/ui';
import { useGymId } from './query-helpers';

const MONTHS_SHOWN = 6;

export interface RevenueSummary {
  monthlyRevenue: { month: string; revenue: number }[];
}

/** Income of the month `monthsAgo` months back. The API totals any range of days; it has no per-month list. */
async function monthRevenue(now: Date, monthsAgo: number) {
  const first = new Date(now.getFullYear(), now.getMonth() - monthsAgo, 1);
  const last = new Date(first.getFullYear(), first.getMonth() + 1, 0);
  const res = await apiClient.get('/billing/revenue', { params: { from: toIsoDay(first), to: toIsoDay(last) } });
  return { month: first.toLocaleDateString('en-US', { month: 'short' }), revenue: res.data.data?.totalRevenue ?? 0 };
}

/** Income is for the owner and the manager; the server refuses it to reception. */
export function useSeesIncome() {
  const { data: session } = useSession();
  return session?.user?.staffSubRole !== 'receptionist';
}

/** The last six months' income, oldest first (this month is the last one). */
export function useRevenue(enabled = true) {
  const gymId = useGymId();
  const seesIncome = useSeesIncome();
  return useQuery<RevenueSummary>({
    queryKey: ['revenue', gymId],
    enabled: enabled && seesIncome,
    queryFn: async () => {
      const now = new Date();
      const monthlyRevenue = await Promise.all(
        Array.from({ length: MONTHS_SHOWN }, (_, i) => monthRevenue(now, MONTHS_SHOWN - 1 - i)),
      );
      return { monthlyRevenue };
    },
  });
}
