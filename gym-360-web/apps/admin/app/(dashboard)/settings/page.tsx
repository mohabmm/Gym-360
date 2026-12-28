'use client';

import { useState } from 'react';
import { PageHeader, ConfirmModal } from '@gym360/ui';
import { useAdminUsers } from '@/lib/hooks';
import { useSecuritySettings } from '@/components/settings/use-security-settings';
import { useReleaseSettings, useSettingsActions, useSettingsToasts } from '@/components/settings/use-settings-actions';
import {
  PdplComplianceTab,
  PlatformConfigTab,
  ReleaseAutomationTab,
  SecurityTab,
  SettingsTabBar,
  type SettingsTab,
} from '@/components/settings/settings-tabs';
import { LoadErrorBanner } from '@/components/plans/load-error-banner';
import { AdminTeamTab } from '@/components/settings/admin-team-tab';

function Toast({ toast }: Pick<ReturnType<typeof useSettingsToasts>, 'toast'>) {
  if (!toast) return null;
  return (
    <div role={toast.refused ? 'alert' : 'status'} className={`fixed top-4 right-4 z-[60] rounded-lg ${toast.refused ? 'bg-red-600' : 'bg-emerald-600'} px-4 py-2 text-sm font-medium text-white shadow-lg`}>
      {toast.text}
    </div>
  );
}

export default function SettingsPage() {
  const [activeTab, setActiveTab] = useState<SettingsTab>('Platform Config');
  const toasts = useSettingsToasts();
  const release = useReleaseSettings(toasts);
  const security = useSecuritySettings(toasts);
  const actions = useSettingsActions(toasts);
  const { data: adminUsersData, isError: teamError } = useAdminUsers();
  const adminUsers = (adminUsersData?.data ?? []).filter(
    (u) => u.role === 'admin' || u.role === 'platform_admin',
  );
  const { deleteAdmin } = actions;

  return (
    <div className="space-y-6">
      <Toast toast={toasts.toast} />
      <PageHeader
        title="Settings"
        description="Platform configuration and administration"
      />

      {/* Tabs */}
      <SettingsTabBar activeTab={activeTab} onChange={setActiveTab} />

      {activeTab === 'Platform Config' && <PlatformConfigTab busy={actions.busy} onSave={actions.savePlatformConfig} />}

      {activeTab === 'Admin Team' &&
        (teamError ? <LoadErrorBanner message="Could not load the admin team." /> : <AdminTeamTab adminUsers={adminUsers} actions={actions} />)}

      {activeTab === 'Security' && <SecurityTab {...security} />}

      {activeTab === 'Release Automation' && <ReleaseAutomationTab {...release} />}

      <ConfirmModal
        open={!!deleteAdmin}
        onClose={() => actions.setDeleteAdmin(null)}
        onConfirm={actions.removeAdmin}
        title="Remove Admin User"
        description={`Remove ${deleteAdmin?.firstName ?? ''} ${deleteAdmin?.lastName ?? ''} from the admin team? They will immediately lose access to the admin dashboard.`}
        confirmLabel="Remove"
        variant="danger"
        isLoading={actions.busy}
      />

      {activeTab === 'PDPL Compliance' && <PdplComplianceTab />}
    </div>
  );
}
