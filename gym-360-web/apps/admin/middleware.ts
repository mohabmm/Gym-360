import { withAuth } from 'next-auth/middleware';
import { NextResponse } from 'next/server';
import type { JWT } from 'next-auth/jwt';
import { mustChoosePassword, NEW_PASSWORD_PATH, SKIPPED_COOKIE } from '@gym360/ui/lib/new-password';
import { canOpen } from '@/lib/page-access';

// Must be a platform admin (API emits role="admin" or "platform_admin" with adminRole claim)
function isPlatformAdmin(token: JWT | null): token is JWT {
  return token?.role === 'admin' || token?.role === 'platform_admin';
}

// Resolve where (if anywhere) the request must be redirected.
function resolveRedirect(path: string, token: JWT | null, skipped: string | undefined): string | null {
  if (!isPlatformAdmin(token)) return '/login';
  // Before any page; open to every admin later too.
  if (path === NEW_PASSWORD_PATH) return null;
  if (mustChoosePassword(token, token.sub, skipped)) return NEW_PASSWORD_PATH;
  if (canOpen(token.adminRole, path)) return null;
  return token.adminRole === 'analyst' ? '/analytics' : '/';
}

export default withAuth(
  function middleware(req) {
    const redirectTo = resolveRedirect(req.nextUrl.pathname, req.nextauth.token, req.cookies.get(SKIPPED_COOKIE)?.value);
    if (redirectTo) {
      return NextResponse.redirect(new URL(redirectTo, req.url));
    }
    return NextResponse.next();
  },
  {
    callbacks: {
      authorized: ({ token }) => !!token,
    },
  }
);

export const config = {
  matcher: [
    '/((?!login|api|_next/static|_next/image|favicon.ico|logo.svg|apple-touch-icon.png|android-chrome-.*\\.png|favicon-.*\\.png|robots.txt|sitemap.xml).*)',
  ],
};
