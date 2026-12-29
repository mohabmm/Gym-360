import { useState } from 'react';
import { useMutation, useQuery } from '@tanstack/react-query';
import apiClient from '@/lib/api-client';
import { paymentNumbers } from '@/lib/send-once';
import { listData, postData, useGymId } from './query-helpers';
import { useRefreshMoney } from './useBilling';

/** One line of a package's account. A cancelled one stays, with its reason. */
export interface PackagePayment {
  id: string;
  amount: number;
  paymentMethod: string;
  status: 'Completed' | 'Voided' | string;
  paidAt?: string | null;
  recordedByName?: string | null;
  voidReason?: string | null;
  voidedByName?: string | null;
}

const accountUrl = (packageId: string) => `/billing/packages/${packageId}/payments`;

export function usePackagePayments(packageId: string) {
  const gymId = useGymId();
  return useQuery<PackagePayment[]>({
    // Under 'packages': money written down anywhere refreshes the account too.
    queryKey: ['packages', gymId, 'account', packageId],
    enabled: !!packageId,
    queryFn: async () => listData<PackagePayment>(await apiClient.get(accountUrl(packageId))),
  });
}

export interface MoneyTyped {
  amount: number;
  paymentMethod: string;
}

/**
 * Writes down money for a package. Sent again after a lost answer it is the same money (same number);
 * `paidBefore` is what this page shows as paid, so two people at the desk don't write the same sum twice.
 */
export function useReceivePackageMoney(packageId: string) {
  const refreshMoney = useRefreshMoney();
  const [numbers] = useState(() => paymentNumbers());
  return useMutation({
    mutationFn: ({ paidBefore, ...money }: MoneyTyped & { paidBefore: number }) =>
      postData(accountUrl(packageId), { paymentId: numbers.numberFor({ packageId, ...money }), ...money, paidBefore }),
    onSuccess: () => numbers.recorded(),
    // Also after a refusal: money the other person at the desk wrote down has to be seen at once.
    onSettled: refreshMoney,
  });
}

/** Cancels a payment with the reason and, when something was received after all, writes that in its place. */
export function useCorrectPackagePayment(packageId: string) {
  const refreshMoney = useRefreshMoney();
  const [numbers] = useState(() => paymentNumbers());
  return useMutation({
    mutationFn: ({ paymentId, reason, instead }: { paymentId: string; reason: string; instead?: MoneyTyped }) =>
      postData(`${accountUrl(packageId)}/${paymentId}/correct`, {
        reason,
        ...(instead ? { ...instead, paymentId: numbers.numberFor({ paymentId, ...instead }) } : {}),
      }),
    onSuccess: () => numbers.recorded(),
    onSettled: refreshMoney,
  });
}
