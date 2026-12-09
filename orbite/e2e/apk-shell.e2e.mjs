// Vérifie le parcours de l'APK sans émulateur : l'interface embarquée (dist/) est servie sur une
// AUTRE origine, avec le marqueur Capacitor natif simulé, et doit demander l'adresse du serveur,
// s'y connecter en CORS et recevoir le flux temps réel.
// Usage : node e2e/apk-shell.e2e.mjs [URL serveur ORBITE] [dossier captures]
import { createRequire } from 'node:module';
import { createServer } from 'node:http';
import { readFile } from 'node:fs/promises';
import { extname, join } from 'node:path';
const require = createRequire(import.meta.url);
const { chromium } = require('playwright');

const API = process.argv[2] ?? 'http://127.0.0.1:8787';
const OUT = process.argv[3] ?? 'docs/results/e2e';
const TYPES = { '.html': 'text/html', '.js': 'text/javascript', '.css': 'text/css', '.png': 'image/png', '.webmanifest': 'application/manifest+json', '.json': 'application/json' };
const srv = createServer(async (req, res) => {
  const p = new URL(req.url, 'http://x').pathname;
  try {
    const f = await readFile(join('dist', p === '/' ? 'index.html' : p));
    res.writeHead(200, { 'Content-Type': TYPES[extname(p)] ?? 'text/html' }).end(f);
  } catch {
    res.writeHead(200, { 'Content-Type': 'text/html' }).end(await readFile('dist/index.html'));
  }
}).listen(4173);

let ok = 0, ko = 0;
const check = (n, c, i = '') => { c ? ok++ : ko++; console.log(`${c ? 'OK  ' : 'ÉCHEC'} ${n}${i ? ' — ' + i : ''}`); };
const b = await chromium.launch();
try {
  const ctx = await b.newContext({ viewport: { width: 412, height: 892 }, deviceScaleFactor: 2.625, isMobile: true, hasTouch: true, locale: 'fr-FR' });
  await ctx.addInitScript(() => { window.Capacitor = { isNativePlatform: () => true, getPlatform: () => 'android' }; });
  const p = await ctx.newPage();
  const errs = [];
  p.on('pageerror', (e) => errs.push(e.message));
  await p.goto('http://localhost:4173/');
  const field = p.getByLabel('Adresse du serveur ORBITE');
  await field.waitFor({ timeout: 15000 });
  check('Premier lancement : adresse du serveur demandée', true);
  await p.screenshot({ path: `${OUT}/apk1-serveur.png` });
  await field.fill(API);
  await p.getByRole('button', { name: 'Créer un compte' }).click();
  await p.getByLabel('E-mail').fill(`apk-${Date.now()}@orbite.test`);
  await p.getByLabel(/Mot de passe/).fill('motdepasse-apk-1');
  await p.getByRole('button', { name: 'Créer le compte' }).click();
  await p.getByRole('button', { name: 'Ouvrir le terminal' }).click({ timeout: 30000 });
  await p.getByRole('navigation', { name: 'Navigation principale' }).waitFor();
  await p.waitForFunction(() => document.querySelectorAll('.wl-items li').length >= 3, null, { timeout: 20000 });
  await p.waitForFunction(() => [...document.querySelectorAll('.wl-items .px')].some((e) => /\d/.test(e.textContent ?? '')), null, { timeout: 30000 });
  check('Connexion CORS au serveur distant + flux temps réel', true, (await p.locator('.stream-state').innerText()).replace(/\n/g, ' '));
  await p.screenshot({ path: `${OUT}/apk2-marches.png` });
  check('Aucune erreur JavaScript', errs.length === 0, errs.join(' | '));
} catch (e) {
  check('Parcours APK sans exception', false, e.message.split('\n')[0]);
} finally {
  await b.close();
  srv.close();
}
console.log(`\n${ok}/${ok + ko} vérifications réussies`);
process.exit(ko ? 1 : 0);
