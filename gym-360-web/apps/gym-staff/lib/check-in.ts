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
  const q = typed.trim().toLowerCase();
  if (!q) return [];
  return members.filter((m) => (m.name ?? '').toLowerCase().includes(q) || m.id.toLowerCase() === q || !!m.phone?.endsWith(q));
}

/** Who comes in, or why nobody can: two people may share a name, and the desk must say which one. */
export function memberToCheckIn<M extends DeskMember>(matches: M[], typed: string): M | string {
  if (matches.length === 0) return `No match for "${typed.trim()}".`;
  if (matches.length > 1) return `${matches.length} members match "${typed.trim()}". Pick one from the list.`;
  const [member] = matches;
  return member.status === 'active' ? member : `${member.name} — membership is ${member.status}.`;
}
