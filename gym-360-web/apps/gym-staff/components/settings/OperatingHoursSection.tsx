import { useEffect, useState } from 'react';
import { toast } from 'sonner';
import { DEFAULT_HOURS, WeekHours, type DaySchedule } from '@gym360/ui';
import { apiErrorMessage } from '@/lib/api-error';
import { useOperatingHours, useSaveOperatingHours } from '@/lib/hooks/useOperatingHours';
import { SaveButton, SettingsCard } from './SettingsCard';

export function OperatingHoursSection() {
  const { data: saved, isLoadingError: isError } = useOperatingHours();
  const save = useSaveOperatingHours();
  const [week, setWeek] = useState<DaySchedule[]>(DEFAULT_HOURS);

  useEffect(() => {
    if (saved) setWeek(saved);
  }, [saved]);

  const handleSave = () =>
    save.mutate(week, {
      onSuccess: () => toast.success('Operating hours saved.'),
      onError: (err: unknown) => {
        toast.error(apiErrorMessage(err, 'Could not save the hours. Try again.'));
      },
    });

  return (
    <SettingsCard title="Operating Hours">
      {isError && <p className="mb-3 text-sm text-destructive">Could not load the saved hours. Refresh the page before you change them.</p>}
      {saved === null && <p className="mb-3 text-sm text-muted-foreground">No hours saved yet. Set them and press save.</p>}
      <WeekHours week={week} onChange={setWeek} />
      <SaveButton onClick={handleSave} disabled={saved === undefined || save.isPending}>Save Hours</SaveButton>
    </SettingsCard>
  );
}
