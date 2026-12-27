/** Every address the two sites call must exist on the server, with the same method. */
import { readdirSync, readFileSync } from 'node:fs';
import path from 'node:path';
import { test, expect } from '@playwright/test';
import * as endpoints from '../api-endpoints';

const WEB = path.resolve(__dirname, '../../../../../..');
const SERVER = path.resolve(WEB, '../src');

function files(dir: string, wanted: RegExp): string[] {
  return readdirSync(dir, { withFileTypes: true }).flatMap((entry) => {
    const full = path.join(dir, entry.name);
    if (entry.isDirectory()) return /^(node_modules|\.next|bin|obj|__tests__)$/.test(entry.name) ? [] : files(full, wanted);
    return wanted.test(entry.name) ? [full] : [];
  });
}

const shape = (url: string) => `/${url.replace(/^\/?(api\/v1\/)?/, '').replace(/\/$/, '')}`.replace(/\{[^}]*\}(\)\})?/g, '*');

/** "GET /gyms/ * /members" for every route a server file maps, group prefixes included. */
function serverRoutes(source: string): string[] {
  const constants = Object.fromEntries([...source.matchAll(/const string (\w+) = "([^"]*)"/g)].map((m) => [m[1], m[2]]));
  const text = (arg: string) => (arg.startsWith('"') ? arg.slice(1, -1) : constants[arg] ?? '');
  const groups = Object.fromEntries([...source.matchAll(/var (\w+) = \w+\.MapGroup\(\s*("[^"]*"|\w+)/g)].map((m) => [m[1], text(m[2])]));
  const single = [...source.matchAll(/(\w+)\.Map(Get|Post|Put|Patch|Delete)\(\s*("[^"]*"|\w+)/g)].map((m) => ({ on: m[1], methods: [m[2].toUpperCase()], url: text(m[3]) }));
  const several = [...source.matchAll(/(\w+)\.MapMethods\(\s*("[^"]*"|\w+),\s*new\[\] \{([^}]*)\}/g)].map((m) => ({ on: m[1], methods: [...m[3].matchAll(/"(\w+)"/g)].map((x) => x[1]), url: text(m[2]) }));
  return [...single, ...several].flatMap((r) => r.methods.map((method) => `${method} ${shape(`${groups[r.on] ?? ''}/${r.url}`.replace(/^\//, '').replace(/\/\//g, '/'))}`));
}

const VERBS: Record<string, string> = { postData: 'POST', putData: 'PUT', apiGet: 'GET', apiPost: 'POST', apiPut: 'PUT', apiPatch: 'PATCH', apiDelete: 'DELETE', useApiQuery: 'GET' };

/** The address an `api-endpoints` expression such as `GYMS.SUSPEND(gymId)` stands for. */
function endpointUrl(group: string, name: string): string | undefined {
  const value = (endpoints as unknown as Record<string, Record<string, string | ((...ids: string[]) => string)>>)[group]?.[name];
  return typeof value === 'function' ? decodeURIComponent(value('{x}', '{x}')) : value;
}

function webCalls(source: string): string[] {
  const calls: string[] = [];
  const add = (method: string, url: string | undefined) => url?.startsWith('/') && calls.push(`${method} ${shape(url.replace(/\$\{[^}]*\}/g, '{x}'))}`);
  for (const m of source.matchAll(/apiClient\.(get|post|put|patch|delete)\(\s*[`']([^`']+)[`']/g)) add(m[1].toUpperCase(), m[2]);
  for (const m of source.matchAll(/\b(postData|putData)\(\s*[`']([^`']+)[`']/g)) add(VERBS[m[1]], m[2]);
  for (const m of source.matchAll(/\b(apiGet|apiPost|apiPut|apiPatch|apiDelete)(?:<[^(]*>)?\(\s*([A-Z]+)(?:_ENDPOINTS)?\.([A-Z_]+)/g)) add(VERBS[m[1]], endpointUrl(m[2], m[3]));
  for (const m of source.matchAll(/useApiQuery(?:<[^(]*>)?\(\s*\[[^\]]*\],\s*([A-Z]+)\.([A-Z_]+)/g)) add('GET', endpointUrl(m[1], m[2]));
  for (const m of source.matchAll(/useApiMutation(?:<[^(]*>)?\(\s*([A-Z]+)\.([A-Z_]+)(?:\([^)]*\))?,\s*'(\w+)'/g)) add(m[3].toUpperCase(), endpointUrl(m[1], m[2]));
  return calls;
}

test('every address the sites call exists on the server', () => {
  const served = files(SERVER, /Endpoints?\.cs$|Endpoints.*\.cs$/).flatMap((f) => serverRoutes(readFileSync(f, 'utf8')));
  const isServed = (call: string) => served.some((route) => new RegExp(`^${route.replace(/[.]/g, '\\.').replace(/\*/g, '[^/]+')}$`).test(call));
  const called = ['apps/gym-staff', 'apps/admin', 'packages/@gym360/ui/src'].flatMap((dir) => files(path.join(WEB, dir), /\.tsx?$/)).flatMap((f) => webCalls(readFileSync(f, 'utf8')));
  expect(new Set(served).size).toBeGreaterThan(250);
  expect(new Set(called).size).toBeGreaterThan(90);
  expect([...new Set(called)].filter((call) => !isServed(call)).sort()).toEqual([]);
});
