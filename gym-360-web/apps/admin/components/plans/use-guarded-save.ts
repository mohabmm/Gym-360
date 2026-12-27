'use client';

import { useState } from 'react';
import { withBusy } from '@/lib/plans';

export type GuardedSave = (work: () => Promise<void>) => Promise<void>;

/** One busy flag and one error for a page: a refused save is said out loud, never swallowed. */
export function useGuardedSave() {
  const [busy, setBusy] = useState(false);
  const [saveError, setSaveError] = useState<string | null>(null);
  const run: GuardedSave = (work) => withBusy(setBusy, work, setSaveError);
  return { busy, saveError, clearSaveError: () => setSaveError(null), run };
}
