import { encode } from '../../apps/gym-staff/node_modules/next-auth/jwt';
import { AUTH_SECRET, STAFF_URL } from './addresses';
import { accessToken } from './room';
import { siteTest, useSession } from './site';
import { GYM_ID, quietGym } from './staff-data';

export { expect } from '@playwright/test';

type StaffRole = 'owner' | 'manager' | 'receptionist';

export interface SignInOptions {
  lang?: 'ar' | 'en';
  /** Extra session facts, e.g. an owner's gyms. */
  session?: object;
}

export const GOLD_HOUSE = { gymId: GYM_ID, name: 'Gold House', slug: 'gold', schemaPrefix: 'g1_' };

function sessionOf(room: string, role: StaffRole, extra: object = {}) {
  const isOwner = role === 'owner';
  return {
    sub: 'desk-1', name: 'Nada Ali', email: 'nada@x.com', accessToken: accessToken(room), refreshToken: 'r1',
    role: isOwner ? 'gym_owner' : 'gym_staff', staffSubRole: role, gymId: GYM_ID, gymName: 'Gold House', schemaPrefix: 'g1_',
    principalType: isOwner ? 'Owner' : 'Staff', ownedGyms: isOwner ? [GOLD_HOUSE] : [],
    accessTokenExpires: Date.now() + 3_600_000, ctxRefreshedAt: Date.now() + 3_600_000, ...extra,
  };
}

/** `enter(role, page)` opens a page of the staff site already signed in as that person. */
export const test = siteTest(quietGym).extend<{ enter: (role: StaffRole, path: string, options?: SignInOptions) => Promise<void> }>({
  enter: async ({ page, room }, use) => {
    await use(async (role, path, { lang = 'en', session } = {}) => {
      const value = await encode({ token: sessionOf(room.name, role, session) as never, secret: AUTH_SECRET });
      await useSession(page, { value, url: STAFF_URL, lang });
      await page.goto(path);
    });
  },
});
