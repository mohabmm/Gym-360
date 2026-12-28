'use client';

import { PageHeader, KpiCard, ChartContainer, DataTable, formatCurrency, formatDate, PageSkeleton } from '@gym360/ui';
import { type ColumnDef } from '@tanstack/react-table';
import { TrendingDown, AlertTriangle, DollarSign } from 'lucide-react';
import { BarChart, Bar, XAxis, YAxis, CartesianGrid, Tooltip, Cell } from 'recharts';
import { useChurnAnalytics } from '@/lib/hooks';
import { measured } from '@/components/charts';
import { PlanBadge } from '@/components/plan-badge';
import { LoadErrorBanner } from '@/components/plans/load-error-banner';
import type { AtRiskGym, ChurnMetrics } from '@gym360/ui';

const PLAN_COLORS = ['#94A3B8', '#3B82F6', '#8B5CF6', '#F59E0B'];

function riskBarClass(riskScore: number): string {
  if (riskScore >= 70) return 'bg-red-500';
  if (riskScore >= 50) return 'bg-amber-500';
  return 'bg-emerald-500';
}

const atRiskColumns: ColumnDef<AtRiskGym, unknown>[] = [
  {
    accessorKey: 'name',
    header: 'Gym',
    cell: ({ row }) => (
      <div>
        <p className="font-medium">{row.original.name}</p>
        <PlanBadge name={row.original.planName} className="mt-1" />
      </div>
    ),
  },
  {
    accessorKey: 'riskScore',
    header: 'Risk Score',
    cell: ({ row }) => (
      <div className="flex items-center gap-2">
        <div className="w-12 h-2 rounded-full bg-muted overflow-hidden">
          <div
            className={`h-full rounded-full ${riskBarClass(row.original.riskScore)}`}
            style={{ width: `${row.original.riskScore}%` }}
          />
        </div>
        <span className="text-sm font-bold">{row.original.riskScore}%</span>
      </div>
    ),
  },
  {
    accessorKey: 'riskFactors',
    header: 'Risk Factors',
    cell: ({ row }) => (
      <div className="flex flex-wrap gap-1">
        {row.original.riskFactors.map((factor) => (
          <span key={factor} className="text-xs bg-red-50 text-red-700 px-2 py-0.5 rounded dark:bg-red-900/20 dark:text-red-400">
            {factor}
          </span>
        ))}
      </div>
    ),
  },
  { accessorKey: 'memberCount', header: 'Members' },
  {
    accessorKey: 'monthlyRevenue',
    header: 'Plan Price',
    cell: ({ row }) => formatCurrency(row.original.monthlyRevenue),
  },
  {
    accessorKey: 'lastActivity',
    header: 'Last Activity',
    cell: ({ row }) => formatDate(row.original.lastActivity),
  },
];

function ChurnKpis({ metrics }: { metrics: ChurnMetrics }) {
  return (
    <div className="grid grid-cols-1 md:grid-cols-3 gap-4">
      <KpiCard value={`${metrics.churnRate}%`} label="Gyms whose subscription ended" change={measured(metrics.churnRateChange)} icon={<TrendingDown className="h-5 w-5" />} variant="danger" />
      {/* The server does not work these two out yet: a 0 would read as "nobody is at risk". */}
      {metrics.atRiskCount > 0 && (
        <KpiCard value={metrics.atRiskCount} label="At-Risk Gyms" change={measured(metrics.atRiskChange)} icon={<AlertTriangle className="h-5 w-5" />} variant="warning" />
      )}
      {metrics.avgLifetimeValue > 0 && (
        <KpiCard value={formatCurrency(metrics.avgLifetimeValue)} label="Avg. Lifetime Value" change={measured(metrics.lifetimeValueChange)} icon={<DollarSign className="h-5 w-5" />} variant="success" />
      )}
    </div>
  );
}

export default function ChurnAnalyticsPage() {
  const { data, isError, refetch } = useChurnAnalytics();
  if (isError) return <LoadErrorBanner message="Failed to load churn analytics." onRetry={() => void refetch()} />;
  if (!data) return <PageSkeleton />;
  const { metrics, atRiskGyms, churnByPlan: rates } = data.data;
  const churnByPlan = rates.map(({ plan, rate }, i) => ({ plan, churnRate: rate, color: PLAN_COLORS[i % PLAN_COLORS.length] }));

  return (
    <div className="space-y-6">
      <PageHeader
        title="Churn Analytics"
        description="Monitor gym churn risk and retention metrics"
        breadcrumbs={[{ label: 'Analytics', href: '/analytics' }, { label: 'Churn' }]}
      />

      {/* KPIs */}
      <ChurnKpis metrics={metrics} />

      {/* Without real numbers there is no chart. */}
      {churnByPlan.length > 0 && (
        <ChartContainer title="Churn Rate by Plan" subtitle="Monthly churn percentage" height={280}>
          <BarChart data={churnByPlan}>
            <CartesianGrid strokeDasharray="3 3" stroke="#E2E8F0" />
            <XAxis dataKey="plan" tick={{ fontSize: 12 }} stroke="#94A3B8" />
            <YAxis tick={{ fontSize: 12 }} stroke="#94A3B8" tickFormatter={(v: number) => `${v}%`} />
            <Tooltip formatter={(value: number) => `${value}%`} />
            <Bar dataKey="churnRate" radius={[4, 4, 0, 0]}>
              {churnByPlan.map((entry) => (
                <Cell key={entry.plan} fill={entry.color} />
              ))}
            </Bar>
          </BarChart>
        </ChartContainer>
      )}

      {/* At-Risk Table */}
      {atRiskGyms.length > 0 && <div>
        <h2 className="text-lg font-semibold mb-4 flex items-center gap-2">
          <AlertTriangle className="h-5 w-5 text-amber-500" />
          At-Risk Gyms
        </h2>
        <DataTable
          data={atRiskGyms}
          columns={atRiskColumns}
          searchPlaceholder="Search at-risk gyms..."
          searchColumn="name"
          emptyMessage="Which gyms are at risk is not measured yet."
        />
      </div>}
    </div>
  );
}
