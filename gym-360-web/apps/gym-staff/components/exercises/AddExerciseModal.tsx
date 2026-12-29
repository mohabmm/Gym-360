import { useState } from 'react';
import { toast } from 'sonner';
import { Modal } from '@gym360/ui';
import { apiErrorMessage } from '@/lib/api-error';
import { CATEGORIES, EQUIPMENT, MUSCLE_GROUPS, useAddExercise, type NewExercise } from '@/lib/hooks/useExercises';
import { useExerciseText } from '@/lib/exercises-text';
import { useSiteText } from '@/lib/site-text';

const EMPTY: NewExercise = { name: '', nameAr: '', muscleGroup: 'Chest', equipment: 'Barbell', category: 'Strength' };
const CONTROL = 'mt-1 w-full h-9 rounded-lg border border-input bg-background px-3 text-sm';

const PICKS = [
  { key: 'muscleGroup', word: 'muscle', options: MUSCLE_GROUPS },
  { key: 'equipment', word: 'equipment', options: EQUIPMENT },
  { key: 'category', word: 'category', options: CATEGORIES },
] as const;

/** Adds an exercise of the gym's own; the coaches find it when they write a plan. */
export function AddExerciseModal({ open, onClose }: { open: boolean; onClose: () => void }) {
  const t = useExerciseText();
  const site = useSiteText();
  const addExercise = useAddExercise();
  const [exercise, setExercise] = useState<NewExercise>(EMPTY);
  const [formError, setFormError] = useState<string | null>(null);
  const set = (key: keyof NewExercise, value: string) => setExercise((now) => ({ ...now, [key]: value }));

  const close = () => {
    setExercise(EMPTY);
    setFormError(null);
    onClose();
  };

  const save = () => {
    if (!exercise.name.trim()) {
      setFormError(t.needsName);
      return;
    }
    setFormError(null);
    addExercise.mutate(exercise, {
      onSuccess: () => {
        toast.success(t.added(exercise.name.trim()));
        close();
      },
      onError: (err: unknown) => setFormError(apiErrorMessage(err, t.saveFailed)),
    });
  };

  return (
    <Modal
      open={open}
      onClose={close}
      title={t.addOwn}
      size="md"
      footer={
        <>
          <button onClick={close} className="rounded-lg border px-4 py-2 text-sm font-medium hover:bg-muted">{site.cancel}</button>
          <button onClick={save} disabled={addExercise.isPending} className="rounded-lg bg-primary px-4 py-2 text-sm font-medium text-white hover:bg-primary/90 disabled:opacity-50">
            {addExercise.isPending ? site.saving : t.add}
          </button>
        </>
      }
    >
      <div className="space-y-3">
        {formError && <p className="text-sm text-destructive">{formError}</p>}
        <div className="grid grid-cols-2 gap-3">
          <label className="block">
            <span className="text-sm font-medium">{t.nameEn}</span>
            <input value={exercise.name} onChange={(e) => set('name', e.target.value)} className={CONTROL} />
          </label>
          <label className="block">
            <span className="text-sm font-medium">{t.nameAr}</span>
            <input value={exercise.nameAr} onChange={(e) => set('nameAr', e.target.value)} className={CONTROL} dir="rtl" />
          </label>
        </div>
        <div className="grid grid-cols-3 gap-3">
          {PICKS.map(({ key, word, options }) => (
            <label key={key} className="block">
              <span className="text-sm font-medium">{t[word]}</span>
              <select value={exercise[key]} onChange={(e) => set(key, e.target.value)} className={CONTROL}>
                {options.map((o) => <option key={o} value={o}>{t.called(o)}</option>)}
              </select>
            </label>
          ))}
        </div>
      </div>
    </Modal>
  );
}
