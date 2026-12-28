// Proefserver voor B2p. Bootst alleen de vorm na van pakket E (manifest en onderdelen onder een map)
// en serveert de statische bundel op dezelfde oorsprong, zoals Pleya Web in de Go-binary.
import http from 'node:http';
import fs from 'node:fs';
import path from 'node:path';

const PORT = Number(process.env.PORT ?? 8870);
const BUILD = process.env.BUILD;                 // map met de statische bundel; leeg = alleen boekroutes
const BOEK = process.env.BOEK;                   // map uit maak_epub.py
const AUTH = process.env.AUTH ?? 'geen';         // geen | alles (elke boekroute eist een bearer)
const JS = process.env.JS ?? 'weiger';           // weiger | lever (script uit het boek als text/javascript)
const CORS = process.env.CORS ?? '';             // toegestane oorsprong voor de vreemde-oorsprongproef
const BELEID = process.env.BELEID ?? '1';        // 1 = kopregels van eis 6.4 punt 7 op elk onderdeel
const PRE = '/pleya/v1/ebooks/files/f1/publication/';
const TOKEN = 'proef-token-123';
const TYPES = { '.xhtml': 'application/xhtml+xml', '.css': 'text/css', '.png': 'image/png', '.json': 'application/json',
  '.html': 'text/html', '.js': 'text/javascript', '.svg': 'image/svg+xml', '.woff2': 'font/woff2', '.txt': 'text/plain' };
const log = [];

function stuur(req, res, status, headers, body) {
  log.push({ m: req.method, pad: req.url, status, auth: Boolean(req.headers.authorization), cookie: Boolean(req.headers.cookie),
    range: req.headers.range ?? null, origin: req.headers.origin ?? null, dest: req.headers['sec-fetch-dest'] ?? null,
    site: req.headers['sec-fetch-site'] ?? null, type: headers['content-type'] ?? null });
  res.writeHead(status, headers);
  res.end(req.method === 'HEAD' ? undefined : body);
}

http.createServer((req, res) => {
  const url = new URL(req.url, 'http://x');
  const cors = CORS && req.headers.origin === CORS
    ? { 'access-control-allow-origin': CORS, 'access-control-allow-headers': 'authorization, range', 'access-control-expose-headers': 'content-range, accept-ranges, content-length', vary: 'Origin' } : {};
  if (url.pathname === '/__log') { const uit = JSON.stringify(log); log.length = 0; res.writeHead(200, { 'content-type': 'application/json' }); return res.end(uit); }
  if (req.method === 'OPTIONS') return stuur(req, res, CORS ? 204 : 405, cors, '');
  if (url.pathname === '/pleya/v1/geheim') {
    const hoe = req.headers.authorization === `Bearer ${TOKEN}` ? 'met-token' : req.headers.cookie?.includes('proef_sessie') ? 'met-cookie' : 'zonder';
    return stuur(req, res, hoe === 'zonder' ? 401 : 200, { 'content-type': 'text/plain' }, `api-bereikt:${hoe}`);
  }
  if (url.pathname.startsWith(PRE)) {
    if (AUTH === 'alles' && req.headers.authorization !== `Bearer ${TOKEN}`) return stuur(req, res, 401, { ...cors, 'content-type': 'application/json' }, '{"error":"auth"}');
    const rel = decodeURIComponent(url.pathname.slice(PRE.length));
    let bestand;
    if (rel === 'manifest.json' || rel === 'positions.json') bestand = path.join(BOEK, rel);
    else {
      bestand = path.join(BOEK, 'uitgepakt', rel);
      if (!bestand.startsWith(path.join(BOEK, 'uitgepakt') + path.sep)) return stuur(req, res, 404, cors, '');
    }
    const ext = path.extname(bestand);
    if (!fs.existsSync(bestand) || !fs.statSync(bestand).isFile() || (ext === '.js' && JS === 'weiger')) return stuur(req, res, 404, cors, '');
    let type = rel === 'manifest.json' ? 'application/webpub+json' : rel === 'positions.json' ? 'application/vnd.readium.position-list+json' : TYPES[ext] ?? 'application/octet-stream';
    let data = fs.readFileSync(bestand);
    if (rel === 'manifest.json' && process.env.POS === 'geen') { const m = JSON.parse(data); m.links = m.links.filter((l) => l.rel === 'self'); data = Buffer.from(JSON.stringify(m)); }
    const kop = { ...cors, 'content-type': type, 'accept-ranges': 'bytes', 'cache-control': 'private, no-store', 'x-content-type-options': 'nosniff' };
    if (BELEID === '1') Object.assign(kop, { 'content-security-policy': "sandbox; default-src 'none'; style-src 'unsafe-inline'; img-src data:; form-action 'none'; frame-ancestors 'none'", 'cross-origin-resource-policy': CORS ? 'cross-origin' : 'same-origin' });
    const m = /^bytes=(\d*)-(\d*)$/.exec(req.headers.range ?? '');
    if (m && (m[1] || m[2])) {
      const a = m[1] ? Number(m[1]) : Math.max(0, data.length - Number(m[2]));
      const b = m[1] && m[2] ? Math.min(Number(m[2]), data.length - 1) : data.length - 1;
      return stuur(req, res, 206, { ...kop, 'content-range': `bytes ${a}-${b}/${data.length}`, 'content-length': String(b - a + 1) }, data.subarray(a, b + 1));
    }
    return stuur(req, res, 200, { ...kop, 'content-length': String(data.length) }, data);
  }
  if (!BUILD) return stuur(req, res, 404, {}, '');
  let f = path.join(BUILD, url.pathname);
  if (!f.startsWith(BUILD) || !fs.existsSync(f) || !fs.statSync(f).isFile()) f = path.join(BUILD, 'index.html');
  const kop = { 'content-type': TYPES[path.extname(f)] ?? 'application/octet-stream', 'x-frame-options': 'DENY' };
  if (f.endsWith('index.html')) kop['set-cookie'] = 'proef_sessie=1; HttpOnly; SameSite=Strict; Path=/';
  stuur(req, res, 200, kop, fs.readFileSync(f));
}).listen(PORT, '127.0.0.1', () => console.log(`proefserver ${PORT} auth=${AUTH} js=${JS} cors=${CORS || '-'} beleid=${BELEID}`));
