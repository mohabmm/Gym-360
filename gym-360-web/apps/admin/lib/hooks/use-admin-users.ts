import { useApiQuery, IDENTITY } from '@gym360/ui';
import type { AdminUser } from '@gym360/ui';

export function useAdminUsers() {
  return useApiQuery<AdminUser[]>(
    ['admin-users'],
    IDENTITY.ADMIN_USERS,
  );
}
