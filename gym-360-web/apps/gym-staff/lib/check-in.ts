import { pageLocale } from '@gym360/ui/lib/locale';
import { stateText, uiText } from '@gym360/ui/lib/ui-text';
import { westernDigits } from '@gym360/ui/lib/utils';
import type { CheckInText } from '@/lib/check-in-text';

/** What the desk sends to record a visit. `method` is the API's CheckInMethod: QR | MemberNumber | Manual. */
export interface CheckInPayload {
  method: 'QR' | 'MemberNumber' | 'Manual';
  qrToken?: string;
  memberNumber?: string;
  memberId?: string;
}

export interface DeskMember {
  id: string;
  name: string;
  phone?: string;
  status: string;
}

/** By part of the name, the exact member id, or the end of the phone number. */
export function membersMatching<M extends DeskMember>(members: M[], typed: string): M[] {
  const q = westernDigits(typed).trim().toLowerCase();
  if (!q) return [];
  return members.filter((m) => (m.name ?? '').toLowerCase().includes(q) || m.id.toLowerCase() === q || !!m.phone?.endsWith(q));
}

/** Who comes in, or why nobody can: two people may share a name, and the desk must say which one. */
export function memberToCheckIn<M extends DeskMember>(matches: M[], typed: string, t: CheckInText): M | string {
  if (matches.length === 0) return t.noMatch(typed.trim());
  if (matches.length > 1) return t.manyMatch(matches.length, typed.trim());
  const [member] = matches;
  return member.status === 'active' ? member : t.membershipIs(member.name ?? '', stateText(member.status, uiText.of(pageLocale())));
}
