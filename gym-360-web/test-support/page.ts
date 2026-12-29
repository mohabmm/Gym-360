/**
 * Draws a page or a window as the person sees it first, without a browser: it is rendered once on the server,
 * what it asks for is fetched from a recorded fake network, and it is rendered again with the answers.
 */
import React from 'react';
import { createElement, Fragment, isValidElement, type ComponentType, type Context, type ReactElement, type ReactNode } from 'react';
import { renderToString } from 'react-dom/server';
import { QueryClient, QueryClientProvider } from '@tanstack/react-query';
import { ServerLocale, type Locale } from '../packages/@gym360/ui/src';
import { DESK, signedInAs } from './hooks';
import { onPage } from './page-language';

type Part = (props: Record<string, unknown>) => ReactNode;
interface TestJsx { __pw_type: 'jsx'; type: unknown; props: Record<string, unknown>; key?: string }

/** Libraries (the table) make elements of the pages' own small components by themselves. */
const makeElement = React.createElement;
React.createElement = ((type: unknown, ...rest: unknown[]) =>
  (makeElement as (...all: unknown[]) => unknown)(typeof type === 'function' && !type.prototype?.isReactComponent ? drawable(type as Part) : type, ...rest)) as typeof React.createElement;

const isTestJsx = (node: unknown): node is TestJsx => (node as TestJsx | null)?.__pw_type === 'jsx';
const parts = new Map<unknown, Part>();

/** A component whose answer is turned into React's own elements. */
function drawable(part: Part): Part {
  const known = parts.get(part);
  if (known) return known;
  const drawn: Part = (props) => real(part(props));
  parts.set(part, drawn);
  return drawn;
}

/** Playwright compiles JSX into plain objects of its own: this makes React elements of them again. */
function real(node: unknown): ReactNode {
  if (Array.isArray(node)) return node.map((one, i) => withKey(real(one), i));
  if (!isTestJsx(node)) return node as ReactNode;
  const { children, ...rest } = Object.fromEntries(Object.entries(node.props).map(([name, value]) => [name, isDrawn(value) ? real(value) : value]));
  const drawn = Array.isArray(children) ? children : [children];
  return createElement(typeOf(node.type) as ComponentType, { ...rest, key: node.key } as never, ...(drawn as ReactNode[]));
}

const isDrawn = (value: unknown) => isTestJsx(value) || (Array.isArray(value) && value.some((one) => isTestJsx(one) || Array.isArray(one)));

const withKey = (node: ReactNode, key: number) => (isValidElement(node) && node.key === null ? createElement(Fragment, { key }, node) : node);

function typeOf(type: unknown): unknown {
  if ((type as { __pw_jsx_fragment?: boolean })?.__pw_jsx_fragment) return Fragment;
  return typeof type === 'function' ? drawable(type as Part) : type;
}

interface NextContexts { router: Context<never>; pathname: Context<never>; params: Context<never>; search: Context<never> }

/** Each site has its own copy of Next: its tests hand over the contexts its pages read (lib/__tests__/support.ts). */
let next: NextContexts | undefined;
export function useNextFrom(contexts: { [name in keyof NextContexts]: unknown }) {
  next = contexts as NextContexts;
}

export interface OnScreen {
  lang?: Locale;
  user?: object;
  path?: string;
  search?: string;
  params?: Record<string, string>;
  /** What is seen before any answer has come. */
  stillLoading?: boolean;
}

/** Where the pages drawn so far sent the person instead of the address they were on, the latest last. */
export const movedTo: string[] = [];
const router = { push: () => {}, replace: (address: string) => void movedTo.push(address), refresh: () => {}, back: () => {}, forward: () => {}, prefetch: () => Promise.resolve() };

function around(element: ReactElement, client: QueryClient, { lang = 'ar', user = DESK, path = '/', search = '', params = {} }: OnScreen) {
  const layers: [ComponentType<never>, object][] = [
    [ServerLocale.Provider as never, { value: lang }],
    [QueryClientProvider as never, { client }],
  ];
  if (next) {
    layers.push([next.router.Provider as never, { value: router }], [next.pathname.Provider as never, { value: path }], [next.params.Provider as never, { value: params }]);
    layers.push([next.search.Provider as never, { value: new URLSearchParams(search) }]);
  }
  return layers.reduce((inside, [Layer, props]) => createElement(Layer, props as never, inside), signedInAs(user, element));
}

/** Not answered yet; what starts from something remembered (a gym's features) is asked for as well. */
const isWaiting = ({ status, dataUpdatedAt }: { status: string; dataUpdatedAt: number }) => status === 'pending' || (status === 'success' && dataUpdatedAt === 0);

/** The page's HTML once everything it asked for has come (or failed). */
export async function drawPage<P extends object>(Page: ComponentType<P>, props: P, screen: OnScreen = {}): Promise<string> {
  const client = new QueryClient({ defaultOptions: { queries: { retry: false, retryOnMount: false, staleTime: Infinity } } });
  const draw = () => onPage(screen.lang ?? 'ar', () => renderToString(around(createElement(drawable(Page as unknown as Part), props as never), client, screen)));
  let html = draw();
  // An answer can make the page ask for more.
  for (let round = 0; round < (screen.stillLoading ? 0 : 3); round += 1) {
    const waiting = client.getQueryCache().getAll().filter((q) => isWaiting(q.state) && (q.options as { enabled?: boolean }).enabled !== false);
    if (waiting.length === 0) break;
    await Promise.allSettled(waiting.map((q) => q.fetch()));
    html = draw();
  }
  return html;
}

/** What is read on the screen: the text between the tags, and the words that stand in boxes and on buttons without text. */
export function wordsOn(html: string): string[] {
  const spoken = [...html.matchAll(/\s(?:placeholder|title|aria-label|alt)="([^"]*)"/g)].map((m) => m[1]);
  const text = html.replace(/<(style|script)[^>]*>[\s\S]*?<\/\1>/g, '').split(/<[^>]*>/);
  return [...text, ...spoken].map((t) => t.replace(/&#x27;/g, "'").replace(/&quot;/g, '"').replace(/&amp;/g, '&').trim()).filter(Boolean);
}
