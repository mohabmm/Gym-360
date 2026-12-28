import type { NextAuthOptions, User } from 'next-auth';
import type { JWT } from 'next-auth/jwt';
import CredentialsProvider from 'next-auth/providers/credentials';
import type { AdminRole } from '@gym360/ui';
import { logIn } from '@gym360/ui/lib/log-in';
import type { PasswordStanding } from '@gym360/ui/lib/new-password';
import { renewOnce } from '@gym360/ui/lib/renew-once';

declare module 'next-auth' {
  interface Session {
    accessToken: string;
    user: {
      id: string;
      email: string;
      name: string;
      role: string;
      adminRole: AdminRole;
      image?: string;
    } & PasswordStanding;
  }

  interface User extends PasswordStanding {
    id: string;
    email: string;
    name: string;
    accessToken: string;
    refreshToken: string;
    role: string;
    adminRole: AdminRole;
  }
}

declare module 'next-auth/jwt' {
  interface JWT extends PasswordStanding {
    accessToken: string;
    refreshToken: string;
    expiresAt: number;
    role: string;
    adminRole: AdminRole;
  }
}

// Refresh the access token this many ms before its embedded `exp`, so client
// API calls never fire with an expired token (which would 401 → forced sign-out).
const ACCESS_TOKEN_REFRESH_SKEW_MS = 60_000;

// Claims of an access token, or null when it cannot be decoded.
function decodeJwtPayload(accessToken: string): Record<string, unknown> | null {
  try {
    return JSON.parse(Buffer.from(accessToken.split('.')[1], 'base64').toString('utf-8'));
  } catch {
    return null;
  }
}

// Decode the `exp` claim (seconds) of an access token into epoch ms.
function decodeJwtExpMs(accessToken: string): number | null {
  const exp = decodeJwtPayload(accessToken)?.exp;
  return typeof exp === 'number' ? exp * 1000 : null;
}

type NewTokens = Pick<JWT, 'accessToken' | 'refreshToken'> & PasswordStanding;

const API_URL = process.env.NEXT_PUBLIC_API_URL ?? 'http://localhost:8080/api/v1';

// Whether they still use a first password, as the server says it. Nothing when it does not say.
function passwordStanding(user: PasswordStanding | undefined): PasswordStanding {
  if (typeof user?.onFirstPassword !== 'boolean') return {};
  return { onFirstPassword: user.onFirstPassword, canSkipNewPassword: user.canSkipNewPassword === true };
}

// Where they stand now, after they chose a password; nothing when the server cannot be asked.
async function askPasswordStanding(accessToken: string): Promise<PasswordStanding> {
  try {
    const res = await fetch(`${API_URL}/identity/me`, { headers: { Authorization: `Bearer ${accessToken}` } });
    return res.ok ? passwordStanding((await res.json())?.data) : {};
  } catch {
    return {};
  }
}

// Exchange a long-lived refresh token for a fresh access/refresh pair; null when refused.
async function fetchNewTokens(refreshToken: string): Promise<NewTokens | null> {
  try {
    const res = await fetch(`${API_URL}/identity/refresh-token`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ refreshToken }),
    });
    if (!res.ok) return null;
    const d = (await res.json())?.data;
    return d?.accessToken && d?.refreshToken ? { accessToken: d.accessToken, refreshToken: d.refreshToken, ...passwordStanding(d.user) } : null;
  } catch {
    return null;
  }
}

// The backend rotates (revokes) the old refresh token, so the new value MUST
// be persisted. Mutates `token`; returns true on success. The admin role
// claim does not change across refreshes, so it is preserved as-is.
async function rotateTokens(token: JWT): Promise<boolean> {
  const { refreshToken } = token;
  const pair = await renewOnce(refreshToken, () => fetchNewTokens(refreshToken));
  if (!pair) return false;
  Object.assign(token, pair, { expiresAt: decodeJwtExpMs(pair.accessToken) ?? 0 });
  return true;
}

// Copy the freshly signed-in user's credentials and role claims onto the JWT.
function applySignIn(token: JWT, user: User): JWT {
  token.accessToken = user.accessToken;
  token.refreshToken = user.refreshToken;
  token.expiresAt = decodeJwtExpMs(user.accessToken) ?? 0;
  token.role = user.role;
  token.adminRole = user.adminRole;
  return Object.assign(token, passwordStanding(user));
}

// True once the access token is inside the pre-expiry refresh window.
function isNearExpiry(expiresAt: number): boolean {
  return expiresAt > 0 && Date.now() > expiresAt - ACCESS_TOKEN_REFRESH_SKEW_MS;
}

// True once the access token is past its embedded expiry.
function isExpired(expiresAt: number): boolean {
  return expiresAt > 0 && Date.now() >= expiresAt;
}

// A refresh is attempted when we hold a refresh token and the access token is
// missing or about to expire.
function needsRotation(token: JWT): boolean {
  if (!token.refreshToken) return false;
  return !token.accessToken || isNearExpiry(token.expiresAt ?? 0);
}

// The current access token can no longer be used for API calls.
function isTokenUnusable(token: JWT): boolean {
  return !token.accessToken || isExpired(token.expiresAt ?? 0);
}

// Backend emits either "admin" (legacy role claim) or "platform_admin".
// Accept both so rotation from one to the other doesn't lock admins out.
function isPlatformAdminRole(role: string): boolean {
  return role === 'admin' || role === 'platform_admin';
}

// Map the /identity/login response onto the NextAuth user; null for anyone who is not a platform
// admin and for an access token that cannot be decoded.
// eslint-disable-next-line @typescript-eslint/no-explicit-any
function toAdminUser({ user, accessToken, refreshToken }: any): User | null {
  if (!user || !isPlatformAdminRole(user.role)) return null;
  const payload = decodeJwtPayload(accessToken);
  if (!payload) return null;
  return {
    id: user.id,
    email: user.email,
    name: `${user.firstName} ${user.lastName}`,
    accessToken,
    refreshToken,
    role: user.role,
    // adminRole lives in the JWT payload, not the user object
    adminRole: (payload.adminRole ?? 'admin') as AdminRole,
    ...passwordStanding(user),
  };
}

export const authOptions: NextAuthOptions = {
  providers: [
    CredentialsProvider({
      name: 'credentials',
      credentials: {
        email: { label: 'Email', type: 'email' },
        password: { label: 'Password', type: 'password' },
      },
      async authorize(credentials) {
        if (!credentials?.email || !credentials?.password) return null;

        return toAdminUser(await logIn({ email: credentials.email, password: credentials.password }));
      },
    }),
  ],
  callbacks: {
    async jwt({ token, user, trigger, session }) {
      if (user) return applySignIn(token, user);
      // After a new password: the server is asked where they stand, the page does not say it.
      if (trigger === 'update' && session?.readAgain) return Object.assign(token, await askPasswordStanding(token.accessToken));

      // The NextAuth session cookie lives 24h (maxAge below) but a backend
      // access token lives ~1h. Without rotation the cookie outlives its token:
      // every admin API call 401s and the user is bounced to /login mid-session.
      // Exchange the long-lived refresh token for a fresh pair before expiry;
      // also recovers a token blanked by an older build.
      if (!needsRotation(token)) return token;
      if (await rotateTokens(token)) return token;
      // Rotation failed. Only force re-auth if the current token is genuinely
      // unusable; keep a still-valid token in the pre-expiry skew window so a
      // later cycle retries instead of a false logout (the backend revokes
      // the old refresh token on rotation, so concurrent calls can race).
      return isTokenUnusable(token) ? { ...token, accessToken: '' } : token;
    },
    async session({ session, token }) {
      session.accessToken = token.accessToken;
      session.user.id = token.sub ?? '';
      session.user.role = token.role;
      session.user.adminRole = token.adminRole;
      Object.assign(session.user, passwordStanding(token));
      return session;
    },
  },
  pages: {
    signIn: '/login',
  },
  session: {
    strategy: 'jwt',
    maxAge: 24 * 60 * 60,
  },
};
