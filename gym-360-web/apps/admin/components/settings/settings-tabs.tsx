'use client';

import type { ReactNode } from 'react';
import { CardSkeleton, StatusBadge, formatDateTime } from '@gym360/ui';
import { Settings, Shield, Users, Lock, Rocket } from 'lucide-react';
import { LoadErrorBanner } from '@/components/plans/load-error-banner';
import type { FirstPasswordSwitch, useSecuritySettings } from './use-security-settings';
import { usePlatformConfig, type PlatformConfig, type useReleaseSettings } from './use-settings-actions';

export const SETTINGS_TABS = ['Platform Config', 'Admin Team', 'Security', 'Release Automation', 'PDPL Compliance'] as const;
export type SettingsTab = (typeof SETTINGS_TABS)[number];

const TAB_ICONS: Record<SettingsTab, typeof Settings> = {
  'Platform Config': Settings,
  'Admin Team': Users,
  Security: Shield,
  'Release Automation': Rocket,
  'PDPL Compliance': Lock,
};

const INPUT_CLASS = 'w-full h-9 rounded-lg border border-input bg-background px-3 text-sm';

function tabClass(isActive: boolean): string {
  const tone = isActive ? 'border-primary text-primary' : 'border-transparent text-muted-foreground hover:text-foreground';
  return `pb-3 text-sm font-medium transition-colors border-b-2 flex items-center gap-2 ${tone}`;
}

export function SettingsTabBar({ activeTab, onChange }: { activeTab: SettingsTab; onChange: (tab: SettingsTab) => void }) {
  return (
    <div className="border-b">
      <div className="flex gap-6">
        {SETTINGS_TABS.map((tab) => {
          const Icon = TAB_ICONS[tab];
          return (
            <button key={tab} onClick={() => onChange(tab)} className={tabClass(activeTab === tab)}>
              <Icon className="h-4 w-4" />
              {tab}
            </button>
          );
        })}
      </div>
    </div>
  );
}

export function LabeledField({ label, children }: { label: string; children: ReactNode }) {
  return (
    <div>
      <label className="block text-sm font-medium mb-1.5">{label}</label>
      {children}
    </div>
  );
}

interface PlatformConfigTabProps {
  busy: boolean;
  onSave: (changes: Partial<PlatformConfig>) => void;
}

export function PlatformConfigTab({ busy, onSave }: PlatformConfigTabProps) {
  const { config, isError, changes, change } = usePlatformConfig();
  if (isError) return <LoadErrorBanner message="Could not load the platform's details, so they cannot be changed now." />;
  if (!config) return <CardSkeleton />;
  const text = (key: 'platformName' | 'defaultCurrency' | 'supportEmail', type = 'text') => (
    <input type={type} value={config[key]} onChange={(e) => change({ [key]: e.target.value })} className={INPUT_CLASS} />
  );
  return (
    <div className="rounded-xl border bg-card p-6 shadow-sm">
      <h3 className="text-sm font-semibold mb-4">General</h3>
      <div className="grid grid-cols-2 gap-4">
        <LabeledField label="Platform Name">{text('platformName')}</LabeledField>
        <LabeledField label="Default Language">
          <select value={config.defaultLanguage} onChange={(e) => change({ defaultLanguage: e.target.value })} className={INPUT_CLASS}>
            <option value="ar">Arabic</option>
            <option value="en">English</option>
          </select>
        </LabeledField>
        <LabeledField label="Default Currency">{text('defaultCurrency')}</LabeledField>
        <LabeledField label="Support Email">{text('supportEmail', 'email')}</LabeledField>
      </div>
      <button
        onClick={() => onSave(changes)}
        disabled={busy || Object.keys(changes).length === 0}
        className="mt-4 rounded-lg bg-primary px-4 py-2 text-sm font-medium text-white hover:bg-primary/90 disabled:opacity-50"
      >
        {busy ? 'Saving...' : 'Save Changes'}
      </button>
    </div>
  );
}

function ToggleSwitch({ on, onToggle, ariaLabel }: { on: boolean; onToggle: () => void; ariaLabel: string }) {
  return (
    <button
      onClick={onToggle}
      aria-label={ariaLabel}
      aria-pressed={on}
      className={`relative inline-flex h-6 w-11 items-center rounded-full transition-colors ${on ? 'bg-emerald-500' : 'bg-gray-300'}`}
    >
      <span className={`inline-block h-4 w-4 transform rounded-full bg-white transition ${on ? 'translate-x-6' : 'translate-x-1'}`} />
    </button>
  );
}

const FIRST_PASSWORD_SWITCHES: { which: FirstPasswordSwitch; label: string; does: string; atProduction: string }[] = [
  {
    which: 'ownFirstPassword',
    label: 'New people start with a password of their own',
    does: 'Off: everybody a gym adds starts with the same first password. On: each one gets a random password, shown to whoever adds them. A new password for somebody who lost theirs is always a random one.',
    atProduction: 'For real gyms: on.',
  },
  {
    which: 'canSkipNewPassword',
    label: 'The new-password screen can be skipped',
    does: 'On: at the first sign-in people may skip choosing their own password. Off: they choose one before anything else, also those who skipped before. Versions of the phone apps from before this screen existed never show it: those people are asked once they update.',
    atProduction: 'For real gyms: off.',
  },
];

function FirstPasswordCard({ saved, isError, toggle }: ReturnType<typeof useSecuritySettings>) {
  if (isError) return <LoadErrorBanner message="Could not load the password switches." />;
  if (!saved) return <CardSkeleton />;
  return (
    <div className="rounded-xl border bg-card p-6 shadow-sm">
      <h3 className="text-sm font-semibold mb-2">First passwords, in every gym</h3>
      {FIRST_PASSWORD_SWITCHES.map(({ which, label, does, atProduction }) => (
        <div key={which} className="flex items-center justify-between gap-6 border-b py-3 last:border-b-0">
          <div>
            <p className="text-sm font-medium">{label}</p>
            <p className="text-xs text-muted-foreground">{does} <span className="font-medium text-foreground">{atProduction}</span></p>
          </div>
          <ToggleSwitch on={saved[which]} onToggle={() => toggle(which)} ariaLabel={label} />
        </div>
      ))}
    </div>
  );
}

/** Only switches the server acts on: ones that saved a wish were here before, and an admin would have trusted them. */
export function SecurityTab(firstPassword: ReturnType<typeof useSecuritySettings>) {
  return (
    <div className="space-y-6">
      <FirstPasswordCard {...firstPassword} />
      <AdminSignInCard />
    </div>
  );
}

function AdminSignInCard() {
  return (
    <div className="rounded-xl border bg-card p-6 shadow-sm">
      <h3 className="text-sm font-semibold mb-2">Admin sign-in</h3>
      <p className="text-sm text-muted-foreground">
        Admins sign in with an email and a password. Two-factor sign-in and a list of allowed addresses are not built yet, so choose strong passwords and remove
        admins who left from the Admin Team.
      </p>
    </div>
  );
}

export function ReleaseAutomationTab({ saved, isError, toggleAndroidAutoPublish }: ReturnType<typeof useReleaseSettings>) {
  if (isError) return <LoadErrorBanner message="Could not load the release settings." />;
  if (!saved) return <CardSkeleton />;
  return (
    <div className="rounded-xl border bg-card p-6 shadow-sm">
      <h3 className="text-sm font-semibold mb-4">Mobile Release Automation</h3>
      <div className="flex items-center justify-between py-3">
        <div>
          <p className="text-sm font-medium">Auto-publish Android to Google Play Internal testing</p>
          <p className="text-xs text-muted-foreground">
            Every merge to develop builds the Staff, Member and Trainer Android apps and uploads them to the Internal testing track. Production is never touched.
          </p>
        </div>
        <ToggleSwitch on={saved.androidInternalAutoPublish} onToggle={toggleAndroidAutoPublish} ariaLabel="Toggle Android auto-publish to internal testing" />
      </div>
      <p className="text-xs text-muted-foreground">
        {saved.updatedAt ? `Last changed ${formatDateTime(saved.updatedAt)}` : 'On by default — never changed.'}
        {' '}iOS TestFlight uploads are not affected by this switch.
      </p>
    </div>
  );
}

const PDPL_ITEMS: { label: string; status: string }[] = [
  { label: 'Consent Tracking', status: 'Compliant' },
  { label: 'Data Export (My Data)', status: 'Enabled' },
  { label: 'Account Deletion', status: 'Enabled' },
  { label: 'Encryption at Rest (TDE)', status: 'Active' },
  { label: 'Data Retention Policy', status: 'Configured' },
  { label: 'Audit Logging', status: 'Active' },
];

export function PdplComplianceTab() {
  return (
    <div className="rounded-xl border bg-card p-6 shadow-sm">
      <h3 className="text-sm font-semibold mb-4 flex items-center gap-2">
        <Shield className="h-4 w-4 text-primary" />
        Egypt PDPL Compliance Status
      </h3>
      <div className="grid grid-cols-2 gap-4">
        {PDPL_ITEMS.map((item) => (
          <div key={item.label} className="flex items-center justify-between py-3 border-b">
            <span className="text-sm">{item.label}</span>
            <StatusBadge variant="active" label={item.status} />
          </div>
        ))}
      </div>
    </div>
  );
}
