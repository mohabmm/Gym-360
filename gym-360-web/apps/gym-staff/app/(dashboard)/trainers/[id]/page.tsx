'use client';

import { useState } from 'react';
import { useParams } from 'next/navigation';
import { useSession } from 'next-auth/react';
import { toast } from 'sonner';
import { PageHeader, type TrainerListItem } from '@gym360/ui';
import { Edit } from 'lucide-react';
import Link from 'next/link';
import {
  useTrainer,
  useTrainerRatings,
  useTrainers,
  useTrainerClients,
  useTrainerSessions,
  useUpdateTrainerProfile,
} from '@/lib/hooks/useTrainers';
import { useMembers } from '@/lib/hooks/useMembers';
import { useRunsTheGym } from '@/lib/hooks/query-helpers';
import { useStaffFlags } from '@/lib/feature-flags';
import { useTrainerRate, useTrainerEarnings, useSetTrainerRate } from '@/lib/hooks/useTrainerEarnings';
import { EditProfileModalForm, EditRateModal } from '@/components/trainers/TrainerModals';
import { TrainerHeaderCard, TrainerKpis } from '@/components/trainers/TrainerHeaderCard';
import {
  TrainerTabBar,
  visibleTrainerTabs,
  TrainerProfileTab,
  TrainerMembersTab,
  TrainerSessionsTab,
  TrainerRatingsTab,
  type TrainerTab,
} from '@/components/trainers/TrainerDetailTabs';
import { CoachLeaves } from '@/components/leaving/CoachLeaves';
import { GiveFirstPassword } from '@/components/login/GiveFirstPassword';
import { TrainerEarningsTab } from '@/components/trainers/TrainerEarningsTab';
import { apiErrorMessage } from '@/lib/api-error';
import { useTrainerText } from '@/lib/trainers-text';

// `t1`, `t2`, … are positional aliases into the trainer list; anything else is a real id.
function useResolvedTrainer(trainerId: string) {
  const isAlias = /^t\d+$/i.test(trainerId);
  const aliasIndex = isAlias ? Math.max(0, parseInt(trainerId.slice(1), 10) - 1) : -1;
  const { data: trainersList } = useTrainers();
  const { data: trainerDirect, isLoading: trainerLoading } = useTrainer(trainerId);
  if (isAlias) {
    return { trainer: trainersList?.[aliasIndex] ?? trainersList?.[0], isLoading: !trainersList };
  }
  return { trainer: trainerDirect, isLoading: trainerLoading };
}

// Tab-scoped queries only fire while their tab is open (empty id disables them).
const idWhenTab = (active: TrainerTab, tab: TrainerTab, id: string) => (active === tab ? id : '');

/** Tabs whose feature is on; a tab whose feature was just turned off falls back to Profile. */
function useTrainerTabs(isEnabled: (key: string) => boolean) {
  const tabs = visibleTrainerTabs(isEnabled);
  const [selectedTab, setActiveTab] = useState<TrainerTab>('Profile');
  const activeTab: TrainerTab = tabs.includes(selectedTab) ? selectedTab : 'Profile';
  return { tabs, activeTab, setActiveTab };
}

function TrainerLoading() {
  const t = useTrainerText();
  return (
    <div className="text-center py-20">
      <p className="text-sm text-muted-foreground">{t.loadingOne}</p>
    </div>
  );
}

function TrainerNotFound() {
  const t = useTrainerText();
  return (
    <div className="text-center py-20">
      <h2 className="text-lg font-semibold">{t.notFound}</h2>
      <Link href="/trainers" className="text-primary text-sm mt-2 inline-block hover:underline">
        {t.backToList}
      </Link>
    </div>
  );
}

/** Sessions and ratings name the member by id; the gym's list knows who that is. */
function useMemberNames() {
  const { formerMember } = useTrainerText();
  const { data: members } = useMembers();
  const names = new Map((members ?? []).map((m) => [m.id, m.name] as const));
  return (memberId: string) => names.get(memberId) ?? (members ? formerMember : '…');
}

function CoachHeaderActions({ trainer, onEdit }: { trainer: TrainerListItem; onEdit: () => void }) {
  const t = useTrainerText();
  const runsTheGym = useRunsTheGym();
  return (
    <div className="flex flex-wrap items-center gap-2">
      {runsTheGym && <CoachLeaves coach={trainer} />}
      <GiveFirstPassword person={trainer} app="coach" />
      <button
        onClick={onEdit}
        className="inline-flex items-center gap-2 rounded-lg border border-border px-4 py-2 text-sm font-medium hover:bg-muted transition-colors"
      >
        <Edit className="h-4 w-4" /> {t.editProfile}
      </button>
    </div>
  );
}

export default function TrainerDetailPage() {
  const t = useTrainerText();
  const params = useParams();
  const trainerId = params.id as string;
  const { data: session } = useSession();
  const gymId = session?.user?.gymId ?? '';

  const { trainer, isLoading } = useResolvedTrainer(trainerId);

  const { isEnabled } = useStaffFlags();
  const { tabs, activeTab, setActiveTab } = useTrainerTabs(isEnabled);
  const [editRateOpen, setEditRateOpen] = useState(false);
  const [editProfileOpen, setEditProfileOpen] = useState(false);

  const { data: rateData, isLoading: rateLoading } = useTrainerRate(gymId, trainerId, tabs.includes('Earnings'));
  const { data: earningsData, isLoading: earningsLoading } = useTrainerEarnings(gymId, trainerId, activeTab === 'Earnings');

  const resolvedTrainerId = trainer?.id ?? trainerId;
  const { data: clientsData, isLoading: clientsLoading } = useTrainerClients(
    idWhenTab(activeTab, 'Members', resolvedTrainerId),
  );
  const { data: sessionsData, isLoading: sessionsLoading } = useTrainerSessions(
    idWhenTab(activeTab, 'Sessions', resolvedTrainerId),
  );
  const { data: ratings, isLoading: ratingsLoading } = useTrainerRatings(idWhenTab(activeTab, 'Ratings', resolvedTrainerId));
  const nameOf = useMemberNames();
  const updateProfileMutation = useUpdateTrainerProfile(resolvedTrainerId);
  const setRateMutation = useSetTrainerRate(gymId, trainerId, () => setEditRateOpen(false));
  const saveRate = (rate: number) =>
    setRateMutation.mutate(rate, { onSuccess: () => toast.success(t.rateSaved), onError: (e) => toast.error(apiErrorMessage(e, t.rateFailed)) });

  if (isLoading) return <TrainerLoading />;

  if (!trainer) return <TrainerNotFound />;

  const currentRate = rateData?.ratePerSession ?? null;

  const saveProfile = async (payload: { bio: string; specializations: string[] }) => {
    try {
      await updateProfileMutation.mutateAsync(payload);
      toast.success(t.profileSaved);
      setEditProfileOpen(false);
    } catch (e) {
      toast.error(apiErrorMessage(e, t.profileFailed));
    }
  };

  const tabContent: Record<TrainerTab, () => React.ReactNode> = {
    Profile: () => <TrainerProfileTab trainer={trainer} isEnabled={isEnabled} />,
    Members: () => <TrainerMembersTab trainer={trainer} clients={clientsData} loading={clientsLoading} />,
    Sessions: () => <TrainerSessionsTab sessions={sessionsData} loading={sessionsLoading} nameOf={nameOf} />,
    Ratings: () => <TrainerRatingsTab ratings={ratings} loading={ratingsLoading} nameOf={nameOf} />,
    Earnings: () => (
      <TrainerEarningsTab
        rate={rateData}
        loading={rateLoading}
        onEditRate={() => setEditRateOpen(true)}
        earnings={earningsData}
        earningsLoading={earningsLoading}
      />
    ),
  };

  return (
    <div className="space-y-6">
      {editRateOpen && (
        <EditRateModal
          currentRate={currentRate}
          onClose={() => setEditRateOpen(false)}
          onSave={saveRate}
          isSaving={setRateMutation.isPending}
        />
      )}

      <PageHeader
        title={trainer.name}
        breadcrumbs={[
          { label: t.title, href: '/trainers' },
          { label: trainer.name },
        ]}
        actions={
          <CoachHeaderActions trainer={trainer} onEdit={() => setEditProfileOpen(true)} />
        }
      />

      {/* Header Card */}
      <TrainerHeaderCard trainer={trainer} />

      {/* KPIs */}
      <TrainerKpis trainer={trainer} rateLoading={rateLoading} currentRate={currentRate} isEnabled={isEnabled} />

      {/* Tabs */}
      <TrainerTabBar tabs={tabs} active={activeTab} onChange={setActiveTab} />

      {/* Tab Content */}
      {tabContent[activeTab]()}

      <EditProfileModalForm
        open={editProfileOpen}
        onClose={() => setEditProfileOpen(false)}
        initialBio={trainer.bio ?? ''}
        initialSpecializations={trainer.specializations ?? []}
        onSave={saveProfile}
        isSaving={updateProfileMutation.isPending}
      />
    </div>
  );
}
