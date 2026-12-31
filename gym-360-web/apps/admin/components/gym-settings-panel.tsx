'use client';

import { useRef, useState, type ReactNode } from 'react';
import { useQuery } from '@tanstack/react-query';
import { CardSkeleton, StatusBadge, WeekHours, apiPut, DEFAULT_HOURS, GYMS as GYMS_ENDPOINTS, toOperatingHours } from '@gym360/ui';
import { Clock, Shield, Users, CalendarDays, Plus, Trash2, Save, type LucideIcon } from 'lucide-react';
import {
  DEFAULT_POLICY,
  DEFAULT_SECTIONS,
  SECTION_TYPES,
  fetchGymSettings,
  newSeasonalOverride,
  type LoadedGymSettings,
  type SectionType,
  type SeasonalOverride,
  type SessionPolicy,
  NOSHOW_ACTIONS,
  sameOverrides,
} from '@/lib/gym-settings';
import { errorMessage } from '@/lib/gym-detail';
import { showFor } from '@/lib/show-for';
import { LoadErrorBanner } from '@/components/plans/load-error-banner';
import { useAdminText } from '@/lib/admin-text';
import { useGymText, type GymText } from '@/lib/gyms-text';

type Notice = { text: string; refused: boolean };

/** Saves one card at a time and shows, for a moment, how it went. */
function useCardSave() {
  const { saveFailed } = useAdminText();
  const [notice, setNotice] = useState<Notice | null>(null);
  const [savingKey, setSavingKey] = useState<string | null>(null);

  const say = (next: Notice) => showFor(setNotice, next, next.refused ? 5000 : 2500);

  /** Saves one card and says how it went; false when the server refused. */
  const save = async (key: string, request: () => Promise<unknown>, done: string) => {
    setSavingKey(key);
    try {
      await request();
      say({ text: done, refused: false });
      return true;
    } catch (err) {
      say({ text: errorMessage(err, saveFailed), refused: true });
      return false;
    } finally {
      setSavingKey(null);
    }
  };

  return { notice, savingKey, save };
}

function SaveNotice({ notice }: { notice: Notice | null }) {
  if (!notice) return null;
  return (
    <div
      role={notice.refused ? 'alert' : 'status'}
      className={`fixed top-[calc(1rem+var(--net-line,0px))] end-4 z-50 rounded-lg ${notice.refused ? 'bg-red-600' : 'bg-emerald-600'} px-4 py-2 text-sm font-medium text-white shadow-lg`}
    >
      {notice.text}
    </div>
  );
}

type SaveCard = ReturnType<typeof useCardSave>['save'];

/** Special hours on screen, next to what the server has: only a real change is sent, and a refused one is undone. */
function useSeasonalOverrides(gymId: string, saved: SeasonalOverride[], save: SaveCard) {
  const t = useGymText();
  const [overrides, setOverrides] = useState(saved);
  const onServer = useRef(saved);

  const send = async (next: SeasonalOverride[], done: string) => {
    setOverrides(next);
    const accepted = await save('seasonal', () => apiPut(GYMS_ENDPOINTS.SEASONAL_HOURS(gymId), { overrides: next }), done);
    if (accepted) onServer.current = next;
    else setOverrides(onServer.current);
  };

  return {
    overrides,
    add: () => send([...overrides, newSeasonalOverride(new Date(), t.newOverride)], t.overrideAdded),
    remove: (id: string) => send(overrides.filter((s) => s.id !== id), t.overrideRemoved),
    change: (id: string, patch: Partial<SeasonalOverride>) => setOverrides((prev) => prev.map((s) => (s.id === id ? { ...s, ...patch } : s))),
    /** Name and dates are saved when the admin leaves the field. */
    leave: () => (sameOverrides(overrides, onServer.current) ? undefined : send(overrides, t.overrideSaved)),
  };
}

interface SeasonalListProps {
  overrides: SeasonalOverride[];
  onChange: (id: string, patch: Partial<SeasonalOverride>) => void;
  onLeave: () => void;
  onRemove: (id: string) => void;
}

function SeasonalList({ overrides, onChange, onLeave, onRemove }: SeasonalListProps) {
  const t = useGymText();
  const { remove } = useAdminText();
  return (
    <>
        {overrides.length === 0 ? (
          <p className="text-sm text-muted-foreground">{t.noOverrides}</p>
        ) : (
          <div className="space-y-2">
            {overrides.map((s) => (
              <div key={s.id} className="grid grid-cols-6 items-center gap-3 rounded-lg border px-3 py-2 text-sm md:grid-cols-12">
                <input
                  type="text"
                  value={s.name}
                  onChange={(e) => onChange(s.id, { name: e.target.value })}
                  onBlur={onLeave}
                  className="col-span-6 rounded-md md:col-span-4 border px-2 py-1 text-sm"
                  placeholder={t.overrideExample}
                />
                <input
                  type="date"
                  value={s.startDate}
                  onChange={(e) => onChange(s.id, { startDate: e.target.value })}
                  onBlur={onLeave}
                  className="col-span-3 rounded-md border px-2 py-1 text-xs"
                />
                <input
                  type="date"
                  value={s.endDate}
                  onChange={(e) => onChange(s.id, { endDate: e.target.value })}
                  onBlur={onLeave}
                  className="col-span-3 rounded-md border px-2 py-1 text-xs"
                />
                <div className="col-span-1">
                  <StatusBadge variant={s.isActive ? 'active' : 'inactive'} label={s.isActive ? t.on : t.off} />
                </div>
                <button
                  onClick={() => onRemove(s.id)}
                  className="col-span-1 inline-flex items-center justify-center rounded-md border border-red-200 bg-red-50 p-1.5 text-red-600 hover:bg-red-100"
                  aria-label={remove}
                >
                  <Trash2 className="h-3.5 w-3.5" />
                </button>
              </div>
            ))}
          </div>
        )}
    </>
  );
}

interface SettingsCardProps {
  icon: LucideIcon;
  title: string;
  hint?: string;
  /** The button of the card, at its top right. */
  action: ReactNode;
  children: ReactNode;
}

function SettingsCard({ icon: Icon, title, hint, action, children }: SettingsCardProps) {
  return (
    <section className="rounded-xl border bg-card p-6 shadow-sm">
      <div className="flex items-center justify-between mb-4">
        <div className="flex items-center gap-2">
          <Icon className="h-4 w-4 text-muted-foreground" />
          <h3 className="text-sm font-semibold">{title}</h3>
          {hint && <span className="text-xs text-muted-foreground">{hint}</span>}
        </div>
        {action}
      </div>
      {children}
    </section>
  );
}

function SaveButton({ saving, onSave }: { saving: boolean; onSave: () => void }) {
  const common = useAdminText();
  return (
    <button
      onClick={onSave}
      disabled={saving}
      className="inline-flex items-center gap-2 rounded-lg bg-primary px-3 py-1.5 text-xs font-medium text-white hover:bg-primary/90 disabled:opacity-50"
    >
      <Save className="h-3.5 w-3.5" /> {saving ? common.saving : common.save}
    </button>
  );
}

const FIELD = 'mt-1 w-full rounded-md border px-3 py-2 text-sm';

type PolicyNumber = 'cancellationWindowHours' | 'noshowThreshold' | 'noshowWindowDays';

const policyNumbers = (t: GymText): { key: PolicyNumber; label: string; min: number; max: number; hint?: string }[] => [
  { key: 'cancellationWindowHours', label: t.cancellation, min: 0, max: 168, hint: t.cancellationHint },
  { key: 'noshowThreshold', label: t.noShows, min: 1, max: 20 },
  { key: 'noshowWindowDays', label: t.noShowDays, min: 1, max: 365 },
];

function PolicyFields({ policy, onChange }: { policy: SessionPolicy; onChange: (policy: SessionPolicy) => void }) {
  const t = useGymText();
  return (
    <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
      {policyNumbers(t).map(({ key, label, min, max, hint }) => (
        <label key={key} className="block">
          <span className="text-xs font-medium text-muted-foreground">{label}</span>
          <input type="number" min={min} max={max} value={policy[key]} onChange={(e) => onChange({ ...policy, [key]: Number(e.target.value) })} className={FIELD} />
          {hint && <p className="mt-1 text-xs text-muted-foreground">{hint}</p>}
        </label>
      ))}
      <label className="block">
        <span className="text-xs font-medium text-muted-foreground">{t.noShowAction}</span>
        <select value={policy.noshowAction} onChange={(e) => onChange({ ...policy, noshowAction: e.target.value })} className={FIELD}>
          {NOSHOW_ACTIONS.map((action) => <option key={action} value={action}>{t.actions[action]}</option>)}
        </select>
      </label>
    </div>
  );
}

type Sections = Record<SectionType, boolean>;

function SectionBoxes({ sections, onChange }: { sections: Sections; onChange: (sections: Sections) => void }) {
  const t = useGymText();
  return (
    <div className="grid grid-cols-1 md:grid-cols-3 gap-3">
      {SECTION_TYPES.map((s) => (
        <label key={s} className="flex items-center gap-3 rounded-lg border px-4 py-3 cursor-pointer hover:bg-accent">
          <input type="checkbox" checked={sections[s]} onChange={(e) => onChange({ ...sections, [s]: e.target.checked })} />
          <div>
            <div className="text-sm font-medium">{t.floors[s]}</div>
            <div className="text-xs text-muted-foreground">{sections[s] ? t.floorOn : t.floorOff}</div>
          </div>
        </label>
      ))}
    </div>
  );
}

/** The gym's settings as they are saved now, ready to be changed. */
function GymSettingsForm({ gymId, saved }: { gymId: string; saved: LoadedGymSettings }) {
  const t = useGymText();
  const [hours, setHours] = useState(saved.hours ?? DEFAULT_HOURS);
  const [policy, setPolicy] = useState(saved.policy ?? DEFAULT_POLICY);
  const [sections, setSections] = useState(saved.sections ?? DEFAULT_SECTIONS);
  const { saving } = useAdminText();
  const { notice, savingKey, save } = useCardSave();
  const seasonal = useSeasonalOverrides(gymId, saved.seasonal, save);

  const saveHours = () => save('hours', () => apiPut(GYMS_ENDPOINTS.OPERATING_HOURS(gymId), { hours: toOperatingHours(hours) }), t.hoursSaved);

  const savePolicy = () => {
    const { cancellationWindowHours, noshowThreshold, noshowWindowDays, noshowAction } = policy;
    return save('policy', () => apiPut(GYMS_ENDPOINTS.SESSION_POLICY(gymId), { cancellationWindowHours, noshowThreshold, noshowWindowDays, noshowAction }), t.policySaved);
  };

  const saveSections = () => {
    const enabled = (Object.keys(sections) as SectionType[]).filter((s) => sections[s]);
    return save('sections', () => apiPut(GYMS_ENDPOINTS.SECTIONS(gymId), { sections: enabled }), t.sectionsSaved);
  };

  const addOverride = (
    <button
      onClick={seasonal.add}
      disabled={savingKey === 'seasonal'}
      className="inline-flex items-center gap-2 rounded-lg border px-3 py-1.5 text-xs font-medium hover:bg-accent disabled:opacity-50"
    >
      <Plus className="h-3.5 w-3.5" /> {savingKey === 'seasonal' ? saving : t.addOverride}
    </button>
  );

  return (
    <div className="space-y-6">
      <SaveNotice notice={notice} />
      <SettingsCard icon={Clock} title={t.hours} action={<SaveButton saving={savingKey === 'hours'} onSave={saveHours} />}>
        <WeekHours week={hours} onChange={setHours} />
      </SettingsCard>
      <SettingsCard icon={Shield} title={t.policy} action={<SaveButton saving={savingKey === 'policy'} onSave={savePolicy} />}>
        <PolicyFields policy={policy} onChange={setPolicy} />
      </SettingsCard>
      <SettingsCard icon={Users} title={t.sections} action={<SaveButton saving={savingKey === 'sections'} onSave={saveSections} />}>
        <SectionBoxes sections={sections} onChange={setSections} />
      </SettingsCard>
      <SettingsCard icon={CalendarDays} title={t.seasonal} hint={t.seasonalHint} action={addOverride}>
        <SeasonalList overrides={seasonal.overrides} onChange={seasonal.change} onLeave={seasonal.leave} onRemove={seasonal.remove} />
      </SettingsCard>
    </div>
  );
}

/**
 * Nothing can be changed before the saved settings are here: a save sends the whole card, so one made
 * over made-up values would wipe the gym's own hours, rules or Ramadan times.
 */
export function GymSettingsPanel({ gymId }: { gymId: string }) {
  const t = useGymText();
  const { data, isError, refetch } = useQuery({ queryKey: ['gym-settings', gymId], queryFn: () => fetchGymSettings(gymId), staleTime: 0, gcTime: 0, refetchInterval: false, refetchOnWindowFocus: false });
  if (isError) return <LoadErrorBanner message={t.settingsFailed} onRetry={() => void refetch()} />;
  return data ? <GymSettingsForm gymId={gymId} saved={data} /> : <CardSkeleton />;
}
