'use client';

import { PageHeader, KpiCard, ChartContainer, formatCurrency, formatNumber, type PlatformKpis } from '@gym360/ui';
import { Building2, Users, DollarSign, Dumbbell } from 'lucide-react';
import { BarChart, Bar, XAxis, YAxis, CartesianGrid, Tooltip } from 'recharts';
import { usePlatformAnalytics } from '@/lib/hooks';
import { PageSkeleton } from '@gym360/ui';
import { PlanDistributionChart } from '@/components/plan-distribution-chart';
import { AreaTrendCard, BarTrendCard, measured, thousands } from '@/components/charts';
import { LoadErrorBanner } from '@/components/plans/load-error-banner';

function FeatureUsageCard({ features }: { features: { featureCode: string; featureName: string; adoptionRate: number }[] }) {
  return (
    <div className="rounded-xl border bg-card p-6 shadow-sm">
      <h3 className="text-sm font-semibold mb-4">Feature Usage</h3>
      <div className="space-y-3">
        {features.slice(0, 6).map((feature) => (
          <div key={feature.featureCode} className="flex items-center gap-3">
            <span className="text-sm w-40 truncate">{feature.featureName}</span>
            <div className="flex-1 h-2 rounded-full bg-muted overflow-hidden">
              <div
                className="h-full bg-primary rounded-full"
                style={{ width: `${feature.adoptionRate}%` }}
              />
            </div>
            <span className="text-xs font-medium w-10 text-right">{feature.adoptionRate}%</span>
          </div>
        ))}
      </div>
    </div>
  );
}

function AnalyticsKpis({ kpis }: { kpis: PlatformKpis }) {
  return (
    <div className="grid grid-cols-2 lg:grid-cols-4 gap-4">
      <KpiCard value={kpis.totalGyms} label="Total Gyms" change={measured(kpis.activeGymsChange)} icon={<Building2 className="h-5 w-5" />} variant="info" />
      <KpiCard value={formatNumber(kpis.totalMembers)} label="Total Members" change={measured(kpis.memberGrowthRate)} icon={<Users className="h-5 w-5" />} variant="success" />
      <KpiCard value={kpis.totalTrainers} label="Total Trainers" change={measured(kpis.trainerGrowthRate)} icon={<Dumbbell className="h-5 w-5" />} />
      <KpiCard value={formatCurrency(kpis.mrr)} label="Plan Prices per Month" change={measured(kpis.mrrChange)} icon={<DollarSign className="h-5 w-5" />} />
    </div>
  );
}

function CityRevenueCard({ data }: { data: { city: string; revenue: number }[] }) {
  return (
    <ChartContainer title="Plan Prices by City" subtitle="What the plans of each city's gyms cost per month" className="lg:col-span-2">
      <BarChart data={data} layout="vertical">
        <CartesianGrid strokeDasharray="3 3" stroke="#E2E8F0" />
        <XAxis type="number" tick={{ fontSize: 12 }} stroke="#94A3B8" tickFormatter={thousands} />
        <YAxis type="category" dataKey="city" tick={{ fontSize: 12 }} stroke="#94A3B8" width={100} />
        <Tooltip formatter={(value: number) => formatCurrency(value)} />
        <Bar dataKey="revenue" fill="#8B5CF6" radius={[0, 4, 4, 0]} />
      </BarChart>
    </ChartContainer>
  );
}

export default function AnalyticsPage() {
  const { data, isError, refetch } = usePlatformAnalytics();
  if (isError) return <LoadErrorBanner message="Failed to load analytics. Please refresh the page." onRetry={() => void refetch()} />;
  if (!data) return <PageSkeleton />;
  const series = data.data;

  return (
    <div className="space-y-6">
      <PageHeader
        title="Platform Analytics"
        description="Comprehensive platform metrics and trends"
      />

      {/* KPIs */}
      <AnalyticsKpis kpis={series.kpis} />

      {/* Charts Row 1 */}
      <div className="grid grid-cols-1 lg:grid-cols-2 gap-6">
        <AreaTrendCard
          title="Member Growth"
          subtitle="Total active members"
          data={series.memberGrowth}
          gradientId="colorMembers"
        />
        <BarTrendCard
          title="Gym Registrations"
          subtitle="New gyms per month"
          data={series.gymGrowth}
          color="#3B82F6"
        />
      </div>

      {/* Charts Row 2 */}
      <div className="grid grid-cols-1 lg:grid-cols-3 gap-6">
        <CityRevenueCard data={series.cityRevenue} />

        <PlanDistributionChart data={series.planDistribution} height={250} />
      </div>

      <FeatureUsageCard features={series.featureUsage} />
    </div>
  );
}
