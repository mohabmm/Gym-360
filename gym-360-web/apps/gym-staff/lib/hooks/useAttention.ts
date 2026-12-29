import { FEATURE_FLAG_KEYS as K, type MemberListItem } from '@gym360/ui';
import { attentionItems } from '@/lib/dashboard-stats';
import { useFinishedPackages, useNotConvertedTrials, usePendingInterests, useSessionsForReview } from './usePt';
import { usePendingStories } from './useStories';
import { useRunsTheGym } from './query-helpers';

interface People {
  members: MemberListItem[];
  trainers: { status: string }[];
}

const withStatus = (people: { status: string }[], status: string) => people.filter((p) => p.status === status).length;

/** Everything on the site that waits for somebody, from the same lists the cards and the pages read. */
export function useAttention(isEnabled: (key: string) => boolean, { members, trainers }: People) {
  const runsTheGym = useRunsTheGym();
  const lists = {
    disputes: useSessionsForReview(isEnabled(K.PT_DUAL_SESSION_LOGGING)),
    interests: usePendingInterests(isEnabled(K.PT_PACKAGE_INTEREST)),
    trials: useNotConvertedTrials(isEnabled(K.PT_TRIAL_END_ALERTS)),
    finished: useFinishedPackages(isEnabled(K.PT_PACKAGES)),
    stories: usePendingStories(runsTheGym && isEnabled(K.PT_SUCCESS_STORIES)),
  };
  const counts = Object.fromEntries(Object.entries(lists).map(([what, { data }]) => [what, data?.length ?? 0]));
  const memberships = isEnabled(K.GYM_MEMBERSHIPS);
  return {
    // A list that is still being read, or could not be, is not "nothing to do".
    ready: Object.values(lists).every(({ isLoading, isError }) => !isLoading && !isError),
    items: attentionItems({
      ...counts,
      trainersWaiting: runsTheGym ? withStatus(trainers, 'pending_approval') : 0,
      expired: memberships ? withStatus(members, 'expired') : 0,
      frozen: memberships ? withStatus(members, 'frozen') : 0,
    }),
  };
}
