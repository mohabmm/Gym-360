import { westernDigits, type MemberListItem } from '@gym360/ui';
import type { ActivePackage } from '@/lib/hooks/useBilling';
import { leftToPay } from '@/lib/package-money';

/** What the desk wants to know of a member at a glance. */
export interface MemberTraining {
  coach: string;
  sessionsLeft: number;
  /** Of how many bought: a package of 3 that was just sold is not about to finish. */
  sessionsBought: number;
  /** Still to pay on any package, also a used-up one. */
  owes: number;
}

/** The last sessions: time to talk about the next package. The phone app counts the same. */
export const FEW_LEFT = 3;

export type TrainingFilter = 'all' | 'finishing' | 'training' | 'none' | 'owes';

const NOTHING: MemberTraining = { coach: '', sessionsLeft: 0, sessionsBought: 0, owes: 0 };

/** Coach, sessions left and money still to come, by member. */
export function trainingByMember(active: ActivePackage[], owed: ActivePackage[]): Map<string, MemberTraining> {
  const all = new Map<string, MemberTraining>();
  const add = (memberId: string, change: (now: MemberTraining) => Partial<MemberTraining>) => {
    const now = all.get(memberId) ?? NOTHING;
    all.set(memberId, { ...now, ...change(now) });
  };
  for (const p of active) add(p.memberId, (now) => ({ coach: p.trainerName || now.coach, sessionsLeft: now.sessionsLeft + p.remaining, sessionsBought: now.sessionsBought + p.total }));
  for (const p of owed) add(p.memberId, (now) => ({ owes: now.owes + leftToPay(p) }));
  return all;
}

const FITS: Record<TrainingFilter, (t: MemberTraining) => boolean> = {
  all: () => true,
  finishing: (t) => t.sessionsLeft > 0 && t.sessionsLeft <= FEW_LEFT && t.sessionsLeft < t.sessionsBought,
  training: (t) => t.sessionsLeft > 0,
  none: (t) => t.sessionsLeft === 0,
  owes: (t) => t.owes > 0,
};

export interface RosterFilters {
  search: string;
  status: string;
  section: string;
  training: TrainingFilter;
}

const plain = (text: string) => text.toLowerCase().replace(/[أإآ]/g, 'ا').replace(/ة/g, 'ه').replace(/ى/g, 'ي').replace(/\s+/g, '');
const digits = (text: string) => westernDigits(text).replace(/\D/g, '').replace(/^0/, '');

/** The name, the phone or the email holds what was typed; letters that people mix up count as the same. */
function matches(member: MemberListItem, search: string) {
  const typed = plain(search);
  const number = digits(search);
  return plain(`${member.name} ${member.email}`).includes(typed) || (number.length > 2 && digits(member.phone).includes(number));
}

const picked = (wanted: string, value: string | undefined) => wanted === 'all' || wanted.toLowerCase() === (value ?? '').toLowerCase();

/** The members the desk asked for, those with the fewest sessions left first. */
export function filterRoster(members: MemberListItem[], training: Map<string, MemberTraining>, { search, status, section, training: wanted }: RosterFilters) {
  const of = (m: MemberListItem) => training.get(m.id) ?? NOTHING;
  return members
    .filter((m) => picked(status, m.status) && picked(section, m.section) && FITS[wanted](of(m)) && (!search.trim() || matches(m, search)))
    .sort((a, b) => of(a).sessionsLeft - of(b).sessionsLeft);
}
