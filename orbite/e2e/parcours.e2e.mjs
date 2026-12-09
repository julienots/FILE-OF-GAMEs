// Parcours de bout en bout dans Chromium (mobile type Galaxy A26 5G + bureau).
// Prérequis : serveur ORBITE démarré (npm start) avec ENABLE_DEV_TOOLS=true et le build web (npm run build).
// Usage : node e2e/parcours.e2e.mjs [URL] [dossier-captures]
import { createRequire } from 'node:module';
import { mkdirSync } from 'node:fs';
const require = createRequire(import.meta.url);
const { chromium } = require('playwright');

const BASE = process.argv[2] ?? 'http://localhost:8787';
const OUT = process.argv[3] ?? 'docs/results/e2e';
mkdirSync(OUT, { recursive: true });
const results = [];
const check = (name, ok, info = '') => {
  results.push({ name, ok, info });
  console.log(`${ok ? 'OK  ' : 'ÉCHEC'} ${name}${info ? ' — ' + info : ''}`);
};

const browser = await chromium.launch();
const email = `e2e-${Date.now()}@orbite.test`;
const pw = 'motdepasse-e2e-1';
const errors = [];

async function waitText(page, re, timeout = 20000) {
  await page.getByText(re).first().waitFor({ timeout });
}

try {
  // ---------- MOBILE : 1080x2340 à 2.625 → viewport CSS ~412x892 ----------
  const mctx = await browser.newContext({ viewport: { width: 412, height: 892 }, deviceScaleFactor: 2.625, isMobile: true, hasTouch: true, locale: 'fr-FR', timezoneId: 'Europe/Paris' });
  const m = await mctx.newPage();
  m.on('pageerror', (e) => errors.push(`mobile: ${e.message}`));
  await m.goto(BASE);
  // Pas de fichiers studio : passage direct à l'authentification.
  await m.getByRole('button', { name: 'Créer un compte' }).click();
  await m.getByLabel('E-mail').fill(email);
  await m.getByLabel(/Mot de passe/).fill(pw);
  await m.getByRole('button', { name: 'Créer le compte' }).click();
  await m.getByRole('button', { name: 'Ouvrir le terminal' }).waitFor({ timeout: 30000 });
  const btnBox = await m.getByRole('button', { name: 'Ouvrir le terminal' }).boundingBox();
  check('Écran de chargement : bouton ≥ 48 px', (btnBox?.height ?? 0) >= 48, `${btnBox?.height} px`);
  await m.screenshot({ path: `${OUT}/m0-chargement.png` });
  await m.getByRole('button', { name: 'Ouvrir le terminal' }).click();
  await m.getByRole('navigation', { name: 'Navigation principale' }).waitFor();
  const tabs = await m.getByRole('navigation', { name: 'Navigation principale' }).getByRole('button').allInnerTexts();
  check('5 onglets mobiles', tabs.join('|') === 'Marchés|Graphiques|Alertes|Portefeuille|Journal', tabs.join('|'));

  // Recherche d'un instrument → provenance + heure
  await m.getByRole('searchbox').first().fill('BTC');
  await m.locator('.results .result').first().waitFor();
  await m.screenshot({ path: `${OUT}/m1-recherche.png` });
  await m.locator('.results .result', { hasText: 'BTC-USD' }).first().click();
  await m.locator('.qh-more summary').waitFor();
  await m.waitForFunction(() => /\d/.test(document.querySelector('.qh-price')?.textContent ?? ''), null, { timeout: 30000 });
  await m.waitForFunction(() => /\d{2}:\d{2}:\d{2}/.test(document.querySelector('.qh-more summary')?.textContent ?? ''), null, { timeout: 30000 });
  const prov = await m.locator('.qh-more summary').innerText();
  check('Cotation réelle avec source et heure', /Coinbase/.test(prov) && /\d{2}:\d{2}:\d{2}/.test(prov), prov.replace(/\n/g, ' ').slice(0, 160));
  const badge = await m.locator('.quote-head [class*="st-"]').first().innerText();
  check('Statut de données affiché', /DIRECT|DIFFÉRÉ|SIMULATION/.test(badge), badge);
  await m.locator('.chart canvas, .chart-wrap canvas').first().waitFor({ timeout: 20000 });
  await m.waitForTimeout(1500);
  await m.screenshot({ path: `${OUT}/m2-graphique.png` });
  check('Graphique affiché', (await m.locator('canvas').count()) > 0);

  // Ticket simulé sur l'instrument SIM (exécution indépendante des marchés réels)
  await m.getByRole('button', { name: 'Marchés' }).click();
  await m.getByRole('searchbox').first().fill('SIM-ALPHA');
  await m.locator('.results .result', { hasText: 'SIM-ALPHA' }).first().click();
  await m.getByRole('button', { name: 'Ordre simulé' }).click();
  await m.locator('.ticket').waitFor();
  await m.locator('.ticket input[inputmode="decimal"]').first().fill('2');
  await m.waitForTimeout(800);
  await m.screenshot({ path: `${OUT}/m3-ticket.png` });
  const submit = m.locator('.ticket button.primary');
  await submit.click(); // première étape : confirmation
  await m.waitForTimeout(300);
  if (await m.locator('.ticket button.primary').count()) await m.locator('.ticket button.primary').click();
  await waitText(m, /Exécuté|Rejeté|En attente/);
  const ticketText = await m.locator('.ticket').innerText();
  check('Ordre simulé exécuté', /Exécuté/.test(ticketText), ticketText.split('\n').filter((l) => /Exécut|Rejet|attente/.test(l)).join(' / ').slice(0, 160));

  // Portefeuille + persistance après rechargement
  await m.getByRole('button', { name: 'Portefeuille' }).click();
  await waitText(m, /SIM-ALPHA/);
  await m.screenshot({ path: `${OUT}/m4-portefeuille.png` });
  await m.reload();
  await m.getByRole('navigation', { name: 'Navigation principale' }).waitFor({ timeout: 30000 });
  check('Rechargement : terminal rouvert directement', true);
  await m.getByRole('button', { name: 'Portefeuille' }).click();
  await waitText(m, /SIM-ALPHA/);
  check('Position persistée après rechargement', true);
  await m.getByRole('button', { name: 'Journal' }).click();
  await waitText(m, /SIM-ALPHA/);
  check('Journal alimenté par l’exécution', true);
  await m.screenshot({ path: `${OUT}/m5-journal.png` });

  // Alerte
  await m.getByRole('button', { name: 'Alertes' }).click();
  await m.waitForTimeout(500);
  await m.screenshot({ path: `${OUT}/m6-alertes.png` });

  // Panne forcée du flux → état visible
  const tok = await m.evaluate(() => localStorage.getItem('orbite.token'));
  await m.getByRole('button', { name: 'Graphiques' }).click();
  const r = await fetch(`${BASE}/api/dev/outage`, { method: 'POST', headers: { 'Content-Type': 'application/json', Authorization: `Bearer ${tok}` }, body: JSON.stringify({ provider: 'simulation', seconds: 20 }) });
  check('Panne simulée déclenchée (outil de dev)', r.ok, String(r.status));
  await m.waitForSelector('.fr-interrupted, .fr-stale', { timeout: 25000 }).then(() => check('État « flux interrompu / obsolète » affiché', true)).catch(() => check('État « flux interrompu / obsolète » affiché', false));
  await m.screenshot({ path: `${OUT}/m7-panne.png` });
  await m.waitForSelector('.quote-head .fr-interrupted', { state: 'detached', timeout: 40000 }).then(() => check('Retour à l’état frais après reprise', true)).catch(() => check('Retour à l’état frais après reprise', false));

  // Hors ligne → message explicite
  await mctx.setOffline(true);
  await m.waitForTimeout(1500);
  const st = await m.locator('.stream-state').innerText();
  check('Hors ligne signalé', /Hors ligne|injoignable|Reconnexion/.test(st), st);
  await m.screenshot({ path: `${OUT}/m8-hors-ligne.png` });
  await mctx.setOffline(false);
  await mctx.close();

  // ---------- BUREAU ----------
  const dctx = await browser.newContext({ viewport: { width: 1440, height: 900 }, locale: 'fr-FR', timezoneId: 'Europe/Paris' });
  const d = await dctx.newPage();
  d.on('pageerror', (e) => errors.push(`bureau: ${e.message}`));
  await d.goto(BASE);
  await d.getByLabel('E-mail').fill(email);
  await d.getByLabel(/Mot de passe/).fill(pw);
  await d.getByRole('button', { name: 'Se connecter' }).click();
  await d.getByRole('button', { name: 'Ouvrir le terminal' }).click({ timeout: 30000 });
  await d.locator('.desk-group').waitFor({ timeout: 30000 });
  check('Disposition bureau en panneaux redimensionnables', (await d.locator('[data-separator]').count()) >= 2);
  await d.waitForTimeout(2500);
  await d.screenshot({ path: `${OUT}/d1-bureau.png` });
  await d.getByRole('tab', { name: 'Portefeuille' }).first().click();
  await d.waitForTimeout(1000);
  const pfText = await d.locator('.pane').nth(2).innerText();
  check('Même compte sur bureau : position visible', /SIM-ALPHA/.test(pfText));
  await d.screenshot({ path: `${OUT}/d2-portefeuille.png` });
  await d.getByRole('tab', { name: 'Couverture' }).click();
  await d.waitForTimeout(800);
  await d.screenshot({ path: `${OUT}/d3-couverture.png` });
  await dctx.close();
} catch (e) {
  check('Parcours sans exception', false, e.message.split('\n')[0]);
} finally {
  await browser.close();
}
check('Aucune erreur JavaScript', errors.length === 0, errors.slice(0, 3).join(' | '));
const failed = results.filter((r) => !r.ok).length;
console.log(`\n${results.length - failed}/${results.length} vérifications réussies`);
process.exit(failed ? 1 : 0);
