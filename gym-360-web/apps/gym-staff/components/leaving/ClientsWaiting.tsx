import { useState } from 'react';
import { ChevronRight, Users } from 'lucide-react';
import type { TrainerListItem } from '@gym360/ui';
import { useCoachesWhoLeft } from '@/lib/hooks/useTrainers';
import { useLeavingText } from '@/lib/leaving-text';
import { CoachLeavesWindow } from './CoachLeaves';

/** Coaches who left while clients of theirs still have sessions: whoever runs the gym says who goes on with them. */
export function ClientsWaiting() {
  const t = useLeavingText();
  const { data: left = [] } = useCoachesWhoLeft();
  // A server from before this answers with everybody: a coach who still works here did not leave.
  const waiting = left.filter((coach) => coach.status === 'inactive');
  const [open, setOpen] = useState<TrainerListItem | null>(null);
  return (
    <>
      {waiting.map((coach) => (
        <button
          key={coach.id}
          onClick={() => setOpen(coach)}
          className="flex w-full items-center gap-3 rounded-xl border border-amber-200 bg-amber-50 p-4 text-start text-sm text-amber-900 hover:bg-amber-100"
        >
          <Users className="h-5 w-5 shrink-0" />
          <span className="flex-1">{t.stillWaiting(coach.name)}</span>
          <ChevronRight className="h-4 w-4 shrink-0 rtl:rotate-180" />
        </button>
      ))}
      {open && <CoachLeavesWindow coach={open} hasLeft onClose={() => setOpen(null)} />}
    </>
  );
}
