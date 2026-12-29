import { KpiCard, formatCurrency } from '@gym360/ui';
import { DollarSign, TrendingUp, Receipt, AlertTriangle } from 'lucide-react';
import type { RevenueRange, RevenueTotals } from '@/lib/gym-revenue';
import { useGymText } from '@/lib/gyms-text';

type Props = {
  totals: RevenueTotals;
  range: RevenueRange;
  monthCount: number;
};

function roundedChange(momChange: number) {
  return momChange ? Math.round(momChange * 10) / 10 : undefined;
}

export function RevenueKpis({ totals, range, monthCount }: Props) {
  const t = useGymText();
  return (
    <div className="grid grid-cols-1 md:grid-cols-4 gap-4">
      <KpiCard
        value={formatCurrency(totals.thisMonth)}
        label={t.thisMonth}
        change={roundedChange(totals.momChange)}
        icon={<DollarSign className="h-5 w-5" />}
        variant="success"
      />
      <KpiCard
        value={formatCurrency(totals.totalRevenue)}
        label={range === 'ytd' ? t.thisYear : t.lastMonths(monthCount)}
        icon={<TrendingUp className="h-5 w-5" />}
        variant="info"
      />
      <KpiCard
        value={totals.completedCount.toString()}
        label={t.completed}
        icon={<Receipt className="h-5 w-5" />}
      />
      <KpiCard
        value={formatCurrency(totals.voidedRevenue)}
        label={t.voided(totals.voidedCount)}
        icon={<AlertTriangle className="h-5 w-5" />}
        variant="warning"
      />
    </div>
  );
}
