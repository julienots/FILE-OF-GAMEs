// Contrôle visuel automatique : 360x640, 390x844, 412x915 ; chaque onglet ; débordements
// horizontaux, cibles tactiles < 44 px, erreurs console. Captures dans docs/results/ecrans.
import { createRequire } from 'node:module';
import { mkdirSync } from 'node:fs';
const require = createRequire(import.meta.url);
const { chromium } = require('playwright');
const BASE = process.argv[2] ?? 'http://localhost:8787';
const OUT = 'docs/results/ecrans';
mkdirSync(OUT, { recursive: true });
const b = await chromium.launch();
const email = `ecrans-${Date.now()}@orbite.test`;
const report = [];
let first = true;
for (const [w, h] of [[360, 640], [390, 844], [412, 915]]) {
  const ctx = await b.newContext({ viewport: { width: w, height: h }, isMobile: true, hasTouch: true, deviceScaleFactor: 1, locale: 'fr-FR' });
  const p = await ctx.newPage();
  const errs = [];
  p.on('console', (m) => m.type() === 'error' && errs.push(m.text()));
  p.on('pageerror', (e) => errs.push(e.message));
  await p.goto(BASE);
  if (first) await p.getByRole('button', { name: 'Créer un compte' }).click();
  await p.getByLabel('E-mail').fill(email);
  await p.getByLabel(/Mot de passe/).fill('motdepasse-ecrans');
  await p.getByRole('button', { name: first ? 'Créer le compte' : 'Se connecter' }).click();
  first = false;
  await p.getByRole('button', { name: 'Ouvrir le terminal' }).click({ timeout: 30000 }).catch(() => {});
  await p.getByRole('navigation', { name: 'Navigation principale' }).waitFor({ timeout: 30000 });
  const screens = [['Marchés', null], ['Marchés', 'Screener'], ['Marchés', 'Monde'], ['Marchés', 'Actus'], ['Marchés', 'Couverture'], ['Graphiques', null], ['Alertes', null], ['Portefeuille', null], ['Portefeuille', 'Replay'], ['Journal', null], ['Journal', 'Backtest'], ['Journal', 'Assistant']];
  for (const [tab, sub] of screens) {
    await p.getByRole('navigation').getByRole('button', { name: tab }).click();
    if (sub) await p.getByRole('tab', { name: sub }).click();
    await p.waitForTimeout(1800);
    const r = await p.evaluate((vw) => {
      const over = [], small = [];
      for (const el of document.querySelectorAll('.app *')) {
        const rc = el.getBoundingClientRect();
        if (!rc.width || !rc.height) continue;
        if (el.closest('.tbl-wrap, .seg, .chart, .tbl, table')) continue; // zones défilantes prévues
        if (rc.right > vw + 1) over.push(`${el.tagName.toLowerCase()}.${String(el.className).split(' ')[0]} (${Math.round(rc.right)}px)`);
        if (el.matches('button, a, select, input:not([type=checkbox]), summary') && rc.height < 40 && getComputedStyle(el).visibility !== 'hidden') small.push(`${el.tagName.toLowerCase()} « ${(el.textContent || el.getAttribute('aria-label') || '').trim().slice(0, 20)} » ${Math.round(rc.height)}px`);
      }
      return { over: [...new Set(over)].slice(0, 5), small: [...new Set(small)].slice(0, 5), docW: document.documentElement.scrollWidth };
    }, w);
    const name = `${w}x${h}-${tab}${sub ? '-' + sub : ''}`.normalize('NFD').replace(/[^\w.-]/g, '');
    await p.screenshot({ path: `${OUT}/${name}.png` });
    report.push({ ecran: `${w}x${h} ${tab}${sub ? ' › ' + sub : ''}`, ...r });
  }
  report.push({ ecran: `${w}x${h} console`, erreurs: errs.slice(0, 5) });
  await ctx.close();
}
await b.close();
let bad = 0;
for (const r of report) {
  const issues = [...(r.over ?? []).map((x) => 'déborde: ' + x), ...(r.small ?? []).map((x) => 'petite cible: ' + x), ...(r.erreurs ?? []).map((x) => 'console: ' + x), ...(r.docW && r.docW > Number(r.ecran.split('x')[0]) ? [`page plus large que l’écran (${r.docW}px)`] : [])];
  if (issues.length) bad++;
  console.log(`${issues.length ? 'À CORRIGER' : 'OK        '} ${r.ecran}${issues.length ? '\n   ' + issues.join('\n   ') : ''}`);
}
process.exit(bad ? 1 : 0);
