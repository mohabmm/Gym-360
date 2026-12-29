'use client';

import type { ReactNode } from 'react';
import { KpiCard, StatusBadge, formatCurrency, formatNumber, formatDate, type Gym } from '@gym360/ui';
import { Building2, Users, DollarSign, Dumbbell } from 'lucide-react';
import type { GymPlanSummary } from '@/lib/gym-detail';
import { planNameIn, useAdminText } from '@/lib/admin-text';
import { useGymText } from '@/lib/gyms-text';

function DetailItem({ label, children }: { label: string; children: ReactNode }) {
  return (
    <div><dt className="text-muted-foreground">{label}</dt>{children}</div>
  );
}

export function GymOverviewTab({ gym, summary }: { gym: Gym; summary: GymPlanSummary }) {
  const t = useGymText();
  const { planNameLower, ownerName, plan } = summary;
  const planLabel = planNameIn(summary.planLabel, useAdminText());
  return (
    <div className="space-y-6">
      <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-4">
        <KpiCard value={formatNumber(gym.activeMemberCount)} label={t.activeMembers} icon={<Users className="h-5 w-5" />} variant="success" />
        <KpiCard value={formatNumber(gym.activeTrainerCount)} label={t.activeTrainers} icon={<Dumbbell className="h-5 w-5" />} variant="info" />
        <KpiCard value={planLabel} label={t.plan} icon={<Building2 className="h-5 w-5" />} />
        <KpiCard value={plan ? formatCurrency(plan.monthlyPriceEgp) : '—'} label={t.pays} icon={<DollarSign className="h-5 w-5" />} />
      </div>
      <div className="rounded-xl border bg-card p-6 shadow-sm">
        <h3 className="text-sm font-semibold mb-4">{t.details}</h3>
        <dl className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-4 text-sm">
          <DetailItem label={t.code}><dd className="font-medium">{gym.gymCode}</dd></DetailItem>
          <DetailItem label={t.city}><dd className="font-medium">{gym.address?.city ?? gym.gymCode}</dd></DetailItem>
          <DetailItem label={t.owner}><dd className="font-medium">{ownerName}</dd></DetailItem>
          <DetailItem label={t.joined}><dd className="font-medium">{formatDate(gym.createdAt)}</dd></DetailItem>
          <DetailItem label={t.plan}><dd><StatusBadge variant={planNameLower} label={planLabel} /></dd></DetailItem>
          <DetailItem label={t.payment}><dd><StatusBadge variant={gym.paymentStatus} /></dd></DetailItem>
        </dl>
      </div>
    </div>
  );
}
