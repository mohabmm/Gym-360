/**
 * Runs the sites' real React Query hooks without a browser: the hook is rendered once on the
 * server (react-dom/server), and its query or mutation is then executed against a recorded
 * fake network. Used by the unit tests only.
 */
import { createElement, Fragment, type ComponentType, type ReactElement } from 'react';
import { renderToString } from 'react-dom/server';
import { QueryClient, QueryClientProvider } from '@tanstack/react-query';
import type { AxiosInstance, AxiosRequestConfig, AxiosResponse } from 'axios';

export interface SentRequest {
  method: string;
  url: string;
  params?: Record<string, unknown>;
  body?: unknown;
}

type Reply = unknown | ((request: SentRequest) => unknown);

export class ApiFailure extends Error {
  constructor(readonly status: number, readonly body: unknown = {}) {
    super(`Request failed with status code ${status}`);
  }
}

const parseBody = (data: unknown) => (typeof data === 'string' && data ? JSON.parse(data) : data);

/** Records every call an axios client makes; `replies` maps "GET /path" to the `data` to answer. */
export function fakeNetwork(client: AxiosInstance, replies: Record<string, Reply> = {}) {
  const sent: SentRequest[] = [];
  client.defaults.adapter = async (config): Promise<AxiosResponse> => {
    const request = toSentRequest(config);
    sent.push(request);
    const reply = replies[`${request.method} ${request.url}`];
    const data = typeof reply === 'function' ? (reply as (r: SentRequest) => unknown)(request) : reply;
    if (data instanceof ApiFailure) throw Object.assign(data, { response: { status: data.status, data: data.body } });
    return { data: { data, errors: null }, status: 200, statusText: 'OK', headers: {}, config };
  };
  return sent;
}

function toSentRequest(config: AxiosRequestConfig): SentRequest {
  const request: SentRequest = { method: (config.method ?? 'get').toUpperCase(), url: config.url ?? '' };
  if (config.params) request.params = JSON.parse(JSON.stringify(config.params));
  if (config.data !== undefined) request.body = parseBody(config.data);
  return request;
}

/** Each site has its own next-auth; the staff tests hand its provider over (lib/__tests__/support.ts). */
let Session: ComponentType<never> = Fragment as never;
export function useSessionFrom(provider: unknown) {
  Session = provider as ComponentType<never>;
}

export const GYM = 'gym-1';
export const DESK = { id: 'desk-1', gymId: GYM, role: 'gym_staff', staffSubRole: 'receptionist' };

/** `child` as somebody signed in sees it. */
export function signedInAs(user: object | null, child: ReactElement) {
  const session = { user: user ?? {}, accessToken: 'token', expires: '2999-01-01' };
  return createElement(Session, (Session === (Fragment as never) ? null : { session }) as never, child);
}

/** The value a hook returns, for a signed-in user (null = a session without a gym). */
export function renderHook<T>(useHook: () => T, options: { user?: object | null; client?: QueryClient } = {}) {
  const client = options.client ?? new QueryClient({ defaultOptions: { queries: { retry: false } } });
  const user = options.user === undefined ? DESK : options.user;
  let result!: T;
  const Probe = () => {
    result = useHook();
    return null;
  };
  renderToString(createElement(QueryClientProvider, { client }, signedInAs(user, createElement(Probe))));
  return { result, client };
}

/** Runs the only query a hook declares and returns its data. */
export async function runQuery<T>(useHook: () => { data: T }, options: { user?: object | null } = {}) {
  const { client } = renderHook(useHook, options);
  const [query] = client.getQueryCache().getAll();
  return { data: (await query.fetch()) as NonNullable<T>, key: query.queryKey, enabled: isEnabled(query.options) };
}

const isEnabled = (options: object) => (options as { enabled?: boolean }).enabled !== false;

interface Mutation<TVars, TData> {
  mutateAsync: (vars: TVars) => Promise<TData>;
}

/** Runs a hook's mutation and lists the cached screens it marks as out of date. */
export async function runMutation<TVars, TData>(
  useHook: () => Mutation<TVars, TData>,
  vars: TVars,
  options: { user?: object | null } = {},
) {
  const { result, client } = renderHook(useHook, options);
  const refreshed: unknown[] = [];
  const invalidate = client.invalidateQueries.bind(client);
  client.invalidateQueries = ((filters: { queryKey?: unknown }) => {
    refreshed.push(filters?.queryKey);
    return invalidate(filters as never);
  }) as typeof client.invalidateQueries;
  const data = await result.mutateAsync(vars);
  return { data, refreshed };
}

/** Runs `work` as if the clock showed `now`. */
export async function atTime<T>(now: Date, work: () => T | Promise<T>): Promise<T> {
  const RealDate = Date;
  const fixed = now.getTime();
  class FrozenDate extends RealDate {
    constructor(...args: unknown[]) {
      super(...((args.length ? args : [fixed]) as [number]));
    }
    static now = () => fixed;
  }
  globalThis.Date = FrozenDate as DateConstructor;
  try {
    return await work();
  } finally {
    globalThis.Date = RealDate;
  }
}
