'use client';

import { StatusBadge, formatDate } from '@gym360/ui';
import type { AdminUser } from '@gym360/ui';
import { type ColumnDef } from '@tanstack/react-table';
import { ChangesOnly } from '@/components/changes-only';
import { UserRowActions } from './user-row-actions';
import { fullName, initials } from '@/lib/person';
import type { UserText } from '@/lib/users-text';
import type { UserActions } from './use-user-actions';

function UserGymsCell({ gyms }: { gyms: NonNullable<AdminUser['gyms']> }) {
  if (gyms.length === 0) {
    return <span className="text-xs text-muted-foreground">—</span>;
  }
  return (
    <div className="flex flex-wrap gap-1">
      {gyms.map((g) => (
        <span
          key={g.id}
          className="inline-flex items-center rounded-md border border-border bg-muted px-2 py-0.5 text-xs"
          title={g.name}
        >
          {g.name || g.id.slice(0, 8)}
        </span>
      ))}
    </div>
  );
}

/** Column definitions for the Super Admin Users table. */
export function buildUserColumns(actions: UserActions, t: UserText): ColumnDef<AdminUser, unknown>[] {
  return [
    {
      id: 'name',
      accessorFn: (u) => `${u.firstName} ${u.lastName} ${u.firstNameAr ?? ''} ${u.lastNameAr ?? ''}`.trim(),
      header: t.name,
      cell: ({ row }) => (
        <div className="flex items-center gap-3">
          <div className="h-8 w-8 shrink-0 rounded-full bg-primary/10 flex items-center justify-center text-xs font-bold text-primary">
            {initials(row.original)}
          </div>
          <div>
            <p className="font-medium">{fullName(row.original)}</p>
            <p className="text-xs text-muted-foreground">{row.original.firstNameAr} {row.original.lastNameAr}</p>
          </div>
        </div>
      ),
    },
    { accessorKey: 'email', header: t.email },
    {
      accessorKey: 'role',
      header: t.role,
      cell: ({ row }) => (
        <div className="flex items-center gap-1.5">
          <StatusBadge variant={row.original.role === 'platform_admin' ? (row.original.adminRole ?? 'default') : row.original.role} />
        </div>
      ),
    },
    {
      id: 'gyms',
      header: t.gym,
      cell: ({ row }) => <UserGymsCell gyms={row.original.gyms ?? []} />,
    },
    {
      accessorKey: 'status',
      header: t.status,
      cell: ({ row }) => <StatusBadge variant={row.original.status} dot />,
    },
    {
      accessorKey: 'createdAt',
      header: t.joined,
      cell: ({ row }) => formatDate(row.original.createdAt),
    },
    {
      accessorKey: 'lastLoginAt',
      header: t.lastLogin,
      cell: ({ row }) => row.original.lastLoginAt ? formatDate(row.original.lastLoginAt) : <span className="text-muted-foreground">{t.noLogin}</span>,
    },
    {
      id: 'actions',
      header: '',
      cell: ({ row }) => <ChangesOnly><UserRowActions user={row.original} actions={actions} /></ChangesOnly>,
    },
  ];
}
