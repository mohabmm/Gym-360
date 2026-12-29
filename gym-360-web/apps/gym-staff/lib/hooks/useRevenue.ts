import { pageLocale } from '@gym360/ui/lib/locale';
import { useQuery } from '@tanstack/react-query';
import apiClient from '@/lib/api-client';
import { toIsoDay } from '@gym360/ui';
import { useGymId, useRunsTheGym } from './query-helpers';

const MONTHS_SHOWN = 6;

export interface MonthRevenue {
  month: string;
  revenue: number;
}

/** Income of the month `monthsAgo` months back. The API totals any range of days; it has no per-month list. */
async function monthRevenue(now: Date, monthsAgo: number): Promise<MonthRevenue> {
  const first = new Date(now.getFullYear(), now.getMonth() - monthsAgo, 1);
  const last = new Date(first.getFullYear(), first.getMonth() + 1, 0);
  const res = await apiClient.get('/billing/revenue', { params: { from: toIsoDay(first), to: toIsoDay(last) } });
  return { month: first.toLocaleDateString(pageLocale() === 'ar' ? 'ar-EG' : 'en-US', { month: 'short' }), revenue: res.data.data?.totalRevenue ?? 0 };
}

/**
 * The last six months' income, oldest first (this month is the last one). For the owner and the manager:
 * the desk takes payments but does not see what the gym earns, and the server refuses it.
 */
export function useRevenue(enabled = true) {
  const gymId = useGymId();
  const seesIncome = useRunsTheGym();
  return useQuery<MonthRevenue[]>({
    queryKey: ['revenue', gymId],
    enabled: enabled && seesIncome,
    queryFn: () => {
      const now = new Date();
      return Promise.all(Array.from({ length: MONTHS_SHOWN }, (_, i) => monthRevenue(now, MONTHS_SHOWN - 1 - i)));
    },
  });
}
