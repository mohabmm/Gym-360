import type { AdminRole, AdminUser } from '@gym360/ui';

/**
 * Who gets a "New password" button on the Users page: a gym's owner, from the super admin. Everybody
 * else at a gym is helped by the gym itself. The server decides by the same rule.
 */
export const mayGetNewPassword = (user: Pick<AdminUser, 'role' | 'status'>, adminRole: AdminRole | undefined) =>
  adminRole === 'super_admin' && user.role === 'gym_owner' && user.status !== 'suspended';
