import { useEffect, useState } from 'react';
import { toast } from 'sonner';
import { addAmenity, amenityChoices, hasAmenity, toggleAmenity } from '@/lib/amenities';
import { apiErrorMessage } from '@/lib/api-error';
import { useUpdateGym } from '@/lib/hooks/useGym';
import { SaveButton, SettingsCard } from './SettingsCard';

/** What the gym has. `saved` is undefined until the gym has loaded, so an early save cannot wipe the list. */
export function AmenitiesSection({ saved }: { saved: string[] | undefined }) {
  const updateGym = useUpdateGym();
  const [chosen, setChosen] = useState<string[]>([]);
  const [own, setOwn] = useState<string[]>([]);
  const [typed, setTyped] = useState('');

  useEffect(() => {
    if (!saved) return;
    setChosen(saved);
    setOwn(saved);
  }, [saved]);

  const add = () => {
    setChosen((now) => addAmenity(now, typed));
    setOwn((now) => addAmenity(now, typed));
    setTyped('');
  };

  const save = () =>
    updateGym.mutate({ amenities: chosen }, {
      onSuccess: () => toast.success('Amenities saved.'),
      onError: (err: unknown) => {
        toast.error(apiErrorMessage(err, 'Could not save the amenities. Try again.'));
      },
    });

  return (
    <SettingsCard title="Amenities">
      <div className="grid grid-cols-2 sm:grid-cols-4 gap-3">
        {amenityChoices(own).map(({ icon, label }) => (
          <label key={label} className="flex items-center gap-3 p-3 rounded-xl border border-border hover:bg-muted/50 transition-colors cursor-pointer">
            <input type="checkbox" checked={hasAmenity(chosen, label)} onChange={() => setChosen((now) => toggleAmenity(now, label))} className="rounded" />
            <span className="text-lg">{icon}</span>
            <span className="text-sm font-medium">{label}</span>
          </label>
        ))}
      </div>
      <div className="mt-3 flex items-center gap-2">
        <input
          value={typed}
          onChange={(e) => setTyped(e.target.value)}
          placeholder="Add custom amenity…"
          className="flex-1 h-9 px-3 rounded-lg border border-border bg-background text-sm focus:outline-none focus:ring-2 focus:ring-primary/30"
        />
        <button onClick={add} disabled={!typed.trim()} className="h-9 px-4 rounded-lg border text-sm font-medium hover:bg-muted transition-colors disabled:opacity-50">
          Add
        </button>
      </div>
      <SaveButton onClick={save} disabled={!saved || updateGym.isPending}>Save Amenities</SaveButton>
    </SettingsCard>
  );
}
