'use client';

import { CardSkeleton, StatusBadge, formatCurrency, type Gym, type SubscriptionPlan } from '@gym360/ui';
import {
  planDefaultFor,
  pluralSuffix,
  usagePercent,
  type FeatureMatrixLookup,
  type GymPlanSummary,
} from '@/lib/gym-detail';
import { ChangesOnly } from '@/components/changes-only';
import { LoadErrorBanner } from '@/components/plans/load-error-banner';
import { ActionErrorBanner } from './gym-detail-header';
import { useFeatureOverrideToggle } from './use-gym-detail-actions';

interface FeatureRef {
  id: string;
  code: string;
  name: string;
}

interface GymOverrideRef {
  id: string;
  featureId: string;
  overrideValue: boolean;
}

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

function OverrideCell({ override }: { override: GymOverrideRef | undefined }) {
  if (!override) return <span className="text-xs text-muted-foreground">Plan Default</span>;
  return <StatusBadge variant={override.overrideValue ? 'active' : 'suspended'} label={override.overrideValue ? 'Force ON' : 'Force OFF'} />;
}

function overrideActionLabel(isBusy: boolean, hasOverride: boolean): string {
  if (isBusy) return '...';
  return hasOverride ? 'Remove Override' : 'Add Override';
}

interface FeatureOverridesCardProps {
  gymId: string;
  plan: SubscriptionPlan | undefined;
  features: FeatureRef[];
  featureMatrix: FeatureMatrixLookup;
  gymOverrides: GymOverrideRef[];
}

function FeatureOverridesCard({ gymId, plan, features, featureMatrix, gymOverrides }: FeatureOverridesCardProps) {
  const { busyOverrideCode, toggleOverride, saveError, clearSaveError } = useFeatureOverrideToggle(gymId);

  return (
    <div className="rounded-xl border bg-card p-6 shadow-sm">
      <ActionErrorBanner message={saveError} onDismiss={clearSaveError} />
      <div className="flex items-center justify-between mb-4">
        <h3 className="text-sm font-semibold">Feature Overrides</h3>
        <span className="text-xs text-muted-foreground">
          {features.length} features · {gymOverrides.length} override{pluralSuffix(gymOverrides.length)}
        </span>
      </div>
      <div className="overflow-x-auto overflow-y-auto max-h-[32rem]">
        <table className="w-full text-sm">
          <thead className="sticky top-0 bg-card">
            <tr className="border-b bg-muted/50">
              <th className="text-left py-2 px-3 font-semibold text-muted-foreground">Feature</th>
              <th className="text-left py-2 px-3 font-semibold text-muted-foreground">Plan Default</th>
              <th className="text-left py-2 px-3 font-semibold text-muted-foreground">Override</th>
              <th className="text-left py-2 px-3 font-semibold text-muted-foreground">Actions</th>
            </tr>
          </thead>
          <tbody>
            {features.map((feature) => {
              const planDefault = planDefaultFor(featureMatrix, plan, feature.id);
              const override = gymOverrides.find((o) => o.featureId === feature.id);
              const isBusy = busyOverrideCode === feature.code;
              return (
                <tr key={feature.id} className="border-b last:border-0 hover:bg-muted/50">
                  <td className="py-2 px-3 font-medium">{feature.name}</td>
                  <td className="py-2 px-3">
                    <StatusBadge variant={planDefault ? 'active' : 'inactive'} label={planDefault ? 'ON' : 'OFF'} />
                  </td>
                  <td className="py-2 px-3">
                    <OverrideCell override={override} />
                  </td>
                  <td className="py-2 px-3">
                    <ChangesOnly>
                      <button
                        onClick={() =>
                          toggleOverride({ featureId: feature.id, featureCode: feature.code, existingOverrideId: override?.id, planDefault })
                        }
                        disabled={isBusy}
                        className="text-xs text-primary hover:underline disabled:opacity-50"
                      >
                        {overrideActionLabel(isBusy, Boolean(override))}
                      </button>
                    </ChangesOnly>
                  </td>
                </tr>
              );
            })}
          </tbody>
        </table>
      </div>
    </div>
  );
}

export type FeaturesLoad = 'loading' | 'failed' | 'ready';

/** Features that were not read would all look OFF, and one press would then force the opposite of the plan. */
function FeatureOverrides({ load, ...card }: FeatureOverridesCardProps & { load: FeaturesLoad }) {
  if (load === 'failed') return <LoadErrorBanner message="Could not load this gym's features, so they cannot be changed now." />;
  return load === 'ready' ? <FeatureOverridesCard {...card} /> : <CardSkeleton />;
}

interface GymSubscriptionTabProps {
  gymId: string;
  gym: Gym;
  summary: GymPlanSummary;
  features: FeatureRef[];
  featureMatrix: FeatureMatrixLookup;
  gymOverrides: GymOverrideRef[];
  featuresLoad: FeaturesLoad;
  onChangePlan: () => void;
}

export function GymSubscriptionTab({ gymId, gym, summary, featuresLoad, onChangePlan, ...matrix }: GymSubscriptionTabProps) {
  return (
    <div className="space-y-6">
      <CurrentPlanCard gym={gym} summary={summary} onChangePlan={onChangePlan} />
      <FeatureOverrides load={featuresLoad} gymId={gymId} plan={summary.plan} {...matrix} />
    </div>
  );
}
