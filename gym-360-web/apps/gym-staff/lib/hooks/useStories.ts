import { useEffect, useState } from 'react';
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query';
import apiClient from '@/lib/api-client';
import { listData, useGymId } from './query-helpers';

/** A before and after that a member agreed to share. No name = they asked to hide it. */
export interface SuccessStory {
  id: string;
  goal?: string | null;
  weeks: number;
  weightChangeKg?: number | null;
  displayName?: string | null;
  beforePhotoUrl: string;
  afterPhotoUrl: string;
  createdAt: string;
}

export type StoryAnswer = 'approve' | 'reject' | 'take-down';

const STORIES = '/progress/stories';

function useStories(which: 'pending' | 'shown', enabled: boolean) {
  const gymId = useGymId();
  return useQuery<SuccessStory[]>({
    queryKey: ['stories', gymId, which],
    queryFn: async () => listData(await apiClient.get(which === 'pending' ? `${STORIES}/pending` : STORIES)),
    enabled: enabled && !!gymId,
  });
}

/** The ones waiting for the owner's or a manager's yes. */
export const usePendingStories = (enabled = true) => useStories('pending', enabled);
/** The ones the members see, the newest first. */
export const useShownStories = (enabled = true) => useStories('shown', enabled);

export function useAnswerStory() {
  const qc = useQueryClient();
  return useMutation({
    mutationFn: ({ id, answer }: { id: string; answer: StoryAnswer }) => apiClient.post(`${STORIES}/${id}/${answer}`),
    onSuccess: () => qc.invalidateQueries({ queryKey: ['stories'] }),
  });
}

/** The server gives a picture's address from its own root; apiClient starts from /api/v1. */
export const pictureOf = (url: string) => url.replace(/^\/?api\/v1/, '');

/** A story's picture as a local address: it is only handed out to somebody signed in, so an <img> can't ask for it itself. */
export function useStoryPicture(url: string) {
  const { data: blob, isError } = useQuery<Blob>({
    queryKey: ['story-picture', url],
    queryFn: async () => (await apiClient.get(pictureOf(url), { responseType: 'blob' })).data,
    staleTime: Infinity,
    refetchInterval: false,
    refetchOnWindowFocus: false,
    refetchOnMount: false,
  });
  const [src, setSrc] = useState<string | null>(null);
  useEffect(() => {
    if (!blob) return undefined;
    const local = URL.createObjectURL(blob);
    setSrc(local);
    return () => URL.revokeObjectURL(local);
  }, [blob]);
  return { src, isError };
}
