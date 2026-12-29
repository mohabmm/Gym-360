import { useEffect, useState } from 'react';
import { toast } from 'sonner';
import { addAmenity, amenityChoices, hasAmenity, toggleAmenity } from '@/lib/amenities';
import { apiErrorMessage } from '@/lib/api-error';
import { useUpdateGym } from '@/lib/hooks/useGym';
import { useSettingsText } from '@/lib/settings-text';
import { SaveButton, SettingsCard } from './SettingsCard';

/** What the gym has. `saved` is undefined until the gym has loaded, so an early save cannot wipe the list. */
export function AmenitiesSection({ saved }: { saved: string[] | undefined }) {
  const t = useSettingsText();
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
      onSuccess: () => toast.success(t.amenitiesSaved),
      onError: (err: unknown) => {
        toast.error(apiErrorMessage(err, t.amenitiesFailed));
      },
    });

  return (
    <SettingsCard title={t.amenities}>
      <div className="grid grid-cols-2 sm:grid-cols-4 gap-3">
        {amenityChoices(own).map(({ icon, label }) => (
          <label key={label} className="flex min-w-0 items-center gap-3 p-3 rounded-xl border border-border hover:bg-muted/50 transition-colors cursor-pointer">
            <input type="checkbox" checked={hasAmenity(chosen, label)} onChange={() => setChosen((now) => toggleAmenity(now, label))} className="rounded" />
            <span className="text-lg">{icon}</span>
            <span className="text-sm font-medium">{t.amenityNames[label] ?? label}</span>
          </label>
        ))}
      </div>
      <div className="mt-3 flex items-center gap-2">
        <input
          value={typed}
          onChange={(e) => setTyped(e.target.value)}
          placeholder={t.ownAmenity}
          className="min-w-0 flex-1 h-9 px-3 rounded-lg border border-border bg-background text-sm focus:outline-none focus:ring-2 focus:ring-primary/30"
        />
        <button onClick={add} disabled={!typed.trim()} className="h-9 px-4 rounded-lg border text-sm font-medium hover:bg-muted transition-colors disabled:opacity-50">
          {t.add}
        </button>
      </div>
      <SaveButton onClick={save} disabled={!saved || updateGym.isPending}>{t.saveAmenities}</SaveButton>
    </SettingsCard>
  );
}
