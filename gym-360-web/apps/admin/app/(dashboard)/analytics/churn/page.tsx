'use client';

import { PageHeader, KpiCard, ChartContainer, StatusBadge, DataTable, formatCurrency, PageSkeleton } from '@gym360/ui';
import { type ColumnDef } from '@tanstack/react-table';
import { TrendingDown, AlertTriangle, DollarSign, AlertCircle } from 'lucide-react';
import { BarChart, Bar, XAxis, YAxis, CartesianGrid, Tooltip, Cell } from 'recharts';
import { useChurnAnalytics } from '@/lib/hooks';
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
        <StatusBadge variant={row.original.planName.toLowerCase()} className="mt-1" />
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
    header: 'Revenue',
    cell: ({ row }) => formatCurrency(row.original.monthlyRevenue),
  },
  {
    accessorKey: 'lastActivity',
    header: 'Last Activity',
    cell: ({ row }) => new Date(row.original.lastActivity).toLocaleDateString(),
  },
];

function LoadFailed() {
  return (
    <div className="flex items-center gap-3 rounded-xl border border-red-200 bg-red-50 px-4 py-4 dark:border-red-800 dark:bg-red-950/20">
      <AlertCircle className="h-5 w-5 text-red-500 shrink-0" />
      <p className="text-sm text-red-700 dark:text-red-400">Failed to load churn analytics. Check API connectivity.</p>
    </div>
  );
}

function ChurnKpis({ metrics }: { metrics: ChurnMetrics | undefined }) {
  return (
    <div className="grid grid-cols-1 md:grid-cols-3 gap-4">
      <KpiCard
        value={metrics ? `${metrics.churnRate}%` : '—'}
        label="Monthly Churn Rate"
        icon={<TrendingDown className="h-5 w-5" />}
        variant="danger"
      />
      {/* The server does not work these two out yet: a 0 would read as "nobody is at risk". */}
      {!!metrics?.atRiskCount && <KpiCard
        value={metrics.atRiskCount.toString()}
        label="At-Risk Gyms"
        icon={<AlertTriangle className="h-5 w-5" />}
        variant="warning"
      />}
      {!!metrics?.avgLifetimeValue && <KpiCard
        value={formatCurrency(metrics.avgLifetimeValue)}
        label="Avg. Lifetime Value"
        icon={<DollarSign className="h-5 w-5" />}
        variant="success"
      />}
    </div>
  );
}

export default function ChurnAnalyticsPage() {
  const { data: churnData, isLoading, isError } = useChurnAnalytics();
  const analytics = churnData?.data;
  const atRiskGyms = analytics?.atRiskGyms ?? [];
  const churnByPlan = (analytics?.churnByPlan ?? []).map(({ plan, rate }, i) => ({ plan, churnRate: rate, color: PLAN_COLORS[i % PLAN_COLORS.length] }));
  const metrics = analytics?.metrics;

  if (isLoading) return <PageSkeleton />;

  return (
    <div className="space-y-6">
      <PageHeader
        title="Churn Analytics"
        description="Monitor gym churn risk and retention metrics"
        breadcrumbs={[{ label: 'Analytics', href: '/analytics' }, { label: 'Churn' }]}
      />

      {(isError || !analytics) && <LoadFailed />}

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
        />
      </div>}
    </div>
  );
}
