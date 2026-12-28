import { withAuth } from 'next-auth/middleware';
import { NextResponse } from 'next/server';
import { mustChoosePassword, NEW_PASSWORD_PATH, SKIPPED_COOKIE, type PasswordStanding } from '@gym360/ui/lib/new-password';
import { isReceptionistPathAllowed } from './lib/receptionist-paths';

type StaffToken = (PasswordStanding & { sub?: string; role?: string; gymId?: unknown; staffSubRole?: string }) | null;

const STAFF_ROLES = ['gym_staff', 'gym_owner'];

const isStaffRole = (token: StaffToken) => !!token?.role && STAFF_ROLES.includes(token.role);

// Hard-mode multi-tenancy: any Owner without an active gymId goes to
// /select-gym (the page handles the zero-owned-gyms case with a sign-out CTA).
const ownerNeedsGym = (token: NonNullable<StaffToken>, path: string) =>
  token.role === 'gym_owner' && !token.gymId && path !== '/select-gym';

// Settings: managers can see settings but not billing (enforced in the page, not here).
function resolveRedirect(token: StaffToken, path: string, skipped: string | undefined): string | null {
  // Must be gym_staff or gym_owner
  if (!token || !isStaffRole(token)) return '/login';
  // Before anything else, also before an owner picks a gym; open to everybody later too.
  if (path === NEW_PASSWORD_PATH) return null;
  if (mustChoosePassword(token, token.sub, skipped)) return NEW_PASSWORD_PATH;
  if (ownerNeedsGym(token, path)) return '/select-gym';
  // Receptionist restrictions
  if (token.staffSubRole === 'receptionist' && !isReceptionistPathAllowed(path)) return '/';
  return null;
}

export default withAuth(
  function middleware(req) {
    const target = resolveRedirect(req.nextauth.token as StaffToken, req.nextUrl.pathname, req.cookies.get(SKIPPED_COOKIE)?.value);
    return target ? NextResponse.redirect(new URL(target, req.url)) : NextResponse.next();
  },
  {
    callbacks: {
      authorized: ({ token }) => !!token,
    },
    pages: {
      signIn: '/login',
    },
  }
);

export const config = {
  matcher: ['/((?!login|select-gym|api|_next/static|_next/image|favicon.ico|logo\\.svg|.*\\.(?:png|jpg|jpeg|gif|svg|ico|webp|avif)).*)'],
};
