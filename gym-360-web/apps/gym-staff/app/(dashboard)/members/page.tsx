'use client';

import { useMemo, useState } from 'react';
import Link from 'next/link';
import { usePathname, useRouter, useSearchParams } from 'next/navigation';
import { toast } from 'sonner';
import { PageHeader, DataTable, StatusBadge, formatDate, FEATURE_FLAG_KEYS as K } from '@gym360/ui';
import { Plus, Filter, Upload } from 'lucide-react';
import { AddMemberModal, type NewMember } from '@/components/members/AddMemberModal';
import { LoginDetailsModal } from '@/components/login/LoginDetailsModal';
import { memberColumns } from '@/components/members/member-columns';
import { downloadMembers } from '@/lib/member-export';
import { samePersonAgain } from '@/lib/deleted-account';
import { useMember, useWholeRoster } from '@/lib/hooks/useMembers';
import { PAGE_SIZE, addressOf, useMembersList, type MembersList } from '@/lib/hooks/useMembersList';
import { useStaffFlags } from '@/lib/feature-flags';
import { useRunsTheGym } from '@/lib/hooks/query-helpers';
import type { LoginDetails } from '@/lib/login-details';
import { useMemberText } from '@/lib/members-text';

interface FilterProps {
  label: string;
  value: string;
  options: Record<string, string>;
  onPick: (value: string) => void;
}

function FilterPick({ label, value, options, onPick }: FilterProps) {
  return (
    <select aria-label={label} value={value} onChange={(e) => onPick(e.target.value)} className="h-9 rounded-lg border border-input bg-background px-3 text-sm">
      {Object.entries(options).map(([id, name]) => <option key={id} value={id}>{name}</option>)}
    </select>
  );
}

/** Active or frozen says something only where the gym runs memberships; with private training alone everybody is active. */
const useShowsStatus = () => useStaffFlags().isEnabled(K.GYM_MEMBERSHIPS);

function MemberFilters({ list }: { list: MembersList }) {
  const t = useMemberText();
  const { place, go } = list;
  const statuses = { all: t.allStatuses, active: t.active, inactive: t.inactive, frozen: t.frozen };
  return (
    <div className="flex flex-wrap items-center gap-3">
      <Filter className="h-4 w-4 text-muted-foreground" aria-hidden />
      {useShowsStatus() && <FilterPick label={t.status} value={place.status} options={statuses} onPick={(status) => go({ status })} />}
      <FilterPick label={t.floor} value={place.section} options={{ all: t.allFloors, ...t.floors }} onPick={(section) => go({ section })} />
      {list.withTraining && (
        <FilterPick label={t.trainingLabel} value={place.training} options={t.training} onPick={(training) => go({ training: training as typeof place.training })} />
      )}
    </div>
  );
}

function PageActions({ onAdd }: { onAdd: () => void }) {
  const t = useMemberText();
  const runsTheGym = useRunsTheGym();
  const canImport = useStaffFlags().isEnabled(K.GYM_DATA_IMPORT) && runsTheGym;
  return (
    <>
      {canImport && (
        <Link href="/data-import" className="inline-flex items-center gap-2 rounded-lg border px-3 py-2 text-sm font-medium hover:bg-accent">
          <Upload className="h-4 w-4" /> {t.bulkImport}
        </Link>
      )}
      <button onClick={onAdd} className="inline-flex items-center gap-2 rounded-lg bg-primary px-4 py-2 text-sm font-medium text-white hover:bg-primary/90">
        <Plus className="h-4 w-4" /> {t.add}
      </button>
    </>
  );
}

/** Saves the whole list, not only the 20 on this page; with a training filter, the ones it leaves. */
function useExport(list: MembersList) {
  const t = useMemberText();
  const readRoster = useWholeRoster();
  return async () => {
    try {
      downloadMembers(list.byTraining ? list.members : await readRoster(), list.training, t);
    } catch {
      toast.error(t.exportFailed);
    }
  };
}

interface Adding {
  start?: NewMember;
}

/** The "Add member" window: empty, or filled in for somebody who deleted their account and comes back (?again=). */
function useAddWindow() {
  const router = useRouter();
  const pathname = usePathname();
  const again = useSearchParams()?.get('again') ?? '';
  const { data: former } = useMember(again);
  const [pressed, setPressed] = useState(false);
  const adding: Adding | null = former ? { start: samePersonAgain(former) } : pressed ? {} : null;
  const close = () => {
    setPressed(false);
    if (again) router.replace(pathname);
  };
  return { adding, open: () => setPressed(true), close };
}

/** Nobody yet is not "nobody matches". */
function useNobody(list: MembersList): string {
  const t = useMemberText();
  return addressOf({ ...list.place, page: 1 }) ? t.empty : t.noneYet;
}

export default function MembersPage() {
  const t = useMemberText();
  const router = useRouter();
  const list = useMembersList();
  const exportAll = useExport(list);
  const showsStatus = useShowsStatus();
  const { adding, open, close } = useAddWindow();
  const nobody = useNobody(list);
  const [login, setLogin] = useState<LoginDetails | null>(null);
  const columns = useMemo(
    () => memberColumns(t, { training: list.withTraining ? list.training : null, status: showsStatus ? (m) => <StatusBadge variant={m.status} dot /> : null, date: formatDate }),
    [t, list.withTraining, list.training, showsStatus],
  );

  return (
    <div className="space-y-6">
      <PageHeader title={t.title} description={t.count(list.totalCount)} actions={<PageActions onAdd={open} />} />

      <MemberFilters list={list} />

      <DataTable
        // Another way of turning the pages is another table.
        key={String(list.byTraining)}
        data={list.members}
        columns={columns}
        searchPlaceholder={t.searchHint}
        emptyMessage={nobody}
        onSearchChange={list.setTyped}
        searchValue={list.typed}
        serverSidePagination={!list.byTraining}
        totalCount={list.totalCount}
        page={list.place.page}
        pageSize={PAGE_SIZE}
        onPageChange={(page) => list.go({ page })}
        isLoading={list.loading}
        enableExport
        exportLabel={t.exportAll}
        onExport={() => void exportAll()}
        onRowClick={(member) => router.push(`/members/${member.id}`)}
      />

      {adding && <AddMemberModal start={adding.start} onClose={close} onLogin={setLogin} />}
      <LoginDetailsModal title={t.memberAdded} details={login} onClose={() => setLogin(null)} />
    </div>
  );
}
