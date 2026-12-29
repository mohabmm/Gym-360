import { useState, type KeyboardEvent } from 'react';
import type { MemberListItem } from '@gym360/ui';
import { Field, INPUT } from '@/components/billing/Fields';
import { isDeleted } from '@/lib/deleted-account';
import { peopleMatching } from '@/lib/find-people';
import { useMemberText } from '@/lib/members-text';

const SHOWN = 5;

/** Two people may have one name: the phone beside it says which of them it is. */
function NameAndPhone({ member }: { member: MemberListItem }) {
  return (
    <>
      <span className="font-medium"><bdi>{member.name}</bdi></span>
      <span className="text-xs text-muted-foreground"><bdi dir="ltr">{member.phone}</bdi></span>
    </>
  );
}

function Picked({ label, member, onChange }: { label: string; member: MemberListItem; onChange: () => void }) {
  const t = useMemberText();
  return (
    <div>
      <p className="text-sm font-medium">{label}</p>
      <div className="mt-1 flex flex-wrap items-center gap-x-3 rounded-lg border bg-muted px-3 py-2 text-sm">
        <NameAndPhone member={member} />
        <button type="button" onClick={onChange} className="ms-auto text-sm font-medium underline">{t.pickAnother}</button>
      </div>
    </div>
  );
}

function Search({ label, members, onPick }: { label: string; members: MemberListItem[]; onPick: (id: string) => void }) {
  const t = useMemberText();
  const [typed, setTyped] = useState('');
  const found = peopleMatching(members, typed);
  // Enter picks the one that is left; it does not press the window's own button.
  const onKeyDown = (event: KeyboardEvent) => {
    if (event.key !== 'Enter') return;
    event.preventDefault();
    event.stopPropagation();
    if (found.length === 1) onPick(found[0].id);
  };
  return (
    <div>
      <Field label={label}>
        <input type="search" value={typed} placeholder={t.findHint} onChange={(e) => setTyped(e.target.value)} onKeyDown={onKeyDown} className={INPUT} />
      </Field>
      <ul role="listbox" aria-label={label} className="mt-1 divide-y rounded-lg border">
        {found.slice(0, SHOWN).map((member) => (
          <li key={member.id} role="none">
            <button type="button" role="option" aria-selected={false} onClick={() => onPick(member.id)} className="flex w-full flex-wrap items-center justify-between gap-x-3 px-3 py-2 text-start text-sm hover:bg-muted">
              <NameAndPhone member={member} />
            </button>
          </li>
        ))}
      </ul>
      {found.length === 0 && <p className="mt-1 text-xs text-muted-foreground">{t.empty}</p>}
      {found.length > SHOWN && <p className="mt-1 text-xs text-muted-foreground">{t.moreFound(found.length - SHOWN)}</p>}
    </div>
  );
}

interface Props {
  label: string;
  members: MemberListItem[];
  value: string;
  onPick: (id: string) => void;
}

/** Finds a member by name or phone. Who deleted their account can be sold nothing, so they are not offered. */
export function MemberPick({ label, members, value, onPick }: Props) {
  const member = members.find((m) => m.id === value);
  if (member) return <Picked label={label} member={member} onChange={() => onPick('')} />;
  return <Search label={label} members={members.filter((m) => !isDeleted(m))} onPick={onPick} />;
}
