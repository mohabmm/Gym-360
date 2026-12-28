import { useMutation, useQueryClient } from '@tanstack/react-query';
import { postData, useGymScope } from './query-helpers';

export interface GivenPassword { email: string; initialPassword: string }

/**
 * Gives somebody of this gym a new password, always a random one: theirs was lost, or they came from
 * an old list. `email` is only for someone who has none yet. The old password stops working.
 */
export function useGiveFirstPassword() {
  const { gymId } = useGymScope();
  const qc = useQueryClient();
  return useMutation({
    // Never kept in the cache: it is shown once.
    gcTime: 0,
    mutationFn: async ({ userId, email }: { userId: string; email?: string }): Promise<GivenPassword> => {
      const body = await postData(`/identity/users/${userId}/first-password`, email ? { email: email.trim() } : {});
      return { email: body.data.email, initialPassword: body.data.initialPassword };
    },
    onSuccess: async () => {
      await qc.invalidateQueries({ queryKey: ['members', gymId] });
      await qc.invalidateQueries({ queryKey: ['trainers', gymId] });
    },
  });
}
