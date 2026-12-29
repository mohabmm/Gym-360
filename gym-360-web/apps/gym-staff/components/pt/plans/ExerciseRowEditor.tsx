'use client';

import { useState } from 'react';
import { wrongBoxes, type ExerciseBox, type PlanExercise } from '@/lib/plan-draft';
import { type PlanText } from '@/lib/plan-text';
import { NumberInput } from './NumberInput';
import { useExerciseSearch, type LibraryExercise } from '@/lib/hooks/usePlanTemplates';

const INPUT = 'w-full rounded-md border bg-background px-2 py-1.5 text-sm aria-[invalid=true]:border-destructive aria-[invalid=true]:ring-1 aria-[invalid=true]:ring-destructive';
const OPTION = 'w-full px-3 py-2 text-start text-sm hover:bg-muted';

interface Props {
  exercise: PlanExercise;
  t: PlanText;
  isArabic: boolean;
  onChange: (e: PlanExercise) => void;
  onMove: (delta: -1 | 1) => void;
  onRemove: () => void;
  /** After a save that was stopped: the boxes to put right are marked. */
  marked: boolean;
}

/** One exercise: library search or free text, sets, reps or time, rest, target and notes. */
export function ExerciseRowEditor({ exercise: e, t, isArabic, onChange, onMove, onRemove, marked }: Props) {
  const wrong = marked ? wrongBoxes(e) : [];
  const box = (name: ExerciseBox) => ({ 'aria-invalid': wrong.includes(name), className: INPUT });
  const set = (patch: Partial<PlanExercise>) => onChange({ ...e, ...patch });
  const timed = e.seconds != null;
  return (
    <div className="rounded-lg border p-3 space-y-2">
      <div className="flex items-start gap-2">
        <ExerciseNameField exercise={e} t={t} isArabic={isArabic} onChange={set} wrong={wrong.includes('name')} />
        <button type="button" className="text-xs text-muted-foreground" onClick={() => onMove(-1)} aria-label={t.moveUp}>▲</button>
        <button type="button" className="text-xs text-muted-foreground" onClick={() => onMove(1)} aria-label={t.moveDown}>▼</button>
        <button type="button" className="text-xs text-destructive" onClick={onRemove}>{t.remove}</button>
      </div>
      <div className="grid grid-cols-2 gap-2 sm:grid-cols-6">
        <Field label={t.sets}><NumberInput min={1} max={20} {...box('sets')} value={e.sets} onValue={(sets) => set({ sets })} /></Field>
        <Field label={t.timed}>
          <input type="checkbox" checked={timed} onChange={(ev) => set({ seconds: ev.target.checked ? 30 : null, reps: ev.target.checked ? null : '10' })} />
        </Field>
        {timed ? (
          <Field label={t.seconds}><NumberInput min={1} max={3600} {...box('seconds')} value={e.seconds} onValue={(seconds) => set({ seconds })} /></Field>
        ) : (
          <Field label={t.reps}><input {...box('reps')} dir="ltr" value={e.reps ?? ''} onChange={(ev) => set({ reps: ev.target.value })} /></Field>
        )}
        <Field label={t.rest}><NumberInput min={0} max={900} {...box('restSeconds')} value={e.restSeconds} onValue={(restSeconds) => set({ restSeconds })} onEmpty={() => set({ restSeconds: null })} /></Field>
        <Field label={t.targetKg}><NumberInput min={0} max={500} step={0.5} {...box('targetWeightKg')} value={e.targetWeightKg} onValue={(targetWeightKg) => set({ targetWeightKg })} onEmpty={() => set({ targetWeightKg: null })} /></Field>
        <Field label={t.rpe}><NumberInput min={1} max={10} {...box('rpe')} value={e.rpe} onValue={(rpe) => set({ rpe })} onEmpty={() => set({ rpe: null })} /></Field>
      </div>
      <div className="grid gap-2 sm:grid-cols-2">
        <input className={INPUT} placeholder={t.notes} value={e.notes ?? ''} onChange={(ev) => set({ notes: ev.target.value })} />
        <input className={INPUT} dir="ltr" placeholder={t.video} value={e.videoUrl ?? ''} onChange={(ev) => set({ videoUrl: ev.target.value })} />
      </div>
    </div>
  );
}

function Field({ label, children }: { label: string; children: React.ReactNode }) {
  return (
    <label className="block text-xs text-muted-foreground space-y-1">
      <span>{label}</span>
      {children}
    </label>
  );
}

const label = (isArabic: boolean, x: { name: string; nameAr?: string | null }) => (isArabic && x.nameAr ? x.nameAr : x.name);

/** The library's demo is mostly a picture kept on our own server («/media/…»): only a real web address is a video link. */
const videoOf = ({ demoMediaUrl }: LibraryExercise) =>
  demoMediaUrl && /^https?:\/\//i.test(demoMediaUrl) && !/\.(webp|png|jpe?g|gif)(\?|$)/i.test(demoMediaUrl) ? demoMediaUrl : null;

/** What a result of the library writes on the exercise; a video the coach already put stays. */
export const linkedTo = (r: LibraryExercise, videoUrl: PlanExercise['videoUrl']): Partial<PlanExercise> => ({
  name: r.name,
  nameAr: r.nameAr ?? null,
  exerciseId: r.id,
  videoUrl: videoUrl || videoOf(r),
});

/** The search box behind an exercise's name: open while the coach types in it. */
function useNameSearch(shown: string, takeText: (text: string) => void) {
  const [query, setQuery] = useState('');
  const [open, setOpen] = useState(false);

  const enter = () => {
    setQuery(shown);
    setOpen(true);
  };
  const leave = () => {
    // Typed and moved on without choosing from the list: keep the words, do not throw them away.
    const text = query.trim();
    const isNewText = text !== '' && text !== shown;
    if (open && isNewText) takeText(text);
    setOpen(false);
  };
  /** A choice from the list closes it, so leaving the box afterwards changes nothing. */
  const choose = (pick: () => void) => {
    pick();
    setOpen(false);
  };
  return { query, setQuery, open, enter, leave, choose };
}

/** Typing searches the library; picking a result links it, otherwise the text is a free-text exercise. */
function ExerciseNameField({ exercise: e, t, isArabic, onChange, wrong }: {
  exercise: PlanExercise; t: PlanText; isArabic: boolean; onChange: (p: Partial<PlanExercise>) => void; wrong: boolean;
}) {
  const shown = label(isArabic, e);
  const takeText = (text: string) => onChange({ name: text, nameAr: null, exerciseId: null });
  const { query, setQuery, open, enter, leave, choose } = useNameSearch(shown, takeText);
  return (
    <div className="relative flex-1">
      <input
        className={INPUT}
        aria-invalid={wrong}
        placeholder={t.searchLibrary}
        value={open ? query : shown}
        onFocus={enter}
        onChange={(ev) => setQuery(ev.target.value)}
        onBlur={leave}
      />
      {!open && <FreeTextNote exercise={e} t={t} />}
      {open && (
        <SearchResults
          query={query}
          t={t}
          isArabic={isArabic}
          onFreeText={() => choose(() => takeText(query.trim()))}
          onPick={(r) => choose(() => onChange(linkedTo(r, e.videoUrl)))}
        />
      )}
    </div>
  );
}

/** Says that the name is the coach's own words, not an exercise of the library. */
function FreeTextNote({ exercise: e, t }: { exercise: PlanExercise; t: PlanText }) {
  if (!e.name || e.exerciseId) return null;
  return <span className="text-[11px] text-muted-foreground">{t.freeText}</span>;
}

function SearchResults({ query, t, isArabic, onFreeText, onPick }: {
  query: string; t: PlanText; isArabic: boolean; onFreeText: () => void; onPick: (r: LibraryExercise) => void;
}) {
  const { data: results = [] } = useExerciseSearch(query);
  const text = query.trim();
  return (
    <ul className="absolute z-10 mt-1 max-h-60 w-full overflow-auto rounded-md border bg-popover text-popover-foreground shadow-lg">
      {text && (
        <li>
          <button type="button" className={OPTION} onMouseDown={onFreeText}>“{text}” · {t.freeText}</button>
        </li>
      )}
      {results.map((r) => (
        <li key={r.id}>
          <button type="button" className={`${OPTION} flex flex-wrap items-baseline justify-between gap-x-4`} onMouseDown={() => onPick(r)}>
            <bdi>{label(isArabic, r)}</bdi>{' '}
            {isArabic && r.nameAr && <bdi className="text-xs text-muted-foreground" dir="ltr">{r.name}</bdi>}
          </button>
        </li>
      ))}
    </ul>
  );
}
