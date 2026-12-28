import { mkdirSync, appendFileSync, writeFileSync } from 'node:fs';
import { chromium } from '@playwright/test';
import { hide, secrets } from './api.mjs';
export const OUT = process.env.OUT ?? 'out'; mkdirSync(OUT, { recursive: true });
export const STAFF = 'http://localhost:4611', ADMIN = 'http://localhost:4612';
const started = Date.now();
export const say = (...a) => { const l = hide(a.map((x) => (typeof x === 'string' ? x : JSON.stringify(x))).join(' ')); appendFileSync(`${OUT}/results.txt`, l + '\n'); };
let n = 0, browser;
export const open = async () => { browser = await chromium.launch({ channel: 'chrome' }); return browser; };
export const close = () => browser.close();
/** One person at one computer. */
export async function seat(name, { width = 1366, height = 820, state, scheme = 'light', mobile = false } = {}) {
  const c = await browser.newContext({ viewport: { width, height }, timezoneId: 'Africa/Cairo', locale: 'en-US', colorScheme: scheme, storageState: state, isMobile: mobile, hasTouch: mobile, deviceScaleFactor: 1 });
  await c.grantPermissions(['clipboard-read', 'clipboard-write']).catch(() => {});
  c.setDefaultTimeout(9000); c.setDefaultNavigationTimeout(25000);
  const p = await c.newPage(); p.who = name; p.net = []; p.asked = [];
  p.on('dialog', async (d) => { p.asked.push(`${d.type()}: ${d.message()}`); await d.accept(p.reply ?? 'سبب').catch(() => {}); });
  p.on('response', async (r) => {
    const u = r.url(); if (!u.includes('/api/')) return;
    const m = r.request().method(), path = u.replace(/^https?:\/\/[^/]+\/api\/(v1\/)?/, '').slice(0, 140);
    if (m !== 'GET' && m !== 'OPTIONS' && r.status() < 300) { const d = await r.json().catch(() => null); const w = d?.data?.initialPassword; if (w) { secrets.add(w); p.lastPw = w; p.lastUser = d.data.userId; } }
    if (m === 'OPTIONS' || path.startsWith('auth/') && r.status() < 400) return;
    p.net.push(`${m} ${path} ${r.status()}`);
  });
  p.on('console', (m) => { if (m.type() === 'error' && !/Failed to load resource|net::ERR/.test(m.text())) p.net.push('console: ' + m.text().slice(0, 220)); });
  p.on('pageerror', (e) => p.net.push('PAGE ERROR: ' + String(e).slice(0, 220)));
  return p;
}
export const calm = async (p, ms = 350) => { await p.waitForLoadState('networkidle', { timeout: 5000 }).catch(() => {}); await p.waitForTimeout(ms); };
export const go = async (p, url) => { await p.goto(url).catch((e) => say('   goto', url, String(e).split('\n')[0])); await calm(p); };
const flushNet = (p, all) => { const l = p.net.filter((x) => all || !/^GET .* 2\d\d$|^GET .* 304$/.test(x)); p.net = []; return [...new Set(l)].map((x) => x + (l.filter((y) => y === x).length > 1 ? ` x${l.filter((y) => y === x).length}` : '')); };
const maskOn = (list) => {
  const undo = (window.__undo = []); const has = (t) => list.some((s) => t.includes(s));
  const w = document.createTreeWalker(document.body, NodeFilter.SHOW_TEXT);
  for (let x = w.nextNode(); x; x = w.nextNode()) if (has(x.data)) { const old = x.data; let t = old; for (const s of list) t = t.split(s).join('••••••••'); x.data = t; undo.push(() => { x.data = old; }); }
  for (const i of document.querySelectorAll('input')) if (i.type !== 'password' && has(i.value)) { const old = i.value, c = i.style.webkitTextSecurity; i.style.webkitTextSecurity = 'disc'; undo.push(() => { i.style.webkitTextSecurity = c; }); void old; }
};
/** A picture (secrets covered) and the words on the page. */
export async function shot(p, name, { full = false, words = true } = {}) {
  const id = `${String(++n).padStart(3, '0')}-${name}`;
  try {
    await p.waitForTimeout(120);
    await p.evaluate(maskOn, [...secrets]);
    await p.screenshot({ path: `${OUT}/${id}.jpg`, type: 'jpeg', quality: 58, fullPage: full, timeout: 15000 });
    await p.evaluate(() => { for (const f of window.__undo ?? []) f(); });
    const wide = await p.evaluate(() => document.documentElement.scrollWidth - document.documentElement.clientWidth).catch(() => 0);
    say(`[shot ${id}] ${p.who} ${p.url().replace('http://localhost:', '')}${wide > 1 ? ` !! page is ${wide}px wider than the window` : ''}`);
    if (words) { const t = await p.evaluate(() => { const o = [...document.querySelectorAll('.fixed.inset-0.z-50, [data-sonner-toast], [role=alert], [role=status]')].map((e) => e.innerText).filter(Boolean); return (o.length ? '<<over: ' + o.join(' || ') + '>>\n' : '') + (document.querySelector('main') ?? document.body).innerText; }); say(t.replace(/\n{2,}/g, '\n').split('\n').map((l) => '   | ' + l).join('\n').slice(0, 3500)); }
  } catch (e) { say(`[shot ${id}] failed ${String(e).split('\n')[0]}`); }
}
let fails = 0;
/** One thing a person does; the walk goes on when it cannot be done. */
export async function step(name, p, fn) {
  const t = Date.now(); say(`\n=== ${name}  (${Math.round((t - started) / 1000)}s)`); console.log('step', name);
  try { await fn(); } catch (e) { fails++; say('!! NOT DONE:', String(e).split('\n').slice(0, 6).join(' / ').slice(0, 700)); console.log('   not done'); if (p) await shot(p, 'x-' + name.replace(/[^\w]+/g, '-').slice(0, 40)); }
  if (p) { const l = flushNet(p); if (l.length) say('   net: ' + l.join('\n        ')); if (p.asked.length) { say('   browser box: ' + p.asked.join(' || ')); p.asked = []; } }
}
export const done = () => { say(`\nfinished, ${fails} steps not done, ${Math.round((Date.now() - started) / 1000)}s`); writeFileSync(`${OUT}/fails.txt`, String(fails)); };
export const dialog = (p, title) => p.locator('.fixed.inset-0.z-50').filter(title ? { has: p.getByRole('heading', { name: title }) } : {}).last();
const C = '*[self::input or self::select or self::textarea]';
export const field = (s, label) => s.locator('label').filter({ hasText: label }).first().locator(`xpath=(.//${C} | ./following-sibling::${C} | ./following-sibling::*//${C})[1]`);
export const btn = (s, name) => s.getByRole('button', { name, exact: typeof name === 'string' });
export const row = (s, text) => s.getByRole('row').filter({ hasText: text });
export const toasts = async (p) => { await p.waitForTimeout(700); const t = await p.locator('[data-sonner-toast]').allInnerTexts().catch(() => []); say('   toast:', t.length ? t.join(' || ').replace(/\n/g, ' ') : '(none)'); return t.join(' '); };
/** Counts the requests that match while `fn` runs. */
export async function sent(p, re, fn, wait = 2500) { const l = []; const h = (r) => { if (r.method() !== 'GET' && r.method() !== 'OPTIONS' && re.test(r.url())) l.push(`${r.method()} ${new URL(r.url()).pathname.replace('/api/v1/', '')}`); }; p.on('request', h); await fn(); await p.waitForTimeout(wait); p.off('request', h); say(`   sent ${l.length}: ${l.join(', ')}`); return l.length; }
/** A slow line for one kind of address. */
export const slow = async (p, glob, ms) => { await p.route(glob, async (r) => { await new Promise((x) => setTimeout(x, ms)); await r.continue().catch(() => {}); }); return () => p.unroute(glob); };
/** The server does it, the answer never arrives. */
export const lost = async (p, glob) => { await p.route(glob, async (r) => { if (r.request().method() === 'OPTIONS' || r.request().method() === 'GET') return r.continue(); await r.fetch().catch(() => {}); await r.abort('connectionreset').catch(() => {}); }); return () => p.unroute(glob); };
export const lang = async (p, code) => { await btn(p, code.toUpperCase()).click(); await calm(p, 500); };
