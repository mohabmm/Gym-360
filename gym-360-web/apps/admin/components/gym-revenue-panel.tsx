'use client';

import { useMemo, useState, type ReactNode } from 'react';
import { useQuery } from '@tanstack/react-query';
import { apiGet, BILLING, CardSkeleton, featureDisabledKey, formatDate } from '@gym360/ui';
import { AlertTriangle, Wallet } from 'lucide-react';
import {
  everyPage,
  latestPayments,
  rangeBounds,
  summarizeRevenue,
  unwrapPayments,
  type PagedPayments,
  type PaymentRow,
  type RevenueRange,
} from '@/lib/gym-revenue';
import { RevenueKpis } from './revenue/revenue-kpis';
import {
  RevenueByMethodChart,
  RevenueByPurposeChart,
  RevenueTrendChart,
} from './revenue/revenue-charts';
import { RecentPaymentsTable } from './revenue/recent-payments-table';
import { useGymText } from '@/lib/gyms-text';

type Props = {
  gymId: string;
};

const RANGES = ['6m', '12m', 'ytd'] as const;

function RangeToggle({ range, onChange }: { range: RevenueRange; onChange: (r: RevenueRange) => void }) {
  const t = useGymText();
  return (
    <div className="inline-flex items-center rounded-lg border bg-card p-0.5 text-xs">
      {RANGES.map((r) => (
        <button
          key={r}
          onClick={() => onChange(r)}
          className={`px-3 py-1.5 rounded-md font-medium transition-colors ${
            range === r ? 'bg-primary text-white' : 'text-muted-foreground hover:text-foreground'
          }`}
        >
          {t.ranges[r]}
        </button>
      ))}
    </div>
  );
}

const Note = ({ icon, title, hint }: { icon: ReactNode; title: string; hint?: string }) => (
  <div className="rounded-xl border bg-card p-10 text-center">
    {icon}
    <p className="mt-3 text-sm text-muted-foreground">{title}</p>
    {hint && <p className="mt-1 text-xs text-muted-foreground">{hint}</p>}
  </div>
);

/** A gym that does not write its money down here is not a page that failed. */
function NoRevenue({ error }: { error: unknown }) {
  const t = useGymText();
  if (featureDisabledKey(error)) return <Note icon={<Wallet className="mx-auto h-8 w-8 text-muted-foreground" />} title={t.revenueOff} hint={t.revenueOffHint} />;
  return <Note icon={<AlertTriangle className="mx-auto h-8 w-8 text-destructive" />} title={t.revenueFailed} />;
}

/** The most the server gives at once. */
const MOST_ON_A_PAGE = 500;

function useGymPayments(gymId: string, { from, to }: ReturnType<typeof rangeBounds>) {
  return useQuery({
    queryKey: ['gym-payments', gymId, from, to],
    queryFn: () => everyPage(async (page) => unwrapPayments((await apiGet<PagedPayments | PaymentRow[]>(BILLING.PAYMENTS, { gymId, from, to, page, pageSize: MOST_ON_A_PAGE })).data as unknown), MOST_ON_A_PAGE),
    enabled: !!gymId,
  });
}

function RevenueReport({ payments, range }: { payments: PaymentRow[]; range: RevenueRange }) {
  const { trend, totals, byMethod, byPurpose } = useMemo(() => summarizeRevenue(payments, range), [payments, range]);
  const recent = useMemo(() => latestPayments(payments, 15), [payments]);
  return (
    <>
      <RevenueKpis totals={totals} range={range} monthCount={trend.length} />
      <div className="grid grid-cols-1 lg:grid-cols-3 gap-6">
        <div className="lg:col-span-2">
          <RevenueTrendChart trend={trend} totalRevenue={totals.totalRevenue} />
        </div>
        <RevenueByMethodChart byMethod={byMethod} />
      </div>
      {byPurpose.length > 0 && <RevenueByPurposeChart byPurpose={byPurpose} />}
      <RecentPaymentsTable recent={recent} totalCount={payments.length} />
    </>
  );
}

export function GymRevenuePanel({ gymId }: Props) {
  const t = useGymText();
  const [range, setRange] = useState<RevenueRange>('6m');
  const bounds = useMemo(() => rangeBounds(range), [range]);
  const { data: payments, isError, error } = useGymPayments(gymId, bounds);

  if (isError) return <NoRevenue error={error} />;

  return (
    <div className="space-y-6">
      <div className="flex items-center justify-between flex-wrap gap-3">
        <div>
          <h3 className="text-base font-semibold">{t.revenue}</h3>
          <p className="text-xs text-muted-foreground">
            {payments ? t.revenueLine(payments.length, formatDate(bounds.from), formatDate(bounds.to)) : t.revenueLoading}
          </p>
        </div>
        <RangeToggle range={range} onChange={setRange} />
      </div>
      {payments ? <RevenueReport payments={payments} range={range} /> : <CardSkeleton />}
    </div>
  );
}
