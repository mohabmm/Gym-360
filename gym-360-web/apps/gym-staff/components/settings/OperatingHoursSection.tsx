import { useEffect, useState } from 'react';
import { toast } from 'sonner';
import { DEFAULT_HOURS, WeekHours, type DaySchedule } from '@gym360/ui';
import { apiErrorMessage } from '@/lib/api-error';
import { useOperatingHours, useSaveOperatingHours } from '@/lib/hooks/useOperatingHours';
import { useSettingsText } from '@/lib/settings-text';
import { SaveButton, SettingsCard } from './SettingsCard';

export function OperatingHoursSection() {
  const t = useSettingsText();
  const { data: saved, isLoadingError: isError } = useOperatingHours();
  const save = useSaveOperatingHours();
  const [week, setWeek] = useState<DaySchedule[]>(DEFAULT_HOURS);

  useEffect(() => {
    if (saved) setWeek(saved);
  }, [saved]);

  const handleSave = () =>
    save.mutate(week, {
      onSuccess: () => toast.success(t.hoursSaved),
      onError: (err: unknown) => {
        toast.error(apiErrorMessage(err, t.hoursFailed));
      },
    });

  return (
    <SettingsCard title={t.hours}>
      {isError && <p className="mb-3 text-sm text-destructive">{t.hoursNotLoaded}</p>}
      {saved === null && <p className="mb-3 text-sm text-muted-foreground">{t.noHours}</p>}
      <WeekHours week={week} onChange={setWeek} />
      <SaveButton onClick={handleSave} disabled={saved === undefined || save.isPending}>{t.saveHours}</SaveButton>
    </SettingsCard>
  );
}
