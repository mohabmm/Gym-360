import { downloadCsv, formatDate, type MemberListItem } from '@gym360/ui';
import type { MemberTraining } from '@/lib/member-training';
import type { MemberText } from '@/lib/members-text';

/** One row a member, with the headings of the page's language. */
export function memberSheet(members: MemberListItem[], training: Map<string, MemberTraining>, t: MemberText) {
  const head = [t.name, t.phone, t.email, t.floor, t.coach, t.sessionsLeft, t.owes, t.joined];
  const rows = members.map((m) => {
    const { coach = '', sessionsLeft = 0, owes = 0 } = training.get(m.id) ?? {};
    return [m.name, m.phone, m.email, t.floors[m.section] ?? m.section, coach, sessionsLeft, owes, formatDate(m.joinDate)];
  });
  return [head, ...rows];
}

export const downloadMembers = (members: MemberListItem[], training: Map<string, MemberTraining>, t: MemberText) =>
  downloadCsv('members.csv', memberSheet(members, training, t));
