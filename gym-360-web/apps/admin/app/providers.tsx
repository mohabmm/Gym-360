'use client';

import { useState, useEffect, useRef, type MutableRefObject, type ReactNode } from 'react';
import { QueryClient, QueryClientProvider, useQueryClient } from '@tanstack/react-query';
import { SessionProvider, useSession, signOut } from 'next-auth/react';
import { configureApiClient, ServerLocale, type Locale } from '@gym360/ui';
import { NetStatusLine } from '@gym360/ui/components/net-status-line';
import { FRESH_QUERIES, SAVES } from '@gym360/ui/lib/fresh-queries';
import { currentAccessToken, keepSession } from '@gym360/ui/lib/session-now';
import { useAdminText } from '@/lib/admin-text';

type SessionStatus = ReturnType<typeof useSession>['status'];

/** A session that has hydrated but carries no usable access token. */
function isTokenlessSession(status: SessionStatus, sessionReady: boolean, token: string | null): boolean {
  return status === 'authenticated' && sessionReady && !token;
}

/**
 * Registers the access token with the shared axios client, which waits for the session: a query
 * fired before next-auth has hydrated it would otherwise get a spurious 401 → forced sign-out.
 */
function useApiClientRegistration(
  tokenRef: MutableRefObject<string | null>,
  sessionReadyRef: MutableRefObject<boolean>
) {
  useEffect(() => {
    configureApiClient({
      getAccessToken: currentAccessToken,
      onUnauthorized: () => {
        // Only bounce to /login if we actually had a session to begin with. If the
        // session is still loading (or never existed), the request races ahead of
        // hydration; swallow the 401 so next-auth middleware handles auth instead.
        if (sessionReadyRef.current && tokenRef.current) {
          void signOut({ callbackUrl: '/login' });
        }
      },
    });
  }, []);
}

function ApiClientConfigurator({ children }: { children: ReactNode }) {
  const t = useAdminText();
  const { data: session, status } = useSession();
  const tokenRef = useRef<string | null>(null);
  const sessionReadyRef = useRef(false);
  const queryClient = useQueryClient();
  const accessToken = session?.accessToken;

  tokenRef.current = accessToken ?? null;
  if (status !== 'loading') sessionReadyRef.current = true;

  useEffect(() => keepSession(session), [session]);
  useApiClientRegistration(tokenRef, sessionReadyRef);

  // Once the session finishes loading with a valid token, refetch any queries that
  // fired during the hydration gap so the UI doesn't stay stuck on an empty state.
  useEffect(() => {
    if (status === 'authenticated' && accessToken) {
      void queryClient.invalidateQueries();
    }
  }, [status, accessToken, queryClient]);

  // A session that is "authenticated" but carries no access token means the
  // refresh token was exhausted/revoked (lib/auth.ts blanks accessToken once it
  // can no longer rotate). Force a clean sign-out so the user lands on /login
  // instead of a half-dead session that 401s on every request.
  useEffect(() => {
    if (isTokenlessSession(status, sessionReadyRef.current, tokenRef.current)) {
      void signOut({ callbackUrl: '/login' });
    }
  }, [status, session]);

  // Only before the first answer: a session being written again is 'loading' too, and the page on screen must stay.
  if (!sessionReadyRef.current) {
    return (
      <div className="min-h-screen flex items-center justify-center text-sm text-muted-foreground">
        {t.loading}
      </div>
    );
  }

  return <>{children}</>;
}

export function Providers({ children, locale }: { children: ReactNode; locale: Locale }) {
  const [queryClient] = useState(() => new QueryClient({ defaultOptions: { queries: FRESH_QUERIES, mutations: SAVES } }));

  return (
    // next-auth takes a site that is away for a moment as "signed out" and never asks a second time, so coming back
    // to the tab does not ask for the session again. Every call asks by itself (session-now.ts).
    <SessionProvider refetchOnWindowFocus={false}>
      <QueryClientProvider client={queryClient}>
        <ServerLocale.Provider value={locale}>
          <NetStatusLine />
          <ApiClientConfigurator>{children}</ApiClientConfigurator>
        </ServerLocale.Provider>
      </QueryClientProvider>
    </SessionProvider>
  );
}
