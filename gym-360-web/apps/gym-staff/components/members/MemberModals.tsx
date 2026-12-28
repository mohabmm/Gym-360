import { Modal } from '@gym360/ui';
import type { MemberPackage } from '@/lib/hooks/useMembers';
import { isOwed, leftToPay, priceText } from '@/lib/package-money';
import { type PackageText, usePackageText } from '@/lib/package-text';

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
  const t = usePackageText();
  return (
    <Modal
      open={open}
      onClose={() => !pending && onClose()}
      title="Remove Member"
      size="sm"
      footer={
        <>
          <button
            onClick={onClose}
            disabled={pending}
            className="rounded-lg border px-4 py-2 text-sm font-medium hover:bg-muted disabled:opacity-50"
          >
            Cancel
          </button>
          <button
            onClick={onConfirm}
            disabled={pending}
            className="rounded-lg bg-red-600 px-4 py-2 text-sm font-medium text-white hover:bg-red-700 disabled:opacity-50"
          >
            {pending ? 'Removing…' : 'Remove'}
          </button>
        </>
      }
    >
      <p className="text-sm">
        Remove <span className="font-medium">{memberName}</span> from this gym? Active memberships are terminated.
      </p>
      {[...stillOpen(packages, t), t.comesBack].map((line) => <p key={line} className="mt-3 text-sm">{line}</p>)}
    </Modal>
  );
}

/** What the server lets the desk change. The email is the member's sign-in and stays theirs. */
export interface EditMemberForm {
  name: string;
  phone: string;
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
  return (
    <Modal
      open={open}
      onClose={onClose}
      title="Edit Profile"
      size="md"
      footer={
        <>
          <button onClick={onClose} className="rounded-lg border px-4 py-2 text-sm font-medium hover:bg-muted">Cancel</button>
          <button onClick={onSave} disabled={saving} className="rounded-lg bg-primary px-4 py-2 text-sm font-medium text-white hover:bg-primary/90 disabled:opacity-50">
            {saving ? 'Saving…' : 'Save Changes'}
          </button>
        </>
      }
    >
      <div className="space-y-4">
        <div>
          <label className="block text-sm font-medium mb-1.5">Name</label>
          <input dir="auto" value={form.name} onChange={(e) => onChange({ ...form, name: e.target.value })} className={INPUT_CLASS} />
        </div>
        <div>
          <label className="block text-sm font-medium mb-1.5">Phone</label>
          <input type="tel" value={form.phone} onChange={(e) => onChange({ ...form, phone: e.target.value })} className={INPUT_CLASS} />
        </div>
      </div>
    </Modal>
  );
}
