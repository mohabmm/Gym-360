'use client';

import { StatusBadge, DataTable, Modal, type AdminUser } from '@gym360/ui';
import { type ColumnDef } from '@tanstack/react-table';
import { Plus, Trash2 } from 'lucide-react';
import { useAdminText } from '@/lib/admin-text';
import { fullName, initials } from '@/lib/person';
import { LabeledField } from './settings-tabs';
import { isAdminFormComplete, type AdminRole, type AddAdminForm, type SettingsActions } from './use-settings-actions';
import { usePlatformText, type PlatformText } from '@/lib/platform-text';

const INPUT_CLASS = 'w-full h-9 rounded-lg border border-input bg-background px-3 text-sm';

function adminColumns(onRemove: (admin: AdminUser) => void, t: PlatformText): ColumnDef<AdminUser, unknown>[] {
  return [
    {
      accessorKey: 'firstName',
      header: t.name,
      cell: ({ row }) => (
        <div className="flex items-center gap-3">
          <div className="h-8 w-8 rounded-full bg-primary/10 flex items-center justify-center text-xs font-bold text-primary">
            {initials(row.original)}
          </div>
          <div>
            <p className="font-medium">{fullName(row.original)}</p>
            <p className="text-xs text-muted-foreground">{row.original.email}</p>
          </div>
        </div>
      ),
    },
    {
      accessorKey: 'adminRole',
      header: t.role,
      cell: ({ row }) =>
        row.original.adminRole ? (
          <StatusBadge variant={row.original.adminRole} />
        ) : (
          <span className="text-xs text-muted-foreground">—</span>
        ),
    },
    {
      accessorKey: 'status',
      header: t.status,
      cell: ({ row }) => <StatusBadge variant={row.original.status} dot />,
    },
    {
      id: 'actions',
      header: '',
      cell: ({ row }) => (
        <div className="flex items-center gap-1">
          {!row.original.isYou && (
            <button
              onClick={() => onRemove(row.original)}
              aria-label={t.removeWho(fullName(row.original))}
              className="p-1.5 rounded-lg hover:bg-muted text-muted-foreground hover:text-red-500"
            >
              <Trash2 className="h-3.5 w-3.5" />
            </button>
          )}
        </div>
      ),
    },
  ];
}

function AddAdminModal({ actions }: { actions: SettingsActions }) {
  const t = usePlatformText();
  const { busy, showAddAdmin, setShowAddAdmin, addAdminForm: form, setAddAdminForm, addAdmin } = actions;
  const { cancel } = useAdminText();
  const set = <K extends keyof AddAdminForm>(key: K) => (value: AddAdminForm[K]) =>
    setAddAdminForm((f) => ({ ...f, [key]: value }));

  return (
    <Modal
      open={showAddAdmin}
      onClose={() => setShowAddAdmin(false)}
      title={t.addAdminTitle}
      size="md"
      footer={
        <>
          <button onClick={() => setShowAddAdmin(false)} className="rounded-lg border px-4 py-2 text-sm font-medium hover:bg-muted">{cancel}</button>
          <button
            onClick={addAdmin}
            disabled={busy || !isAdminFormComplete(form)}
            className="rounded-lg bg-primary px-4 py-2 text-sm font-medium text-white hover:bg-primary/90 disabled:opacity-50"
          >
            {busy ? t.adding : t.addAdmin}
          </button>
        </>
      }
    >
      <div className="space-y-4">
        <div className="grid grid-cols-1 gap-3 sm:grid-cols-2">
          <LabeledField label={t.firstName}>
            <input type="text" value={form.firstName} onChange={(e) => set('firstName')(e.target.value)} className={INPUT_CLASS} />
          </LabeledField>
          <LabeledField label={t.lastName}>
            <input type="text" value={form.lastName} onChange={(e) => set('lastName')(e.target.value)} className={INPUT_CLASS} />
          </LabeledField>
        </div>
        <LabeledField label={t.email}>
          <input type="email" value={form.email} onChange={(e) => set('email')(e.target.value)} className={INPUT_CLASS} />
        </LabeledField>
        <LabeledField label={t.password}>
          <input
            type="text"
            value={form.password}
            onChange={(e) => set('password')(e.target.value)}
            className={INPUT_CLASS}
          />
        </LabeledField>
        <LabeledField label={t.role}>
          <select value={form.adminRole} onChange={(e) => set('adminRole')(e.target.value as AdminRole)} className={INPUT_CLASS}>
            {Object.entries(t.roles).map(([role, name]) => <option key={role} value={role}>{name}</option>)}
          </select>
        </LabeledField>
      </div>
    </Modal>
  );
}

export function AdminTeamTab({ adminUsers, actions }: { adminUsers: AdminUser[]; actions: SettingsActions }) {
  const t = usePlatformText();
  return (
    <div className="space-y-4">
      <div className="flex flex-wrap items-center justify-between gap-3">
        <p className="text-sm text-muted-foreground">
          {t.teamHint}
        </p>
        <button
          onClick={() => actions.setShowAddAdmin(true)}
          className="inline-flex items-center gap-2 rounded-lg bg-primary px-4 py-2 text-sm font-medium text-white hover:bg-primary/90"
        >
          <Plus className="h-4 w-4" /> {t.addAdmin}
        </button>
      </div>
      <DataTable data={adminUsers} columns={adminColumns(actions.setDeleteAdmin, t)} />
      <AddAdminModal actions={actions} />
    </div>
  );
}
