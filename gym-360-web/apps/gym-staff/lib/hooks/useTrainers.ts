import { pageLocale } from '@gym360/ui/lib/locale';
import { siteText } from '@/lib/site-text';
import { useQuery, useMutation, useQueryClient } from '@tanstack/react-query';
import apiClient from '@/lib/api-client';
import type { TrainerListItem } from '@gym360/ui';
import { apiErrorMessage } from '@/lib/api-error';
import { typedName, type TypedName } from '@/lib/person-name';
import { trainerWords } from '@/lib/trainers-text';
import { listData, postData, useGymMutation, useGymScope, type GymScope } from './query-helpers';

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

const STATUS: Record<string, TrainerListItem['status']> = {
  approved: 'active',
  pending: 'pending_approval',
  suspended: 'suspended',
  inactive: 'inactive',
};

/** Undefined for the server's stand-in of somebody who came with no email: nobody can write to it. */
const realEmail = (email: unknown) => (typeof email === 'string' && !email.endsWith('@placeholder.gymapp.local') ? email : undefined);

const fullName = (p: { firstName?: string; lastName?: string }) => [p.firstName, p.lastName].filter(Boolean).join(' ');

/** What a coach has done so far; nothing yet counts as 0. */
// eslint-disable-next-line @typescript-eslint/no-explicit-any
const standing = ({ activeMemberCount, rating, monthlyScore }: any) => ({
  activeMemberCount: activeMemberCount ?? 0, rating: rating ?? 0, monthlyScore: monthlyScore ?? 0,
});

// eslint-disable-next-line @typescript-eslint/no-explicit-any
function normaliseTrainer(t: any): TrainerListItem {
  return {
    id: t.trainerId ?? t.id ?? '',
    name: t.name ?? fullName(t),
    nameAr: t.nameAr ?? '',
    email: realEmail(t.email),
    phone: t.phoneNumber ?? t.phone ?? undefined,
    status: STATUS[String(t.status).toLowerCase()] ?? 'inactive',
    specializations: t.specializations ?? [],
    bio: t.bio ?? undefined,
    ...standing(t),
  };
}

// eslint-disable-next-line @typescript-eslint/no-explicit-any
const clientRow = (m: any): TrainerClientItem => ({
  id: m.memberId,
  name: fullName(m) || '—',
  email: realEmail(m.email),
  phone: m.phoneNumber ?? undefined,
  memberNumber: m.memberNumber ?? undefined,
  joinedAt: m.joinedAt,
});

// eslint-disable-next-line @typescript-eslint/no-explicit-any
const sessionRow = (s: any): TrainerSessionItem => ({
  id: s.id,
  memberId: s.memberId,
  scheduledStart: s.scheduledAt,
  status: s.status,
  type: s.sessionType,
});

/** Coaches who left while clients of theirs still have sessions, waiting for another coach. */
export const useCoachesWhoLeft = () => useCoachList('left');

export const useTrainers = () => useCoachList();

function useCoachList(status?: 'left') {
  const { gymId } = useGymScope();
  return useQuery<TrainerListItem[]>({
    queryKey: ['trainers', gymId, ...(status ? ['with-status', status] : [])],
    enabled: !!gymId,
    queryFn: async () => {
      const res = await apiClient.get(`/gyms/${gymId}/trainers`, { params: { page: 1, pageSize: 100, status } });
      return listData(res).map(normaliseTrainer);
    },
  });
}

export function useTrainer(id: string) {
  const { gymId } = useGymScope();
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

export interface CreateTrainerInput extends TypedName {
  email: string; phone: string;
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
  const userRes = await apiClient.post('/identity/users/staff-create-trainer', {
    ...typedName(data),
    phone: data.phone,
    email: data.email,
  });
  const payload = userRes.data?.data;
  const userId = extractUserId(payload);
  if (!userId) {
    throw new Error(siteText(pageLocale()).noAccount);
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
      return { ...created, listError: apiErrorMessage(e, trainerWords.of(pageLocale()).listFailed) };
    }
  }, trainersKey);
}

export function useTrainerClients(trainerId: string) {
  const { gymId } = useGymScope();
  return useQuery<TrainerClientItem[]>({
    queryKey: ['trainer-clients', gymId, trainerId],
    enabled: !!gymId && !!trainerId,
    queryFn: async () => {
      const res = await apiClient.get(`/gyms/${gymId}/trainers/${trainerId}/clients`);
      return listData(res).map(clientRow);
    },
  });
}

export function useTrainerSessions(trainerId: string) {
  const { gymId } = useGymScope();
  return useQuery<TrainerSessionItem[]>({
    queryKey: ['trainer-sessions', gymId, trainerId],
    enabled: !!gymId && !!trainerId,
    queryFn: async () => {
      const res = await apiClient.get('/scheduling/sessions', {
        params: { gymId, trainerId, page: 1, pageSize: 50 },
        headers: { 'X-Gym-Id': gymId },
      });
      return listData(res).map(sessionRow);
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
  const { gymId } = useGymScope();
  return useQuery<TrainerRating[]>({
    queryKey: ['trainer-ratings', gymId, trainerId],
    enabled: !!gymId && !!trainerId,
    queryFn: async () => {
      const res = await apiClient.get(`/gamification/trainers/${trainerId}/ratings`, { params: { gymId } });
      return listData<TrainerRating>(res).sort((a, b) => b.createdAt.localeCompare(a.createdAt));
    },
  });
}

export function useUpdateTrainerProfile(trainerId: string) {
  const { gymId } = useGymScope();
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
