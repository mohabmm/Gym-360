/**
 * Draws a page or a window as the person sees it first, without a browser: it is rendered once on the server,
 * what it asks for is fetched from a recorded fake network, and it is rendered again with the answers.
 */
import { createElement, Fragment, isValidElement, type ComponentType, type ReactElement, type ReactNode } from 'react';
import { renderToString } from 'react-dom/server';
import { QueryClient, QueryClientProvider } from '@tanstack/react-query';
import { AppRouterContext } from 'next/dist/shared/lib/app-router-context.shared-runtime';
import { PathnameContext, PathParamsContext, SearchParamsContext } from 'next/dist/shared/lib/hooks-client-context.shared-runtime';
import { ServerLocale, type Locale } from '../packages/@gym360/ui/src';
import { DESK, signedInAs } from './hooks';
import { onPage } from './page-language';

type Part = (props: Record<string, unknown>) => ReactNode;
interface TestJsx { __pw_type: 'jsx'; type: unknown; props: Record<string, unknown>; key?: string }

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

export interface OnScreen {
  lang?: Locale;
  user?: object;
  path?: string;
  search?: string;
  params?: Record<string, string>;
}

const router = { push: () => {}, replace: () => {}, refresh: () => {}, back: () => {}, forward: () => {}, prefetch: () => Promise.resolve() };

function around(element: ReactElement, client: QueryClient, { lang = 'ar', user = DESK, path = '/', search = '', params = {} }: OnScreen) {
  const layers: [ComponentType<never>, object][] = [
    [ServerLocale.Provider as never, { value: lang }],
    [AppRouterContext.Provider as never, { value: router }],
    [PathnameContext.Provider as never, { value: path }],
    [PathParamsContext.Provider as never, { value: params }],
    [SearchParamsContext.Provider as never, { value: new URLSearchParams(search) }],
    [QueryClientProvider as never, { client }],
  ];
  return layers.reduce((inside, [Layer, props]) => createElement(Layer, props as never, inside), signedInAs(user, element));
}

/** The page's HTML once everything it asked for has come (or failed). */
export async function drawPage<P extends object>(Page: ComponentType<P>, props: P, screen: OnScreen = {}): Promise<string> {
  const client = new QueryClient({ defaultOptions: { queries: { retry: false, staleTime: Infinity } } });
  const draw = () => onPage(screen.lang ?? 'ar', () => renderToString(around(createElement(drawable(Page as unknown as Part), props as never), client, screen)));
  let html = draw();
  // An answer can make the page ask for more.
  for (let round = 0; round < 3; round += 1) {
    const waiting = client.getQueryCache().getAll().filter((q) => q.state.status === 'pending' && (q.options as { enabled?: boolean }).enabled !== false);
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
