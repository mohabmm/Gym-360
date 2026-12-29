'use client';

import { Modal } from '@gym360/ui';
import { useCorrectionText } from '@/lib/corrections-text';
import type { OpenPackage, PackageStep } from '@/lib/open-package';
import { sessionsTaken, type CorrectablePackage } from '@/lib/package-corrections';
import { priceText } from '@/lib/package-money';
import { CancelPackageModal } from './CancelPackageModal';
import { CorrectPriceModal } from './CorrectPriceModal';
import { PLAIN } from './Fields';
import { PackageMoneyModal } from './PackageMoneyModal';

interface Props {
  opened: OpenPackage | null;
  onStep: (step: PackageStep) => void;
  onClose: () => void;
}

/** The window that is open about a package. It stands outside the row it was opened from, so it stays when the row leaves the list. */
export function PackageWindow({ opened, onStep, onClose }: Props) {
  if (!opened) return null;
  const { pkg, step } = opened;
  if (step === 'money') return <PackageMoneyModal pkg={pkg} onClose={onClose} />;
  if (step === 'cancel') return <CancelPackageModal pkg={pkg} onClose={onClose} />;
  if (step === 'price') return <CorrectPriceModal pkg={pkg} onClose={onClose} />;
  return <WhatWasWrong pkg={pkg} onStep={onStep} onClose={onClose} />;
}

function WhatWasWrong({ pkg, onStep, onClose }: { pkg: CorrectablePackage; onStep: (step: PackageStep) => void; onClose: () => void }) {
  const t = useCorrectionText();
  const choices: [PackageStep, string, string][] = [
    ['cancel', t.wrongPackage, t.question(pkg.remainingSessions, sessionsTaken(pkg))],
    ['price', t.wrongPrice, t.priceNow(priceText(pkg.totalPrice))],
    ['money', t.wrongPayment, t.wrongPaymentHint],
  ];
  return (
    <Modal open onClose={onClose} title={t.whatWasWrong} size="md" footer={<button onClick={onClose} className={PLAIN}>{t.back}</button>}>
      <div className="space-y-2">
        {choices.map(([step, title, about]) => (
          <button key={step} type="button" onClick={() => onStep(step)} className="block w-full rounded-lg border p-3 text-start hover:bg-muted">
            <span className="block text-sm font-semibold">{title}</span>
            <span className="block text-xs text-muted-foreground">{about}</span>
          </button>
        ))}
      </div>
    </Modal>
  );
}
