import type { ReactNode } from 'react';
import { Modal } from '@gym360/ui';
import type { MemberPackage } from '@/lib/hooks/useMembers';
import { isOwed, leftToPay, priceText } from '@/lib/package-money';
import { type PackageText, usePackageText } from '@/lib/package-text';
import { useMemberText } from '@/lib/members-text';
import type { TypedName } from '@/lib/person-name';
import { useSiteText } from '@/lib/site-text';

const INPUT_CLASS = 'w-full h-9 rounded-lg border border-input bg-background px-3 text-sm';

/** What removing somebody would leave behind: sessions they bought and money still to come. */
export function stillOpen(packages: MemberPackage[], t: PackageText): string[] {
  const sessions = packages.filter((p) => p.status === 'Active').reduce((sum, p) => sum + p.remainingSessions, 0);
  const owed = packages.filter(isOwed).reduce((sum, p) => sum + leftToPay(p), 0);
  return [...(sessions > 0 ? [t.sessionsLeft(sessions)] : []), ...(owed > 0 ? [t.owesWhenRemoved(priceText(owed))] : [])];
}

interface RemoveMemberModalProps {
  open: boolean;
  onClose: () => void;
  onConfirm: () => void;
  pending: boolean;
  memberName: string;
  packages: MemberPackage[];
}

export function RemoveMemberModal({ open, onClose, onConfirm, pending, memberName, packages }: RemoveMemberModalProps) {
  const p = usePackageText();
  const t = useMemberText();
  const site = useSiteText();
  return (
    <Modal
      open={open}
      onClose={() => !pending && onClose()}
      title={t.removeTitle}
      size="sm"
      footer={
        <>
          <button
            onClick={onClose}
            disabled={pending}
            className="rounded-lg border px-4 py-2 text-sm font-medium hover:bg-muted disabled:opacity-50"
          >
            {site.cancel}
          </button>
          <button
            onClick={onConfirm}
            disabled={pending}
            className="rounded-lg bg-red-600 px-4 py-2 text-sm font-medium text-white hover:bg-red-700 disabled:opacity-50"
          >
            {pending ? t.removing : site.remove}
          </button>
        </>
      }
    >
      <p className="text-sm">{t.removeQuestion(memberName)}</p>
      {[...stillOpen(packages, p), p.comesBack].map((line) => <p key={line} className="mt-3 text-sm">{line}</p>)}
    </Modal>
  );
}

/** What the server lets the desk change. The email is the member's sign-in and stays theirs. */
export interface EditMemberForm extends TypedName {
  phone: string;
}

function Labelled({ label, children }: { label: string; children: ReactNode }) {
  return (
    <label className="block">
      <span className="block text-sm font-medium mb-1.5">{label}</span>
      {children}
    </label>
  );
}

interface EditMemberModalProps {
  open: boolean;
  onClose: () => void;
  onSave: () => void;
  saving: boolean;
  form: EditMemberForm;
  onChange: (form: EditMemberForm) => void;
}

export function EditMemberModal({ open, onClose, onSave, saving, form, onChange }: EditMemberModalProps) {
  const t = useMemberText();
  const site = useSiteText();
  return (
    <Modal
      open={open}
      onClose={onClose}
      title={t.editTitle}
      size="md"
      footer={
        <>
          <button onClick={onClose} className="rounded-lg border px-4 py-2 text-sm font-medium hover:bg-muted">{site.cancel}</button>
          <button onClick={onSave} disabled={saving} className="rounded-lg bg-primary px-4 py-2 text-sm font-medium text-white hover:bg-primary/90 disabled:opacity-50">
            {saving ? site.saving : site.saveChanges}
          </button>
        </>
      }
    >
      <div className="space-y-4">
        <div className="grid grid-cols-2 gap-3">
          <Labelled label={t.firstName}>
            <input dir="auto" value={form.firstName} onChange={(e) => onChange({ ...form, firstName: e.target.value })} className={INPUT_CLASS} />
          </Labelled>
          <Labelled label={t.lastName}>
            <input dir="auto" value={form.lastName} onChange={(e) => onChange({ ...form, lastName: e.target.value })} className={INPUT_CLASS} />
          </Labelled>
        </div>
        <Labelled label={t.phone}>
          <input type="tel" dir="ltr" value={form.phone} onChange={(e) => onChange({ ...form, phone: e.target.value })} className={INPUT_CLASS} />
        </Labelled>
      </div>
    </Modal>
  );
}
