'use client';

import { useState, useEffect } from 'react';
import Link from 'next/link';
import { useRouter } from 'next/navigation';
import { PageHeader, DataTable, StatusBadge, formatDate, FEATURE_FLAG_KEYS as K } from '@gym360/ui';
import { type ColumnDef } from '@tanstack/react-table';
import { Plus, Filter, Upload } from 'lucide-react';
import { AddMemberModal } from '@/components/members/AddMemberModal';
import { useMembersPaged } from '@/lib/hooks/useMembers';
import { useStaffFlags } from '@/lib/feature-flags';
import { useRunsTheGym } from '@/lib/hooks/query-helpers';
import type { MemberListItem } from '@gym360/ui';
import type { LoginDetails } from '@/lib/login-details';
import { LoginDetailsModal } from '@/components/login/LoginDetailsModal';

const PAGE_SIZE = 20;

const columns: ColumnDef<MemberListItem, unknown>[] = [
  {
    accessorKey: 'name',
    header: 'Name',
    cell: ({ row }) => (
      <div className="flex items-center gap-3">
        <div className="h-9 w-9 rounded-full bg-primary/10 flex items-center justify-center text-xs font-bold text-primary">
          {(row.original.name ?? '').split(' ').map((n) => n[0]).join('').slice(0, 2)}
        </div>
        <div>
          <p className="font-medium">{row.original.name}</p>
          <p className="text-xs text-muted-foreground">{row.original.nameAr}</p>
        </div>
      </div>
    ),
  },
  { accessorKey: 'phone', header: 'Phone' },
  { accessorKey: 'section', header: 'Floor' },
  {
    accessorKey: 'status',
    header: 'Status',
    cell: ({ row }) => <StatusBadge variant={row.original.status} dot />,
  },
  { accessorKey: 'joinDate', header: 'Joined', cell: ({ row }) => formatDate(row.original.joinDate) },
];

/** The page of members the desk is looking at. A new search or filter starts again from the first page. */
function useMembersList() {
  const [page, setPage] = useState(1);
  const [filters, setFilters] = useState({ status: 'all', section: 'all' });
  const [searchInput, setSearchInput] = useState('');
  const [search, setSearch] = useState('');

  // Debounce the search box so each keystroke doesn't fire a request; reset to
  // page 1 whenever a new term settles so results start from the top. Only a new one: on a page
  // just opened this took a quick press on "next" back.
  useEffect(() => {
    if (searchInput === search) return;
    const t = setTimeout(() => {
      setSearch(searchInput);
      setPage(1);
    }, 400);
    return () => clearTimeout(t);
  }, [searchInput, search]);

  const { data, isLoading, isFetching } = useMembersPaged({ page, pageSize: PAGE_SIZE, search, ...filters });

  return {
    page,
    setPage,
    filters,
    changeFilters: (changed: Partial<typeof filters>) => {
      setFilters((current) => ({ ...current, ...changed }));
      setPage(1);
    },
    searchInput,
    setSearchInput,
    members: data?.items ?? [],
    totalCount: data?.totalCount ?? 0,
    loading: isLoading || isFetching,
  };
}

type MembersList = ReturnType<typeof useMembersList>;

const FILTER_SELECT = 'h-9 rounded-lg border border-input bg-background px-3 text-sm';

function MemberFilters({ filters, changeFilters }: Pick<MembersList, 'filters' | 'changeFilters'>) {
  return (
    <div className="flex items-center gap-3">
      <Filter className="h-4 w-4 text-muted-foreground" />
      <select value={filters.status} onChange={(e) => changeFilters({ status: e.target.value })} className={FILTER_SELECT}>
        <option value="all">All Statuses</option>
        <option value="active">Active</option>
        <option value="inactive">Inactive</option>
        <option value="frozen">Frozen</option>
      </select>
      <select value={filters.section} onChange={(e) => changeFilters({ section: e.target.value })} className={FILTER_SELECT}>
        <option value="all">All Floors</option>
        <option value="Mens">Men&apos;s</option>
        <option value="Womens">Ladies</option>
        <option value="Mixed">Mixed</option>
      </select>
    </div>
  );
}

function PageActions({ onAdd }: { onAdd: () => void }) {
  const runsTheGym = useRunsTheGym();
  const canImport = useStaffFlags().isEnabled(K.GYM_DATA_IMPORT) && runsTheGym;
  return (
    <div className="flex items-center gap-2">
      {canImport && (
        <Link href="/data-import" className="inline-flex items-center gap-2 rounded-lg border px-3 py-2 text-sm font-medium hover:bg-accent">
          <Upload className="h-4 w-4" /> Bulk Import
        </Link>
      )}
      <button onClick={onAdd} className="inline-flex items-center gap-2 rounded-lg bg-primary px-4 py-2 text-sm font-medium text-white hover:bg-primary/90">
        <Plus className="h-4 w-4" /> Add Member
      </button>
    </div>
  );
}

export default function MembersPage() {
  const router = useRouter();
  const list = useMembersList();
  const [showAddMember, setShowAddMember] = useState(false);
  const [login, setLogin] = useState<LoginDetails | null>(null);

  return (
    <div className="space-y-6">
      <PageHeader
        title="Members"
        description={`${list.totalCount} members`}
        actions={<PageActions onAdd={() => setShowAddMember(true)} />}
      />

      <MemberFilters filters={list.filters} changeFilters={list.changeFilters} />

      <DataTable
        data={list.members}
        columns={columns}
        searchPlaceholder="Search by name, phone, email or member #..."
        onSearchChange={list.setSearchInput}
        searchValue={list.searchInput}
        serverSidePagination
        totalCount={list.totalCount}
        page={list.page}
        pageSize={PAGE_SIZE}
        onPageChange={list.setPage}
        isLoading={list.loading}
        enableExport
        onRowClick={(member) => router.push(`/members/${member.id}`)}
      />

      <AddMemberModal open={showAddMember} onClose={() => setShowAddMember(false)} onLogin={setLogin} />
      <LoginDetailsModal title="Member added" details={login} onClose={() => setLogin(null)} />
    </div>
  );
}
