'use client';

import { useState } from 'react';
import { toast } from 'sonner';
import { PageHeader, ConfirmModal, FEATURE_FLAG_KEYS as K } from '@gym360/ui';
import { apiErrorMessage } from '@/lib/api-error';
import { useGamificationText } from '@/lib/gamification-text';
import { useStaffFlags } from '@/lib/feature-flags';
import { useMemberLeaderboard, useTrainerRankings, useTestimonials, useModerateTestimonial } from '@/lib/hooks/useGamification';
import { UnderlineTabs } from '@/components/UnderlineTabs';
import { MemberLeaderboardTab, CoachRankingsTab, TestimonialsTab } from '@/components/gamification/GamificationTabs';

const ALL_TABS = ['members', 'coaches', 'testimonials'] as const;
type Tab = (typeof ALL_TABS)[number];

/** Each tab is its own flag; the page itself shows when any of them is ON. */
const TAB_FLAG: Record<Tab, string> = {
  members: K.GAMIFICATION_MEMBER_LEADERBOARD,
  coaches: K.COACH_LEADERBOARD,
  testimonials: K.COACH_TESTIMONIALS,
};

export default function GamificationPage() {
  const t = useGamificationText();
  const { isEnabled } = useStaffFlags();
  const tabs = ALL_TABS.filter((tab) => isEnabled(TAB_FLAG[tab]));
  const { data: leaderboard = [] } = useMemberLeaderboard(tabs.includes('members'));
  const { data: trainerRankings = [] } = useTrainerRankings(tabs.includes('coaches'));
  const { data: testimonials = [] } = useTestimonials(tabs.includes('testimonials'));
  const moderateTestimonial = useModerateTestimonial();

  const [selectedTab, setActiveTab] = useState<Tab>('members');
  const activeTab: Tab | undefined = tabs.includes(selectedTab) ? selectedTab : tabs[0];
  const [rejectTarget, setRejectTarget] = useState<string | null>(null);

  const showModerationError = (err: unknown) => toast.error(apiErrorMessage(err, t.saveFailed));
  const handleApproveTestimonial = (id: string) => {
    moderateTestimonial.mutate({ id, status: 'approved' }, { onError: showModerationError });
  };
  const handleRejectTestimonial = (id: string) => {
    setRejectTarget(id);
  };
  const confirmRejectTestimonial = () => {
    if (!rejectTarget) return;
    moderateTestimonial.mutate({ id: rejectTarget, status: 'rejected' }, { onError: showModerationError });
    setRejectTarget(null);
  };

  return (
    <div className="space-y-6">
      <PageHeader title={t.title} description={t.description} />

      {activeTab && <UnderlineTabs tabs={tabs} active={activeTab} onChange={setActiveTab} nameOf={(tab) => t.tabs[tab]} />}

      {activeTab === 'members' && <MemberLeaderboardTab leaderboard={leaderboard} />}

      {activeTab === 'coaches' && <CoachRankingsTab rankings={trainerRankings} />}

      {activeTab === 'testimonials' && (
        <TestimonialsTab
          testimonials={testimonials}
          onApprove={handleApproveTestimonial}
          onReject={handleRejectTestimonial}
          moderating={moderateTestimonial.isPending}
        />
      )}

      <ConfirmModal
        open={!!rejectTarget}
        onClose={() => setRejectTarget(null)}
        onConfirm={confirmRejectTestimonial}
        title={t.rejectTitle}
        description={t.rejectBody}
        confirmLabel={t.reject}
        variant="danger"
      />
    </div>
  );
}
