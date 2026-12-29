import type { ReactNode } from 'react';
import type { ColumnDef } from '@tanstack/react-table';
import { formatPrice, type MemberListItem } from '@gym360/ui';
import { DeletedMark } from '@/components/members/DeletedAccount';
import { isDeleted } from '@/lib/deleted-account';
import { FEW_LEFT, type MemberTraining } from '@/lib/member-training';
import type { MemberText } from '@/lib/members-text';

interface Shown {
  /** Null in a gym without packages: no columns about them. */
  training: Map<string, MemberTraining> | null;
  status: ((member: MemberListItem) => ReactNode) | null;
  date: (iso: string) => string;
}

type Column = ColumnDef<MemberListItem, unknown>;

const initials = (name: string) => name.split(' ').map((part) => part[0]).join('').slice(0, 2);

function NameCell({ member }: { member: MemberListItem }) {
  return (
    <div className="flex items-center gap-3">
      <div className="h-9 w-9 shrink-0 rounded-full bg-primary/10 flex items-center justify-center text-xs font-bold text-primary">{initials(member.name)}</div>
      <div>
        <p className="font-medium" dir="auto">{member.name}</p>
        {isDeleted(member) && <DeletedMark />}
      </div>
    </div>
  );
}

const SHORT = 'inline-block rounded-full bg-amber-100 px-2 py-0.5 text-xs font-semibold text-amber-800 dark:bg-amber-950 dark:text-amber-200';

function SessionsLeft({ training }: { training: MemberTraining | undefined }) {
  if (!training?.sessionsBought) return <span className="text-muted-foreground">—</span>;
  const isLow = training.sessionsLeft <= FEW_LEFT && training.sessionsLeft < training.sessionsBought;
  return <span className={isLow ? SHORT : 'font-medium'}>{training.sessionsLeft}</span>;
}

const trainingColumns = (t: MemberText, training: Map<string, MemberTraining>): Column[] => [
  { id: 'coach', header: t.coach, cell: ({ row }) => training.get(row.original.id)?.coach || '—' },
  { id: 'sessionsLeft', header: t.sessionsLeft, cell: ({ row }) => <SessionsLeft training={training.get(row.original.id)} /> },
  {
    id: 'owes',
    header: t.owes,
    cell: ({ row }) => {
      const owes = training.get(row.original.id)?.owes ?? 0;
      return owes > 0 ? <span className={SHORT}>{formatPrice(owes)}</span> : <span className="text-muted-foreground">—</span>;
    },
  },
];

/** The members' list: who, their phone, and what the desk works with (coach, sessions left, money to come). */
export function memberColumns(t: MemberText, { training, status, date }: Shown): Column[] {
  return [
    { accessorKey: 'name', header: t.name, cell: ({ row }) => <NameCell member={row.original} /> },
    { accessorKey: 'phone', header: t.phone, cell: ({ row }) => <span dir="ltr">{row.original.phone}</span> },
    { accessorKey: 'section', header: t.floor, cell: ({ row }) => t.floors[row.original.section] ?? row.original.section },
    ...(training ? trainingColumns(t, training) : []),
    ...(status ? [{ accessorKey: 'status', header: t.status, cell: ({ row }) => status(row.original) } satisfies Column] : []),
    { accessorKey: 'joinDate', header: t.joined, cell: ({ row }) => date(row.original.joinDate) },
  ];
}
