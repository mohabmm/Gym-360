'use client';

import { useState } from 'react';
import { toast } from 'sonner';
import { Modal } from '@gym360/ui';
import { receivedOf } from '@/lib/assign-package';
import { apiErrorMessage } from '@/lib/api-error';
import { useAssignPackage, useSessionPackageTemplates } from '@/lib/hooks/useBilling';
import { useMembers } from '@/lib/hooks/useMembers';
import { useTrainers } from '@/lib/hooks/useTrainers';
import { priceText } from '@/lib/package-money';
import { payChoices, usePackageText } from '@/lib/package-text';
import { MemberPick } from '@/components/members/MemberPick';
import { Amount, Pick, PLAIN, PRIMARY, Problem } from './Fields';

/** What the sale starts from: a request to buy names the member, the coach and the package. */
export interface SaleStart {
  memberId?: string;
  trainerId?: string;
  templateId?: string;
}

function useSale(start: SaleStart, onClose: () => void) {
  const t = usePackageText();
  const [sale, setSale] = useState({ memberId: '', trainerId: '', templateId: '', paymentMethod: 'Cash', received: '', ...start });
  const [problem, setProblem] = useState<string | null>(null);
  const assignPackage = useAssignPackage();

  function submit(price: number) {
    if ([sale.memberId, sale.trainerId, sale.templateId].includes('')) {
      setProblem(t.pickAll);
      return;
    }
    const { received, ...rest } = sale;
    const part = sale.paymentMethod ? receivedOf(received, price) : {};
    if (!part) {
      setProblem(t.badReceived);
      return;
    }
    setProblem(null);
    assignPackage.mutate({ ...rest, ...part }, {
      onSuccess: () => {
        toast.success(t.sold);
        onClose();
      },
      onError: (err) => setProblem(apiErrorMessage(err, t.saleFailed)),
    });
  }
  // What was wrong is being put right: it is not said any more.
  const set = (part: Partial<typeof sale>) => {
    setSale({ ...sale, ...part });
    setProblem(null);
  };
  return { sale, set, submit, problem, saving: assignPackage.isPending };
}

/** Sells one of the gym's packages to a member with one of its active coaches; paid in full, a part now, or not yet. */
export function AssignPackageModal({ start = {}, onClose }: { start?: SaleStart; onClose: () => void }) {
  const t = usePackageText();
  const { data: members = [] } = useMembers();
  const { data: trainers = [] } = useTrainers();
  const { data: templates = [] } = useSessionPackageTemplates();
  const { sale, set, submit, problem, saving } = useSale(start, onClose);
  const price = templates.find((p) => p.id === sale.templateId)?.totalPrice ?? 0;
  const packages = templates.filter((p) => p.isActive).map((p) => ({ id: p.id, name: `${p.name} — ${priceText(p.totalPrice)}` }));

  return (
    <Modal
      open
      onClose={() => !saving && onClose()}
      title={t.sell}
      size="md"
      footer={
        <>
          <button onClick={onClose} disabled={saving} className={PLAIN}>{t.cancel}</button>
          <button onClick={() => submit(price)} disabled={saving} className={PRIMARY}>{t.sell}</button>
        </>
      }
    >
      <div className="space-y-3">
        <MemberPick label={t.member} value={sale.memberId} members={members} onPick={(memberId) => set({ memberId })} />
        <Pick label={t.coach} none="…" value={sale.trainerId} options={trainers.filter((c) => c.status === 'active')} onPick={(trainerId) => set({ trainerId })} />
        <Pick label={t.package} none="…" value={sale.templateId} options={packages} onPick={(templateId) => set({ templateId })} />
        <div className="grid grid-cols-2 gap-3">
          <Pick label={t.howPaid} value={sale.paymentMethod} options={payChoices(t)} none={t.notPaidYet} onPick={(paymentMethod) => set({ paymentMethod })} />
          {sale.paymentMethod && <Amount label={t.receivedNow} value={sale.received} placeholder={t.allOfIt} onChange={(received) => set({ received })} />}
        </div>
        <Problem text={problem} />
      </div>
    </Modal>
  );
}
