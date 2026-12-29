import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query';
import apiClient from '@/lib/api-client';
import { putData, useGymScope } from './query-helpers';

/** The PIN that leaves the visits screen of the desk's tablet: whether there is one, and changing or removing it. */
export function useKioskPin() {
  const { gymId } = useGymScope();
  const qc = useQueryClient();
  const queryKey = ['kiosk-pin', gymId];
  const address = `/gyms/${gymId}/kiosk-pin`;
  const nowIs = (isSet: boolean) => () => void qc.setQueryData(queryKey, isSet);

  const isSet = useQuery<boolean>({
    queryKey,
    enabled: !!gymId,
    queryFn: async () => {
      const { data } = await apiClient.get(address);
      return (data?.data ?? data).isSet;
    },
  });
  const save = useMutation({ mutationFn: (pins: { newPin: string; currentPin?: string }) => putData(address, pins), onSuccess: nowIs(true) });
  const remove = useMutation({ mutationFn: (currentPin: string) => apiClient.delete(address, { data: { currentPin } }), onSuccess: nowIs(false) });
  return { gymId, isSet, save, remove };
}
