'use client';

import { useState, useEffect, useRef, type MutableRefObject, type ReactNode } from 'react';
import { QueryCache, QueryClient, QueryClientProvider, useQueryClient } from '@tanstack/react-query';
import { SessionProvider, getSession, useSession, signOut } from 'next-auth/react';
import type { Session } from 'next-auth';
import { useSignalR, useInvalidateQueries, SuspensionOverlay, configureApiClient, FEATURE_FLAGS_QUERY_KEY } from '@gym360/ui';
import { Toaster, toast } from 'sonner';
import { apiErrorStatus } from '@/lib/api-error';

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
      getAccessToken: () => tokenRef.current,
      renewToken: async () => (tokenRef.current = accessTokenOf(await getSession()) || tokenRef.current),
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
 * FeatureGate stayed stuck on the upgrade prompt. Token/gym are read through refs so
 * each request gets the latest value even before React re-renders.
 */
function ApiClientConfigurator({ children }: { children: ReactNode }) {
  const { data: session, status } = useSession();
  const tokenRef = useRef<string | null>(null);
  const sessionTokenRef = useRef<string | null>(null);
  const gymIdRef = useRef<string | null>(null);
  const sessionReadyRef = useRef(false);

  // A token renewed since is newer than the one the session still shows.
  const sessionToken = accessTokenOf(session);
  if (sessionToken !== sessionTokenRef.current) tokenRef.current = sessionToken;
  sessionTokenRef.current = sessionToken;
  gymIdRef.current = session?.user?.gymId ?? null;
  if (status !== 'loading') sessionReadyRef.current = true;

  useConfigureApiClient(tokenRef, gymIdRef, sessionReadyRef);
  useRefetchWhenAuthenticated(status, tokenRef);
  useSignOutWhenTokenLost(status, session, tokenRef);

  if (status === 'loading') {
    return (
      <div className="min-h-screen flex items-center justify-center text-sm text-muted-foreground">
        Loading…
      </div>
    );
  }

  return <>{children}</>;
}

const hubUrl = () => `${(process.env.NEXT_PUBLIC_API_URL ?? 'http://localhost:8080/api/v1').replace(/\/api\/v1$/, '')}/hubs/config`;

type LiveConnection = ReturnType<typeof useSignalR>;

/** The server tells a gym's own group only; it forgets the group when the line drops. */
function useSubscribeToGym({ connectionState, invoke }: LiveConnection, gymId: string | undefined) {
  useEffect(() => {
    if (connectionState === 'Connected' && gymId) void invoke('SubscribeToGym', gymId).catch(() => undefined);
  }, [connectionState, gymId, invoke]);
}

/** Acts on what the server says about the gym; true while the gym is suspended. */
function useGymNews({ connection, on, off }: LiveConnection) {
  const { invalidate } = useInvalidateQueries();
  const [isSuspended, setIsSuspended] = useState(false);

  useEffect(() => {
    if (!connection) return;
    // Plan deploys and Super Admin flag changes both arrive as config_updated.
    const handleConfigUpdate = () => {
      invalidate(['plan-features']);
      invalidate([FEATURE_FLAGS_QUERY_KEY]);
    };

    const handleGymSuspended = () => {
      setIsSuspended(true);
    };

    const handleGymReactivated = () => {
      setIsSuspended(false);
    };

    on('config_updated', handleConfigUpdate);
    on('gym_suspended', handleGymSuspended);
    on('gym_reactivated', handleGymReactivated);

    return () => {
      off('config_updated', handleConfigUpdate);
      off('gym_suspended', handleGymSuspended);
      off('gym_reactivated', handleGymReactivated);
    };
  }, [connection, on, off, invalidate]);

  return isSuspended;
}

function SignalRProvider({ children }: { children: ReactNode }) {
  const { data: session } = useSession();
  const user = session?.user;

  const live = useSignalR({
    hubUrl: hubUrl(),
    // Pass JWT so the hub's [Authorize] check succeeds. Without this,
    // SignalR negotiate returns 401 on every page load.
    accessToken: accessTokenOf(session),
    gymId: user?.gymId,
  });
  useSubscribeToGym(live, user?.gymId);
  const isSuspended = useGymNews(live);

  return (
    <>
      {isSuspended && (
        <SuspensionOverlay
          gymName={user?.gymName || 'Your gym'}
          onContactSupport={() => window.open('mailto:support@gym-360.com')}
        />
      )}
      {children}
    </>
  );
}

/** A list that did not load looks like an empty one: say so, once. Refusals (401, 403, 404) are told where they happen. */
function tellLoadFailed(error: unknown) {
  const status = apiErrorStatus(error);
  if (status !== undefined && status < 500) return;
  toast.error('Some information could not be loaded, so numbers and lists here may be incomplete. Refresh the page to try again.', { id: 'load-failed', duration: 10_000 });
}

export function Providers({ children }: { children: ReactNode }) {
  const [queryClient] = useState(
    () =>
      new QueryClient({
        queryCache: new QueryCache({ onError: tellLoadFailed }),
        defaultOptions: {
          queries: {
            staleTime: 60 * 1000,
            retry: 1,
            refetchOnWindowFocus: false,
          },
        },
      })
  );

  return (
    <SessionProvider>
      <QueryClientProvider client={queryClient}>
        <ApiClientConfigurator>
          <SignalRProvider>{children}</SignalRProvider>
        </ApiClientConfigurator>
        <Toaster position="top-right" richColors />
      </QueryClientProvider>
    </SessionProvider>
  );
}
