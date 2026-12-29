'use client';

import type { ReactNode } from 'react';
import { StatusBadge, formatDate, stateText, uiText } from '@gym360/ui';
import { Shield, UserPlus } from 'lucide-react';
import { ROSTER_PAGE, useGymMembers, useGymTrainers, useGymStaff } from '@/lib/hooks';
import { LoadErrorBanner } from '@/components/plans/load-error-banner';
import { ChangesOnly } from '@/components/changes-only';
import { useGymText, type GymText } from '@/lib/gyms-text';

const TH_LEFT = 'text-start py-2 px-3 font-semibold text-muted-foreground';
const TH_RIGHT = 'text-end py-2 px-3 font-semibold text-muted-foreground';
const ROW = 'border-b last:border-0 hover:bg-muted/50';

function RowsSkeleton() {
  return (
    <div className="space-y-2">
      {Array.from({ length: 5 }).map((_, i) => (
        <div key={i} className="h-10 bg-muted animate-pulse rounded-lg" />
      ))}
    </div>
  );
}

interface PeopleTableProps {
  isLoading: boolean;
  isError: boolean;
  isEmpty: boolean;
  emptyText: string;
  head: ReactNode;
  children: ReactNode;
}

/** Loading skeleton → empty text → table, shared by the Members / Trainers / Staff tabs. */
function PeopleTable({ isLoading, isError, isEmpty, emptyText, head, children }: PeopleTableProps) {
  const t = useGymText();
  if (isLoading) return <RowsSkeleton />;
  if (isError) return <LoadErrorBanner message={t.peopleFailed} />;
  if (isEmpty) return <p className="text-sm text-muted-foreground">{emptyText}</p>;
  return (
    <div className="overflow-x-auto">
      <table className="w-full text-sm">
        <thead>
          <tr className="border-b bg-muted/50">{head}</tr>
        </thead>
        <tbody>{children}</tbody>
      </table>
    </div>
  );
}

interface PeopleColumn<T> {
  header: string;
  align?: 'right';
  cellClass: string;
  render: (row: T) => ReactNode;
}

interface PeopleTabConfig<T extends { id: string }> {
  label: string;
  emptyText: string;
  columns: PeopleColumn<T>[];
}

interface PeopleTabCardProps<T extends { id: string }> extends PeopleTabConfig<T> {
  count: number;
  query: { data?: { data?: T[] }; isLoading: boolean; isError: boolean };
}

/** Card + table body for the Members / Trainers tabs, driven by a column config. */
function PeopleTabCard<T extends { id: string }>({ label, count, query, emptyText, columns }: PeopleTabCardProps<T>) {
  const t = useGymText();
  const rows = query.data?.data ?? [];
  return (
    <div className="rounded-xl border bg-card p-6 shadow-sm">
      <h3 className="text-sm font-semibold mb-4">{label} ({count})</h3>
      <PeopleTable
        isLoading={query.isLoading}
        isError={query.isError}
        isEmpty={rows.length === 0}
        emptyText={emptyText}
        head={columns.map((c) => (
          <th key={c.header} className={c.align === 'right' ? TH_RIGHT : TH_LEFT}>{c.header}</th>
        ))}
      >
        {rows.map((row) => (
          <tr key={row.id} className={ROW}>
            {columns.map((c) => (
              <td key={c.header} className={c.cellClass}>{c.render(row)}</td>
            ))}
          </tr>
        ))}
      </PeopleTable>
      {rows.length < count && rows.length === ROSTER_PAGE && (
        <p className="mt-3 text-xs text-muted-foreground">{t.firstOnes(ROSTER_PAGE, count)}</p>
      )}
    </div>
  );
}

type GymMemberRow = NonNullable<ReturnType<typeof useGymMembers>['data']>['data'][number];
type GymTrainerRow = NonNullable<ReturnType<typeof useGymTrainers>['data']>['data'][number];

const membersTab = (t: GymText): PeopleTabConfig<GymMemberRow> => ({
  label: t.members,
  emptyText: t.noMembers,
  columns: [
    { header: t.person, cellClass: 'py-2 px-3 font-medium', render: (m) => m.name },
    { header: t.email, cellClass: 'py-2 px-3 text-muted-foreground', render: (m) => m.email },
    { header: t.memberNumber, cellClass: 'py-2 px-3', render: (m) => m.memberNumber ?? '—' },
    { header: t.status, cellClass: 'py-2 px-3', render: (m) => <StatusBadge variant={m.status} /> },
    { header: t.joined, cellClass: 'py-2 px-3 text-muted-foreground', render: (m) => formatDate(m.joinDate) },
  ],
});

const trainersTab = (t: GymText): PeopleTabConfig<GymTrainerRow> => ({
  label: t.trainers,
  emptyText: t.noTrainers,
  columns: [
    { header: t.person, cellClass: 'py-2 px-3 font-medium', render: (c) => c.name },
    { header: t.specializations, cellClass: 'py-2 px-3 text-muted-foreground', render: (c) => (c.specializations ?? []).join(', ') || '—' },
    { header: t.activeClients, align: 'right', cellClass: 'py-2 px-3 text-end', render: (c) => c.activeMemberCount },
    { header: t.rating, align: 'right', cellClass: 'py-2 px-3 text-end', render: (c) => (c.rating ? c.rating.toFixed(1) : '—') },
    { header: t.status, cellClass: 'py-2 px-3', render: (c) => <StatusBadge variant={c.status} /> },
  ],
});

export function GymMembersTab({ gymId, count }: { gymId: string; count: number }) {
  return <PeopleTabCard {...membersTab(useGymText())} count={count} query={useGymMembers(gymId)} />;
}

export function GymTrainersTab({ gymId, count }: { gymId: string; count: number }) {
  return <PeopleTabCard {...trainersTab(useGymText())} count={count} query={useGymTrainers(gymId)} />;
}

export function GymStaffTab({ gymId, onAddStaff }: { gymId: string; onAddStaff: () => void }) {
  const t = useGymText();
  const { data, isLoading, isError } = useGymStaff(gymId);
  const staff = data?.data ?? [];
  const ui = uiText.use();
  return (
    <div className="rounded-xl border bg-card p-6 shadow-sm">
      <div className="flex items-center justify-between mb-4">
        <h3 className="text-sm font-semibold flex items-center gap-2">
          <Shield className="h-4 w-4" />
          {t.staff} ({staff.length})
        </h3>
        <ChangesOnly>
          <button
            onClick={onAddStaff}
            className="inline-flex items-center gap-2 rounded-lg bg-primary px-3 py-1.5 text-xs font-medium text-white hover:bg-primary/90"
          >
            <UserPlus className="h-4 w-4" /> {t.addStaff}
          </button>
        </ChangesOnly>
      </div>
      <PeopleTable
        isLoading={isLoading}
        isError={isError}
        isEmpty={staff.length === 0}
        emptyText={t.noStaff}
        head={
          <>
            <th className={TH_LEFT}>{t.person}</th>
            <th className={TH_LEFT}>{t.email}</th>
            <th className={TH_LEFT}>{t.role}</th>
            <th className={TH_LEFT}>{t.phone}</th>
          </>
        }
      >
        {staff.map((s) => (
          <tr key={s.id} className={ROW}>
            <td className="py-2 px-3 font-medium">{s.name}</td>
            <td className="py-2 px-3 text-muted-foreground">{s.email ?? '—'}</td>
            <td className="py-2 px-3 capitalize">{stateText(s.role, ui)}</td>
            <td className="py-2 px-3 text-start text-muted-foreground" dir="ltr">{s.phoneNumber ?? '—'}</td>
          </tr>
        ))}
      </PeopleTable>
    </div>
  );
}
