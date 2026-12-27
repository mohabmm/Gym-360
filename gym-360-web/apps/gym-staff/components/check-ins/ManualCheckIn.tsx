import { useState } from 'react';
import { memberToCheckIn, membersMatching, type DeskMember } from '@/lib/check-in';

interface Props {
  members: DeskMember[];
  busy: boolean;
  /** Records the visit, and closes this box when it went through. */
  onCheckIn: (member: DeskMember) => Promise<void>;
  onProblem: (why: string) => void;
}

function Suggestions({ members, onPick }: { members: DeskMember[]; onPick: (member: DeskMember) => void }) {
  if (members.length === 0) return null;
  return (
    <ul className="absolute z-10 top-full left-0 right-0 mt-1 rounded-lg border bg-card shadow-lg divide-y">
      {members.slice(0, 5).map((m) => (
        <li key={m.id} onClick={() => onPick(m)} className="px-3 py-2 text-sm cursor-pointer hover:bg-muted flex items-center justify-between gap-3">
          <span>{m.name}</span>
          <span className="text-xs text-muted-foreground"><span dir="ltr">{m.phone}</span> · {m.status}</span>
        </li>
      ))}
    </ul>
  );
}

/** Finds the member by name, id or the end of the phone number, and records their visit. */
export function ManualCheckIn({ members, busy, onCheckIn, onProblem }: Props) {
  const [query, setQuery] = useState('');
  const [picked, setPicked] = useState<DeskMember | null>(null);
  const matches = picked ? [picked] : membersMatching(members, query);

  const type = (text: string) => {
    setQuery(text);
    setPicked(null);
  };
  const pick = (member: DeskMember) => {
    setQuery(member.name);
    setPicked(member);
  };
  const submit = async () => {
    if (!query.trim() || busy) return;
    const member = memberToCheckIn(matches, query);
    if (typeof member === 'string') return onProblem(member);
    await onCheckIn(member);
  };

  return (
    <div className="rounded-xl border bg-card p-6 shadow-sm">
      <h3 className="text-sm font-semibold mb-4">Manual Check-In</h3>
      <div className="flex items-center gap-3 flex-wrap">
        <div className="flex-1 min-w-[240px] relative">
          <input
            type="text"
            value={query}
            onChange={(e) => type(e.target.value)}
            onKeyDown={(e) => e.key === 'Enter' && submit()}
            placeholder="Name, member ID or phone…"
            className="w-full h-10 rounded-lg border border-input bg-background px-3 text-sm"
          />
          {!picked && <Suggestions members={matches} onPick={pick} />}
        </div>
        <button
          onClick={submit}
          disabled={!query.trim() || busy}
          className="rounded-lg bg-primary px-6 py-2.5 text-sm font-medium text-white hover:bg-primary/90 disabled:opacity-50"
        >
          {busy ? 'Checking in…' : 'Check In'}
        </button>
      </div>
    </div>
  );
}
