'use client';

import { useState } from 'react';
import { KpiCard, PageHeader, PageSkeleton, ConfirmModal, formatCurrency, formatNumber, type GymListItem, type PlatformKpis } from '@gym360/ui';
import { Building2, Users, DollarSign, Dumbbell } from 'lucide-react';
import { useGyms, usePlatformAnalytics, useBulkSuspendGyms } from '@/lib/hooks';
import { PlanDistributionChart } from '@/components/plan-distribution-chart';
import { AreaTrendCard, BarTrendCard, measured, thousands } from '@/components/charts';
import { LoadErrorBanner } from '@/components/plans/load-error-banner';
import { AtRiskGyms, PaymentAlertsBar, RecentRegistrations, TopGymsTable, gyms as gymCount } from '@/components/dashboard-panels';

function bulkSuspendMessage(successCount: number, failCount: number) {
  const done = `Suspended ${gymCount(successCount)}.`;
  return failCount > 0 ? `${done} ${failCount} failed: they are still open.` : done;
}

// Lists derived from the gym registry for the dashboard panels + payment alerts.
function dashboardLists(gyms: GymListItem[]) {
  const overdueGyms = gyms.filter((g) => g.paymentStatus === 'overdue');
  return {
    recentRegistrations: gyms
      .filter((g) => g.status !== 'terminated')
      .sort((a, b) => new Date(b.createdAt).getTime() - new Date(a.createdAt).getTime())
      .slice(0, 5),
    topGyms: [...gyms]
      .filter((g) => g.status === 'active')
      .sort((a, b) => b.monthlyRevenue - a.monthlyRevenue)
      .slice(0, 5),
    overdueCount: overdueGyms.length,
    warningCount: gyms.filter((g) => g.paymentStatus === 'warning').length,
    suspendableIds: overdueGyms.filter((g) => g.status === 'active').map((g) => g.id),
  };
}

function useBulkSuspendOverdue(suspendableIds: string[]) {
  const bulkSuspend = useBulkSuspendGyms();
  const [showBulkSuspend, setShowBulkSuspend] = useState(false);
  const [bulkResult, setBulkResult] = useState<string | null>(null);
  const [bulkSuspending, setBulkSuspending] = useState(false);

  const bulkSuspendOverdue = async () => {
    setBulkSuspending(true);
    try {
      const { successCount, failCount } = await bulkSuspend.mutateAsync({
        gymIds: suspendableIds,
        reason: 'Bulk suspend — payment overdue',
      });
      setBulkResult(bulkSuspendMessage(successCount, failCount));
    } finally {
      setBulkSuspending(false);
      setShowBulkSuspend(false);
    }
  };

  return {
    showBulkSuspend,
    openBulkSuspend: () => setShowBulkSuspend(true),
    closeBulkSuspend: () => setShowBulkSuspend(false),
    bulkResult,
    bulkSuspending,
    bulkSuspendOverdue,
  };
}

function DashboardKpis({ gyms, kpis }: { gyms: GymListItem[]; kpis: PlatformKpis }) {
  const openGyms = gyms.filter((g) => g.status !== 'terminated').length;
  return (
    <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-4">
      <KpiCard value={openGyms} label="Total Gyms" change={measured(kpis.activeGymsChange)} icon={<Building2 className="h-5 w-5" />} variant="info" />
      <KpiCard value={formatNumber(kpis.totalMembers)} label="Total Members" change={measured(kpis.memberGrowthRate)} icon={<Users className="h-5 w-5" />} variant="success" />
      <KpiCard value={formatCurrency(kpis.mrr)} label="Plan Prices per Month" change={measured(kpis.mrrChange)} icon={<DollarSign className="h-5 w-5" />} />
      <KpiCard value={kpis.totalTrainers} label="Total Trainers" change={measured(kpis.trainerGrowthRate)} icon={<Dumbbell className="h-5 w-5" />} />
    </div>
  );
}

export default function DashboardPage() {
  const gymsQuery = useGyms();
  const analyticsQuery = usePlatformAnalytics();
  const gyms = gymsQuery.data?.data ?? [];
  const analytics = analyticsQuery.data?.data;
  const { recentRegistrations, topGyms, overdueCount, warningCount, suspendableIds } = dashboardLists(gyms);
  const bulk = useBulkSuspendOverdue(suspendableIds);

  if (gymsQuery.isError || analyticsQuery.isError) {
    return <LoadErrorBanner message="Could not load the dashboard. Its numbers are not shown rather than shown as zero." onRetry={() => { void gymsQuery.refetch(); void analyticsQuery.refetch(); }} />;
  }
  if (gymsQuery.isLoading || !analytics) return <PageSkeleton />;

  return (
    <div className="space-y-6">
      <PageHeader
        title="Dashboard"
        description="Platform overview and key metrics"
      />

      <PaymentAlertsBar
        overdueCount={overdueCount}
        warningCount={warningCount}
        suspendableCount={suspendableIds.length}
        onBulkSuspend={bulk.openBulkSuspend}
      />

      {bulk.bulkResult && (
        <div className="rounded-lg border border-emerald-200 bg-emerald-50 px-4 py-2 text-sm font-medium text-emerald-800">
          {bulk.bulkResult}
        </div>
      )}

      <ConfirmModal
        open={bulk.showBulkSuspend}
        onClose={bulk.closeBulkSuspend}
        onConfirm={bulk.bulkSuspendOverdue}
        title="Bulk Suspend Overdue Gyms"
        description={`Suspend ${gymCount(suspendableIds.length)} whose payment is overdue? They lose access at once. No message is sent: tell the owners yourself.`}
        confirmLabel="Suspend all overdue"
        variant="warning"
        isLoading={bulk.bulkSuspending}
      />

      {/* KPI Cards */}
      <DashboardKpis gyms={gyms} kpis={analytics.kpis} />

      {/* Charts Row */}
      <div className="grid grid-cols-1 lg:grid-cols-2 gap-6">
        <AreaTrendCard
          title="Revenue Trend"
          subtitle="Monthly recurring revenue (EGP)"
          data={analytics.revenueTrend}
          gradientId="colorRevenue"
          yTickFormatter={thousands}
          valueFormatter={formatCurrency}
        />
        <BarTrendCard
          title="Gym Growth"
          subtitle="Total active gyms per month"
          data={analytics.gymGrowth}
          color="#3B82F6"
        />
      </div>

      {/* Bottom Row */}
      <div className="grid grid-cols-1 lg:grid-cols-3 gap-6">
        <RecentRegistrations gyms={recentRegistrations} />
        <AtRiskGyms gyms={analytics.atRiskGyms} />
        <PlanDistributionChart data={analytics.planDistribution} height={200} />
      </div>

      <TopGymsTable gyms={topGyms} />
    </div>
  );
}
