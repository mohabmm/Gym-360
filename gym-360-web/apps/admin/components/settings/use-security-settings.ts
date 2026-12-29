'use client';

import { apiPatch, ADMIN, useApiQuery, useInvalidateQueries } from '@gym360/ui';
import { errorMessage } from '@/lib/gym-detail';
import type { useSettingsToasts } from './use-settings-actions';
import { usePlatformText } from '@/lib/platform-text';

/** The switches about first passwords, for every gym at once. */
export interface FirstPasswordSwitches {
  /** Each new person gets a random password of their own, not the one everybody starts with. */
  ownFirstPassword: boolean;
  /** The "choose a new password" screen at the first sign-in has a skip. */
  canSkipNewPassword: boolean;
}

export type FirstPasswordSwitch = keyof FirstPasswordSwitches;

type Toasts = Pick<ReturnType<typeof useSettingsToasts>, 'flash' | 'flashError'>;

/** The switches as saved; a press changes the one pressed and leaves the other as it is. */
export function useSecuritySettings({ flash, flashError }: Toasts) {
  const t = usePlatformText();
  const { invalidate } = useInvalidateQueries();
  const { data, isError } = useApiQuery<FirstPasswordSwitches>(['security-settings'], ADMIN.SECURITY_SETTINGS);
  const saved = data?.data;

  const toggle = async (which: FirstPasswordSwitch) => {
    if (!saved) return;
    try {
      await apiPatch(ADMIN.SECURITY_SETTINGS, { [which]: !saved[which] });
      flash(t.switchSaved);
      invalidate(['security-settings']);
    } catch (err) {
      flashError(errorMessage(err, t.switchNotSaved));
    }
  };

  return { saved, isError, toggle };
}
