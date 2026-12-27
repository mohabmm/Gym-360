import { useState } from 'react';
import { toast } from 'sonner';
import { Modal } from '@gym360/ui';
import { apiErrorMessage } from '@/lib/api-error';
import { CATEGORIES, EQUIPMENT, MUSCLE_GROUPS, useAddExercise, type NewExercise } from '@/lib/hooks/useExercises';

const EMPTY: NewExercise = { name: '', nameAr: '', muscleGroup: 'Chest', equipment: 'Barbell', category: 'Strength' };
const CONTROL = 'mt-1 w-full h-9 rounded-lg border border-input bg-background px-3 text-sm';

const PICKS = [
  { key: 'muscleGroup', label: 'Muscle Group', options: MUSCLE_GROUPS },
  { key: 'equipment', label: 'Equipment', options: EQUIPMENT },
  { key: 'category', label: 'Category', options: CATEGORIES },
] as const;

const spaced = (name: string) => name.replace(/([a-z])([A-Z])/g, '$1 $2');

/** Adds an exercise of the gym's own; the coaches find it when they write a plan. */
export function AddExerciseModal({ open, onClose }: { open: boolean; onClose: () => void }) {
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
      setFormError('Exercise name is required.');
      return;
    }
    setFormError(null);
    addExercise.mutate(exercise, {
      onSuccess: () => {
        toast.success(`${exercise.name.trim()} added.`);
        close();
      },
      onError: (err: unknown) => setFormError(apiErrorMessage(err, 'Could not save the exercise. Try again.')),
    });
  };

  return (
    <Modal
      open={open}
      onClose={close}
      title="Add Custom Exercise"
      size="md"
      footer={
        <>
          <button onClick={close} className="rounded-lg border px-4 py-2 text-sm font-medium hover:bg-muted">Cancel</button>
          <button onClick={save} disabled={addExercise.isPending} className="rounded-lg bg-primary px-4 py-2 text-sm font-medium text-white hover:bg-primary/90 disabled:opacity-50">
            {addExercise.isPending ? 'Saving...' : 'Add Exercise'}
          </button>
        </>
      }
    >
      <div className="space-y-3">
        {formError && <p className="text-sm text-destructive">{formError}</p>}
        <div className="grid grid-cols-2 gap-3">
          <label className="block">
            <span className="text-sm font-medium">Name (English)</span>
            <input value={exercise.name} onChange={(e) => set('name', e.target.value)} className={CONTROL} />
          </label>
          <label className="block">
            <span className="text-sm font-medium">Name (Arabic)</span>
            <input value={exercise.nameAr} onChange={(e) => set('nameAr', e.target.value)} className={CONTROL} dir="rtl" />
          </label>
        </div>
        <div className="grid grid-cols-3 gap-3">
          {PICKS.map(({ key, label, options }) => (
            <label key={key} className="block">
              <span className="text-sm font-medium">{label}</span>
              <select value={exercise[key]} onChange={(e) => set(key, e.target.value)} className={CONTROL}>
                {options.map((o) => <option key={o} value={o}>{spaced(o)}</option>)}
              </select>
            </label>
          ))}
        </div>
      </div>
    </Modal>
  );
}
