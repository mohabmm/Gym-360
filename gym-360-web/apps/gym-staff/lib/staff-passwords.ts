import type { StaffMember, StaffSubRole } from '@gym360/ui';

export interface Giver { userId?: string; staffSubRole?: StaffSubRole }

/**
 * Whom at the gym somebody may give a new password to: the owner all the staff, a manager the
 * receptionists. Nobody themselves: that is the key at the top. The server decides by the same rule.
 */
export function mayGivePassword({ userId, staffSubRole }: Giver, colleague: Pick<StaffMember, 'userId' | 'staffSubRole'>): boolean {
  if (!colleague.userId || colleague.userId === userId) return false;
  return staffSubRole === 'owner' || (staffSubRole === 'manager' && colleague.staffSubRole === 'receptionist');
}
