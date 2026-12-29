import { useState } from 'react';
import { useQuery, useMutation, useQueryClient } from '@tanstack/react-query';
import { useSession } from 'next-auth/react';
import apiClient from '@/lib/api-client';
import type { PaymentListItem } from '@gym360/ui';
import { listData, postData, putData, useGymId, useGymMutation } from './query-helpers';
import { assignPackageBody, type PackageSale } from '@/lib/assign-package';
import { paymentNumbers } from '@/lib/send-once';
import type { PackagePrice } from '@/lib/package-money';
import { correctionsOf, type PackageCorrections } from '@/lib/package-corrections';

export interface MembershipPlan {
  id: string; name: string; durationDays: number;
  price: number; isActive: boolean;
}

export interface SessionPackageTemplate {
  id: string; name: string; sessionCount: number; pricePerSession: number;
  totalPrice: number; validityDays: number | null; isActive: boolean;
}

export interface ActivePackage extends PackagePrice, PackageCorrections {
  id: string; trainerName: string; memberId: string; memberName: string; templateName: string;
  /** They were removed from the gym; what they owe is still to come. */
  memberLeft: boolean;
  remaining: number; total: number; expiresAt: string; status: string;
}

/** A list of the picked gym; the key holds the gym, so another gym never shows it. */
function useGymList<T>(key: string, url: string, params: object, enabled = true) {
  const gymId = useGymId();
  return useQuery<T[]>({ queryKey: [key, gymId], enabled, queryFn: async () => listData<T>(await apiClient.get(url, { params })) });
}

const FIRST_50 = { page: 1, pageSize: 50 };

export const useMembershipPlans = () => useGymList<MembershipPlan>('billing-plans', '/billing/plans', FIRST_50);

export const useSessionPackageTemplates = (enabled = true) =>
  useGymList<SessionPackageTemplate>('package-templates', '/billing/package-templates', { ...FIRST_50, includeInactive: true }, enabled);

interface RawPackage extends PackagePrice, PackageCorrections {
  id: string; trainerName?: string | null; memberId?: string; memberName?: string | null; memberLeft?: boolean; name: string;
  remainingSessions: number; totalSessions: number; expiresAt: string | null; status?: string;
}

const toActivePackage = (p: RawPackage): ActivePackage => ({
  id: p.id,
  trainerName: p.trainerName ?? '',
  memberId: p.memberId ?? '',
  memberName: p.memberName ?? '—',
  memberLeft: p.memberLeft ?? false,
  templateName: p.name,
  remaining: p.remainingSessions,
  total: p.totalSessions,
  expiresAt: p.expiresAt ?? '',
  totalPrice: p.totalPrice,
  paidAmount: p.paidAmount,
  moneyState: p.moneyState,
  amountDue: p.amountDue,
  status: p.status ?? 'Active',
  ...correctionsOf(p),
});

function useGymPackages(which: string, params: object, enabled = true) {
  const gymId = useGymId();
  return useQuery<ActivePackage[]>({
    // Under 'packages' like a member's own list: a sale or a reversed session refreshes both.
    queryKey: ['packages', gymId, which],
    enabled,
    queryFn: async () => listData<RawPackage>(await apiClient.get('/billing/packages', { params })).map(toActivePackage),
  });
}

export const useActivePackages = (enabled = true) => useGymPackages('active', { status: 'Active' }, enabled);

/** Packages with money still to come, also when the sessions are all used or the member was removed. */
export const useOwedPackages = (enabled: boolean) => useGymPackages('owed', { owes: true, withLeft: true }, enabled);

/** Packages whose rest the desk cancelled: what was put right can be found again. */
export const useCancelledPackages = (enabled: boolean) => useGymPackages('cancelled', { status: 'Cancelled' }, enabled);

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

export function useRefreshMoney() {
  const qc = useQueryClient();
  return () => {
    qc.invalidateQueries({ queryKey: ['payments'] });
    qc.invalidateQueries({ queryKey: ['revenue'] });
    // A package shows what was paid of it.
    qc.invalidateQueries({ queryKey: ['packages'] });
  };
}

export function useCreatePayment() {
  const { data: session } = useSession();
  const gymId = session?.user?.gymId;
  const userId = session?.user?.id;
  const refreshMoney = useRefreshMoney();
  const [numbers] = useState(() => paymentNumbers());
  return useMutation({
    mutationFn: async (data: {
      memberId: string; amount: number; method: string; type: string; description?: string;
      /** The package the money is for, when type is SessionPackage. */
      packageId?: string;
    }) => {
      const res = await apiClient.post('/billing/payments', {
        paymentId: numbers.numberFor(data),
        gymId,
        memberId: data.memberId,
        amount: data.amount,
        paymentMethod: data.method,
        purpose: data.type,
        referenceId: data.packageId,
        recordedBy: userId,
      });
      return res.data;
    },
    onSuccess: () => {
      numbers.recorded();
      refreshMoney();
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
    (data: { name: string; sessionCount: number; pricePerSession: number; totalPrice?: number; validityDays?: number | null }, { gymId }) =>
      postData('/billing/package-templates', {
        gymId,
        name: data.name,
        sessionCount: data.sessionCount,
        pricePerSession: data.pricePerSession,
        ...(data.totalPrice ? { totalPrice: data.totalPrice } : {}),
        validityDays: data.validityDays ?? null,
      }),
    () => ['package-templates'],
  );
}

export function useVoidPayment() {
  const refreshMoney = useRefreshMoney();
  return useMutation({
    mutationFn: async ({ id, reason }: { id: string; reason: string }) => {
      const res = await apiClient.post(`/billing/payments/${id}/void`, { reason });
      return res.data;
    },
    onSuccess: refreshMoney,
  });
}

/** Only a package nobody bought: the server refuses (409) one that was sold. */
export function useDeletePackageTemplate() {
  return useGymMutation(
    (id: string) => apiClient.delete(`/billing/package-templates/${id}`),
    () => ['package-templates'],
  );
}

export function useUpdatePackageTemplate() {
  return useGymMutation(
    ({ id, ...data }: { id: string; name?: string; sessionCount?: number; pricePerSession?: number; totalPrice?: number; validityDays?: number | null; clearValidity?: boolean; isActive?: boolean }) =>
      putData(`/billing/package-templates/${id}`, data),
    () => ['package-templates'],
  );
}

/** A sale changes the packages of the gym and of the member, and, when it was paid, the money. */
export function useAssignPackage() {
  const gymId = useGymId();
  const refreshMoney = useRefreshMoney();
  return useMutation({
    mutationFn: (sale: PackageSale) => postData('/billing/packages/assign', assignPackageBody(gymId, sale)),
    onSuccess: refreshMoney,
  });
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
