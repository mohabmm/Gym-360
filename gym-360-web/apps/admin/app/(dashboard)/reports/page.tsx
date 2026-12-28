'use client';

import { useMemo } from 'react';
import { PageHeader, StatusBadge, PageSkeleton, downloadCsv, formatCurrency, toIsoDay, type GymListItem } from '@gym360/ui';
import { Download } from 'lucide-react';
import { useGyms } from '@/lib/hooks';
import { PlanBadge } from '@/components/plan-badge';
import { LoadErrorBanner } from '@/components/plans/load-error-banner';

/** The gyms that pay the most, those that left aside. */
const topPaying = (gyms: GymListItem[]) =>
  gyms.filter((g) => g.status !== 'terminated').sort((a, b) => b.monthlyRevenue - a.monthlyRevenue).slice(0, 15);

function exportCsv(gyms: GymListItem[]) {
  downloadCsv(`gym-report-${toIsoDay(new Date())}.csv`, [
    ['Gym', 'City', 'Plan', 'Members', 'Trainers', 'Plan Price per Month (EGP)', 'Payment', 'Status'],
    ...gyms.map((g) => [g.name, g.city, g.planName, g.activeMemberCount, g.activeTrainerCount, g.monthlyRevenue, g.paymentStatus, g.status]),
  ]);
}

export default function ReportsPage() {
  const { data, isError, refetch } = useGyms();
  const topGyms = useMemo(() => topPaying(data?.data ?? []), [data]);

  if (isError) return <LoadErrorBanner message="Could not load the gyms for this report." onRetry={() => void refetch()} />;
  if (!data) return <PageSkeleton />;

  return (
    <div className="space-y-6">
      <PageHeader
        title="Gym Reports"
        breadcrumbs={[{ label: 'Dashboard', href: '/' }, { label: 'Reports' }]}
        actions={
          <button
            onClick={() => exportCsv(topGyms)}
            disabled={topGyms.length === 0}
            className="inline-flex items-center gap-1.5 h-9 px-3 rounded-lg border border-input bg-background text-sm font-medium hover:bg-muted transition-colors disabled:opacity-50"
          >
            <Download className="h-4 w-4" /> Export CSV
          </button>
        }
      />

      <div className="rounded-xl border bg-card p-5 shadow-sm">
        <h3 className="font-semibold text-sm mb-4">Gym Performance Report</h3>
        {topGyms.length === 0 ? (
          <p className="text-sm text-muted-foreground py-8 text-center">No gyms to report on yet.</p>
        ) : (
          <div className="overflow-x-auto">
            <table className="w-full text-sm">
              <thead>
                <tr className="border-b text-left text-muted-foreground">
                  <th className="pb-2 font-medium">#</th>
                  <th className="pb-2 font-medium">Gym</th>
                  <th className="pb-2 font-medium">City</th>
                  <th className="pb-2 font-medium">Plan</th>
                  <th className="pb-2 font-medium text-right">Members</th>
                  <th className="pb-2 font-medium text-right">Trainers</th>
                  <th className="pb-2 font-medium text-right">Plan Price per Month</th>
                  <th className="pb-2 font-medium">Payment</th>
                  <th className="pb-2 font-medium">Status</th>
                </tr>
              </thead>
              <tbody>
                {topGyms.map((g, i) => (
                  <tr key={g.id} className="border-b border-border/50 hover:bg-muted/30 transition-colors">
                    <td className="py-2.5 text-muted-foreground">{i + 1}</td>
                    <td className="py-2.5">
                      <p className="font-medium">{g.name}</p>
                    </td>
                    <td className="py-2.5 text-muted-foreground">{g.city || '—'}</td>
                    <td className="py-2.5">
                      <PlanBadge name={g.planName} />
                    </td>
                    <td className="py-2.5 text-right font-medium">{g.activeMemberCount}</td>
                    <td className="py-2.5 text-right font-medium">{g.activeTrainerCount}</td>
                    <td className="py-2.5 text-right font-medium">{formatCurrency(g.monthlyRevenue)}</td>
                    <td className="py-2.5">
                      <StatusBadge variant={g.paymentStatus} dot />
                    </td>
                    <td className="py-2.5">
                      <StatusBadge variant={g.status} />
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}
      </div>
    </div>
  );
}
