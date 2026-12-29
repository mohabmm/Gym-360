'use client';

import { useState } from 'react';
import { useParams, useRouter } from 'next/navigation';
import { toast } from 'sonner';
import { useSession } from 'next-auth/react';
import type { Session } from 'next-auth';
import { PageHeader, StatusBadge, type MemberListItem } from '@gym360/ui';
import { Edit, Trash2, ShoppingBag } from 'lucide-react';
import { useMember, useUpdateMember, useDeleteMember, useMemberPackages } from '@/lib/hooks/useMembers';
import { useTrainers } from '@/lib/hooks/useTrainers';
import { useMemberPayments } from '@/lib/hooks/useBilling';
import { MemberTabBar, MemberTabContent, visibleMemberTabs, type MemberTab } from '@/components/members/MemberDetailTabs';
import { useStaffFlags } from '@/lib/feature-flags';
import { FEATURE_FLAG_KEYS as K } from '@gym360/ui';
import { AssignTrainerModal } from '@/components/members/AssignTrainerModal';
import { GiveFirstPassword } from '@/components/login/GiveFirstPassword';
import { DeletedAccountCard } from '@/components/members/DeletedAccount';
import { apiErrorMessage } from '@/lib/api-error';
import { isDeleted } from '@/lib/deleted-account';
import { useMemberText } from '@/lib/members-text';
import { useSiteText } from '@/lib/site-text';
import { MonthlyProgramsCard } from '@/components/members/MonthlyProgramsCard';
import { EditMemberModal, RemoveMemberModal, type EditMemberForm } from '@/components/members/MemberModals';

// BE requires gym_owner_or_admin to DELETE members; gate the UI on the same
// claim so staff (manager/receptionist) don't see a button that would 403.
function isOwnerOrAdmin(session: Session | null) {
  const principalType = session?.user?.principalType;
  const adminRole = (session?.user as unknown as { adminRole?: string } | undefined)?.adminRole;
  return principalType === 'Owner' || principalType === 'PlatformAdmin' || !!adminRole;
}

function MemberLoading() {
  const t = useMemberText();
  return (
    <div className="flex items-center justify-center py-24">
      <p className="text-muted-foreground text-sm">{t.loading}</p>
    </div>
  );
}

function MemberNotFound() {
  const t = useMemberText();
  return (
    <div className="space-y-6">
      <PageHeader title={t.notFoundTitle} breadcrumbs={[{ label: t.title, href: '/members' }, { label: t.notFoundCrumb }]} />
      <div className="rounded-xl border bg-card p-8 text-center shadow-sm">
        <p className="text-muted-foreground">{t.notFound}</p>
      </div>
    </div>
  );
}

interface HeaderActionsProps {
  member: MemberListItem;
  onAssign: () => void;
  onEdit: () => void;
}

/** What is done with a member; with a deleted account none of it can be. */
function MemberHeaderActions({ member, onAssign, onEdit }: HeaderActionsProps) {
  const t = useMemberText();
  const site = useSiteText();
  const { isEnabled } = useStaffFlags();
  const sellsSessions = isEnabled(K.PT_PACKAGES) || isEnabled(K.PT_TRIAL_SESSIONS);
  return (
    <>
      {sellsSessions && (
        <button
          onClick={onAssign}
          className="inline-flex items-center gap-2 rounded-lg bg-emerald-600 px-3 py-2 text-sm font-medium text-white hover:bg-emerald-700"
        >
          <ShoppingBag className="h-4 w-4" /> {t.sell}
        </button>
      )}
      <button
        onClick={onEdit}
        className="inline-flex items-center gap-2 rounded-lg border px-3 py-2 text-sm font-medium hover:bg-accent"
      >
        <Edit className="h-4 w-4" /> {site.edit}
      </button>
      <GiveFirstPassword person={member} app="member" />
    </>
  );
}

function RemoveButton({ onClick }: { onClick: () => void }) {
  const site = useSiteText();
  return (
    <button
      onClick={onClick}
      className="inline-flex items-center gap-2 rounded-lg border border-red-200 bg-red-50 px-3 py-2 text-sm font-medium text-red-700 hover:bg-red-100"
    >
      <Trash2 className="h-4 w-4" /> {site.remove}
    </button>
  );
}

/** Their state, where it says something, and their floor; a deleted account explains itself. */
function MemberStanding({ member }: { member: MemberListItem }) {
  const t = useMemberText();
  const withMemberships = useStaffFlags().isEnabled(K.GYM_MEMBERSHIPS);
  if (isDeleted(member)) return <DeletedAccountCard member={member} />;
  return (
    <div className="flex items-center gap-3">
      {(withMemberships || member.status !== 'active') && <StatusBadge variant={member.status} dot />}
      <span className="text-sm text-muted-foreground">{t.floors[member.section] ?? member.section}</span>
    </div>
  );
}

/** The window that changes the member's name and phone. */
function useEditing(memberId: string) {
  const t = useMemberText();
  const updateMember = useUpdateMember();
  const [open, setOpen] = useState(false);
  const [form, setForm] = useState<EditMemberForm>({ firstName: '', lastName: '', phone: '' });

  const start = (member: MemberListItem) => {
    setForm({ firstName: member.firstName ?? member.name, lastName: member.lastName ?? '', phone: member.phone });
    setOpen(true);
  };
  const onSave = () => {
    // The server leaves an emptied name as it was, so "updated" was not true.
    if (!form.firstName.trim() || !form.phone.trim()) {
      toast.error(t.needsName);
      return;
    }
    updateMember.mutate({ id: memberId, ...form }, {
      onSuccess: () => {
        toast.success(t.updated);
        setOpen(false);
      },
      // The form stays open so nothing typed is lost.
      onError: (e: unknown) => toast.error(apiErrorMessage(e, t.updateFailed)),
    });
  };
  return { start, window: { open, onClose: () => setOpen(false), onSave, saving: updateMember.isPending, form, onChange: setForm } };
}

/** The question before the member is removed. */
function useRemoving(memberId: string) {
  const t = useMemberText();
  const router = useRouter();
  const deleteMember = useDeleteMember();
  const [open, setOpen] = useState(false);
  const onConfirm = () =>
    deleteMember.mutate(memberId, {
      onSuccess: () => {
        toast.success(t.removed);
        setOpen(false);
        router.push('/members');
      },
      onError: (e: unknown) => toast.error(apiErrorMessage(e, t.removeFailed)),
    });
  return { ask: () => setOpen(true), window: { open, onClose: () => setOpen(false), onConfirm, pending: deleteMember.isPending } };
}

export default function MemberDetailPage() {
  const t = useMemberText();
  const params = useParams();
  const { data: session } = useSession();
  const canRemove = isOwnerOrAdmin(session);
  const memberId = params.id as string;
  const { data: member, isLoading: memberLoading } = useMember(memberId);
  const { isEnabled } = useStaffFlags();
  const tabs = visibleMemberTabs(isEnabled);
  const { data: payments = [] } = useMemberPayments(memberId, isEnabled(K.GYM_FINANCE));
  const { data: trainers = [] } = useTrainers();
  const { data: memberPackages = [], isLoading: packagesLoading } = useMemberPackages(memberId);
  const trainerNameById = new Map(trainers.map((coach) => [coach.id, coach.name] as const));
  const [activeTab, setActiveTab] = useState<MemberTab>('Profile');
  const edit = useEditing(memberId);
  const removal = useRemoving(memberId);
  const [showAssignModal, setShowAssignModal] = useState(false);

  if (memberLoading) return <MemberLoading />;

  if (!member) return <MemberNotFound />;

  // A tab whose feature was just turned off falls back to Profile.
  const shownTab: MemberTab = tabs.includes(activeTab) ? activeTab : 'Profile';

  return (
    <div className="space-y-6">
      <PageHeader
        title={member.name}
        breadcrumbs={[{ label: t.title, href: '/members' }, { label: member.name }]}
        actions={
          <>
            {!isDeleted(member) && <MemberHeaderActions member={member} onAssign={() => setShowAssignModal(true)} onEdit={() => edit.start(member)} />}
            {canRemove && <RemoveButton onClick={removal.ask} />}
          </>
        }
      />

      <MemberStanding member={member} />

      {isEnabled(K.PT_STARTER_PLAN) && <MonthlyProgramsCard memberId={memberId} />}

      <MemberTabBar tabs={tabs} active={shownTab} onChange={setActiveTab} />

      <MemberTabContent
        tab={shownTab}
        member={member}
        payments={payments}
        packages={memberPackages}
        loading={packagesLoading}
        trainerNameById={trainerNameById}
      />

      <AssignTrainerModal
        open={showAssignModal}
        onClose={() => setShowAssignModal(false)}
        memberId={memberId}
        trainers={trainers}
      />

      <RemoveMemberModal {...removal.window} memberName={member.name} packages={memberPackages} />

      <EditMemberModal {...edit.window} />
    </div>
  );
}
