import { encode } from '../../apps/admin/node_modules/next-auth/jwt';
import { quietPlatform } from './admin-data';
import { ADMIN_URL, AUTH_SECRET } from './addresses';
import { accessToken } from './room';
import { siteTest, useSession } from './site';

export { expect } from '@playwright/test';

type AdminRole = 'super_admin' | 'admin' | 'support' | 'analyst';

const sessionOf = (room: string, adminRole: AdminRole) => ({
  sub: 'me', name: 'Head Admin', email: 'head@x.com', accessToken: accessToken(room), refreshToken: 'r1', expiresAt: Date.now() + 3_600_000, role: 'platform_admin', adminRole,
});

/** `enter(page, role?, lang?)` opens a page of the super admin site already signed in. */
export const test = siteTest(quietPlatform).extend<{ enter: (path: string, role?: AdminRole, lang?: 'ar' | 'en') => Promise<void> }>({
  enter: async ({ page, room }, use) => {
    await use(async (path, role = 'super_admin', lang = 'en') => {
      const value = await encode({ token: sessionOf(room.name, role) as never, secret: AUTH_SECRET });
      await useSession(page, { value, url: ADMIN_URL, lang });
      await page.goto(path);
    });
  },
});
