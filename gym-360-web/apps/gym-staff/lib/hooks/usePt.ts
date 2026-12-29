import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query';
import { useSession } from 'next-auth/react';
import apiClient from '@/lib/api-client';
import { useRefresh } from './refresh-soon';

/** A trainee who finished a free trial and has not bought a package (pt.trial_end_alerts). */
export interface NotConvertedTrial {
  packageId: string;
  memberId: string;
  memberName: string;
  memberPhone?: string | null;
  trainerName: string;
  finishedAt: string;
  daysSinceFinished: number;
  conversionWindowClosed: boolean;
}

/** A member whose paid package is used up, with no new one (pt.packages). */
export interface FinishedPackage {
  packageId: string;
  memberId: string;
  memberName: string;
  memberPhone?: string | null;
  trainerId: string;
  trainerName: string;
  totalSessions: number;
  finishedAt: string;
  daysSinceFinished: number;
}

export interface PtCoachRow {
  trainerId?: string;
  trainerName?: string;
  trialsFinished: number;
  trialsConverted: number;
  conversionRate: number;
  renewals: number;
  newPaidPackages: number;
  sessionsLogged: number;
}

export interface PtTotals extends PtCoachRow {
  activeTrials?: number;
  notConvertedTrials?: number;
  /** Money taken for packages in the period, and money given back on them. An older server says neither. */
  moneyReceived?: number | null;
  moneyGivenBack?: number | null;
}

export interface PtDashboard {
  totals: PtTotals;
  coaches: PtCoachRow[];
}

/** A session the trainee disputed, waiting for the desk (pt.dual_session_logging). */
export interface ReviewSession {
  id: string;
  memberId: string;
  trainerId: string;
  scheduledAt: string;
  memberConfirmation: string;
  /** What the member wrote when they said it did not happen. */
  disputeReason?: string | null;
}

/** A trainee who tapped "I'm interested" (pt.package_interest). */
export interface PackageInterestLead {
  id: string;
  memberId: string;
  memberName: string;
  memberPhone?: string | null;
  trainerId: string;
  trainerName: string;
  source: 'TrialRecap' | 'TrialFollowUp' | 'Renewal' | string;
  recommendedSessions?: number | null;
  /** The package the member picked in the app (trial-complete screen), if any. */
  requestedSessions?: number | null;
  requestedPackageName?: string | null;
  requestedTemplateId?: string | null;
  state: 'pending' | 'converted' | 'dismissed' | string;
  createdAt: string;
}

const KEYS = {
  interests: 'pt-interests',
  notConverted: 'pt-not-converted',
  finished: 'finished',
  review: 'pt-review',
  dashboard: 'pt-dashboard',
} as const;

function useGymId() {
  const { data: session } = useSession();
  return session?.user?.gymId ?? '';
}

export function useNotConvertedTrials(enabled = true) {
  const gymId = useGymId();
  return useQuery<NotConvertedTrial[]>({
    queryKey: [KEYS.notConverted, gymId],
    queryFn: async () => (await apiClient.get('/billing/trials/not-converted')).data?.data ?? [],
    enabled: enabled && !!gymId,
  });
}

export function useFinishedPackages(enabled = true) {
  const gymId = useGymId();
  return useQuery<FinishedPackage[]>({
    // Under 'packages': a sale takes them off this list too.
    queryKey: ['packages', gymId, KEYS.finished],
    queryFn: async () => (await apiClient.get('/billing/packages/finished')).data?.data ?? [],
    enabled: enabled && !!gymId,
  });
}

/** Pending leads, oldest first: the desk should call them now. */
export function usePendingInterests(enabled = true) {
  const gymId = useGymId();
  return useQuery<PackageInterestLead[]>({
    queryKey: [KEYS.interests, gymId],
    queryFn: async () => (await apiClient.get('/billing/package-interest', { params: { state: 'pending' } })).data?.data ?? [],
    enabled: enabled && !!gymId,
  });
}

export function useDismissInterest() {
  const qc = useQueryClient();
  return useMutation({
    mutationFn: async (id: string) => {
      await apiClient.post(`/billing/package-interest/${id}/dismiss`);
    },
    onSuccess: () => {
      void qc.invalidateQueries({ queryKey: [KEYS.interests] });
    },
  });
}

export function useSessionsForReview(enabled = true) {
  const gymId = useGymId();
  return useQuery<ReviewSession[]>({
    queryKey: [KEYS.review, gymId],
    queryFn: async () => (await apiClient.get('/scheduling/sessions/review')).data?.data ?? [],
    enabled: enabled && !!gymId,
  });
}

/** The desk's two answers: give the session back, or keep it because it did happen. */
export const useReverseSession = () => useSettleDispute((id) => apiClient.post(`/scheduling/sessions/${id}/reverse`));
export const useKeepSession = () => useSettleDispute((id) => apiClient.post(`/scheduling/sessions/${id}/dispute/reject`));

function useSettleDispute(send: (sessionId: string) => Promise<unknown>) {
  const refresh = useRefresh();
  return useMutation({
    mutationFn: async (sessionId: string) => {
      await send(sessionId);
    },
    onSuccess: () => refresh.soon(['packages']),
    // Also after a refusal: somebody else may have answered it.
    onSettled: () => refresh.now([KEYS.review, 'packages', 'member-sessions']),
  });
}

export function usePtDashboard(days: number, enabled = true) {
  const gymId = useGymId();
  return useQuery<PtDashboard>({
    queryKey: [KEYS.dashboard, gymId, days],
    queryFn: async () => {
      const to = new Date();
      const from = new Date(to.getTime() - days * 24 * 60 * 60 * 1000);
      const res = await apiClient.get('/billing/pt-dashboard', {
        params: { from: from.toISOString(), to: to.toISOString() },
      });
      return res.data?.data ?? { totals: emptyRow(), coaches: [] };
    },
    enabled: enabled && !!gymId,
  });
}

export function emptyRow(): PtCoachRow {
  return { trialsFinished: 0, trialsConverted: 0, conversionRate: 0, renewals: 0, newPaidPackages: 0, sessionsLogged: 0 };
}
