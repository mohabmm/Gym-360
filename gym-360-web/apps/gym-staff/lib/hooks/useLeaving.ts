import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query';
import apiClient from '@/lib/api-client';
import type { CoachClient, handover } from '@/lib/leaving';
import { postData, useGymMutation, useGymScope } from './query-helpers';

interface ServerClient { memberId: string; firstName?: string | null; lastName?: string | null; sessionsLeft: number }

const clientOf = ({ memberId, firstName, lastName, sessionsLeft }: ServerClient): CoachClient => ({
  memberId, sessionsLeft, name: [firstName, lastName].filter(Boolean).join(' ') || '—',
});

/** Asked for when the window opens: the clients a coach still has sessions with. */
export function useCoachClients(coachId: string, enabled = true) {
  const { gymId } = useGymScope();
  return useQuery<CoachClient[]>({
    queryKey: ['coach-work', gymId, coachId],
    enabled: enabled && !!gymId,
    queryFn: async () => {
      const work = (await apiClient.get(`/gyms/${gymId}/trainers/${coachId}/work`)).data.data;
      return (work?.clients ?? []).map(clientOf);
    },
  });
}

/** Sent again after a lost answer, it says the same. */
export function useCoachLeaves(coachId: string) {
  const { gymId } = useGymScope();
  const qc = useQueryClient();
  return useMutation({
    mutationFn: (clients: ReturnType<typeof handover>) => postData(`/gyms/${gymId}/trainers/${coachId}/leave`, clients),
    // Also when it was refused: a client may have been sold sessions in the meantime.
    onSettled: () => {
      for (const list of ['coach-work', 'trainers', 'trainer-clients', 'packages']) qc.invalidateQueries({ queryKey: [list, gymId] });
    },
  });
}

export function useStaffLeaves() {
  return useGymMutation((userId: string, { gymId }) => postData(`/gyms/${gymId}/staff/${userId}/leave`, {}), ({ gymId }) => ['staff', gymId]);
}
