import { useState } from 'react';
import { toast } from 'sonner';
import { FEATURE_FLAG_KEYS as K, Modal, type TrainerListItem } from '@gym360/ui';
import { Amount, Field, INPUT, Pick, PLAIN, PRIMARY, Problem } from '@/components/billing/Fields';
import { apiErrorMessage } from '@/lib/api-error';
import { useStaffFlags } from '@/lib/feature-flags';
import { useSessionPackageTemplates } from '@/lib/hooks/useBilling';
import { useMemberSale } from '@/lib/hooks/useMemberSale';
import { usePendingInterests } from '@/lib/hooks/usePt';
import { MOST_SESSIONS, MOST_TRIAL, OTHER, TRIAL, saleProblem, saleRequest, startOfSale, termsOf, type Offers, type SaleForm } from '@/lib/member-sale';
import { priceText } from '@/lib/package-money';
import { payChoices, usePackageText } from '@/lib/package-text';
import { usePtText } from '@/lib/pt-text';
import { useSaleText } from '@/lib/sale-text';
import { useSiteText } from '@/lib/site-text';

type SetForm = (changed: Partial<SaleForm>) => void;

/** What can be sold to this member here; undefined while the gym's packages and the member's request are being read. */
function useOffers(memberId: string): Offers | undefined {
  const { isEnabled } = useStaffFlags();
  const packages = isEnabled(K.PT_PACKAGES);
  const { data: templates, isLoading } = useSessionPackageTemplates(packages);
  const { data: leads, isLoading: asking } = usePendingInterests(isEnabled(K.PT_PACKAGE_INTEREST));
  if (isLoading || asking) return undefined;
  return {
    templates: packages ? (templates ?? []).filter((p) => p.isActive) : [],
    asked: leads?.find((lead) => lead.memberId === memberId),
    packages,
    trials: isEnabled(K.PT_TRIAL_SESSIONS),
  };
}

function useSale(memberId: string, offers: Offers, onClose: () => void) {
  const t = useSaleText();
  const p = usePackageText();
  const [form, setForm] = useState(() => startOfSale(offers));
  const [problem, setProblem] = useState<string | null>(null);
  const { sell, selling } = useMemberSale();
  const { sessions, price } = termsOf(form, offers.templates);
  const isTrial = form.what === TRIAL;
  const asksForMoney = isTrial || price > 0;
  // An empty price gave the sessions away without a word.
  const isMeant = () => asksForMoney || window.confirm(p.freeQuestion(sessions));

  const submit = () => {
    const wrong = saleProblem(form, offers.templates, t, p);
    setProblem(wrong);
    if (wrong || !isMeant()) return;
    sell(saleRequest(form, offers.templates, memberId), {
      onSuccess: () => {
        toast.success(isTrial ? t.given(sessions) : t.sold(sessions));
        onClose();
      },
      onError: (err) => setProblem(apiErrorMessage(err, t.failed)),
    });
  };
  const set: SetForm = (changed) => {
    setForm({ ...form, ...changed });
    // It was about what stood there before.
    setProblem(null);
  };
  return { form, set, price, problem, submit, selling };
}

function TrainerPick({ trainers, form, set }: { trainers: TrainerListItem[]; form: SaleForm; set: SetForm }) {
  const t = useSaleText();
  const options = trainers
    .filter((coach) => coach.status === 'active')
    .map((coach) => ({ id: coach.id, name: [coach.name, coach.specializations?.join(', ')].filter(Boolean).join(' — ') }));
  return (
    <div>
      <Pick label={t.trainer} none={t.pickTrainer} value={form.trainerId} options={options} onPick={(trainerId) => set({ trainerId })} />
      {options.length === 0 && <p className="text-xs text-muted-foreground mt-1">{t.noTrainers}</p>}
    </div>
  );
}

/** The gym's packages first; any other number and the free trial after them. */
function WhatPick({ offers, form, set }: { offers: Offers; form: SaleForm; set: SetForm }) {
  const t = useSaleText();
  const pt = usePtText();
  const { asked } = offers;
  const options = [
    ...offers.templates.map((p) => ({ id: p.id, name: t.offer(p.name, p.sessionCount, priceText(p.totalPrice)) })),
    ...(offers.packages ? [{ id: OTHER, name: t.otherNumber }] : []),
    ...(offers.trials ? [{ id: TRIAL, name: t.freeTrial }] : []),
  ];
  return (
    <div>
      <Pick label={t.what} value={form.what} options={options} onPick={(what) => set({ what, sessionCount: what === TRIAL ? '1' : '', totalPrice: '', received: '' })} />
      {asked?.requestedSessions && (
        <p className="mt-1 text-xs font-medium text-emerald-700 dark:text-emerald-400">{t.asked(asked.requestedPackageName || pt.sessionsCount(asked.requestedSessions))}</p>
      )}
    </div>
  );
}

function NumbersOf({ form, set }: { form: SaleForm; set: SetForm }) {
  const t = useSaleText();
  const isTrial = form.what === TRIAL;
  if (!isTrial && form.what !== OTHER) return null;
  return (
    <>
      <div className="grid grid-cols-2 gap-4">
        <Field label={t.sessions}>
          <input type="number" min={1} max={isTrial ? MOST_TRIAL : MOST_SESSIONS} step={1} value={form.sessionCount} onChange={(e) => set({ sessionCount: e.target.value })} className={INPUT} />
        </Field>
        {!isTrial && <Amount label={t.price} value={form.totalPrice} placeholder={t.pricePlaceholder} onChange={(totalPrice) => set({ totalPrice })} />}
      </div>
      <p className="text-xs text-muted-foreground">{isTrial ? t.trialHint : t.priceHint}</p>
    </>
  );
}

function MoneyOf({ form, set }: { form: SaleForm; set: SetForm }) {
  const t = useSaleText();
  const p = usePackageText();
  return (
    <>
      <div className="grid grid-cols-2 gap-4">
        <Pick label={t.method} value={form.paymentMethod} options={payChoices(p)} none={p.notPaidYet} onPick={(paymentMethod) => set({ paymentMethod })} />
        {form.paymentMethod && <Amount label={p.receivedNow} value={form.received} placeholder={p.allOfIt} onChange={(received) => set({ received })} />}
      </div>
      <p className="text-xs text-muted-foreground">{t.moneyHint}</p>
    </>
  );
}

interface Props {
  onClose: () => void;
  memberId: string;
  trainers: TrainerListItem[];
}

function SaleWindow({ onClose, memberId, trainers, offers }: Props & { offers: Offers }) {
  const t = useSaleText();
  const site = useSiteText();
  const { form, set, price, problem, submit, selling } = useSale(memberId, offers, onClose);
  const doIt = form.what === TRIAL ? t.give : t.sell;
  return (
    <Modal
      open
      onClose={() => !selling && onClose()}
      title={t.title}
      size="md"
      footer={
        <>
          <button onClick={onClose} disabled={selling} className={PLAIN}>{site.cancel}</button>
          <button onClick={submit} disabled={selling} className={PRIMARY}>{selling ? t.selling : doIt}</button>
        </>
      }
    >
      <div className="space-y-4">
        <TrainerPick trainers={trainers} form={form} set={set} />
        <WhatPick offers={offers} form={form} set={set} />
        <NumbersOf form={form} set={set} />
        {price > 0 && <MoneyOf form={form} set={set} />}
        <Problem text={problem} />
      </div>
    </Modal>
  );
}

/** Sells this member sessions with a coach: one of the gym's packages, any other number, or the free trial. */
export function AssignTrainerModal({ open, ...sale }: Props & { open: boolean }) {
  const offers = useOffers(sale.memberId);
  return open && offers ? <SaleWindow {...sale} offers={offers} /> : null;
}
