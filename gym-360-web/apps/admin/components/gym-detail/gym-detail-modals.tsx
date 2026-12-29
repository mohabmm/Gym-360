'use client';

import { useState, type ReactNode } from 'react';
import { ConfirmModal, Modal, formatCurrency, type Gym, type SubscriptionPlan } from '@gym360/ui';
import { confirmsGymName } from '@/lib/gym-detail';
import { plansOnOffer } from '@/lib/plans';
import type { GymDetailActions } from './use-gym-detail-actions';
import { useAdminText } from '@/lib/admin-text';
import { useGymText } from '@/lib/gyms-text';

const CANCEL_CLASS = 'rounded-lg border px-4 py-2 text-sm font-medium hover:bg-muted';
const PRIMARY_CLASS = 'rounded-lg bg-primary px-4 py-2 text-sm font-medium text-white hover:bg-primary/90 disabled:opacity-50';

interface ModalFooterProps {
  onCancel: () => void;
  onConfirm: () => void;
  disabled: boolean;
  busy: boolean;
  busyLabel: string;
  label: string;
  confirmClass: string;
}

function ModalFooter({ onCancel, onConfirm, disabled, busy, busyLabel, label, confirmClass }: ModalFooterProps) {
  const { cancel } = useAdminText();
  return (
    <>
      <button onClick={onCancel} className={CANCEL_CLASS}>
        {cancel}
      </button>
      <button onClick={onConfirm} disabled={disabled} className={confirmClass}>
        {busy ? busyLabel : label}
      </button>
    </>
  );
}

function Field({ label, children }: { label: ReactNode; children: ReactNode }) {
  return (
    <div>
      <label className="block text-sm font-medium mb-1.5">{label}</label>
      {children}
    </div>
  );
}

interface GymModalProps {
  gym: Gym;
  actions: GymDetailActions;
  onClose: () => void;
}

export function SuspendGymModal({ gym, actions, onClose }: GymModalProps) {
  const t = useGymText();
  const [reason, setReason] = useState('');
  const handleSuspend = async () => {
    if (!reason.trim()) return;
    await actions.suspend(reason.trim(), onClose);
  };

  return (
    <Modal
      open
      onClose={onClose}
      title={t.suspendTitle}
      size="md"
      footer={
        <ModalFooter
          onCancel={onClose}
          onConfirm={handleSuspend}
          disabled={actions.busyAction || !reason.trim()}
          busy={actions.busyAction}
          busyLabel={t.suspending}
          label={t.suspend}
          confirmClass="rounded-lg bg-amber-600 px-4 py-2 text-sm font-medium text-white hover:bg-amber-700 disabled:opacity-50"
        />
      }
    >
      <div className="space-y-3">
        <p className="text-sm text-muted-foreground">
          {t.suspendHint(gym.name)}
        </p>
        <Field label={t.reason}>
          <textarea
            value={reason}
            onChange={(e) => setReason(e.target.value)}
            rows={3}
            maxLength={500}
            placeholder={t.suspendExample}
            className="w-full rounded-lg border border-input bg-background px-3 py-2 text-sm"
          />
        </Field>
      </div>
    </Modal>
  );
}

export function ReactivateGymModal({ gym, actions, onClose }: GymModalProps) {
  const t = useGymText();
  return (
    <ConfirmModal
      open
      onClose={onClose}
      onConfirm={() => actions.reactivate(onClose)}
      title={t.reactivateTitle}
      description={t.reactivateHint(gym.name)}
      confirmLabel={t.reactivate}
      variant="success"
      isLoading={actions.busyAction}
    />
  );
}

export function DeleteGymModal({ gym, actions, onClose }: GymModalProps) {
  const t = useGymText();
  const [confirmName, setConfirmName] = useState('');
  const nameMatches = confirmsGymName(confirmName, gym.name);
  const handleDelete = async () => {
    if (!nameMatches) return;
    await actions.remove(onClose);
  };

  return (
    <Modal
      open
      onClose={onClose}
      title={t.deleteTitle}
      size="md"
      footer={
        <ModalFooter
          onCancel={onClose}
          onConfirm={handleDelete}
          disabled={actions.busyAction || !nameMatches}
          busy={actions.busyAction}
          busyLabel={t.deleting}
          label={t.deleteForever}
          confirmClass="rounded-lg bg-red-600 px-4 py-2 text-sm font-medium text-white hover:bg-red-700 disabled:opacity-50"
        />
      }
    >
      <div className="space-y-3">
        <div className="rounded-lg border border-red-200 bg-red-50 p-3 text-sm text-red-700 dark:border-red-800 dark:bg-red-950/20 dark:text-red-400">
          <p className="font-semibold">{t.noWayBack}</p>
          <p className="mt-1">{t.deleteHint(gym.name)}</p>
        </div>
        <Field label={t.typeToConfirm(gym.name)}>
          <input
            type="text"
            value={confirmName}
            onChange={(e) => setConfirmName(e.target.value)}
            placeholder={gym.name}
            className="w-full rounded-lg border border-input bg-background px-3 py-2 text-sm"
          />
        </Field>
      </div>
    </Modal>
  );
}

export function EditGymModal({ gym, actions, onClose }: GymModalProps) {
  const t = useGymText();
  const common = useAdminText();
  const [form, setForm] = useState({ name: gym.name });

  return (
    <Modal
      open
      onClose={onClose}
      title={t.editTitle}
      size="md"
      footer={
        <ModalFooter
          onCancel={onClose}
          onConfirm={() => actions.saveEdit(form, onClose)}
          disabled={actions.busyAction || !form.name.trim()}
          busy={actions.busyAction}
          busyLabel={common.saving}
          label={common.save}
          confirmClass={PRIMARY_CLASS}
        />
      }
    >
      <div className="space-y-4">
        <Field label={t.name}>
          <input
            type="text"
            value={form.name}
            onChange={(e) => setForm({ name: e.target.value })}
            className="w-full h-9 rounded-lg border border-input bg-background px-3 text-sm"
          />
        </Field>
      </div>
    </Modal>
  );
}

interface ChangePlanModalProps {
  actions: GymDetailActions;
  plans: SubscriptionPlan[];
  currentPlanId: string;
  onClose: () => void;
}

export function ChangePlanModal({ actions, plans, currentPlanId, onClose }: ChangePlanModalProps) {
  const t = useGymText();
  const [targetPlanId, setTargetPlanId] = useState(currentPlanId);
  const [reason, setReason] = useState('');
  const canSubmit = targetPlanId !== currentPlanId && Boolean(reason.trim());
  const handleChangePlan = async () => {
    if (!canSubmit) return;
    await actions.changePlan({ planId: targetPlanId, reason: reason.trim() }, onClose);
  };

  return (
    <Modal
      open
      onClose={onClose}
      title={t.changePlan}
      size="md"
      footer={
        <ModalFooter
          onCancel={onClose}
          onConfirm={handleChangePlan}
          disabled={actions.busyAction || !canSubmit}
          busy={actions.busyAction}
          busyLabel={t.updating}
          label={t.changePlan}
          confirmClass={PRIMARY_CLASS}
        />
      }
    >
      <div className="space-y-3">
        <Field label={t.newPlan}>
          <select
            value={targetPlanId}
            onChange={(e) => setTargetPlanId(e.target.value)}
            className="w-full h-9 rounded-lg border border-input bg-background px-3 text-sm"
          >
            {!currentPlanId && <option value="">{t.choosePlan}</option>}
            {plansOnOffer(plans, currentPlanId).map((p) => (
              <option key={p.id} value={p.id}>
                {p.name} — {t.perMonth(formatCurrency(p.monthlyPriceEgp))}
              </option>
            ))}
          </select>
        </Field>
        <Field label={t.reason}>
          <textarea
            value={reason}
            onChange={(e) => setReason(e.target.value)}
            rows={2}
            maxLength={500}
            placeholder={t.planExample}
            className="w-full rounded-lg border border-input bg-background px-3 py-2 text-sm"
          />
        </Field>
        <p className="text-xs text-muted-foreground">
          {t.planHint}
        </p>
      </div>
    </Modal>
  );
}
