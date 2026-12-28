// Talks to the server the way the phone apps do: what coaches and members do in this walk.
import { readFile } from 'node:fs/promises';
export const API = process.env.API ?? 'http://localhost:8200';
export const secrets = new Set([process.env.SEED_PW, process.env.QA_PW].filter(Boolean));
export const hide = (t) => { let s = String(t ?? ''); for (const x of secrets) s = s.split(x).join('•••').split(encodeURIComponent(x)).join('•••'); return s.replace(/(Password|كلمة المرور):\s*(?!•)\S+/g, '$1: •••').replace(/eyJ[\w-]+\.[\w-]+\.[\w-]+/g, '•jwt•'); };
export const cairo = (days = 0) => new Date(Date.now() + 2 * 3600e3 - days * 86400e3).toISOString().slice(0, 10);
export const cairoHour = () => new Date(Date.now() + 2 * 3600e3).getUTCHours();
const noteSecrets = (o) => { if (o && typeof o === 'object') for (const [k, v] of Object.entries(o)) { if (k === 'initialPassword' && v) secrets.add(v); else noteSecrets(v); } };
export async function call(method, path, body, token, gym) {
  const form = body instanceof FormData;
  const r = await fetch(`${API}/api/v1/${path}`, { method, headers: { ...(form ? {} : { 'Content-Type': 'application/json' }), ...(token ? { Authorization: `Bearer ${token}` } : {}), ...(gym ? { 'X-Gym-Id': gym } : {}) }, body: body === undefined ? undefined : form ? body : JSON.stringify(body) });
  const d = await r.json().catch(() => null); noteSecrets(d);
  return { s: r.status, d: d?.data ?? null, e: d?.errors?.[0]?.code ? `${d.errors[0].code}: ${d.errors[0].message}` : r.ok ? null : JSON.stringify(d)?.slice(0, 200) };
}
export async function person(email, password, gym) {
  const l = await call('POST', 'identity/login', { email, password });
  if (l.s !== 200) throw new Error(`sign-in ${email} ${l.s} ${hide(l.e)}`);
  const p = { email, password, id: l.d.user?.id, token: l.d.accessToken, user: l.d.user, gym };
  if (gym) { const g = await call('POST', 'identity/select-gym', { gymId: gym }, p.token); if (g.d?.accessToken) p.token = g.d.accessToken; }
  p.go = (m, path, b) => call(m, path, b, p.token, p.gym);
  p.ok = async (m, path, b) => { const r = await p.go(m, path, b); if (r.s >= 300) throw new Error(`${email.split('@')[0]} ${m} ${path} ${r.s} ${hide(r.e)}`); return r.d; };
  return p;
}
export const items = (x) => (Array.isArray(x) ? x : x?.items ?? []);
export async function photo(p, date, angle = 'Front') {
  const f = new FormData(); f.set('gymId', p.gym); f.set('angle', angle); f.set('date', date);
  f.set('file', new Blob([await readFile(new URL('./photo.jpg', import.meta.url))], { type: 'image/jpeg' }), 'p.jpg');
  const r = await p.go('POST', 'progress/photos/upload', f); if (r.s >= 300) throw new Error(`photo ${r.s} ${r.e}`);
  return r.d.id;
}
export const log = (coach, memberId, days, startTime) => coach.go('POST', 'scheduling/sessions/quick-log', { memberId, date: cairo(days), startTime, durationMinutes: 60 });
