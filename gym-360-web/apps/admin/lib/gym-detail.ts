import { extractApiErrors, type Gym, type SubscriptionPlan } from '@gym360/ui';

export const GYM_DETAIL_TABS = ['Overview', 'Members', 'Trainers', 'Staff', 'Revenue', 'Subscription & Features', 'Settings'] as const;

export type GymDetailTab = (typeof GYM_DETAIL_TABS)[number];

/** Which gym-detail modal is currently open (at most one at a time). */
export type GymDetailModal = 'suspend' | 'reactivate' | 'delete' | 'edit' | 'changePlan' | 'staff';

/** Matrix lookup: planId -> featureId -> isEnabled (backend keys on ids, not codes). */
export type FeatureMatrixLookup = Record<string, Record<string, boolean>>;

export { buildFeatureMatrix } from './plans';

/** Plan-level default for a feature; OFF when the gym has no plan. */
export function planDefaultFor(matrix: FeatureMatrixLookup, plan: SubscriptionPlan | undefined, featureId: string): boolean {
  if (!plan) return false;
  return matrix[plan.id]?.[featureId] ?? false;
}

export interface GymPlanSummary {
  planNameLower: string;
  planLabel: string;
  ownerName: string;
  plan: SubscriptionPlan | undefined;
}

/** The plan of a gym from its subscription. A gym without one is "No Plan"; one we could not read is not called that. */
export function planNameOf({ data, error, isError }: { data?: { data: { planName: string } }; error?: unknown; isError: boolean }): string {
  if (data) return data.data.planName;
  const hasNone = isError && extractApiErrors(error)[0].code === 'Billing.SubscriptionNotFound';
  return hasNone ? 'No Plan' : 'Unknown';
}

export function summarizeGymPlan(gym: Pick<Gym, 'ownerName'>, planName: string, plans: SubscriptionPlan[]): GymPlanSummary {
  const plan = plans.find((p) => p.name === planName);
  return {
    planNameLower: plan ? planName.toLowerCase() : 'inactive',
    planLabel: planName,
    ownerName: gym.ownerName || '—',
    plan,
  };
}

export function errorMessage(err: unknown, fallback: string): string {
  return err instanceof Error ? err.message : fallback;
}

/** Case/whitespace-insensitive gym-name confirmation used by the delete flow. */
export function confirmsGymName(typed: string, gymName: string | undefined): boolean {
  return typed.trim().toLowerCase() === (gymName ?? '').trim().toLowerCase();
}

/** Usage bar width (0–100) for `used` out of `limit`. */
export function usagePercent(used: number, limit: number): number {
  return Math.min((used / Math.max(limit, 1)) * 100, 100);
}

export function pluralSuffix(count: number): string {
  return count === 1 ? '' : 's';
}
