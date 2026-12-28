'use client';

import { useCallback, useEffect, useRef, useState } from 'react';
import { HubConnectionBuilder, HubConnectionState, LogLevel, type HubConnection } from '@microsoft/signalr';
import { currentAccessToken } from '../lib/session-now';

interface UseSignalROptions {
  hubUrl: string;
  /** Nothing connects before the session gives its token: the hub would answer 401. */
  accessToken?: string | null;
  /** The gym whose changes to hear. The server tells a gym's changes only to those who asked for that gym. */
  gymId?: string | null;
}

type Listener = (...args: unknown[]) => void;

interface UseSignalRResult {
  connection: HubConnection | null;
  connectionState: HubConnectionState;
  on: (event: string, listener: Listener) => void;
  off: (event: string, listener: Listener) => void;
  /** Does nothing while there is no connection. */
  invoke: (method: string, ...args: unknown[]) => Promise<void>;
}

const RECONNECT_DELAYS_MS = [0, 2000, 5000, 10000, 30000];
const THEN_EVERY_MS = 60_000;

/** Never gives up: a server restart can take minutes, and the desk's page stays open all day. */
export const nextTryIn = (triesSoFar: number) => RECONNECT_DELAYS_MS[triesSoFar] ?? THEN_EVERY_MS;

/** Every (re)connection asks for the token of that moment: the one the page was opened with is refused an hour later. */
const buildConnection = (hubUrl: string): HubConnection =>
  new HubConnectionBuilder()
    .withUrl(hubUrl, { accessTokenFactory: async () => (await currentAccessToken()) ?? '' })
    .configureLogging(LogLevel.Warning)
    .withAutomaticReconnect({ nextRetryDelayInMilliseconds: ({ previousRetryCount }) => nextTryIn(previousRetryCount) })
    .build();

export type LiveHub = Pick<HubConnection, 'start' | 'invoke' | 'onclose' | 'onreconnecting' | 'onreconnected'>;

interface GoLiveOptions {
  gymId?: string | null;
  onState: (state: HubConnectionState) => void;
}

/** Connects and asks for the gym's changes; asks again after every reconnection, which the server sees as a new caller. */
export async function goLive(hub: LiveHub, { gymId, onState }: GoLiveOptions): Promise<void> {
  const connected = async () => {
    onState(HubConnectionState.Connected);
    if (gymId) await hub.invoke('SubscribeToGym', gymId);
  };
  // Without live news the pages still refresh as they are opened.
  const quietly = () => undefined;
  hub.onclose(() => onState(HubConnectionState.Disconnected));
  hub.onreconnecting(() => onState(HubConnectionState.Reconnecting));
  hub.onreconnected(() => void connected().catch(quietly));
  await hub.start().then(connected).catch(quietly);
}

/** Live news from the server. Listeners stay when the token is renewed and the connection is replaced. */
export function useSignalR({ hubUrl, accessToken, gymId }: UseSignalROptions): UseSignalRResult {
  const hub = useRef<HubConnection | null>(null);
  const listeners = useRef<[string, Listener][]>([]);
  const [connectionState, setConnectionState] = useState<HubConnectionState>(HubConnectionState.Disconnected);

  useEffect(() => {
    if (!accessToken) return;
    const connection = buildConnection(hubUrl);
    listeners.current.forEach(([event, listener]) => connection.on(event, listener));
    hub.current = connection;
    let current = true;
    void goLive(connection, { gymId, onState: (state) => { if (current) setConnectionState(state); } });
    return () => {
      current = false;
      setConnectionState(HubConnectionState.Disconnected);
      void connection.stop();
    };
  }, [hubUrl, accessToken, gymId]);

  const on = useCallback((event: string, listener: Listener) => {
    listeners.current.push([event, listener]);
    hub.current?.on(event, listener);
  }, []);

  const off = useCallback((event: string, listener: Listener) => {
    listeners.current = listeners.current.filter(([e, l]) => e !== event || l !== listener);
    hub.current?.off(event, listener);
  }, []);

  const invoke = useCallback(async (method: string, ...args: unknown[]) => {
    if (hub.current?.state === HubConnectionState.Connected) await hub.current.invoke(method, ...args);
  }, []);

  return { connection: hub.current, connectionState, on, off, invoke };
}
