'use client';

import { useState } from 'react';
import { Modal } from '@gym360/ui';
import { useMayCorrect } from '@/lib/hooks/usePackageCorrections';
import { useCorrectionText } from '@/lib/corrections-text';
import { canBeCorrected, correctionLines, sessionsTaken, type CorrectablePackage } from '@/lib/package-corrections';
import { priceText } from '@/lib/package-money';
import { CancelPackageModal } from './CancelPackageModal';
import { CorrectPriceModal } from './CorrectPriceModal';
import { PLAIN } from './Fields';
import { PackageMoneyModal } from './PackageMoneyModal';

type Step = 'ask' | 'package' | 'price' | 'payment';

/** What was put right on a package, always on it: the cancelled rest or the corrected price. */
export function CorrectionLines({ pkg }: { pkg: CorrectablePackage }) {
  const lines = correctionLines(pkg, useCorrectionText());
  if (lines.length === 0) return null;
  return (
    <div className="mt-2 text-xs text-muted-foreground">
      {lines.map((text, i) => <p key={text} className={i === 0 ? 'font-semibold text-amber-700 dark:text-amber-300' : ''}>{text}</p>)}
    </div>
  );
}

/** On a running package: the way to put a wrong sale right. */
export function WrongSaleButton({ pkg }: { pkg: CorrectablePackage }) {
  const t = useCorrectionText();
  const may = useMayCorrect();
  const [step, setStep] = useState<Step | null>(null);
  const close = () => setStep(null);
  if (!may || (!canBeCorrected(pkg) && !step)) return null;
  return (
    <>
      {/* A free trial has nothing else to be wrong than the package itself. */}
      <button type="button" onClick={() => setStep(pkg.moneyState === 'Free' ? 'package' : 'ask')} className="text-sm font-medium text-primary hover:underline">
        {t.wrongSale}
      </button>
      {step === 'ask' && <WhatWasWrong pkg={pkg} onPick={setStep} onClose={close} />}
      {step === 'package' && <CancelPackageModal pkg={pkg} onClose={close} />}
      {step === 'price' && <CorrectPriceModal pkg={pkg} onClose={close} />}
      {step === 'payment' && <PackageMoneyModal pkg={pkg} onClose={close} />}
    </>
  );
}

function WhatWasWrong({ pkg, onPick, onClose }: { pkg: CorrectablePackage; onPick: (step: Step) => void; onClose: () => void }) {
  const t = useCorrectionText();
  const choices: [Step, string, string][] = [
    ['package', t.wrongPackage, t.question(pkg.remainingSessions, sessionsTaken(pkg))],
    ['price', t.wrongPrice, t.priceNow(priceText(pkg.totalPrice))],
    ['payment', t.wrongPayment, t.wrongPaymentHint],
  ];
  return (
    <Modal open onClose={onClose} title={t.whatWasWrong} size="md" footer={<button onClick={onClose} className={PLAIN}>{t.back}</button>}>
      <div className="space-y-2">
        {choices.map(([step, title, about]) => (
          <button key={step} type="button" onClick={() => onPick(step)} className="block w-full rounded-lg border p-3 text-start hover:bg-muted">
            <span className="block text-sm font-semibold">{title}</span>
            <span className="block text-xs text-muted-foreground">{about}</span>
          </button>
        ))}
      </div>
    </Modal>
  );
}
