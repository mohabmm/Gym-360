'use client';

import { useState } from 'react';
import { AlertCircle } from 'lucide-react';
import { Modal, extractApiErrors } from '@gym360/ui';
import { useAdminText } from '@/lib/admin-text';
import { useCreateGymOwner, type CreateGymOwnerPayload } from '@/lib/hooks';
import { useUserText } from '@/lib/users-text';

const EMPTY_OWNER_FORM: CreateGymOwnerPayload = {
  email: '',
  password: '',
  firstName: '',
  lastName: '',
  phone: '',
  companyName: '',
  billingEmail: '',
  planTier: 'Pro',
  dashboardMode: 'Both',
};

/** t.addOwner dialog: creates User + Owner + Contract in one call. */
export function AddGymOwnerModal({ open, onClose }: { open: boolean; onClose: () => void }) {
  const t = useUserText();
  const [ownerForm, setOwnerForm] = useState<CreateGymOwnerPayload>(EMPTY_OWNER_FORM);
  const [ownerError, setOwnerError] = useState<string | null>(null);
  const createOwnerMutation = useCreateGymOwner();
  const { cancel } = useAdminText();

  const updateOwnerField = <K extends keyof CreateGymOwnerPayload>(key: K, value: CreateGymOwnerPayload[K]) => {
    setOwnerForm((prev) => ({ ...prev, [key]: value }));
  };

  const handleSubmitOwner = async (e: React.FormEvent) => {
    e.preventDefault();
    setOwnerError(null);
    try {
      await createOwnerMutation.mutateAsync({
        ...ownerForm,
        phone: ownerForm.phone?.trim() ? ownerForm.phone.trim() : undefined,
      });
      onClose();
      setOwnerForm(EMPTY_OWNER_FORM);
    } catch (err) {
      const apiErrors = extractApiErrors(err);
      setOwnerError(apiErrors[0]?.message ?? t.ownerFailed);
    }
  };

  const handleCloseOwnerModal = () => {
    if (createOwnerMutation.isPending) return;
    onClose();
    setOwnerError(null);
    setOwnerForm(EMPTY_OWNER_FORM);
  };

  return (
    <Modal
      open={open}
      onClose={handleCloseOwnerModal}
      title={t.addOwner}
      description={t.ownerHint}
      size="lg"
      footer={
        <>
          <button
            type="button"
            onClick={handleCloseOwnerModal}
            disabled={createOwnerMutation.isPending}
            className="rounded-lg border border-input bg-background px-3 py-2 text-sm font-medium hover:bg-muted disabled:opacity-50"
          >
            {cancel}
          </button>
          <button
            type="submit"
            form="create-owner-form"
            disabled={createOwnerMutation.isPending}
            className="inline-flex items-center gap-2 rounded-lg bg-primary px-3 py-2 text-sm font-medium text-primary-foreground hover:bg-primary/90 disabled:opacity-50"
          >
            {createOwnerMutation.isPending ? t.creating : t.createOwner}
          </button>
        </>
      }
    >
      <form id="create-owner-form" onSubmit={handleSubmitOwner} className="space-y-4">
        {ownerError && (
          <div className="flex items-center gap-2 rounded-lg border border-red-200 bg-red-50 px-3 py-2 text-sm text-red-700">
            <AlertCircle className="h-4 w-4 shrink-0" />
            {ownerError}
          </div>
        )}

        <OwnerFormFields form={ownerForm} onChange={updateOwnerField} />
      </form>
    </Modal>
  );
}

type OwnerFieldUpdater = <K extends keyof CreateGymOwnerPayload>(key: K, value: CreateGymOwnerPayload[K]) => void;

function OwnerFormFields({ form: ownerForm, onChange: updateOwnerField }: { form: CreateGymOwnerPayload; onChange: OwnerFieldUpdater }) {
  const t = useUserText();
  return (
    <>
      <div className="grid grid-cols-1 gap-3 sm:grid-cols-2">
        <Field label={t.firstName} required>
          <input
            value={ownerForm.firstName}
            onChange={(e) => updateOwnerField('firstName', e.target.value)}
            required
            maxLength={100}
            className={inputClass}
          />
        </Field>
        <Field label={t.lastName} required>
          <input
            value={ownerForm.lastName}
            onChange={(e) => updateOwnerField('lastName', e.target.value)}
            required
            maxLength={100}
            className={inputClass}
          />
        </Field>
      </div>

      <Field label={t.loginEmail} required>
        <input
          type="email"
          dir="ltr"
          value={ownerForm.email}
          onChange={(e) => updateOwnerField('email', e.target.value)}
          required
          className={inputClass}
        />
      </Field>

      <Field label={t.password} required hint={t.passwordRule}>
        <input
          type="password"
          dir="ltr"
          value={ownerForm.password}
          onChange={(e) => updateOwnerField('password', e.target.value)}
          required
          minLength={8}
          className={inputClass}
        />
      </Field>

      <Field label={t.phone} hint={t.phoneHint}>
        <input
          type="tel"
          dir="ltr"
          value={ownerForm.phone ?? ''}
          onChange={(e) => updateOwnerField('phone', e.target.value)}
          className={inputClass}
        />
      </Field>

      <hr className="border-border" />

      <Field label={t.brand} required hint={t.brandHint}>
        <input
          value={ownerForm.companyName}
          onChange={(e) => updateOwnerField('companyName', e.target.value)}
          required
          maxLength={200}
          className={inputClass}
        />
      </Field>

      <Field label={t.billingEmail} required>
        <input
          type="email"
          dir="ltr"
          value={ownerForm.billingEmail}
          onChange={(e) => updateOwnerField('billingEmail', e.target.value)}
          required
          className={inputClass}
        />
      </Field>

      <div className="grid grid-cols-1 gap-3 sm:grid-cols-2">
        <Field label={t.planTier} required>
          <select
            value={ownerForm.planTier}
            onChange={(e) => updateOwnerField('planTier', e.target.value as CreateGymOwnerPayload['planTier'])}
            className={inputClass}
          >
            <Choices names={t.tiers} />
          </select>
        </Field>
        <Field label={t.dashboardMode} required>
          <select
            value={ownerForm.dashboardMode}
            onChange={(e) => updateOwnerField('dashboardMode', e.target.value as CreateGymOwnerPayload['dashboardMode'])}
            className={inputClass}
          >
            <Choices names={t.modes} />
          </select>
        </Field>
      </div>
    </>
  );
}

const Choices = ({ names }: { names: Record<string, string> }) => <>{Object.entries(names).map(([key, name]) => <option key={key} value={key}>{name}</option>)}</>;

const inputClass = 'h-9 w-full rounded-lg border border-input bg-background px-3 text-sm focus:outline-none focus:ring-2 focus:ring-primary/30';

function Field({
  label,
  required,
  hint,
  children,
}: {
  label: string;
  required?: boolean;
  hint?: string;
  children: React.ReactNode;
}) {
  return (
    <label className="block">
      <span className="mb-1 block text-xs font-medium text-foreground">
        {label} {required && <span className="text-red-500">*</span>}
      </span>
      {children}
      {hint && <span className="mt-1 block text-xs text-muted-foreground">{hint}</span>}
    </label>
  );
}
