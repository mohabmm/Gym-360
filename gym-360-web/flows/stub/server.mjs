// A pretend API for the flow tests. Each test has its own room, named in its access token (`room`
// claim), so tests can run side by side. A test sets the answers of its room and reads back what
// the site asked for, through /__test/<room>/….
import { createServer } from 'node:http';

const rooms = new Map();
const room = (name) => {
  if (!rooms.has(name)) rooms.set(name, { answers: {}, calls: [] });
  return rooms.get(name);
};

const json = (res, status, body, headers = {}) => {
  res.writeHead(status, { 'Content-Type': 'application/json', ...headers });
  res.end(JSON.stringify(body));
};

const readBody = async (req) => {
  const chunks = [];
  for await (const chunk of req) chunks.push(chunk);
  const text = Buffer.concat(chunks).toString('utf8');
  if (!(req.headers['content-type'] ?? '').includes('json')) return text || undefined;
  return text ? JSON.parse(text) : undefined;
};

const claims = (token) => {
  try {
    return JSON.parse(Buffer.from(token.split('.')[1], 'base64url').toString('utf8'));
  } catch {
    return {};
  }
};

const tokenOf = (req) => claims((req.headers.authorization ?? '').replace('Bearer ', ''));
const isOver = ({ exp }) => exp !== undefined && exp * 1000 <= Date.now();

/** Like the server: only signing in (and renewing that) works without a token, and nothing with one whose time is over. */
const isRefused = (req, path) => (req.headers.authorization ? isOver(tokenOf(req)) : !path.startsWith('/identity/'));

/** Before sign-in (and to renew one) there is no token: the room is the part of the email or refresh token after the "+". */
const roomOf = (req, body) =>
  tokenOf(req).room ?? /\+([^@]+)@/.exec(body?.email ?? body?.refreshToken ?? '')?.[1] ?? 'nobody';

function control(req, res, url, body) {
  const [, , name, action] = url.pathname.split('/');
  if (action === 'answers') {
    Object.assign(room(name).answers, body);
    return json(res, 200, {});
  }
  if (req.method === 'DELETE') rooms.delete(name);
  return json(res, 200, room(name).calls);
}

/** Lists the server gives page by page are cut the same way here, after its `from` filter. */
function onePage(data, query) {
  if (!Array.isArray(data?.items) || data.totalPages === undefined) return data;
  const [page, pageSize] = [Number(query.get('page') ?? 1), Number(query.get('pageSize') ?? 20)];
  const from = query.get('from');
  const all = from ? data.items.filter((i) => i.checkedInAt === undefined || Date.parse(i.checkedInAt) >= Date.parse(from)) : data.items;
  return { ...data, items: all.slice((page - 1) * pageSize, page * pageSize), page, pageSize, totalCount: all.length, totalPages: Math.ceil(all.length / pageSize) };
}

/** `Access-Control-*`: the sites call the API from another address, like in production. */
const cors = (req) => ({
  'Access-Control-Allow-Origin': req.headers.origin ?? '*',
  'Access-Control-Allow-Credentials': 'true',
  'Access-Control-Allow-Headers': req.headers['access-control-request-headers'] ?? '*',
  'Access-Control-Allow-Methods': 'GET,POST,PUT,PATCH,DELETE',
});

function answer(req, res, url, body) {
  const headers = cors(req);
  const { answers, calls } = room(roomOf(req, body));
  const path = url.pathname.replace('/api/v1', '');
  const key = `${req.method} ${path}`;
  const reply = answers[key];
  calls.push({ key, query: Object.fromEntries(url.searchParams), body, gym: req.headers['x-gym-id'], known: reply !== undefined });
  if (isRefused(req, path)) return json(res, 401, { data: null, errors: [{ code: 'UNAUTHORIZED', message: 'Sign in first.' }] }, headers);
  if (reply === undefined) return json(res, 404, { data: null, errors: [{ code: 'NOT_STUBBED', message: `No answer set for ${key}` }] }, headers);
  if (reply.errors) return json(res, reply.status, { data: null, errors: reply.errors }, headers);
  if (reply.status === 204) return res.writeHead(204, headers).end();
  return json(res, reply.status, { data: onePage(reply.data, url.searchParams), errors: null }, headers);
}

createServer(async (req, res) => {
  const url = new URL(req.url, 'http://localhost');
  if (url.pathname === '/health/live') return json(res, 200, {}, cors(req));
  if (url.pathname === '/health') return json(res, 200, { ok: true });
  const body = await readBody(req);
  if (url.pathname.startsWith('/__test/')) return control(req, res, url, body);
  if (req.method === 'OPTIONS') return res.writeHead(204, cors(req)).end();
  if (url.pathname.startsWith('/hubs/')) return json(res, 404, {}, cors(req)); // no live connection here
  return answer(req, res, url, body);
}).listen(Number(process.argv[2]));
