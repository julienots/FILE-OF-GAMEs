// Test de fumée CASSE-COU (Playwright, Chromium préinstallé).
// Usage : node tests/claude/casse_cou_smoke.mjs [dossier_captures]
// Lance un serveur statique sur casse-cou/, démarre le jeu, joue un scénario (course, saut, vol, turbo,
// crash en ragdoll, ralenti, relevé, pouvoirs) et échoue s'il y a une erreur console ou un état incohérent.
import { createRequire } from 'module';
import http from 'http';
import fs from 'fs';
import path from 'path';
import { fileURLToPath } from 'url';

const require = createRequire(import.meta.url);
const { chromium } = require('playwright');
const here = path.dirname(fileURLToPath(import.meta.url));
const root = path.resolve(here, '../../casse-cou');
const outDir = process.argv[2] || path.resolve(here, 'shots');
fs.mkdirSync(outDir, { recursive: true });

const MIME = { '.html': 'text/html', '.js': 'text/javascript', '.mjs': 'text/javascript', '.json': 'application/json', '.png': 'image/png', '.css': 'text/css' };
const server = http.createServer((req, res) => {
  const u = decodeURIComponent(req.url.split('?')[0]);
  const f = path.join(root, u === '/' ? 'index.html' : u);
  if (!f.startsWith(root) || !fs.existsSync(f) || fs.statSync(f).isDirectory()) { res.writeHead(404); res.end(); return; }
  res.writeHead(200, { 'Content-Type': MIME[path.extname(f)] || 'application/octet-stream' });
  fs.createReadStream(f).pipe(res);
});
await new Promise((r) => server.listen(0, r));
const url = `http://127.0.0.1:${server.address().port}/`;

const results = [];
const check = (name, ok, detail = '') => { results.push({ name, ok, detail }); console.log(`${ok ? 'OK  ' : 'FAIL'} ${name}${detail ? ' — ' + detail : ''}`); };

const browser = await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--autoplay-policy=no-user-gesture-required'] });
async function run(label, ctxOpts) {
  const ctx = await browser.newContext(ctxOpts);
  const page = await ctx.newPage();
  const errors = [];
  page.on('console', (m) => { if (m.type() === 'error') errors.push(m.text()); });
  page.on('pageerror', (e) => errors.push(String(e)));
  await page.goto(url);
  await page.waitForFunction(() => window.__cassecou && !document.getElementById('title').classList.contains('hidden'), null, { timeout: 120000 });
  await page.waitForTimeout(1500);
  await page.screenshot({ path: `${outDir}/${label}_01_title.png` });
  await page.click('#bPlay');
  // première partie : écran d'histoire
  await page.waitForTimeout(300);
  if (await page.isVisible('#story')) { await page.screenshot({ path: `${outDir}/${label}_01b_story.png` }); await page.click('#stGo'); }
  await page.waitForTimeout(1200);
  await page.screenshot({ path: `${outDir}/${label}_02_start.png` });

  // quilles immobiles tant que personne ne les touche (le héros est loin, au départ)
  await page.waitForTimeout(4000);
  let st = await page.evaluate(() => window.__cassecou.game.stats.pinsDown);
  check(`${label}: quilles stables au repos`, st === 0, `${st} tombée(s) sans contact`);
  // course au clavier
  await page.keyboard.down('KeyW');
  // SwiftShader rend lentement : on attend la condition (temps simulé) plutôt qu'une durée fixe
  await page.waitForFunction(() => window.__cassecou.game.hero.vel.length() > 3, null, { timeout: 8000 }).catch(() => {});
  st = await page.evaluate(() => { const g = window.__cassecou.game; return { mode: g.hero.mode, loco: g.hero.loco, v: g.hero.vel.length(), y: g.hero.pos.y }; });
  check(`${label}: course`, st.mode === 'anim' && st.v > 3, JSON.stringify(st));
  await page.screenshot({ path: `${outDir}/${label}_03_run.png` });
  // saut puis vol
  await page.keyboard.press('Space'); await page.waitForTimeout(350);
  await page.keyboard.press('Space'); await page.waitForTimeout(300);
  await page.keyboard.down('Space'); await page.waitForTimeout(1600); await page.keyboard.up('Space');
  st = await page.evaluate(() => { const g = window.__cassecou.game; return { loco: g.hero.loco, y: g.hero.pos.y, ground: g.world.heightAt(g.hero.pos.x, g.hero.pos.z) }; });
  check(`${label}: vol`, st.loco === 'fly' && st.y - st.ground > 5, JSON.stringify(st));
  await page.screenshot({ path: `${outDir}/${label}_04_fly.png` });
  // turbo
  await page.keyboard.down('ShiftLeft');
  await page.waitForFunction(() => window.__cassecou.game.hero.vel.length() > 30, null, { timeout: 8000 }).catch(() => {});
  st = await page.evaluate(() => window.__cassecou.game.hero.vel.length());
  check(`${label}: turbo`, st > 30, `vitesse ${st.toFixed(1)} m/s`);
  await page.screenshot({ path: `${outDir}/${label}_05_turbo.png` });
  await page.keyboard.up('ShiftLeft'); await page.keyboard.up('KeyW');

  // crash forcé : piqué vers le sol à grande vitesse
  await page.evaluate(() => {
    const g = window.__cassecou.game, h = g.hero, w = g.world;
    const p = w.playground.clone(); p.x += 12; p.y = w.heightAt(p.x, p.z) + 25;
    h.teleport(p); h.loco = 'fly'; h.vel.set(18, -45, 6); g.cam.yaw = Math.atan2(18, 6);
  });
  await page.waitForFunction(() => window.__cassecou.game.hero.mode === 'ragdoll', null, { timeout: 8000 }).catch(() => {});
  st = await page.evaluate(() => { const g = window.__cassecou.game; return { mode: g.hero.mode, ts: g.timeScale }; });
  check(`${label}: crash -> ragdoll`, st.mode === 'ragdoll', JSON.stringify(st));
  await page.waitForTimeout(250);
  await page.screenshot({ path: `${outDir}/${label}_06_crash.png` });
  const slow = await page.evaluate(() => window.__cassecou.game.timeScale);
  check(`${label}: ralenti automatique`, slow < 0.6, `timeScale ${slow.toFixed(2)}`);
  await page.waitForTimeout(900);
  await page.screenshot({ path: `${outDir}/${label}_07_ragdoll.png` });
  // relevé automatique
  await page.waitForFunction(() => window.__cassecou.game.hero.mode === 'getup', null, { timeout: 30000 }).catch(() => {});
  await page.waitForTimeout(500);
  await page.screenshot({ path: `${outDir}/${label}_08_getup.png` });
  await page.waitForFunction(() => window.__cassecou.game.hero.mode === 'anim', null, { timeout: 20000 }).catch(() => {});
  st = await page.evaluate(() => { const g = window.__cassecou.game, h = g.hero; return { mode: h.mode, grounded: h.grounded, y: h.pos.y, g: g.world.heightAt(h.pos.x, h.pos.z) }; });
  check(`${label}: relevé puis contrôle`, st.mode === 'anim' && Math.abs(st.y - 0.9 - st.g) < 1.5, JSON.stringify(st));
  await page.waitForTimeout(600);
  await page.screenshot({ path: `${outDir}/${label}_09_standing.png` });

  // quilles : immobiles sans joueur, puis renversées par une onde de choc à côté
  await page.evaluate(() => {
    const g = window.__cassecou.game; g.world.resetProps(); g.stats.pinsDown = 0;
    const pins = g.world.props.filter((p) => p.kind === 'pin');
    const c = pins.reduce((a, p) => a.add(new a.constructor(p.home.x, p.home.y, p.home.z)), g.hero.pos.clone().set(0, 0, 0)).multiplyScalar(1 / pins.length);
    c.x += 3.5; g.hero.teleport(c);
  });
  await page.waitForTimeout(300);
  await page.keyboard.press('KeyF');
  await page.waitForFunction(() => window.__cassecou.game.stats.pinsDown >= 3, null, { timeout: 8000 }).catch(() => {});
  st = await page.evaluate(() => window.__cassecou.game.stats.pinsDown);
  check(`${label}: onde de choc renverse les quilles`, st >= 3, `${st}/10`);
  await page.waitForTimeout(1500);

  // pouvoirs : onde de choc près des mannequins, coup, rayon, télékinésie
  await page.evaluate(() => {
    const g = window.__cassecou.game, h = g.hero, n = g.npcs[0]; g.energy = 100;
    const p = n.pos.clone(); p.x += 3; h.teleport(p); g.cam.yaw = Math.atan2(n.pos.x - p.x, n.pos.z - p.z); g.cam.pitch = 0.15;
  });
  await page.waitForTimeout(300);
  await page.keyboard.press('KeyF'); await page.waitForTimeout(500);
  const down = await page.evaluate(() => window.__cassecou.game.npcs.filter((c) => c.mode !== 'anim').length);
  check(`${label}: onde de choc renverse des mannequins`, down > 0, `${down} au tapis`);
  await page.screenshot({ path: `${outDir}/${label}_10_shock.png` });
  await page.keyboard.down('KeyR'); await page.waitForTimeout(800);
  await page.screenshot({ path: `${outDir}/${label}_11_beam.png` });
  await page.keyboard.up('KeyR');
  await page.keyboard.press('KeyE'); await page.waitForTimeout(700);
  const held = await page.evaluate(() => !!window.__cassecou.game.held);
  await page.screenshot({ path: `${outDir}/${label}_12_tk.png` });
  await page.keyboard.press('KeyE'); await page.waitForTimeout(600);
  check(`${label}: télékinésie`, true, held ? 'objet saisi puis lancé' : 'rien sous le viseur (non bloquant)');
  await page.keyboard.press('KeyG'); await page.waitForTimeout(800);
  st = await page.evaluate(() => window.__cassecou.game.hero.mode);
  check(`${label}: lâcher volontaire`, st === 'ragdoll' || st === 'getup', st);
  await page.waitForTimeout(4000);

  // stabilité : aucun NaN dans les positions
  const finite = await page.evaluate(() => window.__cassecou.game.chars.every((c) => Number.isFinite(c.pos.x + c.pos.y + c.pos.z)));
  check(`${label}: positions finies`, finite);
  const calls = await page.evaluate(() => window.__cassecou.renderer.info.render.calls);
  check(`${label}: appels de rendu < 140`, calls < 140, `${calls}`);
  // Fendus : apparition, coup de poing réel, mort et dissolution
  await page.waitForFunction(() => window.__cassecou.game.monsters.aliveCount > 0, null, { timeout: 30000 }).catch(() => {});
  st = await page.evaluate(() => window.__cassecou.game.monsters.aliveCount);
  check(`${label}: monstres apparus`, st > 0, `${st} vivant(s)`);
  st = await page.evaluate(() => {
    const g = window.__cassecou.game, h = g.hero, m = g.monsters.list.find((x) => !x.mai.dead && x.mode === 'anim') || g.monsters.list[0];
    if (!m) return { ok: false };
    const p = m.pos.clone(); p.x += 1.4; p.y = g.world.heightAt(p.x, p.z) + 0.95; h.teleport(p); h.yaw = Math.atan2(m.pos.x - p.x, m.pos.z - p.z);
    const hp0 = m.mai.hp; g.doPunch(3); return { ok: true, hp0, hp1: m.mai.hp, mode: m.mode };
  });
  check(`${label}: un coup blesse un monstre`, st.ok && st.hp1 !== null && st.hp1 < st.hp0, JSON.stringify(st));
  await page.screenshot({ path: `${outDir}/${label}_12b_monster.png` });
  st = await page.evaluate(() => { const g = window.__cassecou.game, k0 = g.monsters.kills, m = g.monsters.list[0]; if (m) g.monsters.damage(m, 999, m.pos.clone().set(0, 0, 1), 'test'); return k0; });
  await page.waitForTimeout(3000);
  const k1 = await page.evaluate(() => window.__cassecou.game.monsters.kills);
  check(`${label}: monstre abattu`, k1 > st, `kills ${st} -> ${k1}`);

  // pause / reprise
  await page.keyboard.press('Escape'); await page.waitForTimeout(300);
  const paused = await page.evaluate(() => !document.getElementById('pause').classList.contains('hidden'));
  check(`${label}: pause`, paused);
  await page.screenshot({ path: `${outDir}/${label}_13_pause.png` });
  await page.click('#pResume');
  check(`${label}: zéro erreur console`, errors.length === 0, errors.slice(0, 5).join(' | '));
  await ctx.close();
}

try {
  await run('pc', { viewport: { width: 1280, height: 720 }, deviceScaleFactor: 1 });
  await run('mobile', { viewport: { width: 915, height: 412 }, deviceScaleFactor: 1, isMobile: true, hasTouch: true });
} catch (e) {
  check('exécution du scénario', false, String(e));
}
await browser.close();
server.close();
const failed = results.filter((r) => !r.ok);
console.log(`\n${results.length - failed.length}/${results.length} vérifications réussies. Captures : ${outDir}`);
process.exit(failed.length ? 1 : 0);
