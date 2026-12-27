import type { AdminRole } from '@gym360/ui';

const EVERYONE: AdminRole[] = ['super_admin', 'admin', 'support', 'analyst'];

/** Which admin opens which page: middleware.ts guards by it and the menu shows by it. */
const PAGE_ACCESS: Record<string, AdminRole[]> = {
  '/': EVERYONE,
  '/analytics': EVERYONE,
  '/gyms': ['super_admin', 'admin', 'support'],
  '/users': ['super_admin', 'admin', 'support'],
  '/reports': ['super_admin', 'admin', 'support'],
  '/gyms/onboarding': ['super_admin', 'admin'],
  '/subscriptions': ['super_admin', 'admin'],
  '/plans': ['super_admin', 'admin'],
  '/content': ['super_admin', 'admin'],
  '/settings': ['super_admin'],
  '/feature-flags': ['super_admin'],
};

/** The closest rule decides: /gyms/onboarding by its own, /gyms/g1 by that of /gyms. A page that does not exist opens as "not found". */
export function canOpen(adminRole: AdminRole, path: string): boolean {
  const covers = (route: string) => path === route || path.startsWith(`${route}/`);
  const closest = Object.keys(PAGE_ACCESS).filter(covers).sort((a, b) => b.length - a.length)[0];
  return closest === undefined || PAGE_ACCESS[closest]!.includes(adminRole);
}
