'use client';

import { PageHeader } from '@gym360/ui';
import { KioskPinForms, KioskPinState } from '@/components/settings/KioskPinSections';
import { useKioskText } from '@/lib/check-in-text';
import { useKioskPin } from '@/lib/hooks/useKioskPin';

/** The PIN that leaves the visits screen of the desk's tablet. */
export default function KioskPinPage() {
  const t = useKioskText();
  const pin = useKioskPin();
  const isSet = pin.isSet.data;
  return (
    <div className="space-y-6">
      <PageHeader title={t.title} description={t.description} />
      {pin.gymId ? <KioskPinState isSet={pin.isSet} /> : <p className="text-sm text-muted-foreground">{t.gymFirst}</p>}
      {isSet !== undefined && <KioskPinForms pin={pin} isSet={isSet} />}
    </div>
  );
}
