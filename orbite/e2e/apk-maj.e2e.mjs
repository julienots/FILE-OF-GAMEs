// Reproduit la panne vue sur téléphone : une ancienne APK a enregistré un service worker qui garde
// l'ancienne interface en cache ; après mise à jour, cette interface réclame un module disparu
// (« Failed to fetch dynamically imported module »). La nouvelle APK livre un sw.js d'effacement :
// l'application doit se réparer seule et ouvrir le terminal en mode autonome.
// Usage : node e2e/apk-maj.e2e.mjs  (après npm run build)
import { createRequire } from 'node:module';
import { createServer } from 'node:http';
import { cpSync, readdirSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { extname, join } from 'node:path';
import { tmpdir } from 'node:os';
const require = createRequire(import.meta.url);
const { chromium } = require('playwright');

// « Ancienne » version : la PWA actuelle, dont l'interface réclame un module qui n'existe plus.
const OLD = join(tmpdir(), `orbite-old-${process.pid}`);
rmSync(OLD, { recursive: true, force: true });
cpSync('dist', OLD, { recursive: true });
const assets = readdirSync(join(OLD, 'assets'));
const runtime = assets.find((f) => /^runtime-.*\.js$/.test(f));
for (const f of assets.filter((f) => f.endsWith('.js'))) {
  const p = join(OLD, 'assets', f);
  writeFileSync(p, readFileSync(p, 'utf8').replaceAll(runtime, 'runtime-ANCIEN.js'));
}
let root = OLD;
let killSw = false;
const TYPES = { '.html': 'text/html', '.js': 'text/javascript', '.css': 'text/css', '.png': 'image/png', '.wasm': 'application/wasm', '.data': 'application/octet-stream', '.webmanifest': 'application/manifest+json' };
const srv = createServer((req, res) => {
  const p = new URL(req.url, 'http://x').pathname;
  if (p === '/sw.js' && killSw) return res.writeHead(200, { 'Content-Type': 'text/javascript', 'Cache-Control': 'no-cache' }).end(readFileSync('scripts/sw-kill.js'));
  try {
    const f = readFileSync(join(root, p === '/' ? 'index.html' : p));
    res.writeHead(200, { 'Content-Type': TYPES[extname(p)] ?? 'text/html', 'Cache-Control': 'no-cache' }).end(f);
  } catch {
    if (extname(p)) return res.writeHead(404).end();
    res.writeHead(200, { 'Content-Type': 'text/html' }).end(readFileSync(join(root, 'index.html')));
  }
}).listen(4174);

let ok = 0, ko = 0;
const check = (n, c, i = '') => { c ? ok++ : ko++; console.log(`${c ? 'OK  ' : 'ÉCHEC'} ${n}${i ? ' — ' + i : ''}`); };
const b = await chromium.launch({ args: ['--disable-web-security'], ...(process.env.https_proxy ? { proxy: { server: process.env.https_proxy, bypass: 'localhost,127.0.0.1' } } : {}) });
try {
  const ctx = await b.newContext({ viewport: { width: 412, height: 892 }, locale: 'fr-FR' });
  const p = await ctx.newPage();
  // 1. Ancienne version : service worker installé, interface précachée.
  await p.goto('http://localhost:4174/');
  await p.evaluate(async () => { await navigator.serviceWorker.register('/sw.js'); await navigator.serviceWorker.ready; });
  await p.reload();
  await p.waitForFunction(() => !!navigator.serviceWorker.controller, null, { timeout: 15000 });
  // 2. Mise à jour installée : nouveaux fichiers + sw.js d'effacement ; lancement dans l'APK.
  // La réparation intégrée à l'interface est neutralisée : l'ancienne APK ne l'avait pas, seul le
  // sw.js d'effacement est donc éprouvé ici.
  await ctx.addInitScript(() => { window.Capacitor = { isNativePlatform: () => true, getPlatform: () => 'android' }; sessionStorage.setItem('orbite.purged', '1'); });
  await p.reload();
  await p.waitForFunction(() => /runtime-ANCIEN/.test(document.body.innerText), null, { timeout: 30000 }).catch(() => {});
  const before = await p.evaluate(() => document.body.innerText);
  check('Panne du téléphone reproduite (module disparu)', /runtime-ANCIEN/.test(before), before.split('\n').find((l) => /ANCIEN/.test(l)) ?? before.slice(0, 120));
  root = 'dist';
  killSw = true;
  // Relancer l'application (comme un nouveau lancement) jusqu'à réparation.
  let opened = false;
  for (let i = 0; i < 4 && !opened; i++) {
    await p.goto('http://localhost:4174/').catch(() => {});
    opened = await p
      .waitForFunction(() => !!document.querySelector('nav[aria-label="Navigation principale"]') || [...document.querySelectorAll('button')].some((x) => x.textContent === 'Ouvrir le terminal'), null, { timeout: 20000 })
      .then(() => true, () => false);
    if (opened) check('Réparation automatique', true, `après ${i + 1} lancement(s)`);
  }
  if (!opened) check('Réparation automatique', false, (await p.evaluate(() => document.body.innerText)).slice(0, 200));
  const regs = await p.evaluate(async () => (await navigator.serviceWorker.getRegistrations()).length);
  const cacheKeys = await p.evaluate(async () => (await caches.keys()).length);
  check('Ancien cache supprimé (service worker et caches)', regs === 0 && cacheKeys === 0, `service workers ${regs}, caches ${cacheKeys}`);
} catch (e) {
  check('Scénario sans exception', false, e.message.split('\n')[0]);
} finally {
  await b.close();
  srv.close();
  rmSync(OLD, { recursive: true, force: true });
}
console.log(`\n${ok}/${ok + ko} vérifications réussies`);
process.exit(ko ? 1 : 0);
