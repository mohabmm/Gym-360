import { useAssignPackage } from './useBilling';
import { useQuickAssignTrainer } from './useMembers';
import type { saleRequest } from '@/lib/member-sale';

interface Told {
  onSuccess: () => void;
  onError: (err: unknown) => void;
}

/** Sells what was picked: a package of the gym's list, or any number of sessions (the free trial too). */
export function useMemberSale() {
  const fromList = useAssignPackage();
  const ofAnySize = useQuickAssignTrainer();
  const sell = (request: ReturnType<typeof saleRequest>, told: Told) => {
    if (request.fromList) fromList.mutate(request.fromList, told);
    else ofAnySize.mutate(request.ofAnySize, told);
  };
  return { sell, selling: fromList.isPending || ofAnySize.isPending };
}
