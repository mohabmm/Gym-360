import { withAuth } from 'next-auth/middleware';
import { NextResponse } from 'next/server';
import type { JWT } from 'next-auth/jwt';
import { canOpen } from '@/lib/page-access';

// Must be a platform admin (API emits role="admin" or "platform_admin" with adminRole claim)
function isPlatformAdmin(token: JWT | null): token is JWT {
  return token?.role === 'admin' || token?.role === 'platform_admin';
}

// Resolve where (if anywhere) the request must be redirected.
function resolveRedirect(path: string, token: JWT | null): string | null {
  if (!isPlatformAdmin(token)) return '/login';
  if (canOpen(token.adminRole, path)) return null;
  return token.adminRole === 'analyst' ? '/analytics' : '/';
}

export default withAuth(
  function middleware(req) {
    const redirectTo = resolveRedirect(req.nextUrl.pathname, req.nextauth.token);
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
