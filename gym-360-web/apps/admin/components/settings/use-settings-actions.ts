'use client';

import { useState } from 'react';
import {
  apiPost,
  apiPatch,
  apiDelete,
  ADMIN,
  IDENTITY,
  useInvalidateQueries,
  useApiQuery,
} from '@gym360/ui';
import type { AdminUser } from '@gym360/ui';
import { errorMessage } from '@/lib/gym-detail';

export type AdminRole = 'super_admin' | 'admin' | 'support' | 'analyst';

export interface AddAdminForm {
  email: string;
  password: string;
  firstName: string;
  lastName: string;
  adminRole: AdminRole;
}

export const EMPTY_ADD_ADMIN_FORM: AddAdminForm = { email: '', password: '', firstName: '', lastName: '', adminRole: 'admin' };

export interface PlatformConfig {
  platformName: string;
  defaultLanguage: string;
  defaultCurrency: string;
  supportEmail: string;
}

/** The password too: one the server makes up is shown to nobody, and the new admin could never sign in. */
export function isAdminFormComplete(form: Pick<AddAdminForm, 'email' | 'password' | 'firstName' | 'lastName'>): boolean {
  return [form.email, form.firstName, form.lastName].every((value) => value.trim() !== '') && form.password.trim().length >= 8;
}

/** What just happened, green or red; it goes away by itself. */
export function useSettingsToasts() {
  const [toast, setToast] = useState<{ text: string; refused: boolean } | null>(null);
  const say = (next: { text: string; refused: boolean }) => {
    setToast(next);
    setTimeout(() => setToast((now) => (now === next ? null : now)), 4000);
  };
  return { toast, flash: (text: string) => say({ text, refused: false }), flashError: (text: string) => say({ text, refused: true }) };
}

type Toasts = Pick<ReturnType<typeof useSettingsToasts>, 'flash' | 'flashError'>;

interface ReleaseSettings {
  androidInternalAutoPublish: boolean;
  updatedAt: string | null;
}

/** The switch for publishing the Android apps to Play Internal testing on every merge. Nothing to switch before it has loaded. */
export function useReleaseSettings({ flash, flashError }: Toasts) {
  const { invalidate } = useInvalidateQueries();
  const { data, isError } = useApiQuery<ReleaseSettings>(['release-settings'], ADMIN.RELEASE_SETTINGS);
  const saved = data?.data;

  const toggleAndroidAutoPublish = async () => {
    const next = !saved?.androidInternalAutoPublish;
    try {
      await apiPatch(ADMIN.RELEASE_SETTINGS, { androidInternalAutoPublish: next });
      flash(`Android auto-publish ${next ? 'enabled' : 'disabled'}`);
      invalidate(['release-settings']);
    } catch (err) {
      flashError(errorMessage(err, 'Failed to update Android auto-publish'));
    }
  };

  return { saved, isError, toggleAndroidAutoPublish };
}

/** The platform's details: as saved, plus what the admin has changed since. */
export function usePlatformConfig() {
  const { data, isError } = useApiQuery<PlatformConfig>(['platform-config'], ADMIN.PLATFORM_CONFIG);
  const [changes, setChanges] = useState<Partial<PlatformConfig>>({});
  const saved = data?.data;
  const isNew = ([key, value]: [string, string]) => value !== saved?.[key as keyof PlatformConfig];
  return {
    config: saved && { ...saved, ...changes },
    isError,
    /** Only what differs from what is saved. */
    changes: Object.fromEntries(Object.entries(changes).filter(isNew)) as Partial<PlatformConfig>,
    change: (patch: Partial<PlatformConfig>) => setChanges((before) => ({ ...before, ...patch })),
  };
}

/** Platform config + admin-team mutations sharing one busy flag. */
export function useSettingsActions({ flash, flashError }: Toasts) {
  const { invalidate } = useInvalidateQueries();
  const [busy, setBusy] = useState(false);
  const [showAddAdmin, setShowAddAdmin] = useState(false);
  const [addAdminForm, setAddAdminForm] = useState<AddAdminForm>(EMPTY_ADD_ADMIN_FORM);
  const [deleteAdmin, setDeleteAdmin] = useState<AdminUser | null>(null);

  /** Runs `task` under the busy flag, flashing `success` or the error message. */
  const runWithToast = async (task: () => Promise<void>, success: string, fallback: string) => {
    setBusy(true);
    try {
      await task();
      flash(success);
    } catch (err: unknown) {
      flashError(errorMessage(err, fallback));
    } finally {
      setBusy(false);
    }
  };

  /** Sends only what was changed: the rest stays as another admin may have left it. */
  const savePlatformConfig = (changes: Partial<PlatformConfig>) =>
    runWithToast(
      async () => {
        await apiPatch(ADMIN.PLATFORM_CONFIG, changes);
        invalidate(['platform-config']);
      },
      'Platform config saved',
      'Failed to save platform config',
    );

  const removeAdmin = async () => {
    if (!deleteAdmin) return;
    await runWithToast(async () => {
      await apiDelete(IDENTITY.ADMIN_USER(deleteAdmin.id));
      invalidate(['admin-users']);
      setDeleteAdmin(null);
    }, 'Admin user removed', 'Failed to remove admin user');
  };

  const addAdmin = async () => {
    if (!isAdminFormComplete(addAdminForm)) return;
    await runWithToast(async () => {
      await apiPost(IDENTITY.ADMIN_USERS, addAdminForm);
      invalidate(['admin-users']);
      setShowAddAdmin(false);
      setAddAdminForm(EMPTY_ADD_ADMIN_FORM);
    }, 'Admin user added', 'Failed to add admin user');
  };

  return {
    busy,
    savePlatformConfig,
    showAddAdmin,
    setShowAddAdmin,
    addAdminForm,
    setAddAdminForm,
    addAdmin,
    deleteAdmin,
    setDeleteAdmin,
    removeAdmin,
  };
}

export type SettingsActions = ReturnType<typeof useSettingsActions>;
