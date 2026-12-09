// Vérifie l'APK sans émulateur : l'interface embarquée (dist/) est servie sur une autre origine avec
// le marqueur Capacitor natif simulé. Sans serveur configuré, l'application doit démarrer en MODE
// AUTONOME (moteur ORBITE + PGlite dans l'appareil), recevoir de vrais cours en appelant directement
// les fournisseurs, exécuter un ordre simulé et le retrouver après redémarrage (IndexedDB).
// Puis, facultatif : bascule vers un serveur distant depuis les Réglages.
// Chromium est lancé sans politique CORS pour imiter CapacitorHttp (requêtes natives de l'APK).
// Usage : node e2e/apk-shell.e2e.mjs [URL serveur ORBITE | -] [dossier captures]
import { createRequire } from 'node:module';
import { createServer } from 'node:http';
import { readFile } from 'node:fs/promises';
import { extname, join } from 'node:path';
const require = createRequire(import.meta.url);
const { chromium } = require('playwright');

const API = process.argv[2] ?? 'http://127.0.0.1:8787';
const OUT = process.argv[3] ?? 'docs/results/e2e';
const TYPES = {
  '.html': 'text/html', '.js': 'text/javascript', '.css': 'text/css', '.png': 'image/png',
  '.webmanifest': 'application/manifest+json', '.json': 'application/json',
  '.wasm': 'application/wasm', '.data': 'application/octet-stream',
};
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
const waitText = (p, re, t = 30000) => p.waitForFunction((s) => new RegExp(s).test(document.body.innerText), re.source, { timeout: t });
const b = await chromium.launch({ args: ['--disable-web-security'], ...(process.env.https_proxy ? { proxy: { server: process.env.https_proxy, bypass: 'localhost,127.0.0.1' } } : {}) });
try {
  const ctx = await b.newContext({ viewport: { width: 412, height: 892 }, deviceScaleFactor: 2.625, isMobile: true, hasTouch: true, locale: 'fr-FR' });
  await ctx.addInitScript(() => { window.Capacitor = { isNativePlatform: () => true, getPlatform: () => 'android' }; });
  const p = await ctx.newPage();
  const errs = [];
  p.on('pageerror', (e) => errs.push(e.message));
  const t0 = Date.now();
  await p.goto('http://localhost:4173/');
  await p.getByRole('button', { name: 'Ouvrir le terminal' }).click({ timeout: 60000 });
  await p.getByRole('navigation', { name: 'Navigation principale' }).waitFor();
  check('Premier lancement sans serveur ni compte : terminal ouvert', true, `${((Date.now() - t0) / 1000).toFixed(1)} s (création de la base locale incluse)`);
  await p.waitForFunction(() => document.querySelectorAll('.wl-items li').length >= 3, null, { timeout: 30000 });
  await p.waitForFunction(() => [...document.querySelectorAll('.wl-items li')].some((li) => /BTC/.test(li.textContent ?? '') && /\d{2}[\s ,.]?\d{3}/.test(li.querySelector('.px')?.textContent ?? '')), null, { timeout: 45000 });
  check('Cours réels reçus directement du fournisseur (BTC-USD Coinbase)', true, (await p.locator('.stream-state').innerText()).replace(/\n/g, ' '));
  await p.screenshot({ path: `${OUT}/apk1-autonome.png` });

  // Ordre simulé exécuté par le moteur embarqué
  await p.getByRole('searchbox').first().fill('SIM-ALPHA');
  await p.locator('.results .result', { hasText: 'SIM-ALPHA' }).first().click();
  await p.getByRole('button', { name: 'Ordre simulé' }).click();
  await p.locator('.ticket input[inputmode="decimal"]').first().fill('3');
  await p.waitForTimeout(800);
  await p.locator('.ticket button.primary').click();
  await p.waitForTimeout(300);
  if (await p.locator('.ticket button.primary').count()) await p.locator('.ticket button.primary').click();
  await waitText(p, /Exécuté|Rejeté/);
  check('Ordre simulé exécuté hors ligne serveur', /Exécuté/.test(await p.locator('.ticket').innerText()));

  // Redémarrage : la base locale (IndexedDB) conserve position et journal
  await p.reload();
  await p.getByRole('navigation', { name: 'Navigation principale' }).waitFor({ timeout: 60000 });
  await p.getByRole('button', { name: 'Portefeuille' }).click();
  await waitText(p, /SIM-ALPHA/);
  check('Position persistée dans l’appareil après redémarrage', true);
  await p.screenshot({ path: `${OUT}/apk2-portefeuille.png` });

  // Statut honnête : jamais de « réel » pour la simulation
  await p.getByRole('button', { name: 'Marchés' }).click();
  const sim = p.locator('.wl-items li', { hasText: 'SIM-ALPHA' }).first();
  await sim.locator('[class*="st-"]', { hasText: 'SIMULATION' }).waitFor({ timeout: 20000 }).catch(() => {});
  const simLine = await sim.innerText();
  check('Instrument simulé étiqueté SIMULATION (jamais DIRECT)', /\bSIMULATION\b/.test(simLine) && !/DIRECT/.test(simLine), simLine.replace(/\n/g, ' ').slice(0, 100));

  // Bascule facultative vers un serveur distant
  if (API !== '-') {
    await p.getByRole('button', { name: 'Réglages', exact: true }).click();
    await waitText(p, /Mode autonome/);
    await p.screenshot({ path: `${OUT}/apk3-reglages.png` });
    await p.getByLabel(/Adresse d’un serveur ORBITE/).fill(API);
    await p.getByRole('button', { name: 'Utiliser ce serveur' }).click();
    await p.getByRole('button', { name: 'Créer un compte' }).click({ timeout: 30000 });
    await p.getByLabel('E-mail').fill(`apk-${Date.now()}@orbite.test`);
    await p.getByLabel(/Mot de passe/).fill('motdepasse-apk-1');
    await p.getByRole('button', { name: 'Créer le compte' }).click();
    // Écran de chargement : passé automatiquement après une première entrée.
    await Promise.race([
      p.getByRole('button', { name: 'Ouvrir le terminal' }).click({ timeout: 30000 }).catch(() => {}),
      p.getByRole('navigation', { name: 'Navigation principale' }).waitFor({ timeout: 30000 }),
    ]);
    await p.getByRole('navigation', { name: 'Navigation principale' }).waitFor({ timeout: 30000 });
    await p.waitForFunction(() => [...document.querySelectorAll('.wl-items .px')].some((e) => /\d/.test(e.textContent ?? '')), null, { timeout: 30000 });
    check('Bascule vers un serveur hébergé (compte + flux SSE)', !(await p.evaluate(() => document.body.innerText.includes('Mode autonome'))));
  }
  check('Aucune erreur JavaScript', errs.length === 0, errs.join(' | '));

  // Mise à jour par-dessus l'ancienne APK : service worker déjà installé + adresse de serveur
  // mémorisée sans choix de mode → l'application doit purger le cache et démarrer en autonome.
  const up = await b.newContext({ viewport: { width: 412, height: 892 }, locale: 'fr-FR' });
  const u = await up.newPage();
  await u.goto('http://localhost:4173/');
  await u.evaluate(async () => { await navigator.serviceWorker.register('/sw.js'); await navigator.serviceWorker.ready; localStorage.setItem('orbite.server', 'http://192.168.1.20:8787'); });
  const swBefore = await u.evaluate(async () => (await navigator.serviceWorker.getRegistrations()).length);
  await up.addInitScript(() => { window.Capacitor = { isNativePlatform: () => true, getPlatform: () => 'android' }; });
  await u.reload();
  await u.getByRole('navigation', { name: 'Navigation principale' }).waitFor({ timeout: 60000 }).catch(async () => {
    await u.getByRole('button', { name: 'Ouvrir le terminal' }).click({ timeout: 30000 });
  });
  await u.getByRole('navigation', { name: 'Navigation principale' }).waitFor({ timeout: 30000 });
  const swAfter = await u.evaluate(async () => (await navigator.serviceWorker.getRegistrations()).length);
  const askedServer = await u.evaluate(() => /Connexion|Adresse du serveur/.test(document.body.innerText) && !document.querySelector('nav'));
  check('Mise à jour depuis l’ancienne APK : cache purgé, mode autonome sans écran serveur', swBefore === 1 && swAfter === 0 && !askedServer, `service worker ${swBefore} → ${swAfter}`);
  await up.close();
} catch (e) {
  check('Parcours APK sans exception', false, e.message.split('\n')[0]);
  await b.contexts()[0]?.pages()[0]?.screenshot({ path: `${OUT}/apk-echec.png` }).catch(() => {});
} finally {
  await b.close();
  srv.close();
}
console.log(`\n${ok}/${ok + ko} vérifications réussies`);
process.exit(ko ? 1 : 0);
