import { useState } from 'react';
import { useMutation, useQueryClient } from '@tanstack/react-query';
import { useSession } from 'next-auth/react';
import { FEATURE_FLAG_KEYS as K } from '@gym360/ui';
import { useStaffFlags } from '@/lib/feature-flags';
import { paymentNumbers } from '@/lib/send-once';
import { postData } from './query-helpers';
import { useRefreshMoney } from './useBilling';
import type { MoneyTyped } from './usePackageMoney';

const packageUrl = (packageId: string, what: string) => `/billing/packages/${packageId}/${what}`;

/** The manager and the owner always; the reception while the gym's switch is on (it is, unless turned off). */
export function useMayCorrect(): boolean {
  const { data: session } = useSession();
  const { isEnabled } = useStaffFlags();
  return session?.user?.staffSubRole !== 'receptionist' || isEnabled(K.PT_DESK_CORRECTIONS);
}

export interface PackageCancel {
  reason: string;
  /** How many sessions the question on the page said would be cancelled. */
  sessionsLeft: number;
  givenBack?: MoneyTyped;
}

/** Cancels what is left of a package sold by mistake. Sent again after a lost answer it is the same cancel. */
export function useCancelPackage(packageId: string) {
  const refreshMoney = useRefreshMoney();
  const qc = useQueryClient();
  const [numbers] = useState(() => paymentNumbers());
  return useMutation({
    mutationFn: ({ reason, sessionsLeft, givenBack }: PackageCancel) =>
      postData(packageUrl(packageId, 'cancel'), {
        reason,
        sessionsLeft,
        ...(givenBack && {
          givenBack: givenBack.amount,
          paymentMethod: givenBack.paymentMethod,
          paymentId: numbers.numberFor({ packageId, ...givenBack }),
        }),
      }),
    // Also after a refusal: the sessions left may have changed since the page.
    onSettled: () => {
      refreshMoney();
      void qc.invalidateQueries({ queryKey: ['member-sessions'] });
    },
  });
}

/** Puts right only the price; the package and its sessions go on. */
export function useCorrectPackagePrice(packageId: string) {
  const refreshMoney = useRefreshMoney();
  return useMutation({
    mutationFn: (price: { totalPrice: number; reason: string }) => postData(packageUrl(packageId, 'price'), price),
    onSettled: refreshMoney,
  });
}

/** Hands back money the gym still keeps of a cancelled package. */
export function useGivePackageMoneyBack(packageId: string) {
  const refreshMoney = useRefreshMoney();
  const [numbers] = useState(() => paymentNumbers());
  return useMutation({
    mutationFn: (money: MoneyTyped) =>
      postData(packageUrl(packageId, 'refunds'), { paymentId: numbers.numberFor({ packageId, ...money }), ...money }),
    onSuccess: () => {
      numbers.recorded();
      refreshMoney();
    },
  });
}
