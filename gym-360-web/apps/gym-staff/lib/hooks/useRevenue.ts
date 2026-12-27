import { useQuery } from '@tanstack/react-query';
import apiClient from '@/lib/api-client';
import { toIsoDay, type PaymentListItem } from '@gym360/ui';
import { listData, useGymId } from './query-helpers';
import { toPaymentListItem, type RawPayment } from './useBilling';

const MONTHS_SHOWN = 6;

export interface RevenueSummary {
  monthlyRevenue: { month: string; revenue: number }[];
  recentPayments: PaymentListItem[];
}

/** Income of the month `monthsAgo` months back. The API totals any range of days; it has no per-month list. */
async function monthRevenue(now: Date, monthsAgo: number) {
  const first = new Date(now.getFullYear(), now.getMonth() - monthsAgo, 1);
  const last = new Date(first.getFullYear(), first.getMonth() + 1, 0);
  const res = await apiClient.get('/billing/revenue', { params: { from: toIsoDay(first), to: toIsoDay(last) } });
  return { month: first.toLocaleDateString('en-US', { month: 'short' }), revenue: res.data.data?.totalRevenue ?? 0 };
}

/** The last six months' income, oldest first (this month is the last one), and the latest payments. */
export function useRevenue(enabled = true) {
  const gymId = useGymId();
  return useQuery<RevenueSummary>({
    queryKey: ['revenue', gymId],
    enabled,
    queryFn: async () => {
      const now = new Date();
      const [paymentsRes, ...monthlyRevenue] = await Promise.all([
        apiClient.get('/billing/payments', { params: { page: 1, pageSize: 10 } }),
        ...Array.from({ length: MONTHS_SHOWN }, (_, i) => monthRevenue(now, MONTHS_SHOWN - 1 - i)),
      ]);
      return { monthlyRevenue, recentPayments: listData<RawPayment>(paymentsRes).map(toPaymentListItem) };
    },
  });
}
