// Bouwt de mocks van de UI-herziening (december 2026): src/tvos/*.html op 1920x1080,
// src/ios/*.html op 402x874 (iPhone) of het formaat uit <!-- viewport:BxH -->.
// Pagina's zijn fragmenten met {{macro's}}; dit script zet er het document omheen,
// schrijft out/<platform>/<naam>.html en schiet ../<platform>/<naam>.png.
// Gebruik: node build.mjs [deel van een paginanaam ...]
// PLEYA_MOCKUP_PLAYWRIGHT wijst een Playwright-module aan als `playwright` niet oplosbaar is.
// Er staat geen artwork in git: posters en achtergronden zijn getekende plaatshouders.
import { readFileSync, writeFileSync, readdirSync, mkdirSync } from 'node:fs';
import { join, basename } from 'node:path';
import { createRequire } from 'node:module';

const require = createRequire(import.meta.url);
const pw = process.env.PLEYA_MOCKUP_PLAYWRIGHT
  ? await import(process.env.PLEYA_MOCKUP_PLAYWRIGHT)
  : require('playwright');
const chromium = pw.chromium ?? pw.default.chromium;

const ROOT = new URL('.', import.meta.url).pathname;

const S = (d, extra = '') => `<svg class="ic" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" ${extra}>${d}</svg>`;
const F = d => `<svg class="ic" viewBox="0 0 24 24" fill="currentColor">${d}</svg>`;
const ICONS = {
  search: S('<circle cx="11" cy="11" r="7"/><path d="m20 20-3.5-3.5"/>', 'stroke-width="2.3"'),
  back: S('<path d="m14 6-6 6 6 6"/>', 'stroke-width="2.4"'),
  chev: S('<path d="m9 6 6 6-6 6"/>'),
  chevd: S('<path d="m6 9 6 6 6-6"/>'),
  play: F('<path d="M8 5v14l11-7z"/>'),
  pause: F('<path d="M6 5h4v14H6zM14 5h4v14h-4z"/>'),
  next: F('<path d="M6 5v14l9-7zM17 5h2v14h-2z"/>'),
  prev: F('<path d="M18 5v14l-9-7zM5 5h2v14H5z"/>'),
  plus: S('<path d="M12 5v14M5 12h14"/>'),
  info: S('<circle cx="12" cy="12" r="9"/><path d="M12 11v6M12 7.5v.5"/>'),
  check: S('<path d="m5 12 5 5 9-10"/>', 'stroke-width="2.8"'),
  checkc: S('<circle cx="12" cy="12" r="9"/><path d="m8 12 3 3 5-6"/>'),
  close: S('<path d="m6 6 12 12M18 6 6 18"/>'),
  download: S('<path d="M12 4v11m0 0 4-4m-4 4-4-4M5 19h14"/>'),
  bell: S('<path d="M6 16V11a6 6 0 0 1 12 0v5l1.5 2h-15z"/><path d="M10 21h4"/>'),
  gear: S('<circle cx="12" cy="12" r="3"/><path d="M12 2v3M12 19v3M2 12h3M19 12h3M4.9 4.9 7 7M17 17l2.1 2.1M4.9 19.1 7 17M17 7l2.1-2.1"/>'),
  person: S('<circle cx="12" cy="8" r="4"/><path d="M4 21a8 8 0 0 1 16 0"/>'),
  people: S('<circle cx="9" cy="8" r="3.5"/><path d="M2.5 20a6.5 6.5 0 0 1 13 0M16 4.5a3.5 3.5 0 0 1 0 7M21.5 20a6.5 6.5 0 0 0-5-6.3"/>'),
  swap: S('<path d="M4 7h13l-3-3M20 17H7l3 3"/>'),
  star: S('<path d="m12 3 2.8 5.8 6.2.9-4.5 4.4 1.1 6.3L12 17.5l-5.6 2.9 1.1-6.3L3 9.7l6.2-.9z"/>'),
  starf: F('<path d="m12 3 2.8 5.8 6.2.9-4.5 4.4 1.1 6.3L12 17.5l-5.6 2.9 1.1-6.3L3 9.7l6.2-.9z"/>'),
  trash: S('<path d="M4 7h16M9 7V4h6v3M6 7l1 13h10l1-13M10 11v6M14 11v6"/>'),
  edit: S('<path d="M4 20h4l10-10-4-4L4 16zM13 7l4 4"/>'),
  tv: S('<rect x="3" y="5" width="18" height="12" rx="2"/><path d="M8 21h8"/>'),
  server: S('<rect x="3" y="4" width="18" height="7" rx="2"/><rect x="3" y="13" width="18" height="7" rx="2"/><path d="M7 7.5h.01M7 16.5h.01"/>'),
  folder: S('<path d="M3 7a2 2 0 0 1 2-2h4l2 2h8a2 2 0 0 1 2 2v9a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2z"/>'),
  activity: S('<path d="M3 12h4l3-8 4 16 3-8h4"/>'),
  logout: S('<path d="M10 4H5a1 1 0 0 0-1 1v14a1 1 0 0 0 1 1h5M15 8l4 4-4 4M19 12H9"/>'),
  more: F('<circle cx="5" cy="12" r="2"/><circle cx="12" cy="12" r="2"/><circle cx="19" cy="12" r="2"/>'),
  morev: F('<circle cx="12" cy="5" r="2"/><circle cx="12" cy="12" r="2"/><circle cx="12" cy="19" r="2"/>'),
  clock: S('<circle cx="12" cy="12" r="9"/><path d="M12 7v5l3 2"/>'),
  lock: S('<rect x="5" y="10" width="14" height="10" rx="2"/><path d="M8 10V7a4 4 0 0 1 8 0v3"/>'),
  restart: S('<path d="M4 12a8 8 0 1 0 2.5-5.8"/><path d="M4 4v5h5"/>'),
  rew: S('<path d="M12 4a8 8 0 1 1-7 4"/><path d="M5 3v5h5"/><text x="8.3" y="15.5" font-size="7" font-weight="700" fill="currentColor" stroke="none">10</text>', 'stroke-width="1.8"'),
  fwd: S('<path d="M12 4a8 8 0 1 0 7 4"/><path d="M19 3v5h-5"/><text x="8.3" y="15.5" font-size="7" font-weight="700" fill="currentColor" stroke="none">10</text>', 'stroke-width="1.8"'),
  captions: S('<rect x="3" y="5" width="18" height="14" rx="2"/><path d="M7 15h5M14 15h3M7 11h3M12 11h5"/>'),
  audio: S('<path d="M4 10v4h4l5 4V6L8 10zM16 9a4 4 0 0 1 0 6M19 6a8 8 0 0 1 0 12"/>'),
  list: S('<path d="M8 6h13M8 12h13M8 18h13M3 6h.01M3 12h.01M3 18h.01"/>'),
  wifi: S('<path d="M2 8.5a16 16 0 0 1 20 0M5.5 12a11 11 0 0 1 13 0M9 15.5a6 6 0 0 1 6 0M12 19h.01"/>'),
  cloudoff: S('<path d="M7 18h10a4 4 0 0 0 .8-7.9A6 6 0 0 0 6.6 9 4.5 4.5 0 0 0 7 18z"/><path d="m4 4 16 16"/>'),
  refresh: S('<path d="M20 12a8 8 0 1 1-2.3-5.7"/><path d="M20 4v5h-5"/>'),
  live: S('<circle cx="12" cy="12" r="2.5"/><path d="M7.5 7.5a6.4 6.4 0 0 0 0 9M16.5 7.5a6.4 6.4 0 0 1 0 9M4.5 4.5a10.6 10.6 0 0 0 0 15M19.5 4.5a10.6 10.6 0 0 1 0 15"/>'),
  rec: F('<circle cx="12" cy="12" r="6"/>'),
  bookmark: S('<path d="M6 3h12v18l-6-4-6 4z"/>'),
  bookmarkf: F('<path d="M6 3h12v18l-6-4-6 4z"/>'),
  film: S('<rect x="3" y="4" width="18" height="16" rx="2"/><path d="M7 4v16M17 4v16M3 9h4M3 15h4M17 9h4M17 15h4"/>'),
  show: S('<rect x="3" y="5" width="18" height="12" rx="2"/><path d="M8 21h8M12 17v4"/>'),
  home: S('<path d="m3 11 9-8 9 8v9a1 1 0 0 1-1 1h-5v-6H9v6H4a1 1 0 0 1-1-1z"/>'),
  homef: F('<path d="m3 11 9-8 9 8v9a1 1 0 0 1-1 1h-5v-6H9v6H4a1 1 0 0 1-1-1z"/>'),
  library: S('<path d="M5 4v16M10 4v16M15 5l4 15"/>', 'stroke-width="2.2"'),
  sort: S('<path d="M7 4v16m0 0-3-3m3 3 3-3M17 20V4m0 0-3 3m3-3 3 3"/>'),
  filter: S('<path d="M4 6h16M7 12h10M10 18h4"/>'),
  collection: S('<rect x="3" y="7" width="14" height="14" rx="2"/><path d="M7 3h14v14"/>'),
  playlist: S('<path d="M3 6h12M3 12h12M3 18h8M17 14v6M15 17h4"/>'),
  share: S('<path d="M12 15V3m0 0L8 7m4-4 4 4M5 12v7a1 1 0 0 0 1 1h12a1 1 0 0 0 1-1v-7"/>'),
  cast: S('<path d="M3 8V6a1 1 0 0 1 1-1h16a1 1 0 0 1 1 1v12a1 1 0 0 1-1 1h-7M3 12a7 7 0 0 1 7 7M3 16a3 3 0 0 1 3 3M3 19.5v.01"/>'),
  remote: S('<rect x="7" y="2" width="10" height="20" rx="4"/><circle cx="12" cy="8" r="2.5"/><path d="M12 14v.01M12 18v.01"/>'),
  together: S('<circle cx="8" cy="9" r="3"/><circle cx="16" cy="9" r="3"/><path d="M2 20a6 6 0 0 1 10-4.5A6 6 0 0 1 22 20"/>'),
  requests: S('<circle cx="12" cy="12" r="9"/><path d="M12 8v8M8 12h8"/>'),
  sparkle: S('<path d="M12 3l1.8 5.2L19 10l-5.2 1.8L12 17l-1.8-5.2L5 10l5.2-1.8zM19 16l.8 2.2L22 19l-2.2.8L19 22l-.8-2.2L16 19l2.2-.8z"/>'),
  qr: S('<rect x="3" y="3" width="7" height="7"/><rect x="14" y="3" width="7" height="7"/><rect x="3" y="14" width="7" height="7"/><path d="M14 14h3v3M21 14v3M14 21h3M21 21h-1"/>'),
  plex: F('<path d="M6 3h5l7 9-7 9H6l7-9z"/>'),
  jellyfin: F('<path d="M12 3c-2 0-7 9-7 12s3 4 7 4 7-1 7-4-5-12-7-12zm0 6c1 0 3.5 4.5 3.5 6S13 16 12 16s-3.5 0-3.5-1 2.5-6 3.5-6z"/>'),
  pleya: F('<path d="M6 3h8a5 5 0 0 1 0 10h-4v8H6zm4 3v4h4a2 2 0 0 0 0-4z"/>'),
  warn: S('<path d="M12 4 2.5 20h19zM12 10v5M12 17.5v.5"/>'),
  expand: S('<path d="M4 9V4h5M20 9V4h-5M4 15v5h5M20 15v5h-5"/>'),
  pip: S('<rect x="3" y="5" width="18" height="14" rx="2"/><rect x="12" y="11" width="7" height="6" rx="1" fill="currentColor"/>'),
  speed: S('<path d="M4 14a8 8 0 1 1 16 0"/><path d="m12 14 4-5"/>'),
  heart: S('<path d="M12 20s-7-4.4-7-10a4 4 0 0 1 7-2.5A4 4 0 0 1 19 10c0 5.6-7 10-7 10z"/>'),
  key: S('<circle cx="8" cy="15" r="4"/><path d="m11 12 9-9M16 7l3 3"/>'),
  globe: S('<circle cx="12" cy="12" r="9"/><path d="M3 12h18M12 3c3 3.5 3 14.5 0 18M12 3c-3 3.5-3 14.5 0 18"/>'),
  palette: S('<path d="M12 3a9 9 0 1 0 0 18c1.5 0 2-1 2-2s-.5-2 1-2h2a4 4 0 0 0 4-4c0-5-4-8-9-8z"/><path d="M7.5 12v.01M10 8v.01M15 8v.01"/>'),
};

// Plaatshouderposter: verloop op tint, een grote vorm en de titel in Archivo Black.
const hash = s => [...s].reduce((a, c) => (a * 31 + c.charCodeAt(0)) >>> 0, 7);
function art(title, hue, extra = '') {
  const v = hash(title) % 4;
  return `<div class="ph v${v}" style="--h:${hue}">${extra}<span class="pht">${title}</span></div>`;
}
// {{cards:klasse|Titel;tint;onderregel;vlaggen|...}}  vlaggen: prog=40 seen new focus src=Plex n=3 busy
function cards(cls, items) {
  return items.map(it => {
    const [t, h = '210', s = '', flags = ''] = it.split(';').map(x => x.trim());
    const f = Object.fromEntries(flags.split(/\s+/).filter(Boolean).map(x => { const [k, v = '1'] = x.split('='); return [k, v]; }));
    const over = [
      f.prog ? `<div class="prog"><i style="width:${f.prog}%"></i></div>` : '',
      f.seen ? `<div class="seen">${ICONS.check}</div>` : '',
      f.new ? `<div class="new"></div>` : '',
      f.n ? `<div class="cnt">${f.n}</div>` : '',
      f.src ? `<div class="src">${f.src}</div>` : '',
      f.busy ? `<div class="busy"><i></i></div>` : '',
    ].join('');
    const cap = f.nocap ? '' : `<div class="t">${f.cap ?? t}</div>${s ? `<div class="s">${s}</div>` : ''}`;
    return `<div class="card ${cls}${f.focus ? ' focus' : ''}"><div class="art">${art(t, h)}${over}</div>${cap}</div>`;
  }).join('\n');
}

// tvOS-topmenu in de volgorde van DEC-167: avatar, zoeken, bestemmingen, woordmerk.
const NAV = ['Home', 'Series', 'Films', 'Live TV', 'Mijn Pleya', 'Instellingen'];
function topnav(active, flags) {
  const focus = flags.find(x => x.startsWith('focus='))?.slice(6);
  return `<nav class="topnav${flags.includes('dim') ? ' dim' : ''}"><div class="chip${focus === 'avatar' ? ' focus' : ''}"><img src="@A/avatar.jpg" alt=""></div><div class="cluster">
${ICONS.search.replace('class="ic"', 'class="ic search"')}
${NAV.map(n => `<div class="item${n === active ? ' on' : ''}${focus === n ? ' focus' : ''}">${n}</div>`).join('')}
</div><div class="wordmark"><img src="@A/pleya_wordmark.png" alt="Pleya"></div></nav>`;
}
const STATUS = `<div class="status"><span>9:41</span><div class="island"></div><div class="r">${ICONS.wifi}<span class="batt"><i></i></span></div></div>`;
const TABS = [['Home', 'home'], ['Series', 'show'], ['Films', 'film'], ['Live TV', 'live'], ['Mijn Pleya', 'person']];
function tabbar(active) {
  return `<div class="tabbar">${TABS.map(([n, i]) => `<div class="tab${n === active ? ' on' : ''}">${n === 'Mijn Pleya' ? '<span class="av"><img src="@A/avatar.jpg" alt=""></span>' : ICONS[i]}<span>${n}</span></div>`).join('')}</div><div class="homebar"></div>`;
}

function render(src, assets) {
  return src
    .replace(/\{\{cards:([\w .-]*)\|([\s\S]*?)\}\}/g, (_, c, list) => cards(c.trim(), list.split('|').map(x => x.trim()).filter(Boolean)))
    .replace(/\{\{art:([^|}]+)\|(\d+)\}\}/g, (_, t, h) => art(t.trim(), h))
    .replace(/\{\{icon:(\w+)\}\}/g, (_, n) => { if (!ICONS[n]) throw new Error('onbekend icoon ' + n); return ICONS[n]; })
    .replace(/\{\{nav:([^}|]+)(?:\|([^}]*))?\}\}/g, (_, a, f) => topnav(a.trim(), (f ?? '').split(',').filter(Boolean)))
    .replace(/\{\{status\}\}/g, STATUS)
    .replace(/\{\{tabbar:([^}]+)\}\}/g, (_, a) => tabbar(a.trim()))
    .replace(/@A\//g, assets + '/');
}

const wanted = process.argv.slice(2);
const browser = await chromium.launch();
const SETS = [
  { dir: 'tvos', css: 'tv.css', vp: { width: 1920, height: 1080 }, dsf: 1 },
  { dir: 'ios', css: 'ios.css', vp: { width: 402, height: 874 }, dsf: 2 },
];
let n = 0;
for (const set of SETS) {
  const out = join(ROOT, 'out', set.dir);
  const dest = join(ROOT, '..', set.dir);
  mkdirSync(out, { recursive: true });
  mkdirSync(dest, { recursive: true });
  const ctx = await browser.newContext({ viewport: set.vp, deviceScaleFactor: set.dsf, colorScheme: 'dark' });
  const page = await ctx.newPage();
  page.on('console', m => { if (m.type() === 'error') console.log('  console:', m.text()); });
  const pages = readdirSync(join(ROOT, set.dir)).filter(f => f.endsWith('.html') && (wanted.length === 0 || wanted.some(w => f.includes(w)))).sort();
  for (const f of pages) {
    const name = basename(f, '.html');
    const src = readFileSync(join(ROOT, set.dir, f), 'utf8');
    const vp = src.match(/<!--\s*viewport:(\d+)x(\d+)\s*-->/);
    const size = vp ? { width: +vp[1], height: +vp[2] } : set.vp;
    const html = `<!doctype html><html lang="nl"><head><meta charset="utf-8"><title>${name}</title><link rel="stylesheet" href="../../${set.css}"></head><body style="width:${size.width}px;height:${size.height}px">${render(src, '../../../../tvos-unified/src/assets')}</body></html>`;
    writeFileSync(join(out, f), html);
    await page.setViewportSize(size);
    await page.goto('file://' + join(out, f), { waitUntil: 'networkidle' });
    await page.evaluate(() => document.fonts.ready);
    await page.waitForTimeout(120);
    // Meld tekst die buiten zijn vak valt: dat is in een mock altijd een fout.
    const clipped = await page.evaluate(() => [...document.querySelectorAll('[data-fit], .btn, .chip-btn, .pill, .act span, .tab span')]
      .filter(e => e.scrollWidth > e.clientWidth + 1).map(e => e.textContent.trim().slice(0, 40)));
    if (clipped.length) console.log('  afgekapt in', name, clipped);
    await page.screenshot({ path: join(dest, name + '.png') });
    console.log('shot', set.dir + '/' + name + '.png');
    n++;
  }
  await ctx.close();
}
await browser.close();
console.log(n, 'beelden');
