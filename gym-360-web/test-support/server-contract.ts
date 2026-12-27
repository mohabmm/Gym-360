/**
 * Reads the real server's C# source: which addresses exist, the status each one answers with when
 * all is well, and the fields of the record it sends. The pretend API of the flow tests is built on
 * this, so it cannot answer something the server never would. Used by tests only.
 */
import { readdirSync, readFileSync } from 'node:fs';
import path from 'node:path';

const SERVER = path.resolve(__dirname, '../../src');

/** A verb and a path, like "GET /gyms/g1/members". */
export type Address = string;
/** A piece of the server's source text. */
type CSharp = string;
/** A path under src/. */
type SourceFile = string;

export interface ServerRoute {
  method: string;
  /** With `{names}` for the changing parts, without "/api/v1". */
  path: string;
  status: number;
  /** The C# type inside ApiResponse<…>, when the endpoint names it. */
  type?: CSharp;
  file: SourceFile;
}

const csharpFiles = (() => {
  let files: string[] | undefined;
  return () => (files ??= (readdirSync(SERVER, { recursive: true }) as string[]).filter((f) => f.endsWith('.cs') && !/[\\/](bin|obj|Migrations)[\\/]/.test(f)));
})();

const sources = new Map<string, string>();
function read(file: SourceFile) {
  if (!sources.has(file)) sources.set(file, readFileSync(path.join(SERVER, file), 'utf8'));
  return sources.get(file)!;
}

/** `"literal"` or the name of a `const string` in the same file. */
function textOf(argument: CSharp, source: CSharp) {
  const literal = /^\$?"([^"]*)"$/.exec(argument)?.[1];
  return literal ?? new RegExp(`const string ${argument} = "([^"]*)"`).exec(source)?.[1] ?? '';
}

function statusOf(handler: CSharp) {
  const outcome = /ToNoContent|Results\.NoContent|ApiResults\.Created|ApiResults\.Ok|Results\.Ok/.exec(handler)?.[0] ?? '';
  if (outcome.endsWith('NoContent')) return 204;
  return outcome.endsWith('Created') ? 201 : Number(/\.Produces(?:<.+>)?\((?:StatusCodes\.Status)?(20[014])/.exec(handler)?.[1] ?? 200);
}

const ROUTE = /(\w+)\s*\.Map(Get|Post|Put|Patch|Delete|Methods)\(\s*("[^"]*"|\w+)\s*,/g;

/** Verbs in `MapMethods(address, new[] { "PATCH", "PUT" }, …)`, or the one in `MapPatch`. */
const verbsOf = (map: string, handler: CSharp) =>
  map === 'Methods' ? [.../new\[\] \{ ([^}]+) \}/.exec(handler)![1].matchAll(/\w+/g)].map((v) => v[0]) : [map.toUpperCase()];

/** "api/v1/gyms/{gymId:guid}" → "/gyms/{gymId}"; a part that may be left out keeps its "?". */
const plainPath = (address: Address) => `/${address.replace(/\{(\w+)[^}?]*(\??)\}/g, '{$1$2}').replace(/^api\/v1\//, '')}`;

function routesIn(file: SourceFile): ServerRoute[] {
  const source = read(file);
  const groups = new Map([...source.matchAll(/var (\w+) = \w+\.MapGroup\(\s*("[^"]*"|\w+)\)/g)].map((m) => [m[1], textOf(m[2], source)]));
  const found = [...source.matchAll(ROUTE)];
  return found.flatMap((m, i) => {
    const handler = source.slice(m.index, found[i + 1]?.index);
    const address = plainPath([groups.get(m[1]), textOf(m[3], source)].filter(Boolean).join('/'));
    const type = /\.Produces<ApiResponse<(.+)>>\((?:StatusCodes\.Status)?20/.exec(handler)?.[1];
    return verbsOf(m[2], handler).map((method) => ({ method, path: address, status: statusOf(handler), type, file }));
  });
}

const routes = (() => {
  let all: ServerRoute[] | undefined;
  return () => (all ??= csharpFiles().filter((f) => /Endpoints?\.cs$/.test(f)).flatMap(routesIn));
})();

const matches = (route: ServerRoute, address: Address) => new RegExp(`^${route.path.replace(/\/\{\w+\?\}/g, '(?:/[^/]+)?').replace(/\{\w+\}/g, '[^/]+')}$`).test(address);

/** The server's own route for "GET /gyms/g1/members"; throws when the server has no such address. */
export function serverRoute(key: Address): ServerRoute {
  const [method, address] = key.split(' ');
  const fits = routes().filter((r) => r.method === method && matches(r, address));
  const exact = fits.sort((a, b) => a.path.split('{').length - b.path.split('{').length)[0];
  if (!exact) throw new Error(`The server has no address "${key}"`);
  return exact;
}

/** Splits "A x, B<C, D> y" at the commas between the fields only. */
function splitFields(list: CSharp) {
  const parts = [''];
  let depth = 0;
  for (const char of list) {
    if ('<(['.includes(char)) depth++;
    if ('>)]'.includes(char)) depth--;
    if (char === ',' && depth === 0) parts.push('');
    else parts[parts.length - 1] += char;
  }
  return parts.map((p) => p.trim()).filter(Boolean);
}

const camel = (name: string) => name[0].toLowerCase() + name.slice(1);

type Fields = Map<string, CSharp>;

/** The text between the bracket at `open` and the one that closes it. */
function insideBrackets(source: CSharp, open: number) {
  let depth = 0;
  for (let i = open; i < source.length; i++) {
    if (source[i] === '(') depth++;
    if (source[i] === ')' && --depth === 0) return source.slice(open + 1, i);
  }
  return '';
}

const field = (type: CSharp, name: CSharp) => [camel(name), type.trim().replace(/\?$/, '')] as const;

/** Fields written as `(Guid Id, string Name)`. */
function listedFields(list: CSharp) {
  const clean = list.replace(/\/\/.*$/gm, '').replace(/\[property: [^\]]*\]/g, '');
  return splitFields(clean).map((text) => text.replace(/ = .*$/, '')).map((text) => field(text.slice(0, text.lastIndexOf(' ')), text.slice(text.lastIndexOf(' ') + 1)));
}

/** Fields written as `public required Guid Id { get; init; }` in the record's body. */
const bodyFields = (body: CSharp) => [...body.matchAll(/public (?:required )?([\w<>?, ]+) (\w+) \{ get;/g)].map((m) => field(m[1], m[2]));

function fieldsIn(source: CSharp, name: CSharp): Fields | undefined {
  const start = new RegExp(`record ${name}(?:<\\w+>)?\\s*[({]`).exec(source);
  if (!start) return undefined;
  const open = start.index + start[0].length - 1;
  const list = source[open] === '(' ? insideBrackets(source, open) : '';
  const rest = source.slice(source[open] === '(' ? open + list.length + 2 : open).trimStart();
  const body = rest.startsWith('{') ? rest.slice(0, rest.search(/^\}/m)) : '';
  return new Map([...listedFields(list), ...bodyFields(body)]);
}

/** A C# type, the file that names it, and where in the answer we are. */
interface Spot {
  type: CSharp;
  file: SourceFile;
  at: string;
}

/** The fields of a record as sent in JSON → their C# types. Looks in the endpoint's own file, then its module. */
function recordFields({ type, file }: Spot): Fields | undefined {
  const name = type.replace(/<.*$/, '');
  const module = file.split(/[\\/]/).slice(0, 2).join(path.sep);
  for (const candidate of [file, ...csharpFiles().filter((f) => f.startsWith(module))]) {
    const fields = fieldsIn(read(candidate), name);
    if (fields) return fields;
  }
  return undefined;
}

const PLAIN = /^(?:Guid|string|bool|int|long|decimal|double|DateTime|DateOnly)$/;
const LIST = /^(?:List|IReadOnlyList|IReadOnlyCollection|IEnumerable)<(.+)>$/;

const isObject = (value: unknown): value is Record<string, unknown> => typeof value === 'object' && value !== null;

/** Where `value` differs from the C# type: fields the server never sends, and fields it always sends. */
function differences(value: unknown, spot: Spot): string[] {
  const item = LIST.exec(spot.type)?.[1];
  if (item) return listDifferences(value, { ...spot, type: item });
  if (!isObject(value)) return [];
  if (PLAIN.test(spot.type)) return [`${spot.at} must be a plain value`];
  return Array.isArray(value) ? [`${spot.at} must not be a list`] : recordDifferences(value, spot);
}

function listDifferences(value: unknown, item: Spot): string[] {
  if (!Array.isArray(value)) return [`${item.at} must be a list`];
  return value.flatMap((entry, i) => differences(entry, { ...item, at: `${item.at}[${i}]` }));
}

function recordDifferences(value: Record<string, unknown>, spot: Spot): string[] {
  const fields = recordFields(spot);
  if (!fields) return [];
  // PagedResponse<MemberDto>: its `T` is a MemberDto.
  const generic = /<(.+)>$/.exec(spot.type)?.[1] ?? 'T';
  const extra = Object.keys(value).filter((key) => !fields.has(key)).map((key) => `${spot.at}.${key} is not sent by the server`);
  const missing = [...fields.keys()].filter((key) => !(key in value)).map((key) => `${spot.at}.${key} is missing`);
  const nested = Object.keys(value).flatMap((key) => differences(value[key], { ...spot, type: (fields.get(key) ?? '').replace(/\bT\b/, generic), at: `${spot.at}.${key}` }));
  return [...extra, ...missing, ...nested];
}

/** Empty when an answer has exactly the fields the server's own record has. */
export function answerDifferences(key: Address, data: unknown): string[] {
  const { type, file } = serverRoute(key);
  if (!type) return [`${key}: the server does not say what it answers`];
  return differences(data, { type, file, at: 'data' });
}
