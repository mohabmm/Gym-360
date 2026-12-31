'use client';

import { useState, useEffect, useRef, type MutableRefObject, type ReactNode } from 'react';
import { QueryCache, QueryClient, QueryClientProvider, useQueryClient } from '@tanstack/react-query';
import { SessionProvider, useSession, signOut } from 'next-auth/react';
import type { Session } from 'next-auth';
import { useSignalR, useInvalidateQueries, configureApiClient, FEATURE_FLAGS_QUERY_KEY, ServerLocale, pageLocale, type Locale } from '@gym360/ui';
import { NetStatusLine } from '@gym360/ui/components/net-status-line';
import { FRESH_QUERIES, SAVES } from '@gym360/ui/lib/fresh-queries';
import { pageNet } from '@gym360/ui/lib/net-page';
import { SiteAway, currentAccessToken, keepSession } from '@gym360/ui/lib/session-now';
import { Toaster, toast } from 'sonner';
import { apiErrorStatus } from '@/lib/api-error';
import { siteText, useSiteText } from '@/lib/site-text';

type SessionStatus = ReturnType<typeof useSession>['status'];

function accessTokenOf(session: Session | null): string | null {
  return (session as unknown as { accessToken?: string } | null)?.accessToken ?? null;
}

function useConfigureApiClient(
  tokenRef: MutableRefObject<string | null>,
  gymIdRef: MutableRefObject<string | null>,
  sessionReadyRef: MutableRefObject<boolean>,
) {
  useEffect(() => {
    configureApiClient({
      getAccessToken: currentAccessToken,
      getActiveGymId: () => gymIdRef.current,
      onUnauthorized: () => {
        if (sessionReadyRef.current && tokenRef.current) {
          void signOut({ callbackUrl: '/login' });
        }
      },
    });
  }, [tokenRef, gymIdRef, sessionReadyRef]);
}

// Refetch any queries that fired during the hydration gap once the session is ready.
function useRefetchWhenAuthenticated(status: SessionStatus, tokenRef: MutableRefObject<string | null>) {
  const queryClient = useQueryClient();
  useEffect(() => {
    if (status === 'authenticated' && tokenRef.current) {
      void queryClient.invalidateQueries();
    }
  }, [status, queryClient, tokenRef]);
}

// A session that is "authenticated" but carries no access token means the
// refresh token was exhausted/revoked (lib/auth.ts blanks accessToken once it
// can no longer rotate). Without this guard the cookie keeps status as
// 'authenticated', so the page never bounces to /login and Owners get stuck on
// /select-gym with an "Unauthenticated" banner. Force a clean sign-out.
function useSignOutWhenTokenLost(
  status: SessionStatus,
  session: Session | null,
  tokenRef: MutableRefObject<string | null>,
) {
  useEffect(() => {
    if (status === 'authenticated' && !tokenRef.current) {
      void signOut({ callbackUrl: '/login' });
    }
  }, [status, session, tokenRef]);
}

/**
 * Wires the shared @gym360/ui axios client (used by usePlanFeatures / FeatureGate)
 * with the next-auth access token + active gymId. Without this the shared client
 * sent no Authorization/X-Gym-Id, so /billing/plan-features returned 401 and every
 * FeatureGate stayed stuck on the upgrade prompt. The gym is read through a ref so
 * each request gets the latest value even before React re-renders.
 */
function ApiClientConfigurator({ children }: { children: ReactNode }) {
  const t = useSiteText();
  const { data: session, status } = useSession();
  const tokenRef = useRef<string | null>(null);
  const gymIdRef = useRef<string | null>(null);
  const sessionReadyRef = useRef(false);

  tokenRef.current = accessTokenOf(session);
  gymIdRef.current = session?.user?.gymId ?? null;
  if (status !== 'loading') sessionReadyRef.current = true;

  useEffect(() => keepSession(session), [session]);
  useConfigureApiClient(tokenRef, gymIdRef, sessionReadyRef);
  useRefetchWhenAuthenticated(status, tokenRef);
  useSignOutWhenTokenLost(status, session, tokenRef);

  if (status === 'loading') {
    return (
      <div className="min-h-screen flex items-center justify-center text-sm text-muted-foreground">
        {t.loading}
      </div>
    );
  }

  return <>{children}</>;
}

const hubUrl = () => `${(process.env.NEXT_PUBLIC_API_URL ?? 'http://localhost:8080/api/v1').replace(/\/api\/v1$/, '')}/hubs/config`;

type LiveConnection = ReturnType<typeof useSignalR>;

/** Acts on what the server says about the gym. */
function useGymNews({ connection, on, off }: LiveConnection) {
  const { invalidate } = useInvalidateQueries();

  useEffect(() => {
    if (!connection) return;
    // Plan deploys and Super Admin flag changes both arrive as config_updated.
    const handleConfigUpdate = () => {
      invalidate(['plan-features']);
      invalidate([FEATURE_FLAGS_QUERY_KEY]);
    };

    on('config_updated', handleConfigUpdate);
    return () => off('config_updated', handleConfigUpdate);
  }, [connection, on, off, invalidate]);
}

function SignalRProvider({ children }: { children: ReactNode }) {
  const { data: session } = useSession();

  const live = useSignalR({
    hubUrl: hubUrl(),
    // Pass JWT so the hub's [Authorize] check succeeds. Without this,
    // SignalR negotiate returns 401 on every page load.
    accessToken: accessTokenOf(session),
    gymId: session?.user?.gymId,
  });
  useGymNews(live);

  return <>{children}</>;
}

/** A list that did not load looks like an empty one: say so, once. Refusals (401, 403, 404) are told where they happen. */
function tellLoadFailed(error: unknown, { state }: { state: { data?: unknown } }) {
  if (error instanceof SiteAway && state.data !== undefined) return; // what is shown stays; the page asks again by itself
  if (pageNet.now() !== 'online') return; // the line on top says why
  const status = apiErrorStatus(error);
  if (status !== undefined && status < 500) return;
  toast.error(siteText(pageLocale()).loadFailed, { id: 'load-failed', duration: 10_000 });
}

const newQueryClient = () => new QueryClient({ queryCache: new QueryCache({ onError: tellLoadFailed }), defaultOptions: { queries: FRESH_QUERIES, mutations: SAVES } });

const UNDER_NET_LINE = { top: 'calc(1rem + var(--net-line, 0px))' };

export function Providers({ children, locale }: { children: ReactNode; locale: Locale }) {
  const [queryClient] = useState(newQueryClient);

  return (
    // Coming back to the tab does not ask for the session again: next-auth takes a site that is away for a moment
    // as "signed out" and never asks a second time, so the desk lost its gym. Every call asks by itself (session-now.ts).
    <SessionProvider refetchOnWindowFocus={false}>
      <QueryClientProvider client={queryClient}>
        <ServerLocale.Provider value={locale}>
          <NetStatusLine />
          <ApiClientConfigurator>
            <SignalRProvider>{children}</SignalRProvider>
          </ApiClientConfigurator>
          <Toaster position="top-center" richColors offset={UNDER_NET_LINE} mobileOffset={UNDER_NET_LINE} />
        </ServerLocale.Provider>
      </QueryClientProvider>
    </SessionProvider>
  );
}
