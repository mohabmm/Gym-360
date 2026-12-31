'use client';

import { StatusBadge, stateText, uiText, type Gym } from '@gym360/ui';
import { Edit, Pause, Play, Trash2, AlertCircle } from 'lucide-react';
import { GYM_DETAIL_TABS, type GymDetailTab, type GymPlanSummary } from '@/lib/gym-detail';
import { planNameIn, useAdminText } from '@/lib/admin-text';
import { useGymText } from '@/lib/gyms-text';

/** Why the last action was refused. Fixed above any open window: under one it could not be read. */
export function ActionErrorBanner({ message, onDismiss }: { message: string | null; onDismiss: () => void }) {
  const { dismiss } = useAdminText();
  if (!message) return null;
  return (
    <div role="alert" className="fixed left-1/2 top-[calc(1rem+var(--net-line,0px))] z-[60] flex w-[min(92vw,36rem)] -translate-x-1/2 items-center gap-3 rounded-xl border border-red-200 bg-red-50 px-4 py-3 shadow-lg dark:border-red-800 dark:bg-red-950">
      <AlertCircle className="h-5 w-5 text-red-500 shrink-0" />
      <p className="text-sm text-red-700 dark:text-red-400">{message}</p>
      <button onClick={onDismiss} aria-label={dismiss} className="ms-auto text-red-400 hover:text-red-600 text-lg leading-none">×</button>
    </div>
  );
}

interface GymHeaderActionsProps {
  status: Gym['status'];
  onEdit: () => void;
  onSuspend: () => void;
  onReactivate: () => void;
  onDelete: () => void;
}

export function GymHeaderActions({ status, onEdit, onSuspend, onReactivate, onDelete }: GymHeaderActionsProps) {
  const t = useGymText();
  return (
    <div className="flex flex-wrap items-center gap-2">
      <button
        onClick={onEdit}
        className="inline-flex items-center gap-2 rounded-lg border px-3 py-2 text-sm font-medium hover:bg-accent"
      >
        <Edit className="h-4 w-4" /> {t.edit}
      </button>
      {status === 'active' && (
        <button
          onClick={onSuspend}
          className="inline-flex items-center gap-2 rounded-lg border border-amber-200 bg-amber-50 px-3 py-2 text-sm font-medium text-amber-700 hover:bg-amber-100"
        >
          <Pause className="h-4 w-4" /> {t.suspend}
        </button>
      )}
      {(status === 'suspended' || status === 'terminated') && (
        <button
          onClick={onReactivate}
          className="inline-flex items-center gap-2 rounded-lg bg-emerald-600 px-3 py-2 text-sm font-medium text-white hover:bg-emerald-700"
        >
          <Play className="h-4 w-4" /> {t.reactivate}
        </button>
      )}
      <button
        onClick={onDelete}
        className="inline-flex items-center gap-2 rounded-lg border border-red-200 bg-red-50 px-3 py-2 text-sm font-medium text-red-700 hover:bg-red-100 dark:border-red-800 dark:bg-red-950/30 dark:text-red-400"
      >
        <Trash2 className="h-4 w-4" /> {t.delete}
      </button>
    </div>
  );
}

export function GymStatusBadges({ gym, summary }: { gym: Gym; summary: GymPlanSummary }) {
  const t = useGymText();
  const [ui, common] = [uiText.use(), useAdminText()];
  return (
    <div className="flex flex-wrap items-center gap-3">
      <StatusBadge variant={gym.status} dot label={t.statusIs(stateText(gym.status, ui))} />
      <StatusBadge variant={summary.planNameLower} label={t.planIs(planNameIn(summary.planLabel, common))} />
      <StatusBadge variant={gym.paymentStatus} label={t.paymentIs(stateText(gym.paymentStatus, ui))} />
    </div>
  );
}

const tabClass = (isActive: boolean) =>
  `pb-3 text-sm font-medium transition-colors border-b-2 ${
    isActive ? 'border-primary text-primary' : 'border-transparent text-muted-foreground hover:text-foreground'
  }`;

export function GymTabBar({ activeTab, onChange }: { activeTab: GymDetailTab; onChange: (tab: GymDetailTab) => void }) {
  const t = useGymText();
  return (
    <div className="overflow-x-auto border-b">
      <div className="flex w-max gap-6">
        {GYM_DETAIL_TABS.map((tab) => (
          <button key={tab} onClick={() => onChange(tab)} className={tabClass(activeTab === tab)}>
            {t.tabs[tab]}
          </button>
        ))}
      </div>
    </div>
  );
}
