'use client';

import type { ReactNode } from 'react';
import { useSession } from 'next-auth/react';
import { StatusBadge, formatCurrency, type Gym, type SubscriptionPlan } from '@gym360/ui';
import { planNameIn, useAdminText } from '@/lib/admin-text';
import { NO_LIMIT, usagePercent, type GymPlanSummary } from '@/lib/gym-detail';
import { useGymLimits, type GymLimits } from '@/lib/hooks';
import { canOpen } from '@/lib/page-access';
import { LoadErrorBanner } from '@/components/plans/load-error-banner';
import { FLAGS_BASE } from '@/components/feature-flags/flags-shell';
import { ChangesOnly } from '@/components/changes-only';
import { GymFlags } from '@/components/feature-flags/gym-flags-panel';
import { useGymText, type GymText } from '@/lib/gyms-text';

const limitText = (limit: number, t: GymText) => (limit === NO_LIMIT ? t.unlimited : String(limit));

interface UsageBarProps {
  label: string;
  used: number;
  limit: number;
  barClass: string;
}

function UsageBar({ label, used, limit, barClass }: UsageBarProps) {
  const t = useGymText();
  return (
    <div>
      <p className="text-xs text-muted-foreground mb-1">{label}</p>
      <div className="flex items-center gap-2">
        <div className="flex-1 h-2 rounded-full bg-muted overflow-hidden">
          <div className={`h-full ${barClass} rounded-full`} style={{ width: `${usagePercent(used, limit)}%` }} />
        </div>
        <span className="text-xs font-medium">{`${used}/${limitText(limit, t)}`}</span>
      </div>
    </div>
  );
}

const sameLimits = (a: GymLimits, b: GymLimits) => (['memberLimit', 'trainerLimit', 'staffLimit'] as const).every((which) => a[which] === b[which]);

function Fact({ label, children }: { label: string; children: ReactNode }) {
  return (
    <div>
      <p className="text-xs text-muted-foreground mb-1">{label}</p>
      <span className="text-xs font-medium">{children}</span>
    </div>
  );
}

/** What the gym uses out of what the server holds it to: not always what its plan says. */
function PlanUsageGrid({ gymId, gym, plan }: { gymId: string; gym: Gym; plan: SubscriptionPlan }) {
  const t = useGymText();
  const { data, isError } = useGymLimits(gymId);
  if (isError) return <LoadErrorBanner message={t.oneFailed} />;
  if (!data) return <div className="h-10 animate-pulse rounded-lg bg-muted" />;
  const limits = data.data;
  return (
    <>
      <div className="grid grid-cols-2 md:grid-cols-4 gap-4">
        <UsageBar label={t.members} used={gym.activeMemberCount} limit={limits.memberLimit} barClass="bg-emerald-500" />
        <UsageBar label={t.trainers} used={gym.activeTrainerCount} limit={limits.trainerLimit} barClass="bg-blue-500" />
        <Fact label={t.staffLimit}>{limitText(limits.staffLimit, t)}</Fact>
        <Fact label={t.planTier}><span className="uppercase">{plan.code}</span></Fact>
      </div>
      {!sameLimits(limits, plan) && <p className="mt-3 text-xs text-muted-foreground">{t.limitsFromPreset}</p>}
    </>
  );
}

function CurrentPlanCard({ gymId, gym, summary, onChangePlan }: GymSubscriptionTabProps) {
  const t = useGymText();
  const common = useAdminText();
  const { plan, planNameLower, planLabel } = summary;
  return (
    <div className="rounded-xl border bg-card p-6 shadow-sm">
      <div className="flex items-center justify-between mb-4">
        <h3 className="text-sm font-semibold">{t.currentPlan}</h3>
        <ChangesOnly>
          <button
            onClick={onChangePlan}
            className="inline-flex items-center gap-2 rounded-lg bg-primary px-3 py-1.5 text-xs font-medium text-white hover:bg-primary/90"
          >
            {t.changePlan}
          </button>
        </ChangesOnly>
      </div>
      <div className="flex items-center gap-4 mb-4">
        <StatusBadge variant={planNameLower} label={planNameIn(planLabel, common)} className="text-base px-4 py-1" />
        {plan && <span className="text-lg font-bold">{t.perMonth(formatCurrency(plan.monthlyPriceEgp))}</span>}
      </div>
      {plan && <PlanUsageGrid gymId={gymId} gym={gym} plan={plan} />}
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
      <CurrentPlanCard gymId={gymId} gym={gym} summary={summary} onChangePlan={onChangePlan} />
      <GymFeatures gymId={gymId} />
    </div>
  );
}

/** The features are the super admin's alone: the server refuses anybody else, so the others are told who to ask. */
function GymFeatures({ gymId }: { gymId: string }) {
  const t = useGymText();
  const { data: session } = useSession();
  if (canOpen(session?.user?.adminRole ?? 'analyst', FLAGS_BASE)) return <GymFlags gymId={gymId} />;
  return <p className="rounded-xl border bg-card p-4 text-sm text-muted-foreground">{t.featuresForSuperAdmin}</p>;
}
