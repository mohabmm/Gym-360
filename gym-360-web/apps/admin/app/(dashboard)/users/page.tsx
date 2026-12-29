'use client';

import { useState, useMemo } from 'react';
import { PageHeader, DataTable } from '@gym360/ui';
import { Filter, AlertCircle, UserPlus } from 'lucide-react';
import { useAdminUsers } from '@/lib/hooks';
import { useUserActions } from '@/components/users/use-user-actions';
import { UserActionModals } from '@/components/users/user-action-modals';
import { AddGymOwnerModal } from '@/components/users/add-gym-owner-modal';
import { LoadErrorBanner } from '@/components/plans/load-error-banner';
import { ChangesOnly } from '@/components/changes-only';
import { buildUserColumns } from '@/components/users/user-columns';
import { TableSkeleton } from '@gym360/ui';
import type { AdminUser } from '@gym360/ui';
import { useUserText } from '@/lib/users-text';

export default function UsersPage() {
  const t = useUserText();
  const [roleFilter, setRoleFilter] = useState('all');
  const [statusFilter, setStatusFilter] = useState('all');
  const userActions = useUserActions();

  const [showOwnerModal, setShowOwnerModal] = useState(false);
  const columns = buildUserColumns(userActions, t);

  const { data: usersData, isLoading, isError } = useAdminUsers();
  const allUsers = usersData?.data ?? [];

  const filteredUsers = useMemo<AdminUser[]>(
    () => allUsers.filter((user) => matchesFilter(roleFilter, user.role) && matchesFilter(statusFilter, user.status)),
    [allUsers, roleFilter, statusFilter],
  );

  return (
    <div className="space-y-6">
      <PageHeader
        title={t.title}
        description={usersData ? t.count(allUsers.length) : undefined}
        actions={
          <ChangesOnly>
            <button
              onClick={() => setShowOwnerModal(true)}
              className="inline-flex items-center gap-2 rounded-lg bg-primary px-3 py-2 text-sm font-medium text-primary-foreground hover:bg-primary/90"
            >
              <UserPlus className="h-4 w-4" />
              {t.addOwner}
            </button>
          </ChangesOnly>
        }
      />

      {!userActions.pending && <ActionErrorBanner message={userActions.error} onDismiss={userActions.clearError} />}

      <UserActionModals actions={userActions} />

      <div className="flex flex-wrap items-center gap-3">
        <Filter className="h-4 w-4 text-muted-foreground" />
        <FilterSelect value={roleFilter} onChange={setRoleFilter} all={t.allRoles} names={t.roles} />
        <FilterSelect value={statusFilter} onChange={setStatusFilter} all={t.allStatuses} names={t.statuses} />
      </div>

      <UsersTable isError={isError} isLoading={isLoading}>
        <DataTable
          data={filteredUsers}
          columns={columns}
          searchPlaceholder={t.search}
          enableExport
        />
      </UsersTable>

      <AddGymOwnerModal open={showOwnerModal} onClose={() => setShowOwnerModal(false)} />
    </div>
  );
}

const matchesFilter = (filter: string, value: string) => filter === 'all' || value === filter;

function FilterSelect({ value, onChange, all, names }: { value: string; onChange: (value: string) => void; all: string; names: Record<string, string> }) {
  return (
    <select value={value} onChange={(e) => onChange(e.target.value)} className="h-9 rounded-lg border border-input bg-background px-3 text-sm">
      <option value="all">{all}</option>
      {Object.entries(names).map(([key, name]) => <option key={key} value={key}>{name}</option>)}
    </select>
  );
}

function ActionErrorBanner({ message, onDismiss }: { message: string | null; onDismiss: () => void }) {
  if (!message) return null;
  return (
    <div className="flex items-center gap-2 rounded-lg border border-red-200 bg-red-50 px-4 py-2 text-sm text-red-700">
      <AlertCircle className="h-4 w-4 shrink-0" />
      {message}
      <button onClick={onDismiss} className="ms-auto text-red-400 hover:text-red-600">✕</button>
    </div>
  );
}

function UsersTable({ isError, isLoading, children }: { isError: boolean; isLoading: boolean; children: React.ReactNode }) {
  const t = useUserText();
  if (isError) return <LoadErrorBanner message={t.listFailed} />;
  if (isLoading) return <TableSkeleton rows={8} columns={6} />;
  return <>{children}</>;
}
