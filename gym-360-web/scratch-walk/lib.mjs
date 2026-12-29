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
  p.on('dialog', async (d) => { p.asked.push(`${d.type()}: ${d.message()}`); await (p.no ? d.dismiss() : d.accept(p.reply ?? 'سبب')).catch(() => {}); });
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
  // A window that hands a password over: the value is covered also when nobody told us of it.
  for (const e of document.querySelectorAll('.select-all')) { const v = e.textContent ?? ''; if (!v.includes('@') && !/^#?\d{1,8}$/.test(v) && v !== '••••••••') { const old = v; e.textContent = '••••••••'; undo.push(() => { e.textContent = old; }); } }
  for (const i of document.querySelectorAll('input')) if (i.type !== 'password' && has(i.value)) { const c = i.style.webkitTextSecurity; i.style.webkitTextSecurity = 'disc'; undo.push(() => { i.style.webkitTextSecurity = c; }); }
};
/** What a person who reads only Arabic would trip over, text that is cut, and text too faint to read. */
const look = () => {
  const out = [], ar = document.documentElement.lang === 'ar', seen = (e) => { const r = e.getBoundingClientRect(), c = getComputedStyle(e); return r.width > 1 && r.height > 1 && c.visibility !== 'hidden' && c.display !== 'none' && +c.opacity > 0.05; };
  const names = /Gym[ -]?360|WhatsApp|\bRPE\b|\bHIIT\b|\bEN\b|\bAR\b|InBody|you@firstgym\.com|https?:\/\/\S+|\S+@\S+|\b(Pro|Starter|Business|iOS|Android)\b/g;
  const latin = (t) => { const c = (t ?? '').replace(names, ' '); return /[A-Za-z]{2,}/.test(c) ? c.trim().replace(/\s+/g, ' ').slice(0, 90) : null; };
  const eng = new Set(), rtl = new Set(), cut = new Set(), faint = new Map();
  const rgb = (s) => { const m = s.match(/[\d.]+/g)?.map(Number) ?? [0, 0, 0, 0]; return m.length < 4 ? [...m, 1] : m; };
  const over = (f, b) => [0, 1, 2].map((i) => f[i] * f[3] + b[i] * (1 - f[3]));
  const back = (e) => { const l = []; for (let x = e; x; x = x.parentElement) { const c = rgb(getComputedStyle(x).backgroundColor); if (c[3] > 0) { l.push(c); if (c[3] === 1) break; } } let b = [255, 255, 255]; if (document.documentElement.classList.contains('dark') && !l.some((c) => c[3] === 1)) b = [10, 10, 10]; for (const c of l.reverse()) b = over(c, b); return b; };
  const lum = (c) => { const [r, g, b] = c.map((v) => { v /= 255; return v <= 0.03928 ? v / 12.92 : ((v + 0.055) / 1.055) ** 2.4; }); return 0.2126 * r + 0.7152 * g + 0.0722 * b; };
  const top = document.querySelector('.fixed.inset-0.z-50');
  const w = document.createTreeWalker(document.body, NodeFilter.SHOW_TEXT);
  for (let x = w.nextNode(); x; x = w.nextNode()) {
    const t = x.data.trim(), e = x.parentElement; if (!t || !e || !seen(e) || ['SCRIPT', 'STYLE', 'NOSCRIPT'].includes(e.tagName)) continue;
    if (ar) { const l = latin(t); if (l) eng.add(l); if (/^\+?[\d ()-]{9,}$/.test(t) && getComputedStyle(e).direction === 'rtl') rtl.add(t); }
    else if (/[\u0621-\u064a]{2,}/.test(t) && e.closest('button, label, th, h1, h2, h3, nav, option')) rtl.add('arabic on the english page: ' + t.slice(0, 60));
    if (e.scrollWidth > e.clientWidth + 2 && e.clientWidth > 0 && getComputedStyle(e).overflowX !== 'visible' && getComputedStyle(e).display !== 'inline') cut.add(t.slice(0, 60));
    if (e.closest('button:disabled') || (top && !top.contains(e))) continue;
    const b = back(e), f = over(rgb(getComputedStyle(e).color), b), [h, l] = [lum(f), lum(b)].sort((p, q) => q - p), r = (h + 0.05) / (l + 0.05); if (r < 3) faint.set(t.slice(0, 40), r.toFixed(1));
  }
  if (ar) for (const e of document.querySelectorAll('[placeholder],[aria-label],[title],img[alt]')) if (seen(e)) for (const a of ['placeholder', 'aria-label', 'title', 'alt']) { const l = latin(e.getAttribute(a)); if (l) eng.add(`[${a}] ${l}`); }
  if (ar && latin(document.title)) eng.add('[tab] ' + document.title);
  if (eng.size) out.push('ENGLISH: ' + [...eng].slice(0, 30).join(' ¦ '));
  if (rtl.size) out.push('DIRECTION: ' + [...rtl].slice(0, 10).join(' ¦ '));
  if (cut.size) out.push('CUT: ' + [...cut].slice(0, 12).join(' ¦ '));
  if (faint.size) out.push('FAINT: ' + [...faint].slice(0, 12).map(([t, r]) => `${t} (${r})`).join(' ¦ '));
  const de = document.documentElement; if (de.scrollWidth > de.clientWidth + 1) out.push(`WIDER than the window by ${de.scrollWidth - de.clientWidth}px`);
  for (const e of document.querySelectorAll('.overflow-x-auto, .overflow-auto')) if (seen(e) && e.scrollWidth > e.clientWidth + 1) out.push(`a table slides sideways by ${e.scrollWidth - e.clientWidth}px of ${e.clientWidth}`);
  return out;
};
/** A picture (secrets covered), the words on the page, and what the checks above find. */
export async function shot(p, name, { full = false, words = true } = {}) {
  const id = `${String(++n).padStart(3, '0')}-${name}`;
  try {
    await p.waitForTimeout(150);
    await p.evaluate(maskOn, [...secrets]);
    await p.screenshot({ path: `${OUT}/${id}.jpg`, type: 'jpeg', quality: 58, fullPage: full, timeout: 15000 });
    const found = await p.evaluate(look).catch((e) => ['look failed ' + String(e).slice(0, 200)]);
    const t = words ? await p.evaluate(() => { const o = [...document.querySelectorAll('.fixed.inset-0.z-50, [data-sonner-toast], [role=alert], [role=status]')].map((e) => e.innerText).filter(Boolean); return (o.length ? '<<over: ' + o.join(' || ') + '>>\n' : '') + (document.querySelector('main') ?? document.body).innerText; }) : '';
    await p.evaluate(() => { for (const f of (window.__undo ?? []).reverse()) f(); });
    say(`[shot ${id}] ${p.who} ${p.url().replace('http://localhost:', '')}`); for (const f of found) say('   !! ' + f);
    if (words) say(t.replace(/\n{2,}/g, '\n').split('\n').map((l) => '   | ' + l).join('\n').slice(0, 3000));
  } catch (e) { say(`[shot ${id}] failed ${String(e).split('\n')[0]}`); }
}
let fails = 0;
/** One thing a person does; the walk goes on when it cannot be done. */
export async function step(name, p, fn) {
  const t = Date.now(); say(`\n=== ${name}  (${Math.round((t - started) / 1000)}s)`); console.log('step', name);
  try { await fn(); } catch (e) { fails++; say('!! NOT DONE:', String(e).split('\n').slice(0, 6).join(' / ').slice(0, 700)); console.log('   not done'); if (p) await shot(p, 'x-' + name.replace(/[^\w]+/g, '-').slice(0, 40)); }
  writeFileSync('/tmp/walk-secrets', [...secrets].join('\n'), { mode: 0o600 });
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

export const signIn = async (p, base, email, pw, { skip = true, code } = {}) => {
  await go(p, base + '/login'); await p.locator('input[type=email]').fill(email); await p.locator('input[autocomplete=current-password], input[type=password]').first().fill(pw); await p.locator('form button[type=submit]').click();
  await p.waitForURL((u) => !u.pathname.startsWith('/login'), { timeout: 20000 }); await calm(p, 800);
  if (skip && p.url().includes('new-password')) { await p.getByRole('button', { name: /^(Skip|تخطي)/ }).first().click(); await p.waitForURL((u) => !u.pathname.includes('new-password'), { timeout: 15000 }); await calm(p, 900); }
  if (code) await lang(p, code);
};
export const theme = async (p, dark) => { for (let i = 0; i < 4; i++) { const l = await p.evaluate(() => document.documentElement.classList.contains('dark')); if (l === dark) return; await p.getByRole('button', { name: /^(Theme|الشكل): / }).click(); await p.waitForTimeout(300); } };
export const copied = (p) => p.evaluate(() => navigator.clipboard.readText()).catch(() => '-');
export const box = async (p, fn) => { const k = p.asked.length; await fn(); await p.waitForTimeout(400); const l = p.asked.slice(k); say('   asked by the browser:', l.length ? l.join(' || ') : 'nothing'); return l; };
