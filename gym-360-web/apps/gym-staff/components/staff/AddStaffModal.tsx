import { useState } from 'react';
import { Modal } from '@gym360/ui';
import { useCreateStaff } from '@/lib/hooks/useStaff';
import { apiErrorMessage } from '@/lib/api-error';
import { LoginDetailsModal } from '@/components/login/LoginDetailsModal';
import { fullName, typedName } from '@/lib/person-name';
import { isEmail, type LoginDetails } from '@/lib/login-details';
import { useLoginText } from '@/lib/login-text';
import { useSiteText } from '@/lib/site-text';
import { type StaffText, useStaffText } from '@/lib/staff-text';

const INPUT_CLASS = 'w-full h-9 rounded-lg border border-input bg-background px-3 text-sm';

const EMPTY_STAFF = { firstName: '', lastName: '', email: '', phone: '', role: 'manager' };
type NewStaff = typeof EMPTY_STAFF;

/** What is missing, in the order of the boxes; null when they can be added. */
export function staffProblem({ firstName, email }: NewStaff, t: StaffText) {
  if (!firstName.trim()) return t.needsName;
  return isEmail(email) ? null : t.needsEmail;
}

function TextField({ label, type = 'text', value, onChange }: {
  label: string;
  type?: 'text' | 'email' | 'tel';
  value: string;
  onChange: (v: string) => void;
}) {
  return (
    <div>
      <label className="block text-sm font-medium mb-1.5">{label}</label>
      <input type={type} dir={type === 'text' ? 'auto' : 'ltr'} value={value} onChange={(e) => onChange(e.target.value)} className={INPUT_CLASS} />
    </div>
  );
}

export function AddStaffModal({ open, onClose }: { open: boolean; onClose: () => void }) {
  const t = useStaffText();
  const site = useSiteText();
  const { firstPasswordHint } = useLoginText();
  const createStaff = useCreateStaff();
  const [newStaff, setNewStaff] = useState<NewStaff>(EMPTY_STAFF);
  const [formError, setFormError] = useState<string | null>(null);
  const [login, setLogin] = useState<LoginDetails | null>(null);
  const set = (key: keyof NewStaff) => (value: string) => setNewStaff({ ...newStaff, [key]: value });

  const resetForm = () => {
    setNewStaff(EMPTY_STAFF);
    setFormError(null);
  };

  const close = () => {
    resetForm();
    onClose();
  };

  const handleAddStaff = () => {
    const problem = staffProblem(newStaff, t);
    setFormError(problem);
    if (problem) return;
    createStaff.mutate(
      {
        ...typedName(newStaff),
        email: newStaff.email.trim(),
        phone: newStaff.phone,
        staffSubRole: newStaff.role,
        permissions: [],
      },
      {
        onSuccess: ({ initialPassword }) => {
          setLogin({ name: fullName(newStaff), firstName: newStaff.firstName, email: newStaff.email, phone: newStaff.phone, password: initialPassword, app: 'staff' });
          close();
        },
        onError: (err: unknown) => {
          setFormError(apiErrorMessage(err, t.addFailed));
        },
      },
    );
  };

  if (login) return <LoginDetailsModal title={t.added} details={login} onClose={() => setLogin(null)} />;

  return (
    <Modal
      open={open}
      onClose={close}
      title={t.addTitle}
      size="md"
      footer={
        <>
          <button onClick={close} className="rounded-lg border px-4 py-2 text-sm font-medium hover:bg-muted">{site.cancel}</button>
          <button onClick={handleAddStaff} disabled={createStaff.isPending} className="rounded-lg bg-primary px-4 py-2 text-sm font-medium text-white hover:bg-primary/90 disabled:opacity-50">
            {createStaff.isPending ? site.adding : t.add}
          </button>
        </>
      }
    >
      <div className="space-y-4">
        {formError && <p className="text-sm text-destructive">{formError}</p>}
        <div className="grid grid-cols-2 gap-4">
          <TextField label={t.firstName} value={newStaff.firstName} onChange={set('firstName')} />
          <TextField label={t.lastName} value={newStaff.lastName} onChange={set('lastName')} />
        </div>
        <TextField label={t.email} type="email" value={newStaff.email} onChange={set('email')} />
        <TextField label={t.phone} type="tel" value={newStaff.phone} onChange={set('phone')} />
        <p className="text-xs text-muted-foreground">{firstPasswordHint}</p>
        <div>
          <label className="block text-sm font-medium mb-1.5">{t.role}</label>
          <select value={newStaff.role} onChange={(e) => setNewStaff({ ...newStaff, role: e.target.value })} className={INPUT_CLASS}>
            <option value="manager">{t.manager}</option>
            <option value="receptionist">{t.receptionist}</option>
          </select>
        </div>
      </div>
    </Modal>
  );
}
