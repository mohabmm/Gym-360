'use client';

import type { ReactNode } from 'react';
import { CardSkeleton, formatDateTime } from '@gym360/ui';
import { Settings, Shield, Users, Rocket } from 'lucide-react';
import { LoadErrorBanner } from '@/components/plans/load-error-banner';
import { useAdminText } from '@/lib/admin-text';
import type { FirstPasswordSwitch, useSecuritySettings } from './use-security-settings';
import { usePlatformConfig, type PlatformConfig, type useReleaseSettings } from './use-settings-actions';
import { usePlatformText } from '@/lib/platform-text';

export const SETTINGS_TABS = ['Platform Config', 'Admin Team', 'Security', 'Release Automation'] as const;
export type SettingsTab = (typeof SETTINGS_TABS)[number];

const TAB_ICONS: Record<SettingsTab, typeof Settings> = {
  'Platform Config': Settings,
  'Admin Team': Users,
  Security: Shield,
  'Release Automation': Rocket,
};

const INPUT_CLASS = 'w-full h-9 rounded-lg border border-input bg-background px-3 text-sm';

function tabClass(isActive: boolean): string {
  const tone = isActive ? 'border-primary text-primary' : 'border-transparent text-muted-foreground hover:text-foreground';
  return `pb-3 text-sm font-medium transition-colors border-b-2 flex items-center gap-2 ${tone}`;
}

export function SettingsTabBar({ activeTab, onChange }: { activeTab: SettingsTab; onChange: (tab: SettingsTab) => void }) {
  const t = usePlatformText();
  return (
    <div className="overflow-x-auto border-b">
      <div className="flex w-max gap-6">
        {SETTINGS_TABS.map((tab) => {
          const Icon = TAB_ICONS[tab];
          return (
            <button key={tab} onClick={() => onChange(tab)} className={tabClass(activeTab === tab)}>
              <Icon className="h-4 w-4" />
              {t.tabs[tab]}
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
  const t = usePlatformText();
  const { config, isError, changes, change } = usePlatformConfig();
  const { saving } = useAdminText();
  if (isError) return <LoadErrorBanner message={t.configFailed} />;
  if (!config) return <CardSkeleton />;
  const text = (key: 'platformName' | 'defaultCurrency' | 'supportEmail', type = 'text') => (
    <input type={type} value={config[key]} onChange={(e) => change({ [key]: e.target.value })} className={INPUT_CLASS} />
  );
  return (
    <div className="rounded-xl border bg-card p-6 shadow-sm">
      <h3 className="text-sm font-semibold mb-4">{t.general}</h3>
      <div className="grid grid-cols-1 gap-4 sm:grid-cols-2">
        <LabeledField label={t.platformName}>{text('platformName')}</LabeledField>
        <LabeledField label={t.language}>
          <select value={config.defaultLanguage} onChange={(e) => change({ defaultLanguage: e.target.value })} className={INPUT_CLASS}>
            <option value="ar">{t.languages.ar}</option>
            <option value="en">{t.languages.en}</option>
          </select>
        </LabeledField>
        <LabeledField label={t.currency}>{text('defaultCurrency')}</LabeledField>
        <LabeledField label={t.supportEmail}>{text('supportEmail', 'email')}</LabeledField>
      </div>
      <button
        onClick={() => onSave(changes)}
        disabled={busy || Object.keys(changes).length === 0}
        className="mt-4 rounded-lg bg-primary px-4 py-2 text-sm font-medium text-white hover:bg-primary/90 disabled:opacity-50"
      >
        {busy ? saving : t.saveChanges}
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
      className={`relative inline-flex h-6 w-11 shrink-0 items-center rounded-full transition-colors ${on ? 'bg-emerald-500' : 'bg-gray-300'}`}
    >
      <span className={`inline-block h-4 w-4 transform rounded-full bg-white transition ${on ? 'translate-x-6 rtl:-translate-x-6' : 'translate-x-1 rtl:-translate-x-1'}`} />
    </button>
  );
}

const FIRST_PASSWORD_SWITCHES: FirstPasswordSwitch[] = ['ownFirstPassword', 'canSkipNewPassword'];

function FirstPasswordCard({ saved, isError, toggle }: ReturnType<typeof useSecuritySettings>) {
  const t = usePlatformText();
  if (isError) return <LoadErrorBanner message={t.switchesFailed} />;
  if (!saved) return <CardSkeleton />;
  return (
    <div className="rounded-xl border bg-card p-6 shadow-sm">
      <h3 className="text-sm font-semibold mb-2">{t.firstPasswords}</h3>
      {FIRST_PASSWORD_SWITCHES.map((which) => (
        <div key={which} className="flex items-center justify-between gap-6 border-b py-3 last:border-b-0">
          <div>
            <p className="text-sm font-medium">{t[which].label}</p>
            <p className="text-xs text-muted-foreground">{t[which].does} <span className="font-medium text-foreground">{t[which].atProduction}</span></p>
          </div>
          <ToggleSwitch on={saved[which]} onToggle={() => toggle(which)} ariaLabel={t[which].label} />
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
  const t = usePlatformText();
  return (
    <div className="rounded-xl border bg-card p-6 shadow-sm">
      <h3 className="text-sm font-semibold mb-2">{t.adminSignIn}</h3>
      <p className="text-sm text-muted-foreground">
        {t.adminSignInHint}
      </p>
    </div>
  );
}

export function ReleaseAutomationTab({ saved, isError, toggleAndroidAutoPublish }: ReturnType<typeof useReleaseSettings>) {
  const t = usePlatformText();
  if (isError) return <LoadErrorBanner message={t.releaseFailed} />;
  if (!saved) return <CardSkeleton />;
  return (
    <div className="rounded-xl border bg-card p-6 shadow-sm">
      <h3 className="text-sm font-semibold mb-4">{t.releases}</h3>
      <div className="flex items-center justify-between gap-6 py-3">
        <div>
          <p className="text-sm font-medium">{t.autoPublish}</p>
          <p className="text-xs text-muted-foreground">
            {t.autoPublishHint}
          </p>
        </div>
        <ToggleSwitch on={saved.androidInternalAutoPublish} onToggle={toggleAndroidAutoPublish} ariaLabel={t.autoPublishSwitch} />
      </div>
      <p className="text-xs text-muted-foreground">
        {saved.updatedAt ? t.lastChanged(formatDateTime(saved.updatedAt)) : t.neverChanged}
        {' '}{t.iosNote}
      </p>
    </div>
  );
}
