'use client';

import { useState } from 'react';
import { apiDelete, apiPatch, apiPost, extractApiErrors, IDENTITY, useInvalidateQueries } from '@gym360/ui';
import type { AdminUser } from '@gym360/ui';
import type { PersonLogin } from '@/components/login-to-pass-on';

export type PendingUserAction = { kind: 'suspend' | 'delete' | 'password'; user: AdminUser } | null;

export type UserActions = ReturnType<typeof useUserActions>;

const fullName = (user: AdminUser) => `${user.firstName} ${user.lastName}`;

function errorMessage(err: unknown, fallback: string): string {
  return extractApiErrors(err)[0]?.message ?? fallback;
}

/**
 * Suspend / reactivate / permanently delete users from the Super Admin console.
 * Suspend, delete and a new password go through a confirm modal (`pending`); reactivate is immediate.
 */
export function useUserActions() {
  const { invalidate } = useInvalidateQueries();
  const [pending, setPending] = useState<PendingUserAction>(null);
  const [busyUserId, setBusyUserId] = useState<string | null>(null);
  const [error, setError] = useState<string | null>(null);
  // Said once: gone when its window is closed.
  const [newLogin, setNewLogin] = useState<PersonLogin | null>(null);

  const run = async (user: AdminUser, action: () => Promise<unknown>, fallback: string) => {
    setBusyUserId(user.id);
    setError(null);
    try {
      await action();
      invalidate(['admin-users']);
      setPending(null);
    } catch (err) {
      setError(errorMessage(err, fallback));
    } finally {
      setBusyUserId(null);
    }
  };

  const setStatus = (user: AdminUser, status: 'active' | 'suspended') =>
    run(
      user,
      () => apiPatch(IDENTITY.ADMIN_USER_STATUS(user.id), { status }),
      `Failed to ${status === 'active' ? 'reactivate' : 'suspend'} ${fullName(user)}.`,
    );

  const givePassword = async (user: AdminUser) => {
    const { data } = await apiPost<{ email: string; initialPassword: string }>(IDENTITY.ADMIN_USER_FIRST_PASSWORD(user.id));
    setNewLogin({ name: fullName(user), email: data.email, password: data.initialPassword });
  };

  const CONFIRMED = {
    suspend: (user: AdminUser) => setStatus(user, 'suspended'),
    delete: (user: AdminUser) => run(user, () => apiDelete(IDENTITY.ADMIN_USER(user.id)), `Failed to delete ${fullName(user)}.`),
    password: (user: AdminUser) => run(user, () => givePassword(user), `Failed to make a new password for ${fullName(user)}.`),
  };
  const confirm = () => (pending ? CONFIRMED[pending.kind](pending.user) : Promise.resolve());

  const ask = (kind: NonNullable<PendingUserAction>['kind']) => (user: AdminUser) => {
    setError(null);
    setPending({ kind, user });
  };

  return {
    pending,
    busyUserId,
    error,
    clearError: () => setError(null),
    newLogin,
    closeNewLogin: () => setNewLogin(null),
    requestSuspend: ask('suspend'),
    requestDelete: ask('delete'),
    requestPassword: ask('password'),
    activate: (user: AdminUser) => setStatus(user, 'active'),
    confirm,
    cancel: () => { if (!busyUserId) setPending(null); },
  };
}
