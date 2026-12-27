import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query';
import { mapOperatingHours, toOperatingHours, type DaySchedule } from '@gym360/ui';
import apiClient from '@/lib/api-client';
import { useGymId } from './query-helpers';

/** The gym's saved week; null when nothing was saved yet. */
export function useOperatingHours() {
  const gymId = useGymId();
  return useQuery<DaySchedule[] | null>({
    queryKey: ['operating-hours', gymId],
    enabled: !!gymId,
    queryFn: async () => mapOperatingHours((await apiClient.get(`/gyms/${gymId}/operating-hours`)).data.data),
  });
}

export function useSaveOperatingHours() {
  const gymId = useGymId();
  const qc = useQueryClient();
  return useMutation({
    mutationFn: async (week: DaySchedule[]) => {
      await apiClient.put(`/gyms/${gymId}/operating-hours`, { hours: toOperatingHours(week) });
    },
    onSuccess: () => qc.invalidateQueries({ queryKey: ['operating-hours', gymId] }),
  });
}
