// The same small gym for every walk: made through the server, as the apps do.
import { call, person, items, photo, log, cairo, secrets } from './api.mjs';
import { say } from './lib.mjs';
export const T = String(Date.now()).slice(-7), SEED = process.env.SEED_PW, PW = process.env.QA_PW;
export const E = (n) => `${n}${T}@qa.test`, wait = (ms) => new Promise((r) => setTimeout(r, ms)), GYM = 'جيم النيل';
export const ON = ['nutrition', 'pt.plan_four_weeks', 'pt.package_scan', 'pt.strength_wins', 'pt.goal_roadmap', 'pt.success_stories', 'pt.voice_session_log', 'progress.photos'];
export async function world() {
  const X = await person('admin@demo.local', SEED), P = {}, pw = {}, W = { X, P, pw };
  await X.ok('POST', 'admin/owners', { email: E('owner'), password: PW, firstName: 'عمر', lastName: 'الشريف', phone: '+20101' + T, companyName: GYM, billingEmail: E('owner'), planTier: 'Pro', dashboardMode: 'Both' });
  for (const [n, r] of [['support', 'support'], ['hala', 'super_admin']]) await X.ok('POST', 'admin/users', { email: E(n), password: PW, firstName: n === 'hala' ? 'هالة' : 'سيف', lastName: 'المنصة', adminRole: r });
  let g; for (let i = 0; i < 60 && !g; i++) { await wait(1000); g = items((await X.go('GET', 'gyms?page=1&pageSize=100')).d).find((x) => x.name === GYM)?.id; } W.g = g;
  for (const k of ON) await X.ok('PUT', `admin/feature-flags/gyms/${g}/overrides/${k}`, { enabled: true, reason: 'qa' });
  const f = (await X.go('GET', `admin/feature-flags/gyms/${g}`)).d; say('switches on:', f.flags.filter((r) => r.enabled).map((r) => r.feature.key).join(' '));
  const O = (W.O = await person(E('owner'), PW, g));
  for (const [n, a, b, role, ph] of [['rana', 'رنا', 'علي', 'Receptionist', '111'], ['hany', 'هاني', 'فؤاد', 'Manager', '112'], ['soha', 'سها', 'كمال', 'Receptionist', '114']]) pw[n] = (await O.ok('POST', `gyms/${g}/staff/create`, { email: E(n), firstName: a, lastName: b, phone: '+20' + ph + T, staffSubRole: role })).initialPassword;
  for (const [n, a, b, ph] of [['karim', 'كريم', 'سالم', '120'], ['dina', 'دينا', 'منصور', '121'], ['wael', 'وائل', 'حسين', '122']]) { const c = await O.ok('POST', 'identity/users/staff-create-trainer', { firstName: a, lastName: b, phone: '+20' + ph + T, email: E(n) }); await O.go('POST', `gyms/${g}/trainers`, { trainerId: c.userId, bio: null, specializations: n === 'karim' ? ['قوة', 'كمال أجسام'] : [] }); P[n] = await person(E(n), c.initialPassword, g); pw[n] = c.initialPassword; }
  const mem = [['mona', 'منى', 'السيد', 'Womens'], ['sara', 'سارة', 'محمود', 'Womens'], ['ahmed', 'أحمد', 'عبد العزيز', 'Mens'], ['khaled', 'خالد', 'منصور', 'Mens'], ['abdo', 'عبد الرحمن', 'محمد الشناوي', 'Mens'], ['laila', 'ليلى', 'حسن', 'Womens'], ['noor', 'نور', 'فهمي', 'Mens'], ['hoda', 'هدى', 'عبد الفتاح أبو المجد السيد المنشاوي', 'Womens'], ['yasser', 'ياسر', 'جلال', 'Mens'], ['heba', 'هبة', 'مصطفى', 'Womens']];
  let i = 0; for (const [k, a, b, section] of mem) { const m = await O.ok('POST', 'identity/users/staff-create', { firstName: a, lastName: b, phone: `+2010${i++}0${T}`.slice(0, 13), email: E(k), section, nationalId: null }); pw[k] = m.initialPassword; P[k] = await person(E(k), m.initialPassword, g); }
  W.tpl = []; for (const [n, c, p] of [['باقة ٨ حصص', 8, 400], ['باقة ١٠ حصص', 10, 380], ['باقة ٢٤ حصة', 24, 350]]) { const d = await O.ok('POST', 'billing/package-templates', { gymId: g, name: n, sessionCount: c, pricePerSession: p, validityDays: null }); W.tpl.push(typeof d === 'string' ? d : d.id); }
  const sell = (k, c, n, b) => O.ok('POST', 'billing/packages/quick-assign', { gymId: g, trainerId: P[c].id, memberId: P[k].id, sessionCount: n, ...b }); W.sell = sell;
  const l = async (c, k, d, h) => { const r = await log(P[c], P[k].id, d, h); if (r.s >= 300) say('   session', c, k, d, r.s, r.e); return r.d?.sessionId; }; W.log = l;
  await sell('mona', 'karim', 2, { isTrial: true }); await l('karim', 'mona', 3, '18:00:00'); await l('karim', 'mona', 1, '18:00:00');
  await sell('laila', 'dina', 1, { isTrial: true }); await l('dina', 'laila', 20, '18:00:00');
  await sell('sara', 'dina', 12, { totalPrice: 4500.5, paymentMethod: 'Cash' }); W.s1 = await l('dina', 'sara', 3, '10:00:00'); W.s2 = await l('dina', 'sara', 2, '10:00:00'); await l('dina', 'sara', 1, '19:30:00');
  await sell('ahmed', 'karim', 8, { totalPrice: 3200, paymentMethod: 'Cash', paidAmount: 1000 }); await l('karim', 'ahmed', 1, '12:00:00');
  await sell('khaled', 'karim', 4, { totalPrice: 1600, paymentMethod: 'Card' }); for (const d of [6, 5, 4, 2]) await l('karim', 'khaled', d, '09:00:00');
  await sell('abdo', 'karim', 8, { totalPrice: 3200, paymentMethod: 'Cash' }); await l('karim', 'abdo', 3, '08:00:00'); await l('karim', 'abdo', 2, '08:00:00');
  await sell('noor', 'dina', 12, { totalPrice: 4500, paymentMethod: 'BankTransfer' });
  await sell('hoda', 'dina', 24, { totalPrice: 8400, notPaidYet: true }); for (const d of [5, 3]) await l('dina', 'hoda', d, '17:00:00');
  await sell('yasser', 'wael', 8, { totalPrice: 3200, paymentMethod: 'Cash' }); await l('wael', 'yasser', 4, '16:00:00');
  say('disputes', (await P.sara.go('POST', `scheduling/sessions/${W.s1}/member-dispute`, { reason: 'كنت مسافرة اليوم ده وما جيتش الجيم خالص' })).s, (await P.sara.go('POST', `scheduling/sessions/${W.s2}/member-dispute`, { reason: '' })).s);
  for (const [k, hidden] of [['sara', false], ['noor', true], ['abdo', false]]) { const a = await photo(P[k], cairo(45)), b = await photo(P[k], cairo(0)); const r = await P[k].go('POST', 'progress/stories', { beforePhotoId: a, afterPhotoId: b, anonymous: hidden, consentText: 'موافق' }); say('story', k, r.s, r.e ?? ''); }
  W.wants = async (k, t) => { const pk = items((await P[k].go('GET', 'billing/me/packages')).d)[0]; return (await P[k].go('POST', 'billing/package-interest', { sourcePackageId: pk.id, templateId: W.tpl[t] })).s; };
  say('interest laila', await W.wants('laila', 0));
  W.packs = async (k) => items((await O.go('GET', `billing/packages?memberId=${P[k].id}`)).d);
  await wait(3000); return W;
}
