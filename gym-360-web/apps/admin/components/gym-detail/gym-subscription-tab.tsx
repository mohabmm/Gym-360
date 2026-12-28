'use client';

import { StatusBadge, formatCurrency, type Gym, type SubscriptionPlan } from '@gym360/ui';
import { usagePercent, type GymPlanSummary } from '@/lib/gym-detail';
import { ChangesOnly } from '@/components/changes-only';
import { GymFlags } from '@/components/feature-flags/gym-flags-panel';

interface UsageBarProps {
  label: string;
  used: number;
  limit: number;
  barClass: string;
}

function UsageBar({ label, used, limit, barClass }: UsageBarProps) {
  return (
    <div>
      <p className="text-xs text-muted-foreground mb-1">{label}</p>
      <div className="flex items-center gap-2">
        <div className="flex-1 h-2 rounded-full bg-muted overflow-hidden">
          <div className={`h-full ${barClass} rounded-full`} style={{ width: `${usagePercent(used, limit)}%` }} />
        </div>
        <span className="text-xs font-medium">{used}/{limit}</span>
      </div>
    </div>
  );
}

function PlanUsageGrid({ gym, plan }: { gym: Gym; plan: SubscriptionPlan }) {
  return (
    <div className="grid grid-cols-2 md:grid-cols-4 gap-4">
      <UsageBar label="Members" used={gym.activeMemberCount} limit={plan.memberLimit} barClass="bg-emerald-500" />
      <UsageBar label="Trainers" used={gym.activeTrainerCount} limit={plan.trainerLimit} barClass="bg-blue-500" />
      <div>
        <p className="text-xs text-muted-foreground mb-1">Staff Limit</p>
        <span className="text-xs font-medium">{plan.staffLimit}</span>
      </div>
      <div>
        <p className="text-xs text-muted-foreground mb-1">Plan Tier</p>
        <div className="flex items-center gap-2">
          <span className="text-xs font-medium uppercase">{plan.code}</span>
        </div>
      </div>
    </div>
  );
}

function CurrentPlanCard({ gym, summary, onChangePlan }: { gym: Gym; summary: GymPlanSummary; onChangePlan: () => void }) {
  const { plan, planNameLower, planLabel } = summary;
  return (
    <div className="rounded-xl border bg-card p-6 shadow-sm">
      <div className="flex items-center justify-between mb-4">
        <h3 className="text-sm font-semibold">Current Plan</h3>
        <ChangesOnly>
          <button
            onClick={onChangePlan}
            className="inline-flex items-center gap-2 rounded-lg bg-primary px-3 py-1.5 text-xs font-medium text-white hover:bg-primary/90"
          >
            Change Plan
          </button>
        </ChangesOnly>
      </div>
      <div className="flex items-center gap-4 mb-4">
        <StatusBadge variant={planNameLower} label={planLabel} className="text-base px-4 py-1" />
        {plan && <span className="text-lg font-bold">{formatCurrency(plan.monthlyPriceEgp)}/mo</span>}
      </div>
      {plan && <PlanUsageGrid gym={gym} plan={plan} />}
    </div>
  );
}

interface GymSubscriptionTabProps {
  gymId: string;
  gym: Gym;
  summary: GymPlanSummary;
  onChangePlan: () => void;
}

export function GymSubscriptionTab({ gymId, gym, summary, onChangePlan }: GymSubscriptionTabProps) {
  return (
    <div className="space-y-6">
      <CurrentPlanCard gym={gym} summary={summary} onChangePlan={onChangePlan} />
      <GymFlags gymId={gymId} />
    </div>
  );
}
