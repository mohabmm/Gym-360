import { useState } from 'react';
import { Modal } from '@gym360/ui';
import { useCreateStaff } from '@/lib/hooks/useStaff';
import { apiErrorMessage } from '@/lib/api-error';
import { LoginDetailsModal } from '@/components/login/LoginDetailsModal';
import { FIRST_PASSWORD_HINT, type LoginDetails } from '@/lib/login-details';

const INPUT_CLASS = 'w-full h-9 rounded-lg border border-input bg-background px-3 text-sm';

const EMPTY_STAFF = { firstName: '', lastName: '', email: '', phone: '', role: 'manager' };
type NewStaff = typeof EMPTY_STAFF;

const REQUIRED_FIELDS: (keyof NewStaff)[] = ['firstName', 'lastName', 'email'];

const hasRequiredFields = (s: NewStaff) => REQUIRED_FIELDS.every((k) => s[k].trim() !== '');

function TextField({ label, type = 'text', value, onChange }: {
  label: string;
  type?: string;
  value: string;
  onChange: (v: string) => void;
}) {
  return (
    <div>
      <label className="block text-sm font-medium mb-1.5">{label}</label>
      <input type={type} value={value} onChange={(e) => onChange(e.target.value)} className={INPUT_CLASS} />
    </div>
  );
}

export function AddStaffModal({ open, onClose }: { open: boolean; onClose: () => void }) {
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
    if (!hasRequiredFields(newStaff)) {
      setFormError('First name, last name and email are required.');
      return;
    }
    createStaff.mutate(
      {
        firstName: newStaff.firstName,
        lastName: newStaff.lastName,
        email: newStaff.email,
        phone: newStaff.phone,
        staffSubRole: newStaff.role,
        permissions: [],
      },
      {
        onSuccess: ({ initialPassword }) => {
          setLogin({ name: `${newStaff.firstName} ${newStaff.lastName}`, email: newStaff.email, phone: newStaff.phone, password: initialPassword, app: 'staff' });
          close();
        },
        onError: (err: unknown) => {
          setFormError(apiErrorMessage(err, 'Failed to add staff member. Please try again.'));
        },
      },
    );
  };

  if (login) return <LoginDetailsModal title="Staff member added" details={login} onClose={() => setLogin(null)} />;

  return (
    <Modal
      open={open}
      onClose={close}
      title="Add Staff Member"
      size="md"
      footer={
        <>
          <button onClick={close} className="rounded-lg border px-4 py-2 text-sm font-medium hover:bg-muted">Cancel</button>
          <button onClick={handleAddStaff} disabled={createStaff.isPending} className="rounded-lg bg-primary px-4 py-2 text-sm font-medium text-white hover:bg-primary/90 disabled:opacity-50">
            {createStaff.isPending ? 'Adding...' : 'Add Staff'}
          </button>
        </>
      }
    >
      <div className="space-y-4">
        {formError && <p className="text-sm text-destructive">{formError}</p>}
        <div className="grid grid-cols-2 gap-4">
          <TextField label="First Name" value={newStaff.firstName} onChange={set('firstName')} />
          <TextField label="Last Name" value={newStaff.lastName} onChange={set('lastName')} />
        </div>
        <TextField label="Email" type="email" value={newStaff.email} onChange={set('email')} />
        <TextField label="Phone" type="tel" value={newStaff.phone} onChange={set('phone')} />
        <p className="text-xs text-muted-foreground">{FIRST_PASSWORD_HINT}</p>
        <div>
          <label className="block text-sm font-medium mb-1.5">Role</label>
          <select value={newStaff.role} onChange={(e) => setNewStaff({ ...newStaff, role: e.target.value })} className={INPUT_CLASS}>
            <option value="manager">Manager</option>
            <option value="receptionist">Receptionist</option>
          </select>
        </div>
      </div>
    </Modal>
  );
}
