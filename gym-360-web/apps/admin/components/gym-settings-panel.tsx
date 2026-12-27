'use client';

import { useCallback, useEffect, useRef, useState } from 'react';
import { StatusBadge, apiPut, GYMS as GYMS_ENDPOINTS } from '@gym360/ui';
import { Clock, Shield, Users, CalendarDays, Plus, Trash2, Save } from 'lucide-react';
import {
  DEFAULT_HOURS,
  fetchGymSettings,
  newSeasonalOverride,
  type DaySchedule,
  type LoadedGymSettings,
  type NoshowAction,
  type SectionType,
  type SeasonalOverride,
  NOSHOW_ACTIONS,
  sameOverrides,
} from '@/lib/gym-settings';
import { errorMessage } from '@/lib/gym-detail';

type Props = {
  gymId: string;
  gymName: string;
};

/** Saves one card at a time and shows, for a moment, how it went. */
function useCardSave() {
  const [saved, setSaved] = useState<string | null>(null);
  const [saveError, setSaveError] = useState<string | null>(null);
  const [savingKey, setSavingKey] = useState<string | null>(null);

  function flash(msg: string, isError = false) {
    setSaved(isError ? null : msg);
    setSaveError(isError ? msg : null);
    setTimeout(() => (isError ? setSaveError(null) : setSaved(null)), isError ? 5000 : 2500);
  }

  /** Saves one card and says how it went; false when the server refused. */
  const save = async (key: string, request: () => Promise<unknown>, done: string) => {
    setSavingKey(key);
    try {
      await request();
      flash(done);
      return true;
    } catch (err) {
      flash(errorMessage(err, 'Could not save. Try again.'), true);
      return false;
    } finally {
      setSavingKey(null);
    }
  };

  return { saved, saveError, savingKey, save };
}

function SaveNotice({ saved, saveError }: { saved: string | null; saveError: string | null }) {
  return (
    <>
      {saveError && (
        <div role="alert" className="fixed top-4 right-4 z-50 rounded-lg bg-red-600 px-4 py-2 text-sm font-medium text-white shadow-lg">
          {saveError}
        </div>
      )}
      {saved && (
        <div className="fixed top-4 right-4 z-50 rounded-lg bg-emerald-600 px-4 py-2 text-sm font-medium text-white shadow-lg">
          {saved}
        </div>
      )}
    </>
  );
}

type SaveCard = ReturnType<typeof useCardSave>['save'];

/** Special hours on screen, next to what the server has: only a real change is sent, and a refused one is undone. */
function useSeasonalOverrides(gymId: string, save: SaveCard) {
  const [overrides, setOverrides] = useState<SeasonalOverride[]>([]);
  const onServer = useRef<SeasonalOverride[]>([]);

  const show = useCallback((list: SeasonalOverride[]) => {
    setOverrides(list);
    onServer.current = list;
  }, []);

  const send = async (next: SeasonalOverride[], done: string) => {
    setOverrides(next);
    const accepted = await save('seasonal', () => apiPut(GYMS_ENDPOINTS.SEASONAL_HOURS(gymId), { overrides: next }), done);
    if (accepted) onServer.current = next;
    else setOverrides(onServer.current);
  };

  return {
    overrides,
    show,
    add: () => send([...overrides, newSeasonalOverride(new Date())], 'Override added'),
    remove: (id: string) => send(overrides.filter((s) => s.id !== id), 'Override removed'),
    change: (id: string, patch: Partial<SeasonalOverride>) => setOverrides((prev) => prev.map((s) => (s.id === id ? { ...s, ...patch } : s))),
    /** Name and dates are saved when the admin leaves the field. */
    leave: () => (sameOverrides(overrides, onServer.current) ? undefined : send(overrides, 'Override saved')),
  };
}

interface SeasonalListProps {
  overrides: SeasonalOverride[];
  onChange: (id: string, patch: Partial<SeasonalOverride>) => void;
  onLeave: () => void;
  onRemove: (id: string) => void;
}

function SeasonalList({ overrides, onChange, onLeave, onRemove }: SeasonalListProps) {
  return (
    <>
        {overrides.length === 0 ? (
          <p className="text-sm text-muted-foreground">No seasonal overrides configured.</p>
        ) : (
          <div className="space-y-2">
            {overrides.map((s) => (
              <div key={s.id} className="grid grid-cols-12 items-center gap-3 rounded-lg border px-3 py-2 text-sm">
                <input
                  type="text"
                  value={s.name}
                  onChange={(e) => onChange(s.id, { name: e.target.value })}
                  onBlur={onLeave}
                  className="col-span-4 rounded-md border px-2 py-1 text-sm"
                  placeholder="e.g., Ramadan 2026"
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
                  <StatusBadge variant={s.isActive ? 'active' : 'inactive'} label={s.isActive ? 'On' : 'Off'} />
                </div>
                <button
                  onClick={() => onRemove(s.id)}
                  className="col-span-1 inline-flex items-center justify-center rounded-md border border-red-200 bg-red-50 p-1.5 text-red-600 hover:bg-red-100"
                  aria-label="Remove"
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

export function GymSettingsPanel({ gymId, gymName }: Props) {
  const [hours, setHours] = useState<DaySchedule[]>(DEFAULT_HOURS);

  // Q5: Session Policy
  const [cancellationWindow, setCancellationWindow] = useState(24);
  const [noshowThreshold, setNoshowThreshold] = useState(3);
  const [noshowWindow, setNoshowWindow] = useState(30);
  const [noshowAction, setNoshowAction] = useState<NoshowAction>('FlagOnly');

  // Q31: Sections
  const [sections, setSections] = useState<Record<SectionType, boolean>>({
    Mens: true,
    Womens: true,
    Mixed: false,
  });

  // Q32: Seasonal Hours (Ramadan etc.)
  const { saved, saveError, savingKey, save } = useCardSave();
  const seasonal = useSeasonalOverrides(gymId, save);
  const showSeasonal = seasonal.show;
  const [loaded, setLoaded] = useState(false);

  useEffect(() => {
    let cancelled = false;
    function apply({ hours: nextHours, policy, sections: nextSections, seasonal: overrides }: LoadedGymSettings) {
      if (nextHours) setHours(nextHours);
      if (policy) {
        setCancellationWindow(policy.cancellationWindowHours);
        setNoshowThreshold(policy.noshowThreshold);
        setNoshowWindow(policy.noshowWindowDays);
        setNoshowAction(policy.noshowAction as NoshowAction);
      }
      if (nextSections) setSections(nextSections);
      if (overrides) showSeasonal(overrides);
    }
    async function load() {
      try {
        const loadedSettings = await fetchGymSettings(gymId);
        if (!cancelled) apply(loadedSettings);
      } finally {
        if (!cancelled) setLoaded(true);
      }
    }
    load();
    return () => {
      cancelled = true;
    };
  }, [gymId, showSeasonal]);

  const updateHour = (idx: number, patch: Partial<DaySchedule>) => {
    setHours((prev) => prev.map((h, i) => (i === idx ? { ...h, ...patch } : h)));
  };

  const saveOperatingHours = () => {
    const payload = hours.map((h) => ({
      dayOfWeek: h.day,
      openTime: h.is24Hour ? '00:00' : h.openTime,
      closeTime: h.is24Hour ? '23:59' : h.closeTime,
      isClosed: h.isClosed,
    }));
    return save('hours', () => apiPut(GYMS_ENDPOINTS.OPERATING_HOURS(gymId), { hours: payload }), 'Operating hours saved');
  };

  const saveSessionPolicy = () => {
    const policy = { cancellationWindowHours: cancellationWindow, noshowThreshold, noshowWindowDays: noshowWindow, noshowAction };
    return save('policy', () => apiPut(GYMS_ENDPOINTS.SESSION_POLICY(gymId), policy), 'Session policy saved');
  };

  const saveSections = () => {
    const enabled = (Object.keys(sections) as SectionType[]).filter((s) => sections[s]);
    return save('sections', () => apiPut(GYMS_ENDPOINTS.SECTIONS(gymId), { sections: enabled }), 'Sections saved');
  };

  return (
    <div className="space-y-6">
      <SaveNotice saved={saved} saveError={saveError} />

      {/* Operating Hours */}
      <section className="rounded-xl border bg-card p-6 shadow-sm">
        <div className="flex items-center justify-between mb-4">
          <div className="flex items-center gap-2">
            <Clock className="h-4 w-4 text-muted-foreground" />
            <h3 className="text-sm font-semibold">Operating Hours</h3>
          </div>
          <button
            onClick={saveOperatingHours}
            disabled={savingKey === 'hours'}
            className="inline-flex items-center gap-2 rounded-lg bg-primary px-3 py-1.5 text-xs font-medium text-white hover:bg-primary/90 disabled:opacity-50"
          >
            <Save className="h-3.5 w-3.5" /> {savingKey === 'hours' ? 'Saving...' : 'Save'}
          </button>
        </div>
        <div className="space-y-2">
          {hours.map((h, i) => (
            <div key={h.day} className="grid grid-cols-12 items-center gap-3 rounded-lg border px-3 py-2 text-sm">
              <div className="col-span-2 font-medium">{h.day}</div>
              <label className="col-span-2 flex items-center gap-2 text-xs">
                <input
                  type="checkbox"
                  checked={h.is24Hour}
                  onChange={(e) => updateHour(i, { is24Hour: e.target.checked, isClosed: false })}
                />
                24h
              </label>
              <label className="col-span-2 flex items-center gap-2 text-xs">
                <input
                  type="checkbox"
                  checked={h.isClosed}
                  onChange={(e) => updateHour(i, { isClosed: e.target.checked, is24Hour: false })}
                />
                Closed
              </label>
              <input
                type="time"
                value={h.openTime}
                disabled={h.is24Hour || h.isClosed}
                onChange={(e) => updateHour(i, { openTime: e.target.value })}
                className="col-span-3 rounded-md border px-2 py-1 text-xs disabled:bg-muted"
              />
              <input
                type="time"
                value={h.closeTime}
                disabled={h.is24Hour || h.isClosed}
                onChange={(e) => updateHour(i, { closeTime: e.target.value })}
                className="col-span-3 rounded-md border px-2 py-1 text-xs disabled:bg-muted"
              />
            </div>
          ))}
        </div>
      </section>

      {/* Session Policy (Q5) */}
      <section className="rounded-xl border bg-card p-6 shadow-sm">
        <div className="flex items-center justify-between mb-4">
          <div className="flex items-center gap-2">
            <Shield className="h-4 w-4 text-muted-foreground" />
            <h3 className="text-sm font-semibold">Session Policy</h3>
            <span className="text-xs text-muted-foreground">(Q5 — configurable per gym)</span>
          </div>
          <button
            onClick={saveSessionPolicy}
            disabled={savingKey === 'policy'}
            className="inline-flex items-center gap-2 rounded-lg bg-primary px-3 py-1.5 text-xs font-medium text-white hover:bg-primary/90 disabled:opacity-50"
          >
            <Save className="h-3.5 w-3.5" /> {savingKey === 'policy' ? 'Saving...' : 'Save'}
          </button>
        </div>
        <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
          <label className="block">
            <span className="text-xs font-medium text-muted-foreground">
              Cancellation Window (hours)
            </span>
            <input
              type="number"
              min={0}
              max={168}
              value={cancellationWindow}
              onChange={(e) => setCancellationWindow(Number(e.target.value))}
              className="mt-1 w-full rounded-md border px-3 py-2 text-sm"
            />
            <p className="mt-1 text-xs text-muted-foreground">
              Cancellations made within this window will be deducted from the member's package.
            </p>
          </label>
          <label className="block">
            <span className="text-xs font-medium text-muted-foreground">No-show Threshold</span>
            <input
              type="number"
              min={1}
              max={20}
              value={noshowThreshold}
              onChange={(e) => setNoshowThreshold(Number(e.target.value))}
              className="mt-1 w-full rounded-md border px-3 py-2 text-sm"
            />
          </label>
          <label className="block">
            <span className="text-xs font-medium text-muted-foreground">No-show Window (days)</span>
            <input
              type="number"
              min={1}
              max={365}
              value={noshowWindow}
              onChange={(e) => setNoshowWindow(Number(e.target.value))}
              className="mt-1 w-full rounded-md border px-3 py-2 text-sm"
            />
          </label>
          <label className="block">
            <span className="text-xs font-medium text-muted-foreground">Action on Threshold</span>
            <select
              value={noshowAction}
              onChange={(e) => setNoshowAction(e.target.value as NoshowAction)}
              className="mt-1 w-full rounded-md border px-3 py-2 text-sm"
            >
              {NOSHOW_ACTIONS.map((a) => <option key={a.value} value={a.value}>{a.label}</option>)}
            </select>
          </label>
        </div>
      </section>

      {/* Sections (Q31) */}
      <section className="rounded-xl border bg-card p-6 shadow-sm">
        <div className="flex items-center justify-between mb-4">
          <div className="flex items-center gap-2">
            <Users className="h-4 w-4 text-muted-foreground" />
            <h3 className="text-sm font-semibold">Gym Sections</h3>
            <span className="text-xs text-muted-foreground">(Q31)</span>
          </div>
          <button
            onClick={saveSections}
            disabled={savingKey === 'sections'}
            className="inline-flex items-center gap-2 rounded-lg bg-primary px-3 py-1.5 text-xs font-medium text-white hover:bg-primary/90 disabled:opacity-50"
          >
            <Save className="h-3.5 w-3.5" /> {savingKey === 'sections' ? 'Saving...' : 'Save'}
          </button>
        </div>
        <div className="grid grid-cols-1 md:grid-cols-3 gap-3">
          {(['Mens', 'Womens', 'Mixed'] as SectionType[]).map((s) => (
            <label
              key={s}
              className="flex items-center gap-3 rounded-lg border px-4 py-3 cursor-pointer hover:bg-accent"
            >
              <input
                type="checkbox"
                checked={sections[s]}
                onChange={(e) => setSections((prev) => ({ ...prev, [s]: e.target.checked }))}
              />
              <div>
                <div className="text-sm font-medium">{s === 'Mens' ? "Men's Floor" : s === 'Womens' ? "Women's Floor" : 'Mixed Floor'}</div>
                <div className="text-xs text-muted-foreground">
                  {sections[s] ? 'Enabled for member assignment' : 'Disabled'}
                </div>
              </div>
            </label>
          ))}
        </div>
      </section>

      {/* Seasonal Hours (Q32) */}
      <section className="rounded-xl border bg-card p-6 shadow-sm">
        <div className="flex items-center justify-between mb-4">
          <div className="flex items-center gap-2">
            <CalendarDays className="h-4 w-4 text-muted-foreground" />
            <h3 className="text-sm font-semibold">Seasonal Hour Overrides</h3>
            <span className="text-xs text-muted-foreground">(Q32 — Ramadan, holidays, etc.)</span>
          </div>
          <button
            onClick={seasonal.add}
            disabled={savingKey === 'seasonal'}
            className="inline-flex items-center gap-2 rounded-lg border px-3 py-1.5 text-xs font-medium hover:bg-accent disabled:opacity-50"
          >
            <Plus className="h-3.5 w-3.5" /> {savingKey === 'seasonal' ? 'Saving...' : 'Add override'}
          </button>
        </div>
        <SeasonalList overrides={seasonal.overrides} onChange={seasonal.change} onLeave={seasonal.leave} onRemove={seasonal.remove} />
        <p className="mt-3 text-xs text-muted-foreground">
          Configured: {gymName} ({gymId.slice(0, 8)})
        </p>
      </section>
    </div>
  );
}
