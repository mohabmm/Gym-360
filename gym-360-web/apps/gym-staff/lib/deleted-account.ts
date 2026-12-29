import type { MemberListItem } from '@gym360/ui';
import { hasNoEmail } from '@/lib/login-details';

type Account = Pick<MemberListItem, 'status' | 'email'>;

/** They deleted their account in the app, and are listed as long as sessions or money are left. */
export const isDeleted = ({ status }: Pick<Account, 'status'>) => status === 'deleted';

/** Their phone and email went on to a new account: the old one keeps a made-up address. */
export const cameBack = ({ email }: Pick<Account, 'email'>) => email.startsWith('deleted-');

/** What "Add member" starts with for the same person again. An address the gym's list made up is left for the desk to fill. */
export function samePersonAgain({ firstName, name, lastName, phone, email, section, nationalId }: MemberListItem) {
  return { firstName: firstName ?? name, lastName: lastName ?? '', phone, email: hasNoEmail(email) ? '' : email, section, nationalId: nationalId ?? '' };
}
