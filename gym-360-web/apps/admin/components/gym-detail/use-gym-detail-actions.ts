'use client';

import { useState } from 'react';
import { useRouter } from 'next/navigation';
import { apiPost, apiPut, GYMS as GYMS_ENDPOINTS, useInvalidateQueries } from '@gym360/ui';
import { useChangePlan, useSuspendGym, useDeleteGym } from '@/lib/hooks';
import { errorMessage } from '@/lib/gym-detail';
import { useGymText } from '@/lib/gyms-text';

export interface EditGymForm {
  name: string;
}

export interface ChangePlanInput {
  planId: string;
  reason: string;
}

/** Shared busy/error state for the gym-detail header and modal actions. */
function useBusyAction() {
  const [busyAction, setBusyAction] = useState(false);
  const [actionError, setActionError] = useState<string | null>(null);

  /** Runs `task`, surfacing any thrown error as `actionError` (falls back to `fallback`). */
  const runGuarded = async (task: () => Promise<void>, fallback: string) => {
    setBusyAction(true);
    setActionError(null);
    try {
      await task();
    } catch (err: unknown) {
      setActionError(errorMessage(err, fallback));
    } finally {
      setBusyAction(false);
    }
  };

  return { busyAction, actionError, setActionError, runGuarded };
}

export function useGymDetailActions(gymId: string) {
  const t = useGymText();
  const router = useRouter();
  const { invalidate } = useInvalidateQueries();
  const suspendGym = useSuspendGym();
  const deleteGym = useDeleteGym();
  const movePlan = useChangePlan();
  const busy = useBusyAction();

  /** The gym's own page and every list it is in. */
  const invalidateGym = () => invalidate(['gyms']);

  const saveEdit = (form: EditGymForm, onDone: () => void) =>
    busy.runGuarded(async () => {
      await apiPut(GYMS_ENDPOINTS.UPDATE(gymId), form);
      invalidateGym();
      onDone();
    }, t.failed.edit);

  const reactivate = (onDone: () => void) =>
    busy.runGuarded(async () => {
      await apiPost(GYMS_ENDPOINTS.REACTIVATE(gymId), {});
      invalidateGym();
      onDone();
    }, t.failed.reactivate);

  const changePlan = ({ planId, reason }: ChangePlanInput, onDone: () => void) =>
    busy.runGuarded(async () => {
      await movePlan.mutateAsync({ gymId, planId, reason });
      onDone();
    }, t.failed.plan);

  const remove = (onDone: () => void) =>
    busy.runGuarded(async () => {
      await deleteGym.mutateAsync({ gymId });
      onDone();
      router.push('/gyms');
    }, t.failed.remove);

  const suspend = (reason: string, onDone: () => void) =>
    busy.runGuarded(async () => {
      await suspendGym.mutateAsync({ gymId, reason });
      onDone();
    }, t.failed.suspend);

  return {
    busyAction: busy.busyAction,
    actionError: busy.actionError,
    clearActionError: () => busy.setActionError(null),
    saveEdit,
    reactivate,
    changePlan,
    remove,
    suspend,
  };
}

export type GymDetailActions = ReturnType<typeof useGymDetailActions>;
