import { useMutation, useQuery } from '@tanstack/react-query';
import {
  useInvalidateQueries,
  ADMIN,
  GYMS,
  apiGet,
  apiPost,
  apiDelete,
} from '@gym360/ui';
import type {
  GymListItem,
  PendingGym,
  Gym,
  MemberListItem,
  TrainerListItem,
  ApiResponse,
} from '@gym360/ui';

type Raw = Record<string, any>;
type PagedItems = { items: Raw[] };

/** The rows of an answer, whether the server sends a bare list or a page of one. */
function rowsOf(raw: unknown): Raw[] {
  if (Array.isArray(raw)) return raw;
  return (raw as PagedItems | undefined)?.items ?? [];
}

const lower = (value: unknown): string => String(value ?? '').toLowerCase();

// The API's words for a gym's state → the ones the badges, filters and alerts use.
const GYM_STATUS: Record<string, string> = { pendingapproval: 'pending', graceperiod: 'grace_period' };
const PAYMENT_STATUS: Record<string, string> = { graceperiod: 'warning' };

const mapped = (names: Record<string, string>, value: unknown) => names[lower(value)] ?? lower(value);

/** What the list and the page of a gym show the same way. */
function toGym(raw: Raw) {
  return {
    ...raw,
    status: mapped(GYM_STATUS, raw.status),
    paymentStatus: mapped(PAYMENT_STATUS, raw.paymentStatus),
    ownerName: raw.ownerName ?? '',
    activeMemberCount: raw.memberCount ?? 0,
    activeTrainerCount: raw.trainerCount ?? 0,
  };
}

/** A gym's plan and what it pays the platform each month. A gym with no plan is not in the server's list. */
interface GymPlan {
  gymId: string;
  planName: string;
  monthlyPriceEgp: number;
}

function toListItem(raw: Raw, plan: GymPlan | undefined): GymListItem {
  return { ...toGym(raw), city: raw.address?.city ?? '', planName: plan?.planName ?? '', monthlyRevenue: plan?.monthlyPriceEgp ?? 0 } as unknown as GymListItem;
}

// Without a page size the API sends the first 20 gyms only; 100 is its largest page.
const ALL_GYMS = { page: 1, pageSize: 100 };

/**
 * Every gym with its plan and its monthly price, which the server keeps apart. When the plans can't be
 * read the whole list fails: "no plan, EGP 0" for every gym would look like the truth.
 */
export function useGyms() {
  return useQuery<ApiResponse<GymListItem[]>, Error>({
    queryKey: ['gyms', 'all'],
    queryFn: async () => {
      const [gyms, plans] = await Promise.all([apiGet<PagedItems>(GYMS.LIST, ALL_GYMS), apiGet<GymPlan[]>(ADMIN.GYM_PLANS)]);
      const planOf = new Map((plans.data ?? []).map((plan) => [plan.gymId, plan]));
      return { ...gyms, data: rowsOf(gyms.data).map((raw) => toListItem(raw, planOf.get(raw.id))) };
    },
  });
}

export function useGym(id: string) {
  return useQuery<ApiResponse<Gym>, Error>({
    queryKey: ['gyms', id],
    enabled: !!id,
    queryFn: async () => {
      const res = await apiGet<Raw>(GYMS.DETAIL(id));
      return { ...res, data: toGym(res.data) as unknown as Gym };
    },
  });
}

function toPendingGym(raw: Raw): PendingGym {
  return {
    id: raw.id,
    name: raw.name,
    ownerName: raw.ownerName ?? '',
    ownerEmail: raw.contact?.email ?? '',
    ownerPhone: raw.contact?.phone ?? '',
    city: raw.address?.city ?? '',
    district: raw.address?.state ?? '',
    submittedAt: raw.createdAt,
  };
}

export function usePendingGyms() {
  return useQuery<ApiResponse<PendingGym[]>, Error>({
    queryKey: ['gyms', 'pending'],
    queryFn: async () => {
      const res = await apiGet<Raw[]>(GYMS.PENDING);
      return { ...res, data: rowsOf(res.data).map(toPendingGym) };
    },
  });
}

// Shared shape for gym lifecycle mutations: call the endpoint, then refresh
// the given query keys.
function useGymMutation<TVars>(
  mutationFn: (vars: TVars) => Promise<ApiResponse<void>>,
  invalidateKeys: string[][],
) {
  const { invalidate } = useInvalidateQueries();
  return useMutation<ApiResponse<void>, Error, TVars>({
    mutationFn,
    onSuccess: () => {
      invalidateKeys.forEach((key) => invalidate(key));
    },
  });
}

const GYMS_KEYS = [['gyms']];
const PENDING_AND_GYMS_KEYS = [['gyms', 'pending'], ['gyms']];

export function useSuspendGym() {
  return useGymMutation<{ gymId: string; reason: string }>(
    ({ gymId, reason }) => apiPost(GYMS.SUSPEND(gymId), { reason }),
    GYMS_KEYS,
  );
}

export function useDeleteGym() {
  return useGymMutation<{ gymId: string }>(({ gymId }) => apiDelete(GYMS.DELETE(gymId)), GYMS_KEYS);
}

export function useReactivateGym() {
  return useGymMutation<{ gymId: string }>(({ gymId }) => apiPost(GYMS.REACTIVATE(gymId)), GYMS_KEYS);
}

export function useApproveGym() {
  return useGymMutation<{ gymId: string }>(
    ({ gymId }) => apiPost(GYMS.APPROVE(gymId)),
    PENDING_AND_GYMS_KEYS,
  );
}

export function useRejectGym() {
  return useGymMutation<{ gymId: string; reason: string }>(
    ({ gymId, reason }) => apiPost(GYMS.REJECT(gymId), { reason }),
    PENDING_AND_GYMS_KEYS,
  );
}

// People come with split names and the API's own field names.
function toPerson(raw: Raw) {
  return { ...raw, name: [raw.firstName, raw.lastName].filter(Boolean).join(' ') || '—' };
}

export type GymMemberRow = MemberListItem & { memberNumber: string | null };

function toMember(raw: Raw): GymMemberRow {
  return { ...toPerson(raw), id: raw.memberId, status: raw.isFrozen ? 'frozen' : lower(raw.status), joinDate: raw.joinedAt } as unknown as GymMemberRow;
}

function toTrainer(raw: Raw): TrainerListItem {
  return { ...toPerson(raw), id: raw.trainerId, status: mapped({ approved: 'active' }, raw.status) } as unknown as TrainerListItem;
}

/** People shown on a gym's page: the first of them, the page says how many there are in all. */
export const ROSTER_PAGE = 100;

function useGymRoster<T>(gymId: string, resource: 'members' | 'trainers', toRow: (raw: Raw) => T) {
  return useQuery<ApiResponse<T[]>, Error>({
    queryKey: ['gyms', gymId, resource],
    enabled: !!gymId,
    queryFn: async () => {
      const res = await apiGet<PagedItems | Raw[]>(resource === 'members' ? GYMS.MEMBERS(gymId) : GYMS.TRAINERS(gymId), { page: 1, pageSize: ROSTER_PAGE });
      return { ...res, data: rowsOf(res.data).map(toRow) };
    },
  });
}

export function useGymMembers(gymId: string) {
  return useGymRoster(gymId, 'members', toMember);
}

export function useGymTrainers(gymId: string) {
  return useGymRoster(gymId, 'trainers', toTrainer);
}

export interface CreateGymStaffPayload {
  email: string;
  firstName: string;
  lastName: string;
  phone?: string;
  staffSubRole: 'Owner' | 'Manager' | 'Receptionist';
}

export interface CreateGymStaffResponse {
  userId: string;
  /** For whoever adds them to pass on. Null when they had a staff account already and keep their password. */
  initialPassword: string | null;
}

export function useCreateGymStaff(gymId: string) {
  const { invalidate } = useInvalidateQueries();
  return useMutation<ApiResponse<CreateGymStaffResponse>, Error, CreateGymStaffPayload>({
    mutationFn: async (payload) => {
      const res = await apiPost<CreateGymStaffResponse>(GYMS.ADMIN_CREATE_STAFF(gymId), {
        ...payload,
        phone: payload.phone?.trim() ? payload.phone.trim() : undefined,
      });
      return res;
    },
    onSuccess: () => {
      invalidate(['gyms']);
      invalidate(['gyms', gymId, 'staff']);
      invalidate(['admin-users']);
    },
  });
}

export interface GymStaffRow {
  id: string;
  name: string;
  role: string;
  email: string | null;
  phoneNumber: string | null;
}

export function useGymStaff(gymId: string) {
  return useQuery<ApiResponse<GymStaffRow[]>, Error>({
    queryKey: ['gyms', gymId, 'staff'],
    queryFn: async () => {
      const res = await apiGet<Raw[]>(GYMS.STAFF(gymId));
      return { ...res, data: rowsOf(res.data).map((raw) => toPerson(raw) as unknown as GymStaffRow) };
    },
  });
}

export function useBulkSuspendGyms() {
  const { invalidate } = useInvalidateQueries();
  return useMutation<{ successCount: number; failCount: number }, Error, { gymIds: string[]; reason: string }>({
    mutationFn: async ({ gymIds, reason }) => {
      let successCount = 0;
      let failCount = 0;
      for (const gymId of gymIds) {
        try {
          await apiPost(GYMS.SUSPEND(gymId), { reason });
          successCount++;
        } catch {
          failCount++;
        }
      }
      return { successCount, failCount };
    },
    onSuccess: () => {
      invalidate(['gyms']);
    },
  });
}
