import { useQuery, useMutation, useQueryClient } from '@tanstack/react-query';
import { useSession } from 'next-auth/react';
import apiClient from '@/lib/api-client';
import type { TrainerListItem } from '@gym360/ui';
import { apiErrorMessage } from '@/lib/api-error';
import { useGymMutation, postData, type GymScope } from './query-helpers';

export interface TrainerClientItem {
  id: string;
  name: string;
  email?: string;
  phone?: string;
  memberNumber?: string;
  joinedAt: string;
}

export interface TrainerSessionItem {
  id: string;
  memberId: string;
  memberName?: string;
  scheduledStart: string;
  scheduledEnd?: string;
  status: string;
  type?: string;
}

// eslint-disable-next-line @typescript-eslint/no-explicit-any
function normaliseTrainer(t: any): TrainerListItem {
  const statusMap: Record<string, TrainerListItem['status']> = {
    approved: 'active',
    pending: 'pending_approval',
    suspended: 'suspended',
    inactive: 'inactive',
  };
  const rawEmail: string | undefined = t.email ?? undefined;
  const isPlaceholder = typeof rawEmail === 'string' && rawEmail.endsWith('@placeholder.gymapp.local');
  return {
    id: t.trainerId ?? t.id ?? '',
    name: t.name ?? ([t.firstName, t.lastName].filter(Boolean).join(' ') || ''),
    nameAr: t.nameAr ?? '',
    email: isPlaceholder ? undefined : rawEmail,
    phone: t.phoneNumber ?? t.phone ?? undefined,
    status: statusMap[(t.status ?? '').toLowerCase()] ?? 'inactive',
    specializations: t.specializations ?? [],
    bio: t.bio ?? undefined,
    activeMemberCount: t.activeMemberCount ?? 0,
    rating: t.rating ?? 0,
    monthlyScore: t.monthlyScore ?? 0,
  };
}

export function useTrainers() {
  const { data: session } = useSession();
  const gymId = session?.user?.gymId;
  return useQuery<TrainerListItem[]>({
    queryKey: ['trainers', gymId],
    enabled: !!gymId,
    queryFn: async () => {
      const res = await apiClient.get(`/gyms/${gymId}/trainers`, { params: { page: 1, pageSize: 100 } });
      const raw: unknown[] = res.data.data?.items ?? res.data.data ?? [];
      // eslint-disable-next-line @typescript-eslint/no-explicit-any
      return (raw as any[]).map(normaliseTrainer);
    },
  });
}

export function useTrainer(id: string) {
  const { data: session } = useSession();
  const gymId = session?.user?.gymId;
  const isAlias = /^t\d+$/i.test(id);
  return useQuery<TrainerListItem | null>({
    queryKey: ['trainers', gymId, id],
    enabled: !!gymId && !!id && !isAlias,
    queryFn: async () => {
      const res = await apiClient.get(`/gyms/${gymId}/trainers/${id}`);
      const t = res.data.data;
      return t ? normaliseTrainer(t) : null;
    },
  });
}

export interface CreateTrainerInput {
  name: string; email: string; phone: string;
}

// Identity may return `{ userId }`, `{ id }` or the bare id as the payload.
// eslint-disable-next-line @typescript-eslint/no-explicit-any
function extractUserId(payload: any): string | null {
  return payload?.userId ?? payload?.id ?? payload ?? null;
}

/** The trainer's id, and their first password — null when they already had an account. */
export interface CreatedTrainer {
  userId: string;
  initialPassword: string | null;
  /** Why the gym's list refused a new coach. Their account is made and its password is said once, so it still comes back. */
  listError?: string;
}

async function createTrainerUser(data: CreateTrainerInput): Promise<CreatedTrainer> {
  const [firstName, ...rest] = data.name.trim().split(/\s+/);
  const lastName = rest.join(' ') || firstName;
  const userRes = await apiClient.post('/identity/users/staff-create-trainer', {
    firstName,
    lastName,
    phone: data.phone,
    email: data.email,
  });
  const payload = userRes.data?.data;
  const userId = extractUserId(payload);
  if (!userId) {
    throw new Error('Identity service did not return a user id.');
  }
  return { userId, initialPassword: payload?.initialPassword ?? null };
}

const trainersKey = ({ gymId }: GymScope) => ['trainers', gymId];

export function useCreateTrainer() {
  return useGymMutation(async (data: CreateTrainerInput, { gymId }): Promise<CreatedTrainer> => {
    const created = await createTrainerUser(data);
    try {
      await postData(`/gyms/${gymId}/trainers`, { trainerId: created.userId });
      return created;
    } catch (e) {
      if (!created.initialPassword) throw e;
      return { ...created, listError: apiErrorMessage(e, "Failed to put the coach on the gym's list.") };
    }
  }, trainersKey);
}

export function useTrainerClients(trainerId: string) {
  const { data: session } = useSession();
  const gymId = session?.user?.gymId;
  return useQuery<TrainerClientItem[]>({
    queryKey: ['trainer-clients', gymId, trainerId],
    enabled: !!gymId && !!trainerId,
    queryFn: async () => {
      const res = await apiClient.get(`/gyms/${gymId}/trainers/${trainerId}/clients`);
      const raw: unknown[] = res.data?.data ?? [];
      // eslint-disable-next-line @typescript-eslint/no-explicit-any
      return (raw as any[]).map((m) => ({
        id: m.memberId,
        name: [m.firstName, m.lastName].filter(Boolean).join(' ') || '—',
        email: typeof m.email === 'string' && !m.email.endsWith('@placeholder.gymapp.local') ? m.email : undefined,
        phone: m.phoneNumber ?? undefined,
        memberNumber: m.memberNumber ?? undefined,
        joinedAt: m.joinedAt,
      }));
    },
  });
}

export function useTrainerSessions(trainerId: string) {
  const { data: session } = useSession();
  const gymId = session?.user?.gymId;
  return useQuery<TrainerSessionItem[]>({
    queryKey: ['trainer-sessions', gymId, trainerId],
    enabled: !!gymId && !!trainerId,
    queryFn: async () => {
      const res = await apiClient.get('/scheduling/sessions', {
        params: { gymId, trainerId, page: 1, pageSize: 50 },
        headers: { 'X-Gym-Id': gymId },
      });
      const raw: unknown[] = res.data?.data?.items ?? res.data?.data ?? [];
      // eslint-disable-next-line @typescript-eslint/no-explicit-any
      return (raw as any[]).map((s) => ({
        id: s.id,
        memberId: s.memberId,
        scheduledStart: s.scheduledAt,
        status: s.status,
        type: s.sessionType,
      }));
    },
  });
}

export interface TrainerRating {
  id: string;
  clientId: string;
  stars: number;
  comment: string | null;
  createdAt: string;
}

/** What members said about a coach, newest first. */
export function useTrainerRatings(trainerId: string) {
  const { data: session } = useSession();
  const gymId = session?.user?.gymId;
  return useQuery<TrainerRating[]>({
    queryKey: ['trainer-ratings', gymId, trainerId],
    enabled: !!gymId && !!trainerId,
    queryFn: async () => {
      const res = await apiClient.get(`/gamification/trainers/${trainerId}/ratings`, { params: { gymId } });
      const ratings: TrainerRating[] = res.data?.data ?? [];
      return [...ratings].sort((a, b) => b.createdAt.localeCompare(a.createdAt));
    },
  });
}

export function useUpdateTrainerProfile(trainerId: string) {
  const { data: session } = useSession();
  const gymId = session?.user?.gymId;
  const qc = useQueryClient();
  return useMutation({
    mutationFn: async (payload: { bio?: string | null; specializations?: string[] | null }) => {
      const res = await apiClient.put(`/gyms/${gymId}/trainers/${trainerId}/profile`, payload);
      return res.data;
    },
    onSuccess: () => {
      qc.invalidateQueries({ queryKey: ['trainers', gymId] });
      qc.invalidateQueries({ queryKey: ['trainers', gymId, trainerId] });
    },
  });
}

export function useApproveTrainer() {
  return useGymMutation(
    (trainerId: string, { gymId }) => postData(`/gyms/${gymId}/trainers/${trainerId}/approve`),
    trainersKey,
  );
}

export function useRejectTrainer() {
  return useGymMutation(
    ({ trainerId, reason }: { trainerId: string; reason: string }, { gymId }) =>
      postData(`/gyms/${gymId}/trainers/${trainerId}/reject`, { reason }),
    trainersKey,
  );
}
