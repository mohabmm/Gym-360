# Puts the switch into the flow tests and the two sites' build settings (scratch branch only).
import re
R='gym-360-web/'
p=R+'flows/support/site.ts'; s=open(p).read()
s=s.replace("  pageOnFailure: void;\n}","  pageOnFailure: void;\n  /** Number of the break that is on; 0 = none. */\n  mut: number;\n  mutOn: void;\n}")
s=s.replace("  base.extend<SiteFixtures>({","""  base.extend<SiteFixtures>({
    mut: [0, { option: true }],
    mutOn: [
      async ({ page, mut }, use, info) => {
        const hits = new Set<number>();
        if (process.env.MUT_RECORD) {
          await page.context().exposeFunction('__mutTell', (l: number[]) => l.forEach((i) => hits.add(i)));
          await page.context().addInitScript(() => {
            const g = globalThis as any; const seen = new Set<number>(); let wait: number[] = [];
            g.__mutHit = (i: number) => { if (seen.has(i)) return; seen.add(i); if (!wait.length) Promise.resolve().then(() => { const w = wait; wait = []; g.__mutTell?.(w); }); wait.push(i); };
          });
        } else if (mut) await page.context().addInitScript((m) => { (globalThis as any).__mut = m; }, mut);
        await use();
        if (process.env.MUT_RECORD) { await page.waitForTimeout(150).catch(() => {}); require('fs').appendFileSync(process.env.MUT_RECORD, JSON.stringify({ t: info.titlePath.slice(1).join(' ~ '), f: info.file, line: info.line, p: info.project.name, ms: info.duration, h: [...hits] }) + '\\n'); }
      },
      { auto: true },
    ],""",1)
open(p,'w').write(s)
for a in('admin','gym-staff'):
    p=R+f'apps/{a}/next.config.js'; s=open(p).read(); s=s.replace("const nextConfig = {","const nextConfig = {\n  typescript: { ignoreBuildErrors: true }, eslint: { ignoreDuringBuilds: true },",1); open(p,'w').write(s)
