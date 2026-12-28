import { useState } from 'react';
import type { InputHTMLAttributes } from 'react';
import { toast } from 'sonner';
import { Modal } from '@gym360/ui';
import {
  useCreateMember,
  useLookupMemberByPhone,
  useLinkExistingMember,
  type ExistingMemberLookup,
} from '@/lib/hooks/useMembers';
import { apiErrorMessage, apiErrorStatus } from '@/lib/api-error';
import type { LoginDetails } from '@/lib/login-details';

const EMPTY_MEMBER = { name: '', email: '', phone: '', section: 'Mens', nationalId: '' };
type NewMember = typeof EMPTY_MEMBER;

// Validation message for the Add Member form, or null when it can be submitted.
function validateNewMember(member: NewMember): string | null {
  if (!member.name.trim() || !member.phone.trim()) return 'Name and phone are required.';
  // Members sign in to the Member app with their email.
  if (!/^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(member.email.trim())) return 'A valid email is required: the member signs in with it.';
  const nid = member.nationalId.trim();
  if (nid && !/^\d{14}$/.test(nid)) return 'National ID must be exactly 14 digits.';
  return null;
}

/** What is typed in the window, and what was found out about it. */
function useMemberForm() {
  const [member, setMember] = useState(EMPTY_MEMBER);
  const [error, setError] = useState<string | null>(null);
  // Set when staff-create reports a duplicate (409) AND we resolved who the phone
  // belongs to — drives the "Add existing member?" confirm prompt inside the modal.
  const [existing, setExisting] = useState<ExistingMemberLookup | null>(null);

  return {
    member,
    change: (changed: Partial<NewMember>) => setMember({ ...member, ...changed }),
    error,
    setError,
    existing,
    setExisting,
    reset: () => {
      setMember(EMPTY_MEMBER);
      setError(null);
      setExisting(null);
    },
  };
}

type MemberForm = ReturnType<typeof useMemberForm>;

/** What was done, and how the person signs in from now on. */
type OnAdded = (text: string, login: LoginDetails) => void;

/** Adds the typed member, or finds who already has that phone or email. */
function useAddNew({ member, setError, setExisting }: MemberForm, onAdded: OnAdded) {
  const create = useCreateMember();
  const lookup = useLookupMemberByPhone();

  const tellRefusal = (err: unknown) => {
    const msg = apiErrorMessage(err, 'Failed to add member.');
    if (apiErrorStatus(err) !== 409) {
      setError(msg);
      return;
    }
    // 409 = phone/email already belongs to an existing member. Resolve their
    // identity so staff can confirm and re-link instead of creating a duplicate.
    lookup.mutate(member.phone, {
      onSuccess: (match) => { setError(null); setExisting(match); },
      onError: () => setError(msg),
    });
  };

  const add = () => {
    const invalid = validateNewMember(member);
    setError(invalid);
    if (invalid) return;
    setExisting(null);
    create.mutate(member, {
      onSuccess: ({ initialPassword, memberNumber }) =>
        onAdded(`Member ${member.name} added.`, { name: member.name, email: member.email.trim(), phone: member.phone, memberNumber, password: initialPassword, app: 'member' }),
      onError: tellRefusal,
    });
  };

  return { add, adding: create.isPending || lookup.isPending };
}

/** Adds the person who already has an account to this gym too. */
function useAddExisting({ member, existing, setError }: MemberForm, onAdded: OnAdded) {
  const link = useLinkExistingMember();

  const add = () => {
    if (!existing) return;
    setError(null);
    link.mutate(
      { phone: member.phone, section: member.section },
      {
        onSuccess: () => {
          const name = `${existing.firstName} ${existing.lastName}`;
          onAdded(`${name} added to your gym.`, { name, email: existing.email, phone: existing.phone, password: null, app: 'member' });
        },
        onError: (err: unknown) => setError(apiErrorMessage(err, 'Failed to add existing member.')),
      },
    );
  };

  return { add, adding: link.isPending };
}

function AddButton({ onClick, adding, disabled, text }: { onClick: () => void; adding: boolean; disabled: boolean; text: string }) {
  return (
    <button onClick={onClick} disabled={disabled} className="rounded-lg bg-primary px-4 py-2 text-sm font-medium text-white hover:bg-primary/90 disabled:opacity-50">
      {adding ? 'Adding…' : text}
    </button>
  );
}

function ExistingMemberNotice({ existing }: { existing: ExistingMemberLookup }) {
  return (
    <div className="rounded-lg border border-amber-300 bg-amber-50 p-3 text-sm">
      <p className="font-medium text-amber-900">
        {existing.firstName} {existing.lastName} is already registered
      </p>
      <p className="text-amber-800">
        {existing.email} · {existing.phone}
      </p>
      <p className="mt-1 text-amber-800">
        {existing.isAlreadyMemberOfThisGym
          ? 'This person is already a member of your gym.'
          : 'Add this existing member to your gym instead of creating a duplicate?'}
      </p>
    </div>
  );
}

const FIELD = 'mt-1 w-full h-9 rounded-lg border border-input bg-background px-3 text-sm';

type TextFieldProps = Omit<InputHTMLAttributes<HTMLInputElement>, 'onChange'> & { label: string; onText: (text: string) => void };

function TextField({ label, onText, ...input }: TextFieldProps) {
  return (
    <label className="block">
      <span className="text-sm font-medium">{label}</span>
      <input {...input} onChange={(e) => onText(e.target.value)} className={FIELD} />
    </label>
  );
}

function MemberFields({ member, change }: Pick<MemberForm, 'member' | 'change'>) {
  return (
    <>
      <TextField label="Name" value={member.name} onText={(name) => change({ name })} />
      <TextField label="Phone" type="tel" value={member.phone} onText={(phone) => change({ phone })} />
      <TextField label="Email (used to sign in) *" type="email" value={member.email} onText={(email) => change({ email })} />
      <TextField label="National ID" inputMode="numeric" maxLength={14} value={member.nationalId} onText={(text) => change({ nationalId: text.replace(/\D/g, '') })} placeholder="14 digits (optional)" />
      <p className="text-xs text-muted-foreground">The member gets a password of their own. You see it once, after adding them.</p>
      <label className="block">
        <span className="text-sm font-medium">Floor</span>
        <select value={member.section} onChange={(e) => change({ section: e.target.value })} className={FIELD}>
          <option value="Mens">Men&apos;s</option>
          <option value="Womens">Ladies</option>
          <option value="Mixed">Mixed</option>
        </select>
      </label>
    </>
  );
}

/** Adds a member at the desk; somebody who already has an account is offered to be added as they are. */
export function AddMemberModal({ open, onClose, onLogin }: { open: boolean; onClose: () => void; onLogin: (login: LoginDetails) => void }) {
  const form = useMemberForm();
  const { existing, error } = form;

  const close = () => {
    form.reset();
    onClose();
  };
  const closeSaying: OnAdded = (text, login) => {
    toast.success(text);
    onLogin(login);
    close();
  };
  const addNew = useAddNew(form, closeSaying);
  const addExisting = useAddExisting(form, closeSaying);

  return (
    <Modal
      open={open}
      onClose={close}
      title="Add Member"
      size="md"
      footer={
        <>
          <button onClick={close} className="rounded-lg border px-4 py-2 text-sm font-medium hover:bg-muted">Cancel</button>
          {existing ? (
            <AddButton onClick={addExisting.add} adding={addExisting.adding} disabled={addExisting.adding || existing.isAlreadyMemberOfThisGym} text="Add existing member" />
          ) : (
            <AddButton onClick={addNew.add} adding={addNew.adding} disabled={addNew.adding} text="Add Member" />
          )}
        </>
      }
    >
      <div className="space-y-3">
        {error && <p className="text-sm text-destructive">{error}</p>}
        {existing && <ExistingMemberNotice existing={existing} />}
        <MemberFields member={form.member} change={form.change} />
      </div>
    </Modal>
  );
}
