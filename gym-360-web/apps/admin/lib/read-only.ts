import type { AdminRole } from '@gym360/ui';

/** Support and analyst accounts look at the platform; only an admin or the super admin changes it (PRODUCT_SPEC 1.5). */
export function isReadOnly(adminRole: AdminRole | undefined): boolean {
  return adminRole !== 'super_admin' && adminRole !== 'admin';
}
