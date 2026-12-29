import { pageLocale } from '@gym360/ui/lib/locale';
import { siteText } from '@/lib/site-text';
import { useQuery, useMutation, useQueryClient, type QueryClient } from '@tanstack/react-query';
import apiClient from '@/lib/api-client';
import type { MemberListItem } from '@gym360/ui';
import { listData, useGymId, useGymScope, type GymScope } from './query-helpers';
import type { PackagePrice } from '@/lib/package-money';
import { correctionsOf, type PackageCorrections } from '@/lib/package-corrections';
import type { LinkedPerson } from '@/lib/login-details';
import { typedName } from '@/lib/person-name';

const STATUSES: MemberListItem['status'][] = ['active', 'inactive', 'frozen', 'deleted'];

/** What the desk goes by. A frozen member who deleted the account is gone, not frozen; a word nobody knows lets nobody in. */
function statusOf({ status, isFrozen }: { status?: string | null; isFrozen?: boolean }): MemberListItem['status'] {
  const said = String(status).toLowerCase();
  if (isFrozen && said !== 'deleted') return 'frozen';
  return STATUSES.find((known) => known === said) ?? 'inactive';
}

// eslint-disable-next-line @typescript-eslint/no-explicit-any
function normaliseMember(m: any): MemberListItem {
  return {
    id: m.memberId ?? m.id ?? '',
    name: m.name ?? ([m.firstName, m.lastName].filter(Boolean).join(' ') || ''),
    firstName: m.firstName ?? undefined,
    lastName: m.lastName ?? undefined,
    nameAr: m.nameAr ?? '',
    email: m.email ?? '',
    phone: m.phoneNumber ?? m.phone ?? '',
    status: statusOf(m),
    membershipType: m.membershipType ?? undefined,
    joinDate: m.joinedAt ?? m.joinDate ?? '',
    expiryDate: m.expiryDate ?? '',
    section: m.section ?? '',
    nationalId: m.nationalId ?? undefined,
    avatarUrl: m.profilePhotoUrl ?? undefined,
  };
}

// Refresh the member list and the member's own detail query.
function invalidateMember(qc: QueryClient, gymId: string | undefined, memberId: string) {
  qc.invalidateQueries({ queryKey: ['members', gymId] });
  qc.invalidateQueries({ queryKey: ['members', gymId, memberId] });
}

const ROSTER_PAGE = 200; // the most the server gives at once

/**
 * Every member of the gym, for the pickers (payment, package, check-in) and the dashboard's count.
 * All pages are read: stopping at the first hid everybody after the 200th member from the desk.
 */
async function readRoster(gymId: string | undefined): Promise<MemberListItem[]> {
  const readPage = (page: number) => apiClient.get(`/gyms/${gymId}/members`, { params: { page, pageSize: ROSTER_PAGE } });
  const first = await readPage(1);
  const morePages = (first.data.data?.totalPages ?? 1) - 1;
  const rest = await Promise.all(Array.from({ length: Math.max(morePages, 0) }, (_, i) => readPage(i + 2)));
  // By id: a member added while we read pushes the others along, so one can come twice.
  const members = [first, ...rest].flatMap((res) => listData(res)).map(normaliseMember);
  return [...new Map(members.map((m) => [m.id, m])).values()];
}

export function useMembers(enabled = true) {
  const gymId = useGymId();
  return useQuery<MemberListItem[]>({
    queryKey: ['members', gymId],
    enabled: enabled && !!gymId,
    queryFn: () => readRoster(gymId),
  });
}

/** Everybody of the gym, read now: for saving the whole list, which the page only shows 20 at a time. */
export function useWholeRoster() {
  const gymId = useGymId();
  return () => readRoster(gymId);
}

export interface MembersPage {
  items: MemberListItem[];
  page: number;
  pageSize: number;
  totalCount: number;
  totalPages: number;
}

export interface MembersQuery {
  page: number;
  pageSize: number;
  search?: string;
  status?: string;
  section?: string;
}

// 'all' (or empty) means "no filter" in the roster dropdowns.
function isActiveFilter(value?: string): value is string {
  return !!value && value !== 'all';
}

function rosterParams({ page, pageSize, search, status, section }: MembersQuery) {
  const params: Record<string, string | number> = { page, pageSize };
  if (search?.trim()) params.search = search.trim();
  if (isActiveFilter(status)) params.status = status;
  if (isActiveFilter(section)) params.section = section;
  return params;
}

// eslint-disable-next-line @typescript-eslint/no-explicit-any
function toMembersPage(data: any, { page, pageSize }: MembersQuery): MembersPage {
  const raw: unknown[] = data.items ?? (Array.isArray(data) ? data : []);
  return {
    // eslint-disable-next-line @typescript-eslint/no-explicit-any
    items: (raw as any[]).map(normaliseMember),
    page: data.page ?? page,
    pageSize: data.pageSize ?? pageSize,
    totalCount: data.totalCount ?? raw.length,
    totalPages: data.totalPages ?? 1,
  };
}

/**
 * Server-side paged + searched member list for the Members table. The BE filters
 * by name/email/phone/memberNumber (search) and status/section across the WHOLE roster.
 */
export function useMembersPaged(query: MembersQuery, enabled = true) {
  const gymId = useGymId();
  const { page, pageSize, search, status, section } = query;
  return useQuery<MembersPage>({
    queryKey: ['members', gymId, 'paged', { page, pageSize, search, status, section }],
    enabled: enabled && !!gymId,
    placeholderData: (prev) => prev, // keep the table populated while paging/searching
    queryFn: async () => {
      const res = await apiClient.get(`/gyms/${gymId}/members`, { params: rosterParams(query) });
      return toMembersPage(res.data.data ?? {}, query);
    },
  });
}

export function useMember(id: string) {
  const gymId = useGymId();
  return useQuery<MemberListItem | null>({
    queryKey: ['members', gymId, id],
    enabled: !!gymId && !!id,
    queryFn: async () => {
      const res = await apiClient.get(`/gyms/${gymId}/members/${id}`);
      const m = res.data.data;
      return m ? normaliseMember(m) : null;
    },
  });
}

// eslint-disable-next-line @typescript-eslint/no-explicit-any
function returnedUserId(body: any): unknown {
  return body?.data?.userId ?? body?.data?.id ?? body?.data ?? null;
}

/** The new member. Their first password is said once: show it, never keep it. */
export interface CreatedMember { userId: string; initialPassword: string | null; memberNumber: string | null }

export function useCreateMember() {
  const gymId = useGymId();
  const qc = useQueryClient();
  return useMutation({
    mutationFn: async (data: {
      firstName: string; lastName: string; email: string; phone: string; section?: string; nationalId?: string;
    }) => {
      // staff-create is the authoritative entry point for NEW members: it creates
      // the Trainee user, calls AddMemberCommand (gym.MemberIds + gym_members
      // directory row), and links the user to the gym. It now REJECTS a phone/email
      // that already belongs to an existing member (409) instead of silently
      // returning that other person's account — the caller handles 409 by offering
      // the "Add existing member" re-link flow (useLinkExistingMember).
      // Email is required: the member signs in with it.
      const userRes = await apiClient.post('/identity/users/staff-create', {
        ...typedName(data),
        phone: data.phone,
        email: data.email.trim(),
        section: data.section,
        ...(data.nationalId ? { nationalId: data.nationalId } : {}),
      });
      const userId = returnedUserId(userRes.data);
      if (!userId) {
        throw new Error(siteText(pageLocale()).noAccount);
      }
      const { initialPassword = null, memberNumber = null } = userRes.data.data;
      return { userId, initialPassword, memberNumber } as CreatedMember;
    },
    // Also after a failure: when only the answer was lost, the member was added.
    onSettled: () => qc.invalidateQueries({ queryKey: ['members', gymId] }),
  });
}

export interface ExistingMemberLookup {
  userId: string;
  firstName: string;
  lastName: string;
  email: string;
  phone: string;
  isAlreadyMemberOfThisGym: boolean;
}

/**
 * Resolves an existing trainee by phone, or by email when the phone is a new one, so the Add
 * Member dialog can confirm a returning member before re-linking. Called when staff-create
 * returns 409 (phone/email already registered). Backed by GET /identity/users/staff-lookup.
 */
export function useLookupMember() {
  return useMutation<ExistingMemberLookup, unknown, { phone: string; email: string }>({
    mutationFn: async (typed) => {
      const res = await apiClient.get('/identity/users/staff-lookup', { params: typed });
      return res.data.data as ExistingMemberLookup;
    },
  });
}

/**
 * Re-links an existing trainee (resolved by phone, or by email) to the staff's gym without
 * creating a duplicate. Backed by POST /identity/users/staff-link-existing.
 */
export function useLinkExistingMember() {
  const gymId = useGymId();
  const qc = useQueryClient();
  return useMutation({
    mutationFn: async (data: { phone: string; email: string; section?: string }): Promise<LinkedPerson> => {
      const res = await apiClient.post('/identity/users/staff-link-existing', {
        phone: data.phone,
        email: data.email,
        section: data.section,
      });
      return res.data?.data ?? {};
    },
    onSuccess: () => qc.invalidateQueries({ queryKey: ['members', gymId] }),
  });
}

export function useUpdateMember() {
  const gymId = useGymId();
  const qc = useQueryClient();
  return useMutation({
    mutationFn: async ({ id, ...typed }: {
      id: string; firstName: string; lastName: string; phone: string;
    }) => {
      const res = await apiClient.patch(`/gyms/${gymId}/members/${id}`, { ...typedName(typed), phone: typed.phone });
      return res.data;
    },
    onSuccess: (_, vars) => invalidateMember(qc, gymId, vars.id),
  });
}

export interface MemberPackage extends PackagePrice, PackageCorrections {
  id: string;
  trainerId: string;
  name: string;
  totalSessions: number;
  remainingSessions: number;
  pricePerSession: number;
  currency: string;
  status: string;
  expiresAt: string | null;
  createdAt: string;
  /** The coach is no longer in the gym: the sessions left move to the next coach the desk assigns. */
  coachLeft: boolean;
}

/**
 * Lists this member's session packages. Backed by GET /billing/packages?memberId=...
 * — used by the Sessions tab on the member detail screen so the assigned trainer,
 * session counts, and remaining sessions are visible after a quick-assign.
 */
export function useMemberPackages(memberId: string) {
  const gymId = useGymId();
  return useQuery<MemberPackage[]>({
    queryKey: ['packages', gymId, 'member', memberId],
    enabled: !!gymId && !!memberId,
    queryFn: async () => {
      const res = await apiClient.get('/billing/packages', { params: { memberId } });
      const raw: unknown[] = res.data.data?.items ?? res.data.data ?? [];
      // eslint-disable-next-line @typescript-eslint/no-explicit-any
      return (raw as any[]).map((p) => ({
        id: p.id,
        trainerId: p.trainerId,
        name: p.name,
        totalSessions: p.totalSessions ?? 0,
        remainingSessions: p.remainingSessions ?? 0,
        pricePerSession: p.pricePerSession ?? 0,
        totalPrice: p.totalPrice ?? 0,
        currency: p.currency ?? 'EGP',
        status: p.status ?? 'Active',
        expiresAt: p.expiresAt ?? null,
        createdAt: p.createdAt ?? '',
        paidAmount: p.paidAmount,
        moneyState: p.moneyState,
        amountDue: p.amountDue,
        ...correctionsOf(p),
        coachLeft: p.coachLeft ?? false,
      }));
    },
  });
}

// A quick-assign touches the member, their packages, and billing views.
function invalidateAfterQuickAssign(qc: QueryClient, gymId: string | undefined, memberId: string) {
  invalidateMember(qc, gymId, memberId);
  qc.invalidateQueries({ queryKey: ['packages'] });
  qc.invalidateQueries({ queryKey: ['packages', gymId, 'member', memberId] });
  qc.invalidateQueries({ queryKey: ['payments'] });
  qc.invalidateQueries({ queryKey: ['revenue'] });
}

/**
 * Sells this member any number of sessions with a trainer, or gives the free trial.
 * Backed by POST /billing/packages/quick-assign — creates an Active
 * SessionPackage that downstream apps (trainer roster, scheduling, billing)
 * read to surface the trainer-member relationship.
 */
export interface QuickAssignInput {
  memberId: string; trainerId: string; sessionCount: number; totalPrice?: number; paymentMethod?: string;
  /** A part of the price, received at the moment of the sale. */
  paidAmount?: number;
  /** The desk said the money is still to come. */
  notPaidYet?: boolean;
  /** pt.trial_sessions: a free 1–20 session trial (one per trainee). */
  isTrial?: boolean;
}

function requireGymAndUser({ gymId, userId }: GymScope) {
  if (!gymId) throw new Error(siteText(pageLocale()).noGym);
  if (!userId) throw new Error('No active session.');
  return { gymId, userId };
}

export function useQuickAssignTrainer() {
  const scope = useGymScope();
  const qc = useQueryClient();
  return useMutation({
    mutationFn: async (data: QuickAssignInput) => {
      const { gymId, userId } = requireGymAndUser(scope);
      const res = await apiClient.post('/billing/packages/quick-assign', {
        gymId,
        trainerId: data.trainerId,
        memberId: data.memberId,
        sessionCount: data.sessionCount,
        totalPrice: data.totalPrice,
        paymentMethod: data.paymentMethod,
        assignedBy: userId,
        ...(data.isTrial ? { isTrial: true } : {}),
        ...(data.paidAmount ? { paidAmount: data.paidAmount } : {}),
        ...(data.notPaidYet ? { notPaidYet: true } : {}),
      });
      return res.data;
    },
    onSuccess: (_, vars) => invalidateAfterQuickAssign(qc, scope.gymId, vars.memberId),
  });
}

/**
 * Owner-only on the BE (RemoveMemberEndpoint requires gym_owner_or_admin).
 * The UI gates this behind the owner principal check at the call site so
 * non-owners never see the affordance.
 */
export function useDeleteMember() {
  const gymId = useGymId();
  const qc = useQueryClient();
  return useMutation({
    mutationFn: async (id: string) => {
      if (!gymId) throw new Error(siteText(pageLocale()).noGym);
      await apiClient.delete(`/gyms/${gymId}/members/${id}`);
    },
    onSuccess: (_, id) => invalidateMember(qc, gymId, id),
  });
}
