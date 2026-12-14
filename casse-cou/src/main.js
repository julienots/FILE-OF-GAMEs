// CASSE-COU — démarrage, rendu, post-traitement, qualité adaptative, écrans et HUD.
import * as THREE from 'three';
import { EffectComposer } from 'three/addons/postprocessing/EffectComposer.js';
import { RenderPass } from 'three/addons/postprocessing/RenderPass.js';
import { UnrealBloomPass } from 'three/addons/postprocessing/UnrealBloomPass.js';
import { ShaderPass } from 'three/addons/postprocessing/ShaderPass.js';
import { OutputPass } from 'three/addons/postprocessing/OutputPass.js';
import RAPIER from '../vendor/rapier/rapier.mjs';
import { GRAVITY } from './character.js';
import { createWorld } from './world.js';
import { createAudio } from './audio.js';
import { FX } from './fx.js';
import { Input } from './input.js';
import { Game } from './game.js';
import { clamp, lerp } from './util.js';

const $ = (id) => document.getElementById(id);
const isMobile = matchMedia('(pointer:coarse)').matches;

// ---------------------------------------------------------------------------
// Réglages persistants
// ---------------------------------------------------------------------------
const DEFAULTS = { quality: isMobile ? 'medium' : 'high', sens: 1, invertY: false, autoSlowmo: true, volume: 0.8, vibrate: true, showFps: false };
let settings = { ...DEFAULTS };
try { settings = { ...DEFAULTS, ...JSON.parse(localStorage.getItem('cassecou.settings') || '{}') }; } catch { /* réglages corrompus : défauts */ }
const saveSettings = () => { try { localStorage.setItem('cassecou.settings', JSON.stringify(settings)); } catch { /* ignore */ } };

// ---------------------------------------------------------------------------
// Passe d'étalonnage : vignette, grain, aberration chromatique et flou radial (vitesse / ralenti)
// ---------------------------------------------------------------------------
const GradeShader = {
  uniforms: {
    tDiffuse: { value: null }, uTime: { value: 0 }, uSlow: { value: 0 }, uSpeed: { value: 0 }, uAspect: { value: 1 },
    // ondes de choc : (centre uv, rayon, force) + épaisseur ; 4 transitoires + 1 champ d'emprise
    uW: { value: [0, 1, 2, 3, 4].map(() => new THREE.Vector4()) }, uWT: { value: [0.05, 0.05, 0.05, 0.05, 0.05] },
    // ondulation de chaleur le long de la lance : segment écran (a, b), force, largeur
    uHeat: { value: new THREE.Vector4() }, uHeatP: { value: new THREE.Vector2() },
  },
  vertexShader: 'varying vec2 vUv; void main(){ vUv = uv; gl_Position = projectionMatrix * modelViewMatrix * vec4(position,1.0); }',
  fragmentShader: /* glsl */`
    precision mediump float;
    uniform sampler2D tDiffuse; uniform float uTime, uSlow, uSpeed, uAspect;
    uniform vec4 uW[5]; uniform float uWT[5]; uniform vec4 uHeat; uniform vec2 uHeatP;
    varying vec2 vUv;
    float h(vec2 p){ return fract(sin(dot(p, vec2(12.9898,78.233))) * 43758.5453); }
    void main(){
      vec2 c = vUv - 0.5;
      float r = length(c * vec2(uAspect, 1.0));
      vec2 asp = vec2(uAspect, 1.0);
      // réfraction par les ondes de choc
      vec2 off = vec2(0.0); float edge = 0.0;
      for (int i = 0; i < 5; i++) {
        vec4 w = uW[i];
        if (w.w <= 0.0) continue;
        vec2 dv = (vUv - w.xy) * asp;
        float d = length(dv);
        float x = (d - w.z) / uWT[i];
        float g = exp(-x * x * 2.0);
        off += (dv / max(d, 1e-4)) * (x * g * w.w) / asp;
        edge += g * w.w;
      }
      // ondulation de chaleur autour de la lance
      if (uHeatP.x > 0.0) {
        vec2 pa = (vUv - uHeat.xy) * asp, ba = (uHeat.zw - uHeat.xy) * asp;
        float t = clamp(dot(pa, ba) / max(dot(ba, ba), 1e-6), 0.0, 1.0);
        float dd = length(pa - ba * t) / uHeatP.y;
        float wg = exp(-dd * dd) * uHeatP.x * smoothstep(0.0, 0.08, t);
        off += vec2(sin(vUv.y * 160.0 + uTime * 23.0 + vUv.x * 40.0), cos(vUv.x * 140.0 - uTime * 19.0 + vUv.y * 70.0)) * wg;
      }
      vec2 uv = vUv + off;
      // flou radial léger à grande vitesse
      vec3 col = vec3(0.0);
      float blur = uSpeed * 0.035 * smoothstep(0.15, 0.7, r);
      for (int i = 0; i < 6; i++) {
        float k = float(i) / 5.0;
        col += texture2D(tDiffuse, uv - c * blur * k).rgb;
      }
      col /= 6.0;
      // aberration chromatique (ralenti, vitesse, front d'onde)
      vec2 av = c * (uSlow * 0.006 + uSpeed * 0.002) * r + off * 0.9;
      col.r = mix(col.r, texture2D(tDiffuse, uv + av).r, 0.85);
      col.b = mix(col.b, texture2D(tDiffuse, uv - av).b, 0.85);
      // front d'onde : air comprimé légèrement plus clair
      col *= 1.0 + min(edge, 0.08) * 2.5;
      // ralenti : légère désaturation froide
      float l = dot(col, vec3(0.299, 0.587, 0.114));
      col = mix(col, vec3(l) * vec3(0.92, 1.0, 1.08), uSlow * 0.38);
      // vignette
      col *= mix(1.0, smoothstep(0.95, 0.25, r), 0.35 + uSlow * 0.35);
      // grain
      col += (h(vUv * 913.0 + uTime) - 0.5) * 0.018;
      gl_FragColor = vec4(col, 1.0);
    }`,
};

// Projette les ondes de fx (monde) en espace écran pour le GradeShader
const _wp = new THREE.Vector3(), _wq = new THREE.Vector3();
function projectDistortion(grade, fx, camera, active) {
  const W = grade.uniforms.uW.value, T = grade.uniforms.uWT.value;
  const tanH = Math.tan(THREE.MathUtils.degToRad(camera.fov) / 2);
  const toScreen = (p, out) => { out.copy(p).project(camera); return out.z < 1 && out.z > -1; };
  const scr = (p, worldR) => worldR / (2 * Math.max(0.5, camera.position.distanceTo(p)) * tanH);
  for (let i = 0; i < 4; i++) {
    const w = active && fx.waves[i];
    W[i].w = 0;
    if (!w || !toScreen(w.p, _wp)) continue;
    const rS = scr(w.p, w.r), th = Math.max(0.012, rS * w.thick, scr(w.p, 0.35));
    W[i].set(_wp.x * 0.5 + 0.5, _wp.y * 0.5 + 0.5, rS, Math.min(0.035, th * 0.55) * w.strength * w.fade);
    T[i] = th;
  }
  const f = fx.field;
  W[4].w = 0;
  if (active && f.on > 0.01 && toScreen(f.p, _wp)) {
    const rS = scr(f.p, f.r * 1.3), th = Math.max(0.01, rS * 0.45);
    W[4].set(_wp.x * 0.5 + 0.5, _wp.y * 0.5 + 0.5, rS, Math.min(0.012, th * 0.22) * f.on * (0.75 + 0.25 * Math.sin(fx.time * 9)));
    T[4] = th;
  }
  const H = grade.uniforms.uHeatP.value;
  H.x = 0;
  if (active && fx.heat.on && toScreen(fx.heat.a, _wp) && toScreen(fx.heat.b, _wq)) {
    grade.uniforms.uHeat.value.set(_wp.x * 0.5 + 0.5, _wp.y * 0.5 + 0.5, _wq.x * 0.5 + 0.5, _wq.y * 0.5 + 0.5);
    const mid = _wp.copy(fx.heat.a).add(fx.heat.b).multiplyScalar(0.5);
    H.set(0.0028, clamp(scr(mid, 0.4), 0.006, 0.05));
  }
}

// ---------------------------------------------------------------------------
// HUD et messages
// ---------------------------------------------------------------------------
const OUCH_WORDS = [[0, ['Aïe !', 'Ouille !', 'Ouch !']], [90, ['AÏE AÏE !', 'BOUM !', 'Ça pique !']], [160, ['PATATRAS !', 'OUILLE !!', 'KABOUM !']], [260, ['CATASTROPHE !', 'MÉGA AÏE !']]];
class UI {
  constructor() {
    this.last = {};
    this.hintT = 0;
  }
  hud(d) {
    const L = this.last;
    if (Math.round(d.energy) !== L.energy) { L.energy = Math.round(d.energy); $('energyArc').setAttribute('stroke-dashoffset', String(163.4 * (1 - d.energy / 100))); $('energyArc').setAttribute('stroke', d.energy < 25 ? '#ff5a4e' : '#5ff0ff'); }
    if (d.ouch !== L.ouch) { L.ouch = d.ouch; $('ouchN').textContent = d.ouch; }
    if (d.record !== L.record) { L.record = d.record; $('rec').textContent = d.record; }
    if (d.speed !== L.speed) { L.speed = d.speed; $('spd').textContent = d.speed; }
    if (d.alt !== L.alt) { L.alt = d.alt; $('alt').textContent = d.alt; }
    const flying = d.fly && d.mode === 'anim';
    if (flying !== L.fly) { L.fly = flying; $('aDown').classList.toggle('hidden', !flying); $('aJumpL').textContent = flying ? 'MONTER' : 'SAUT'; }
    if (d.held !== L.held) { L.held = d.held; $('aTkL').textContent = d.held ? 'LANCER' : 'EMPRISE'; }
    if (d.aim !== L.aim) { L.aim = d.aim; $('cross').classList.toggle('hot', d.aim); }
    const rag = d.mode !== 'anim';
    if (rag !== L.rag) { L.rag = rag; for (const id of ['aTk']) $(id).classList.toggle('dim', rag); $('aJumpL').textContent = rag ? 'REPRENDRE' : (flying ? 'MONTER' : 'SAUT'); }
    // horloge réelle : l'interface n'est pas forcément rafraîchie à chaque image
    if (this.hintT > 0 && performance.now() > this.hintT) { this.hintT = 0; $('hint').classList.remove('on'); }
  }
  ouch(kmh, kind) {
    let words = OUCH_WORDS[0][1];
    for (const [min, w] of OUCH_WORDS) if (kmh >= min) words = w;
    $('ouchW').textContent = kind === 'drop' ? 'Plouf…' : words[(Math.random() * words.length) | 0];
    $('ouchK').textContent = kmh > 5 ? `${kmh} KM/H` : '';
    const el = $('ouch'); el.classList.remove('pop'); void el.offsetWidth; el.classList.add('pop');
  }
  bounce(n) { const el = $('bounce'); el.textContent = `× ${n} REBONDS`; el.classList.remove('pop'); void el.offsetWidth; el.classList.add('pop'); }
  toast(text) {
    const el = document.createElement('div'); el.className = 'toast'; el.textContent = text;
    $('toasts').appendChild(el); setTimeout(() => el.remove(), 3700);
  }
  hint(text) { $('hint').textContent = text; $('hint').classList.add('on'); this.hintT = performance.now() + Math.max(2600, text.length * 55); }
  slowmo(on) { $('slowfx').classList.toggle('on', on); $('slowtag').classList.toggle('on', on); document.querySelector('[data-btn=slowmo]').classList.toggle('on', on); }
}

// ---------------------------------------------------------------------------
// Démarrage
// ---------------------------------------------------------------------------
function fail(msg) {
  $('err').style.display = 'grid';
  $('errMsg').textContent = msg;
  console.error(msg);
}
function progress(p, txt) { $('loadbar').style.width = `${Math.round(p * 100)}%`; if (txt) $('loadtxt').textContent = txt; }
const nextFrame = () => new Promise((r) => requestAnimationFrame(() => r()));

async function boot() {
  progress(0.05, 'Moteur physique…');
  await RAPIER.init();
  progress(0.2, 'Rendu…');
  const canvas = $('game');
  let renderer;
  try {
    renderer = new THREE.WebGLRenderer({ canvas, antialias: !isMobile, powerPreference: 'high-performance', stencil: false });
  } catch (e) { fail('WebGL n\'est pas disponible sur cet appareil. Active l\'accélération matérielle ou essaie un autre navigateur.'); return; }
  renderer.outputColorSpace = THREE.SRGBColorSpace;
  renderer.toneMapping = THREE.ACESFilmicToneMapping;
  renderer.toneMappingExposure = 1.0;
  renderer.shadowMap.type = THREE.PCFSoftShadowMap;
  renderer.info.autoReset = false;

  const scene = new THREE.Scene();
  const camera = new THREE.PerspectiveCamera(62, innerWidth / innerHeight, 0.1, 4000);
  const physics = new RAPIER.World({ x: 0, y: -GRAVITY, z: 0 });
  physics.timestep = 1 / 60;
  physics.integrationParameters.numSolverIterations = 6;

  const quality = settings.quality;
  applyRendererQuality(renderer, quality, 1);
  progress(0.3, 'La vallée se dessine…');
  await nextFrame();
  const world = await createWorld({ scene, renderer, camera, RAPIER, physics, quality });
  progress(0.75, 'Les mannequins s\'échauffent…');
  await nextFrame();

  const fx = new FX(scene, quality);
  const audio = createAudio();
  audio.setVolume(settings.volume);
  const input = new Input(document.body, canvas);
  input.sensitivity = settings.sens; input.invertY = settings.invertY; input.vibrate = settings.vibrate;
  const ui = new UI();
  const game = new Game({ scene, camera, physics, RAPIER, world, fx, audio, input, ui, quality, settings });
  window.__cassecou = { game, renderer, scene, camera, world, physics, settings };

  // post-traitement
  let composer = null, bloom = null, grade = null;
  function buildComposer() {
    if (composer) { composer.dispose?.(); composer = null; }
    if (settings.quality === 'low') return;
    composer = new EffectComposer(renderer);
    composer.addPass(new RenderPass(scene, camera));
    bloom = new UnrealBloomPass(new THREE.Vector2(innerWidth / 2, innerHeight / 2), 0.42, 0.55, 0.86);
    composer.addPass(bloom);
    grade = new ShaderPass(GradeShader);
    composer.addPass(grade);
    composer.addPass(new OutputPass());
    resize();
  }

  let dynScale = 1;
  function resize() {
    const w = innerWidth, h = innerHeight;
    camera.aspect = w / h; camera.updateProjectionMatrix();
    applyRendererQuality(renderer, settings.quality, dynScale);
    renderer.setSize(w, h, false);
    if (composer) { composer.setPixelRatio(renderer.getPixelRatio()); composer.setSize(w, h); if (bloom) bloom.resolution.set(w / 2, h / 2); }
    if (grade) grade.uniforms.uAspect.value = w / h;
    game.viewH = h * renderer.getPixelRatio();
    fx.setViewport(game.viewH, camera.fov);
  }
  addEventListener('resize', resize);
  // WebView Android : la taille change quand les barres système se cachent
  if (window.visualViewport) visualViewport.addEventListener('resize', resize);
  addEventListener('orientationchange', () => setTimeout(resize, 120));
  buildComposer();
  resize();

  // perte de contexte WebGL (mobile)
  canvas.addEventListener('webglcontextlost', (e) => { e.preventDefault(); running = false; });
  canvas.addEventListener('webglcontextrestored', () => { buildComposer(); resize(); running = state === 'play'; });

  // ---------------- états ----------------
  let state = 'title', running = true, paused = false;
  const show = (id, on) => $(id).classList.toggle('hidden', !on);
  const titleCam = { a: 0 };

  function startPlay() {
    audio.unlock(); audio.startMusic(); audio.uiClick();
    state = 'play'; paused = false;
    show('title', false); show('hud', true); show('actions', isMobile || input.touchMode); show('touchzone', true);
    show('stickghost', isMobile);
    input.enabled = true;
    setTimeout(() => show('stickghost', false), 6000);
    ui.hint(isMobile ? 'Joystick à gauche, glisse à droite pour viser.' : 'Clique pour capturer la souris. ZQSD/WASD, Espace, Maj…');
    if (!localStorage.getItem('cassecou.seenHelp')) { localStorage.setItem('cassecou.seenHelp', '1'); setTimeout(() => ui.hint('Saute deux fois pour voler. Fonce dans un rocher pour voir…'), 3200); }
  }
  function pause(on) {
    if (state !== 'play') return;
    paused = on;
    show('pause', on);
    input.enabled = !on;
    if (on) { input.clearAll(); document.exitPointerLock?.(); renderStats(); }
  }
  function toTitle() { pause(false); state = 'title'; input.enabled = false; show('hud', false); show('actions', false); show('touchzone', false); show('title', true); }
  function renderStats() {
    const s = game.stats;
    $('pstats').innerHTML = `Plus gros choc : <b>${s.maxImpact} km/h</b><br>Aïe cumulés : <b>${s.totalOuch}</b><br>Altitude max : <b>${s.maxAlt} m</b><br>Mannequins projetés : <b>${s.dummiesLaunched}</b>`;
  }
  function openChallenges() {
    const list = $('chalList'); list.innerHTML = '';
    for (const c of game.challenges()) {
      const d = document.createElement('div'); d.className = 'chal' + (c.done ? ' done' : '');
      d.innerHTML = `<i></i><span></span>`; d.querySelector('span').textContent = c.label; list.appendChild(d);
    }
    const s = game.stats;
    $('chalStats').textContent = `Record de choc ${s.maxImpact} km/h · ${Math.round(s.lowFly)} m en rase-mottes · ${s.dummiesLaunched} mannequins projetés`;
    show('chal', true);
  }
  function openSettings() {
    for (const b of $('sQual').children) b.classList.toggle('on', b.dataset.v === settings.quality);
    $('sSens').value = settings.sens; $('sVol').value = settings.volume;
    $('sInv').classList.toggle('on', settings.invertY); $('sSlow').classList.toggle('on', settings.autoSlowmo);
    $('sVib').classList.toggle('on', settings.vibrate); $('sFps').classList.toggle('on', settings.showFps);
    $('qualNote').textContent = '';
    show('settings', true);
  }
  // première partie : l'histoire d'abord
  $('bPlay').onclick = () => {
    let seen = false; try { seen = !!localStorage.getItem('cassecou.seenStory'); } catch { /* stockage indisponible */ }
    if (seen) return startPlay();
    try { localStorage.setItem('cassecou.seenStory', '1'); } catch { /* idem */ }
    audio.unlock(); audio.uiClick(); show('title', false); show('story', true); storyThenPlay = true;
  };
  let storyThenPlay = false;
  $('bStory').onclick = () => { audio.unlock(); audio.uiClick(); show('story', true); };
  $('stGo').onclick = () => { show('story', false); if (storyThenPlay) { storyThenPlay = false; startPlay(); } else audio.uiClick(); };
  $('bSet').onclick = () => { audio.unlock(); audio.uiClick(); openSettings(); };
  $('bHelp').onclick = () => { audio.unlock(); audio.uiClick(); show('help', true); };
  $('bChal').onclick = () => { audio.unlock(); audio.uiClick(); openChallenges(); };
  $('hClose').onclick = () => show('help', false);
  $('cClose').onclick = () => show('chal', false);
  $('sClose').onclick = () => { show('settings', false); saveSettings(); };
  $('pResume').onclick = () => pause(false);
  $('pRespawn').onclick = () => { game.respawnHero(); pause(false); };
  $('pSet').onclick = openSettings;
  $('pChal').onclick = openChallenges;
  $('pTitle').onclick = toTitle;
  for (const b of $('sQual').children) b.onclick = () => {
    const changed = settings.quality !== b.dataset.v;
    settings.quality = b.dataset.v; saveSettings();
    for (const x of $('sQual').children) x.classList.toggle('on', x === b);
    if (changed) {
      dynScale = 1; applyRendererQuality(renderer, settings.quality, 1); buildComposer(); resize(); world.setQuality(settings.quality);
      scene.traverse((o) => { if (o.material) for (const m of [].concat(o.material)) m.needsUpdate = true; });
      $('qualNote').textContent = 'Le nombre de mannequins et d\'objets s\'ajuste au prochain lancement.';
    }
  };
  $('sSens').oninput = (e) => { settings.sens = +e.target.value; input.sensitivity = settings.sens; };
  $('sVol').oninput = (e) => { settings.volume = +e.target.value; audio.setVolume(settings.volume); };
  const tog = (id, key, after) => { $(id).onclick = () => { settings[key] = !settings[key]; $(id).classList.toggle('on', settings[key]); after && after(); saveSettings(); }; };
  tog('sInv', 'invertY', () => { input.invertY = settings.invertY; });
  tog('sSlow', 'autoSlowmo');
  tog('sVib', 'vibrate', () => { input.vibrate = settings.vibrate; });
  tog('sFps', 'showFps', () => show('fps', settings.showFps));
  show('fps', settings.showFps);

  document.addEventListener('visibilitychange', () => { if (document.hidden && state === 'play' && !paused) pause(true); });
  addEventListener('keydown', (e) => { if (e.code === 'Escape' && state === 'play' && paused) { e.preventDefault(); pause(false); } });

  // ---------------- boucle ----------------
  let last = performance.now(), fpsAcc = 0, fpsN = 0, lowT = 0, highT = 0, fpsShowT = 0;
  progress(1, 'Prêt.');
  // premier rendu avant d'enlever l'écran de chargement (compilation des shaders)
  renderer.compile(scene, camera);
  $('loading').style.opacity = '0';
  setTimeout(() => $('loading').remove(), 650);
  show('title', true);

  renderer.setAnimationLoop(() => {
    if (!running) return;
    const now = performance.now();
    const realDt = Math.min((now - last) / 1000, 0.05);
    renderer.info.reset();
    last = now;
    if (state === 'play' && input.pressed.pause) pause(!paused);
    if (state === 'title') {
      // caméra de démonstration qui tourne autour de l'aire de jeu
      titleCam.a += realDt * 0.05;
      const pg = world.playground;
      camera.position.set(pg.x + Math.cos(titleCam.a) * 62, world.heightAt(pg.x, pg.z) + 26 + Math.sin(titleCam.a * 0.7) * 6, pg.z + Math.sin(titleCam.a) * 62);
      camera.lookAt(pg.x, world.heightAt(pg.x, pg.z) + 8, pg.z);
      world.update(realDt, now / 1000, pg);
      // les mannequins vivent aussi sur l'écran titre
      game.input.poll();
      for (const c of game.npcs) { game.updateNpc(c, realDt); c.updateVisual(realDt, now / 1000); }
      game.physics.step(game.eventQueue); game.eventQueue.drainContactForceEvents(() => {});
      game.hero.updateVisual(realDt, now / 1000);
      fx.update(realDt, camera.position, [camera.position, camera.position, camera.position], [0, 0, 0]);
      input.endFrame();
    } else if (!paused) {
      game.update(realDt);
      world.update(realDt * game.timeScale, game.simT, game.hero.mode === 'ragdoll' ? game.hero.pivW[0] : game.hero.pos);
    } else {
      input.endFrame();
    }
    if (composer) {
      grade.uniforms.uTime.value = now / 1000 % 100;
      grade.uniforms.uSlow.value = lerp(grade.uniforms.uSlow.value, state === 'play' ? clamp((1 - game.timeScale) / 0.8, 0, 1) : 0, 0.15);
      const spd = state === 'play' && game.hero.mode === 'anim' && game.hero.loco === 'fly' ? clamp((game.hero.vel.length() - 30) / 50, 0, 1) : 0;
      grade.uniforms.uSpeed.value = lerp(grade.uniforms.uSpeed.value, spd, 0.1);
      projectDistortion(grade, fx, camera, state === 'play');
      composer.render(realDt);
    } else renderer.render(scene, camera);

    // qualité adaptative
    fpsAcc += realDt; fpsN++;
    if (fpsAcc >= 1) {
      const fps = fpsN / fpsAcc; fpsAcc = 0; fpsN = 0;
      if (settings.showFps) $('fps').textContent = `${fps.toFixed(0)} i/s · ${renderer.info.render.calls} appels · ${(renderer.info.render.triangles / 1000).toFixed(0)}k tri · ×${renderer.getPixelRatio().toFixed(2)}`;
      if (fps < 45) { lowT++; highT = 0; } else if (fps > 58) { highT++; lowT = 0; } else { lowT = 0; highT = 0; }
      if (lowT >= 2 && dynScale > 0.55) { dynScale = Math.max(0.55, dynScale - 0.15); resize(); lowT = 0; }
      else if (highT >= 6 && dynScale < 1) { dynScale = Math.min(1, dynScale + 0.1); resize(); highT = 0; }
    }
    void fpsShowT;
  });
}

function applyRendererQuality(renderer, q, scale) {
  const base = q === 'low' ? Math.min(devicePixelRatio, 1) * 0.8 : q === 'medium' ? Math.min(devicePixelRatio, isMobile ? 1.35 : 1.5) : Math.min(devicePixelRatio, 2);
  renderer.setPixelRatio(Math.max(0.5, base * scale));
  renderer.shadowMap.enabled = q !== 'low';
}

boot().catch((e) => fail('Le jeu n\'a pas pu démarrer : ' + (e && e.message ? e.message : e)));
