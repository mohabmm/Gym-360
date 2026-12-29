import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query';
import apiClient from '@/lib/api-client';
import type { TakenBack } from '@/lib/package-corrections';
import { listData, useGymScope } from './query-helpers';

/** How far back the desk sees a member's sessions: a mistake is found within weeks, not years. */
const DAYS_BACK = 90;

/** A session the member had. `Reversed` = it was taken back and does not count. */
export interface MemberSession {
  id: string;
  trainerId: string;
  scheduledAt: string;
  memberConfirmation: string;
  /** The package that counted it. */
  packageId?: string | null;
  takenBack?: TakenBack | null;
}

const KEY = 'member-sessions';

const day = (d: Date) => d.toISOString().slice(0, 10);

/** The member's sessions of the last three months, newest first. */
export function useMemberSessions(memberId: string, enabled = true) {
  const { gymId } = useGymScope();
  return useQuery<MemberSession[]>({
    queryKey: [KEY, gymId, memberId],
    enabled: enabled && !!gymId && !!memberId,
    queryFn: async () => {
      const today = new Date();
      const from = new Date(today.getTime() - DAYS_BACK * 24 * 60 * 60 * 1000);
      // A day ahead: after midnight in Cairo it is still yesterday in UTC.
      const to = new Date(today.getTime() + 24 * 60 * 60 * 1000);
      const res = await apiClient.get('/scheduling/sessions', {
        params: { gymId, memberId, status: 'Completed', from: day(from), to: day(to), page: 1, pageSize: 100 },
        headers: { 'X-Gym-Id': gymId },
      });
      return listData<MemberSession>(res).sort((a, b) => b.scheduledAt.localeCompare(a.scheduledAt));
    },
  });
}

/** The desk takes back a session recorded by mistake: it returns to the package, and the member and the coach are told. */
export function useTakeSessionBack() {
  const qc = useQueryClient();
  return useMutation({
    mutationFn: async ({ sessionId, reason }: { sessionId: string; reason: string }) => {
      await apiClient.post(`/scheduling/sessions/${sessionId}/reverse`, { reason });
    },
    onSuccess: () => {
      for (const key of [KEY, 'packages', 'pt-review', 'trainer-sessions']) void qc.invalidateQueries({ queryKey: [key] });
    },
  });
}
