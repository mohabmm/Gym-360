import { useState } from 'react';
import type { InputHTMLAttributes, ReactNode } from 'react';
import Link from 'next/link';
import { toast } from 'sonner';
import { Modal, westernDigits } from '@gym360/ui';
import { useCreateMember, useLookupMember, useLinkExistingMember, type ExistingMemberLookup } from '@/lib/hooks/useMembers';
import { NewPasswordWindow, type Person } from '@/components/login/NewPasswordWindow';
import { apiErrorMessage, apiErrorStatus } from '@/lib/api-error';
import { existingLogin, isEmail, type LoginDetails } from '@/lib/login-details';
import { useLoginText } from '@/lib/login-text';
import { useMemberText, type MemberText } from '@/lib/members-text';
import { fullName } from '@/lib/person-name';
import { useSiteText } from '@/lib/site-text';

const EMPTY_MEMBER = { firstName: '', lastName: '', email: '', phone: '', section: 'Mens', nationalId: '' };
export type NewMember = typeof EMPTY_MEMBER;

/** What stands in the way of adding them, or null. */
export function memberProblem({ firstName, phone, email, nationalId }: NewMember, t: MemberText): string | null {
  if (!firstName.trim() || !phone.trim()) return t.needsName;
  // Members sign in to the Member app with their email.
  if (!isEmail(email)) return t.needsEmail;
  const nid = nationalId.trim();
  return nid && !/^\d{14}$/.test(nid) ? t.needsNationalId : null;
}

/** What is typed in the window, and what was found out about it. */
function useMemberForm(start: NewMember) {
  const [member, setMember] = useState(start);
  const [error, setError] = useState<string | null>(null);
  // Set when staff-create reports a duplicate (409) AND we resolved who the phone
  // belongs to — drives the "Add existing member?" confirm prompt inside the modal.
  const [existing, setExisting] = useState<ExistingMemberLookup | null>(null);

  return {
    member,
    change: (changed: Partial<NewMember>) => {
      setMember({ ...member, ...changed });
      // Another phone or email may be another person's.
      if ('phone' in changed || 'email' in changed) setExisting(null);
    },
    error,
    setError,
    existing,
    setExisting,
  };
}

type MemberForm = ReturnType<typeof useMemberForm>;

/** What was done, and how the person signs in from now on. */
type OnAdded = (text: string, login: LoginDetails) => void;

const loginOf = (member: NewMember, { initialPassword, memberNumber }: { initialPassword: string | null; memberNumber: string | null }): LoginDetails => ({
  name: fullName(member), firstName: member.firstName, email: member.email.trim(), phone: member.phone, memberNumber, password: initialPassword, app: 'member',
});

/** Adds the typed member, or finds who already has that phone or email. */
function useAddNew({ member, setError, setExisting }: MemberForm, onAdded: OnAdded) {
  const t = useMemberText();
  const create = useCreateMember();
  const lookup = useLookupMember();

  const tellRefusal = (err: unknown) => {
    const msg = apiErrorMessage(err, t.addFailed);
    if (apiErrorStatus(err) !== 409) {
      setError(msg);
      return;
    }
    // 409 = phone/email already belongs to an existing member. Resolve their
    // identity so staff can confirm and re-link instead of creating a duplicate.
    lookup.mutate({ phone: member.phone, email: member.email.trim() }, {
      onSuccess: (match) => { setError(null); setExisting(match); },
      onError: () => setError(msg),
    });
  };

  const add = () => {
    const invalid = memberProblem(member, t);
    setError(invalid);
    if (invalid) return;
    setExisting(null);
    create.mutate(member, {
      onSuccess: (made) => onAdded(t.added(fullName(member)), loginOf(member, made)),
      onError: tellRefusal,
    });
  };

  return { add, adding: create.isPending || lookup.isPending };
}

/** Adds the person who already has an account to this gym too. */
function useAddExisting({ member, existing, setError }: MemberForm, onAdded: OnAdded) {
  const t = useMemberText();
  const link = useLinkExistingMember();

  const add = () => {
    if (!existing) return;
    setError(null);
    link.mutate(
      { phone: member.phone, email: member.email.trim(), section: member.section },
      {
        onSuccess: (linked) => {
          const login = existingLogin({ ...existing, phone: member.phone }, linked);
          onAdded(t.addedToGym(login.name), login);
        },
        onError: (err: unknown) => setError(apiErrorMessage(err, t.addExistingFailed)),
      },
    );
  };

  return { add, adding: link.isPending };
}

function AddButton({ onClick, adding, text }: { onClick: () => void; adding: boolean; text: string }) {
  const site = useSiteText();
  return (
    <button onClick={onClick} disabled={adding} className="rounded-lg bg-primary px-4 py-2 text-sm font-medium text-white hover:bg-primary/90 disabled:opacity-50">
      {adding ? site.adding : text}
    </button>
  );
}

/** The last seven digits tell whether it is the phone just typed: the rest is written in several ways, or hidden. */
const samePhone = (a: string, b: string) => westernDigits(a).replace(/\D/g, '').slice(-7) === westernDigits(b).replace(/\D/g, '').slice(-7);

/** Whose phone or email it is. Somebody of this gym may be the one just added, when only the server's answer was lost. */
function ExistingMemberNotice({ existing, phone }: { existing: ExistingMemberLookup; phone: string }) {
  const t = useMemberText();
  const isHere = existing.isAlreadyMemberOfThisGym;
  return (
    <div className="rounded-lg border border-amber-300 bg-amber-50 p-3 text-sm">
      <p className="font-medium text-amber-900">{t.alreadyRegistered(`${existing.firstName} ${existing.lastName}`)}</p>
      <p className="text-amber-800"><bdi>{existing.email}</bdi> · <bdi dir="ltr">{existing.phone}</bdi></p>
      <p className="mt-1 text-amber-800">{isHere ? t.alreadyHere : t.addThem}</p>
      {!samePhone(existing.phone, phone) && <p className="mt-1 text-amber-800">{isHere ? t.otherPhoneHere : t.otherPhone}</p>}
      {isHere && <p className="mt-1 text-amber-800">{t.needsPassword}</p>}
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
  const t = useMemberText();
  const { firstPasswordHint } = useLoginText();
  return (
    <>
      <div className="grid grid-cols-2 gap-3">
        <TextField label={t.firstName} dir="auto" value={member.firstName} onText={(firstName) => change({ firstName })} />
        <TextField label={t.lastName} dir="auto" value={member.lastName} onText={(lastName) => change({ lastName })} />
      </div>
      <TextField label={t.phone} type="tel" dir="ltr" value={member.phone} onText={(phone) => change({ phone })} />
      <TextField label={t.emailToSignIn} type="email" dir="ltr" value={member.email} onText={(email) => change({ email })} />
      <TextField label={t.nationalId} inputMode="numeric" maxLength={14} value={member.nationalId} onText={(text) => change({ nationalId: westernDigits(text).replace(/\D/g, '') })} placeholder={t.nationalIdHint} />
      <p className="text-xs text-muted-foreground">{firstPasswordHint}</p>
      <label className="block">
        <span className="text-sm font-medium">{t.floor}</span>
        <select value={member.section} onChange={(e) => change({ section: e.target.value })} className={FIELD}>
          {Object.entries(t.floors).map(([id, name]) => <option key={id} value={id}>{name}</option>)}
        </select>
      </label>
    </>
  );
}

const PLAIN = 'rounded-lg border px-4 py-2 text-sm font-medium hover:bg-muted';

/** For somebody who is here already: their page, and a password to give them. */
function AlreadyHereButtons({ id, onPassword }: { id: string; onPassword: () => void }) {
  const t = useMemberText();
  const { newPassword } = useLoginText();
  return (
    <>
      <button type="button" onClick={onPassword} className={PLAIN}>{newPassword}</button>
      <Link href={`/members/${id}`} className="rounded-lg bg-primary px-4 py-2 text-sm font-medium text-white hover:bg-primary/90">{t.openPage}</Link>
    </>
  );
}

interface Props {
  /** Who comes back after deleting their account: their details are filled in. */
  start?: NewMember;
  onClose: () => void;
  onLogin: (login: LoginDetails) => void;
}

const personOf = ({ userId, firstName, lastName, email, phone }: ExistingMemberLookup): Person => ({ id: userId, name: `${firstName} ${lastName}`.trim(), email, phone });

/** Adds a member at the desk; somebody who already has an account is offered to be added as they are. */
export function AddMemberModal({ start = EMPTY_MEMBER, onClose, onLogin }: Props) {
  const t = useMemberText();
  const site = useSiteText();
  const form = useMemberForm(start);
  const [needsPassword, setNeedsPassword] = useState<Person | null>(null);
  const { existing, error } = form;

  const closeSaying: OnAdded = (text, login) => {
    toast.success(text);
    onLogin(login);
    onClose();
  };
  const addNew = useAddNew(form, closeSaying);
  const addExisting = useAddExisting(form, closeSaying);
  if (needsPassword) return <NewPasswordWindow person={needsPassword} app="member" onClose={onClose} />;

  let doIt: ReactNode = <AddButton onClick={addNew.add} adding={addNew.adding} text={t.add} />;
  if (existing) doIt = <AddButton onClick={addExisting.add} adding={addExisting.adding} text={t.addExisting} />;
  if (existing?.isAlreadyMemberOfThisGym) doIt = <AlreadyHereButtons id={existing.userId} onPassword={() => setNeedsPassword(personOf(existing))} />;

  return (
    <Modal open onClose={onClose} title={t.add} size="md" footer={<><button onClick={onClose} className={PLAIN}>{site.cancel}</button>{doIt}</>}>
      <div className="space-y-3">
        {error && <p className="text-sm text-destructive">{error}</p>}
        {existing && <ExistingMemberNotice existing={existing} phone={form.member.phone} />}
        <MemberFields member={form.member} change={form.change} />
      </div>
    </Modal>
  );
}
