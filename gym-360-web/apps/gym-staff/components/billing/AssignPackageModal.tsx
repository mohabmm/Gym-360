'use client';

import { useState } from 'react';
import { toast } from 'sonner';
import { Modal, formatCurrency } from '@gym360/ui';
import { SALE_PAYMENT_METHODS } from '@/lib/assign-package';
import { useAssignPackage } from '@/lib/hooks/useBilling';
import { useTrainers } from '@/lib/hooks/useTrainers';
import { apiErrorMessage } from '@/lib/api-error';

interface Option {
  id: string;
  name: string;
}

interface PackageOption extends Option {
  totalPrice: number;
  isActive: boolean;
}

interface Props {
  open: boolean;
  onClose: () => void;
  members: Option[];
  templates: PackageOption[];
}

interface PickerProps {
  label: string;
  value: string;
  options: Option[];
  onPick: (id: string) => void;
  none?: string;
}

const emptySale = { memberId: '', trainerId: '', templateId: '', paymentMethod: 'Cash' };

const PAYMENTS = SALE_PAYMENT_METHODS.map((m) => ({ id: m.value, name: m.label }));

function Picker({ label, value, options, onPick, none = `Select ${label.toLowerCase()}...` }: PickerProps) {
  return (
    <label className="block">
      <span className="text-sm font-medium">{label}</span>
      <select value={value} onChange={(e) => onPick(e.target.value)} className="mt-1 w-full h-9 rounded-lg border px-3 text-sm">
        <option value="">{none}</option>
        {options.map((o) => <option key={o.id} value={o.id}>{o.name}</option>)}
      </select>
    </label>
  );
}

/** Sells a package template to a member with one of the gym's active coaches. */
export function AssignPackageModal({ open, onClose, members, templates }: Props) {
  const [sale, setSale] = useState(emptySale);
  const { data: trainers = [] } = useTrainers();
  const assignPackage = useAssignPackage();
  const packages = templates
    .filter((t) => t.isActive)
    .map((t) => ({ id: t.id, name: `${t.name} — ${formatCurrency(t.totalPrice)}` }));

  function submit() {
    if ([sale.memberId, sale.trainerId, sale.templateId].includes('')) {
      toast.error('Select a member, a trainer and a template.');
      return;
    }
    assignPackage.mutate(sale, {
      onSuccess: () => {
        toast.success('Package assigned.');
        setSale(emptySale);
        onClose();
      },
      onError: (err) => toast.error(apiErrorMessage(err, 'Failed to assign package.')),
    });
  }

  return (
    <Modal
      open={open}
      onClose={onClose}
      title="Assign Package to Member"
      size="md"
      footer={
        <>
          <button onClick={onClose} className="rounded-lg border px-4 py-2 text-sm font-medium hover:bg-muted">Cancel</button>
          <button onClick={submit} disabled={assignPackage.isPending} className="rounded-lg bg-primary px-4 py-2 text-sm font-medium text-white hover:bg-primary/90 disabled:opacity-50">Assign</button>
        </>
      }
    >
      <div className="space-y-3">
        <Picker label="Member" value={sale.memberId} options={members} onPick={(memberId) => setSale({ ...sale, memberId })} />
        <Picker label="Trainer" value={sale.trainerId} options={trainers.filter((t) => t.status === 'active')} onPick={(trainerId) => setSale({ ...sale, trainerId })} />
        <Picker label="Template" value={sale.templateId} options={packages} onPick={(templateId) => setSale({ ...sale, templateId })} />
        <Picker label="Paid by" value={sale.paymentMethod} options={PAYMENTS} none="Not paid yet" onPick={(paymentMethod) => setSale({ ...sale, paymentMethod })} />
      </div>
    </Modal>
  );
}
