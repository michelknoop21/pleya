// Draait een scenario: start de proefserver, opent /lezer in Chromium, bladert, leest en herstelt de plek.
const { chromium } = require('playwright');
const { spawn } = require('node:child_process');
const fs = require('node:fs');

const naam = process.argv[2];
const opt = JSON.parse(process.argv[3] ?? '{}');
const PORT = opt.port ?? 8870;
const wacht = (ms) => new Promise((r) => setTimeout(r, ms));

(async () => {
  const servers = [];
  const start = (env) => { const p = spawn(process.execPath, ['proefserver.mjs'], { env: { ...process.env, BOEK: __dirname + '/boek', ...env }, stdio: 'ignore' }); servers.push(p); };
  start({ PORT: String(PORT), BUILD: __dirname + '/app/' + (opt.build ?? 'build-a'), AUTH: opt.auth ?? 'geen', JS: opt.js ?? 'weiger', BELEID: opt.beleid ?? '1', POS: opt.pos ?? '' });
  if (opt.vreemd) start({ PORT: String(PORT + 1), AUTH: opt.auth ?? 'geen', JS: opt.js ?? 'weiger', CORS: opt.cors === false ? '' : `http://127.0.0.1:${PORT}`, BELEID: opt.beleid ?? '1' });
  await wacht(600);
  const uit = { naam, opt, console: [], stappen: [] };
  const browser = await chromium.launch();
  try {
    uit.chromium = browser.version();
    const page = await browser.newPage({ viewport: { width: 1000, height: 800 } });
    page.on('console', (m) => { if (m.type() === 'error' || m.type() === 'warning') uit.console.push(m.text().slice(0, 300)); });
    page.on('pageerror', (e) => uit.console.push('pageerror: ' + String(e).slice(0, 300)));
    const basis = `http://127.0.0.1:${PORT}`;
    const q = new URLSearchParams();
    if (opt.vreemd) q.set('bron', `http://127.0.0.1:${PORT + 1}`);
    if (opt.token === false) q.set('token', '0');
    if (opt.posities === 'geen') q.set('posities', 'geen');
    await page.goto(basis + '/');
    await page.evaluate(() => localStorage.setItem('proef.access_token', 'GEHEIM-TOKEN'));
    await page.goto(basis + '/lezer?' + q);
    await page.waitForFunction(() => window.__b2p && window.__b2p.status() !== 'laden', null, { timeout: 15000 }).catch(() => {});
    await wacht(1500);
    uit.status = await page.evaluate(() => window.__b2p?.status());
    const nu = () => page.evaluate(() => window.__b2p.nu());
    const zicht = async () => {
      const r = [];
      for (const f of page.frames()) if (f !== page.mainFrame()) r.push({ url: f.url().slice(0, 30), tekst: await f.evaluate(() => document.body ? document.body.innerText.length : -1).catch((e) => 'x:' + String(e).slice(0, 80)), css: await f.evaluate(() => getComputedStyle(document.querySelector('h1')).color).catch(() => null), img: await f.evaluate(() => { const i = document.querySelector('img'); return i ? i.naturalWidth : null; }).catch(() => null) });
      return r;
    };
    if (uit.status === 'geladen') {
      uit.aantalPosities = await page.evaluate(() => window.__b2p.aantalPosities());
      uit.start = await nu();
      uit.frames = await zicht();
      await page.screenshot({ path: `${__dirname}/uit/${naam}-1.png` });
      let eerste;
      for (let i = 0; i < 300; i++) {
        const ok = await page.evaluate(() => window.__b2p.vooruit());
        await wacht(120);
        const l = await nu();
        if (i < 3) uit.stappen.push({ ok, l });
        if (i === 2) eerste = l;
        if (l && l.href.endsWith('h2.xhtml') && l.locations.progression > 0.3) { uit.inH2 = { naStappen: i + 1, l }; break; }
      }
      await wacht(800);
      await page.screenshot({ path: `${__dirname}/uit/${naam}-2.png` });
      uit.boekscript = await page.evaluate(() => { const d = document.documentElement; const r = {}; for (const a of d.attributes) if (a.name.startsWith('data-boekscript-')) r[a.name.slice(16)] = a.value; return r; });
      // Terugzetten binnen dezelfde sessie.
      if (eerste) { uit.gaTerug = { doel: eerste, ok: await page.evaluate((l) => window.__b2p.ga(l), eerste) }; await wacht(600); uit.gaTerug.nu = await nu(); }
      // Terugzetten na herladen, met alleen de velden uit het venstervoorstel (href, type, progression, totalProgression).
      if (uit.inH2) {
        const b = uit.inH2.l; const kaal = { href: b.href, type: b.type, locations: { progression: b.locations.progression, totalProgression: b.locations.totalProgression } };
        q.set('begin', JSON.stringify(kaal));
        await page.goto(basis + '/lezer?' + q);
        await page.waitForFunction(() => window.__b2p && window.__b2p.status() !== 'laden', null, { timeout: 15000 }).catch(() => {});
        await wacht(1500);
        uit.naHerladen = { gestuurd: kaal, status: await page.evaluate(() => window.__b2p.status()), nu: await nu().catch(() => null) };
        await page.screenshot({ path: `${__dirname}/uit/${naam}-3.png` });
      }
    } else {
      await page.screenshot({ path: `${__dirname}/uit/${naam}-fout.png` });
    }
    uit.log = await (await fetch(basis + '/__log')).json();
    if (opt.vreemd) uit.logVreemd = await (await fetch(`http://127.0.0.1:${PORT + 1}/__log`)).json();
  } finally {
    await browser.close();
    servers.forEach((p) => p.kill());
  }
  fs.writeFileSync(`${__dirname}/uit/${naam}.json`, JSON.stringify(uit, null, 1));
  const kort = { ...uit, log: undefined, logVreemd: undefined };
  console.log(JSON.stringify(kort, null, 1).slice(0, 6000));
})();
