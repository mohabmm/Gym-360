import { useQuery, useMutation, useQueryClient } from '@tanstack/react-query';
import { useSession } from 'next-auth/react';
import apiClient from '@/lib/api-client';
import type { PaymentListItem } from '@gym360/ui';
import { listData, postData, putData, useGymId, useGymMutation } from './query-helpers';
import { assignPackageBody, type PackageSale } from '@/lib/assign-package';

export interface MembershipPlan {
  id: string; name: string; description: string; durationDays: number;
  price: number; isActive: boolean; memberCount?: number;
}

export interface SessionPackageTemplate {
  id: string; name: string; sessionCount: number; pricePerSession: number;
  totalPrice: number; validityDays: number | null; isActive: boolean;
}

export interface ActivePackage {
  id: string; memberName: string; templateName: string;
  remaining: number; total: number; expiresAt: string;
}

export function useMembershipPlans() {
  const gymId = useGymId();
  return useQuery<MembershipPlan[]>({
    queryKey: ['billing-plans', gymId],
    queryFn: async () => {
      const res = await apiClient.get('/billing/plans', { params: { page: 1, pageSize: 50 } });
      return res.data.data?.items ?? res.data.data ?? [];
    },
  });
}

export function useSessionPackageTemplates() {
  const gymId = useGymId();
  return useQuery<SessionPackageTemplate[]>({
    queryKey: ['package-templates', gymId],
    queryFn: async () => {
      const res = await apiClient.get('/billing/package-templates', { params: { page: 1, pageSize: 50, includeInactive: true } });
      return res.data.data?.items ?? res.data.data ?? [];
    },
  });
}

interface RawPackage {
  id: string; memberName?: string | null; name: string;
  remainingSessions: number; totalSessions: number; expiresAt: string | null;
}

export function useActivePackages() {
  const gymId = useGymId();
  return useQuery<ActivePackage[]>({
    queryKey: ['active-packages', gymId],
    queryFn: async () => {
      const res = await apiClient.get('/billing/packages', { params: { status: 'Active' } });
      return listData<RawPackage>(res).map((p) => ({
        id: p.id,
        memberName: p.memberName ?? '—',
        templateName: p.name,
        remaining: p.remainingSessions,
        total: p.totalSessions,
        expiresAt: p.expiresAt ?? '',
      }));
    },
  });
}

// BE returns enum names in PascalCase (e.g. "Completed", "SessionPackage", "BankTransfer")
// and uses purpose/paymentMethod field names. The UI compares lowercase tokens and renders
// snake_case as spaced words, so normalize the shape here.
const toToken = (v: unknown): string =>
  String(v ?? '')
    .replace(/([a-z0-9])([A-Z])/g, '$1_$2')
    .toLowerCase();

export type RawPayment = {
  id: string;
  memberId: string;
  memberName?: string | null;
  amount: number;
  status?: string;
  paymentMethod?: string;
  method?: string;
  purpose?: string;
  type?: string;
  paidAt?: string | null;
  createdAt: string;
};

export function toPaymentListItem(p: RawPayment): PaymentListItem {
  return {
    id: p.id,
    memberName: p.memberName ?? '—',
    amount: p.amount,
    status: toToken(p.status) as PaymentListItem['status'],
    method: toToken(p.paymentMethod ?? p.method) as PaymentListItem['method'],
    type: toToken(p.purpose ?? p.type) as PaymentListItem['type'],
    createdAt: p.paidAt ?? p.createdAt,
  };
}

/** One member's own payments (the gym-wide list below must never stand in for them). */
export function useMemberPayments(memberId: string, enabled = true) {
  const gymId = useGymId();
  return useQuery<PaymentListItem[]>({
    queryKey: ['payments', gymId, 'member', memberId],
    enabled: enabled && !!memberId,
    queryFn: async () => listData<RawPayment>(await apiClient.get(`/billing/members/${memberId}/payments`)).map(toPaymentListItem),
  });
}

export function usePayments(pageSize = 50, enabled = true) {
  const gymId = useGymId();
  return useQuery<PaymentListItem[]>({
    queryKey: ['payments', gymId, pageSize],
    enabled,
    queryFn: async () => {
      const res = await apiClient.get('/billing/payments', { params: { page: 1, pageSize } });
      return listData<RawPayment>(res).map(toPaymentListItem);
    },
  });
}

export function useCreatePayment() {
  const { data: session } = useSession();
  const gymId = session?.user?.gymId;
  const userId = session?.user?.id;
  const qc = useQueryClient();
  return useMutation({
    mutationFn: async (data: {
      memberId: string; amount: number; method: string; type: string; description?: string;
    }) => {
      const res = await apiClient.post('/billing/payments', {
        gymId,
        memberId: data.memberId,
        amount: data.amount,
        paymentMethod: data.method,
        purpose: data.type,
        recordedBy: userId,
      });
      return res.data;
    },
    onSuccess: () => {
      qc.invalidateQueries({ queryKey: ['payments'] });
      qc.invalidateQueries({ queryKey: ['revenue'] });
    },
  });
}

export function useCreateMembershipPlan() {
  return useGymMutation(
    (data: { name: string; durationDays: number; price: number; features?: string[] }, { gymId }) =>
      postData('/billing/plans', {
        gymId,
        name: data.name,
        durationDays: data.durationDays,
        price: data.price,
        features: data.features ?? [],
      }),
    () => ['billing-plans'],
  );
}

export function useUpdateMembershipPlan() {
  return useGymMutation(
    ({ id, ...data }: { id: string; name?: string; durationDays?: number; price?: number; isActive?: boolean }) =>
      putData(`/billing/plans/${id}`, data),
    () => ['billing-plans'],
  );
}

export function useCreatePackageTemplate() {
  return useGymMutation(
    (data: { name: string; sessionCount: number; pricePerSession: number; validityDays?: number | null }, { gymId }) =>
      postData('/billing/package-templates', {
        gymId,
        name: data.name,
        sessionCount: data.sessionCount,
        pricePerSession: data.pricePerSession,
        validityDays: data.validityDays ?? null,
      }),
    () => ['package-templates'],
  );
}

export function useVoidPayment() {
  const qc = useQueryClient();
  return useMutation({
    mutationFn: async ({ id, reason }: { id: string; reason: string }) => {
      const res = await apiClient.post(`/billing/payments/${id}/void`, { reason });
      return res.data;
    },
    onSuccess: () => {
      qc.invalidateQueries({ queryKey: ['payments'] });
      qc.invalidateQueries({ queryKey: ['revenue'] });
    },
  });
}

export function useUpdatePackageTemplate() {
  return useGymMutation(
    ({ id, ...data }: { id: string; name?: string; sessionCount?: number; pricePerSession?: number; validityDays?: number | null; isActive?: boolean }) =>
      putData(`/billing/package-templates/${id}`, data),
    () => ['package-templates'],
  );
}

export function useAssignPackage() {
  return useGymMutation(
    (sale: PackageSale, { gymId }) => postData('/billing/packages/assign', assignPackageBody(gymId, sale)),
    () => ['active-packages'],
  );
}

export interface MySubscription {
  id: string;
  gymId: string;
  planId: string;
  planCode: string;
  planName: string;
  startedAt: string;
  expiresAt: string;
  isActive: boolean;
  isTrial: boolean;
  trialExpiresAt: string | null;
  paymentStatus: string;
  lastPaymentAt: string | null;
  nextPaymentDue: string | null;
  overdueSince: string | null;
  gracePeriodEndsAt: string | null;
}

export function useMySubscription() {
  const gymId = useGymId();
  return useQuery<MySubscription | null>({
    queryKey: ['my-subscription', gymId],
    queryFn: async () => {
      const res = await apiClient.get('/billing/my-subscription');
      return res.data.data ?? null;
    },
  });
}

export interface PlanFeatureSet {
  planCode: string;
  enabledFeatures: string[];
  memberLimit: number;
  trainerLimit: number;
  staffLimit: number;
}

/** The API lists every feature with an on/off mark; the page needs the codes that are on. */
type RawPlanFeatures = Omit<PlanFeatureSet, 'enabledFeatures'> & { features?: { featureCode: string; isEnabled: boolean }[] };

export function useMyPlanFeatures() {
  const gymId = useGymId();
  return useQuery<PlanFeatureSet | null>({
    queryKey: ['my-plan-features', gymId],
    queryFn: async () => {
      const raw: RawPlanFeatures | null = (await apiClient.get('/billing/plan-features')).data.data ?? null;
      if (!raw) return null;
      const { features = [], ...limits } = raw;
      return { ...limits, enabledFeatures: features.filter((f) => f.isEnabled).map((f) => f.featureCode) };
    },
  });
}
