import type { StaffMember, TrainerListItem } from '@gym360/ui';
import { mayGivePassword, type Giver } from './staff-passwords';

/** One of a coach's clients, with what is left to train. */
export interface CoachClient {
  memberId: string;
  name: string;
  sessionsLeft: number;
}

/** Who goes on with the clients: one coach for everybody, and another one for some of them. */
export interface NewCoaches {
  everybody: string;
  own: Record<string, string>;
}

/** The owner says it of all the staff, a manager of reception; nobody of the owner or of themselves. The server decides the same. */
export const mayLetGo = (me: Giver, colleague: Pick<StaffMember, 'userId' | 'staffSubRole'>) =>
  colleague.staffSubRole !== 'owner' && mayGivePassword(me, colleague);

/** The coaches somebody's clients can go on with. */
export const otherCoaches = (coaches: TrainerListItem[], leaving: string) =>
  coaches.filter((c) => c.id !== leaving && c.status === 'active');

export const everyoneHasACoach = ({ everybody, own }: NewCoaches, clients: CoachClient[]) =>
  !!everybody || clients.every((c) => !!own[c.memberId]);

/** What the server is sent; `mayWait` when the gym has no other coach yet. */
export const handover = ({ everybody, own }: NewCoaches, mayWait: boolean) => ({
  ...(everybody && { toTrainerId: everybody }),
  clients: Object.entries(own).filter(([, coach]) => coach).map(([memberId, trainerId]) => ({ memberId, trainerId })),
  withoutCoach: mayWait,
});
