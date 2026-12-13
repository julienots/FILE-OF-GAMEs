// CASSE-COU · audio.js
// Tout le son du jeu, synthétisé en Web Audio (aucun fichier, aucun réseau).
//
// Contrat (src/CONTRACTS.md) :
//   createAudio() -> { unlock, setMuted, setVolume, setTimeScale, update, impact, ouch, whoosh, boom,
//                      jump, land, footstep, punch, shockwave, beamStart, beamStop, grab, throwSfx,
//                      explosion, splash, uiClick, slowmoIn, slowmoOut, startMusic, stopMusic }
// Toutes les méthodes sont sans effet et ne lèvent jamais d'exception tant que unlock() n'a pas été appelé.
//
// Extension réservée aux tests : createAudio({ context }) accepte un AudioContext/OfflineAudioContext
// fourni (rendu hors ligne mesurable). stats() renvoie un petit état de diagnostic.
//
// Graphe :
//   sfxBus ─┐
//   ambBus ─┼─> master (volume/muet) ─> slowLP (ralenti) ─> comp ─> limiter ─> destination
//   musicBus┘        ^
//   revIn ─> convolver (réponse impulsionnelle générée « vallée ») ─> revOut ─┘

const MAX_VOICES = 24;
const LOOKAHEAD = 0.3;      // s, ordonnanceur musical
const TICK_MS = 60;

const R = Math.random;
const rnd = (a, b) => a + (b - a) * R();
const clamp = (v, a, b) => (v < a ? a : v > b ? b : v);
const c01 = (v) => (typeof v === 'number' && v === v ? clamp(v, 0, 1) : 0.5);
const pick = (arr) => arr[(R() * arr.length) | 0];
const mtof = (m) => 440 * Math.pow(2, (m - 69) / 12);

// Bruit de valeur 1D lisse (sans allocation) pour les rafales.
function vhash(n) { const s = Math.sin(n * 127.1 + 311.7) * 43758.5453; return s - Math.floor(s); }
function vnoise(x) {
  const i = Math.floor(x), fr = x - i;
  const u = fr * fr * (3 - 2 * fr);
  return (vhash(i) * (1 - u) + vhash(i + 1) * u) * 2 - 1;
}

export function createAudio(options) {
  const opts = options || {};
  let ctx = null, ready = false, offline = false;
  let master, slowLP, comp, limiter, sfxBus, ambBus, musicBus, musicDuck, revIn, revOut;
  let noiseW, noiseP, noiseB, nwaveBuf, glottalWave, crunchCurve, softCurve;
  let muted = false, volume = 0.8, timeScale = 1, pf = 1, musicDetune = 0;
  const voices = [];
  let LAT = 0.01;

  // État continu
  let wind = null, amb = null, beam = null;
  let birdTimer = 2, windClock = 0, upAcc = 0, gustPhase = R() * 100;
  // Limiteur d'impacts
  const impTimes = new Float64Array(12); let impIdx = 0, impMerged = 0;
  // Musique
  let music = null;
  // Visibilité / interruption
  let hiddenSuspended = false, gestureHooked = false;

  // ───────────────────────── utilitaires de voix ─────────────────────────
  function now() { return ctx.currentTime; }

  function voice(dur, gain, o) {
    while (voices.length >= MAX_VOICES) steal();
    const p = o && o.noScale ? 1 : pf;
    const t0 = now() + LAT;
    const out = ctx.createGain();
    out.gain.value = gain;
    const v = { t0, p, out, nodes: [out], srcs: [], end: t0 + dur / p, done: false };
    let last = out;
    if (o && o.pan) {
      const pn = ctx.createStereoPanner();
      pn.pan.value = clamp(o.pan, -1, 1);
      out.connect(pn); v.nodes.push(pn); last = pn;
    }
    last.connect((o && o.bus) || sfxBus);
    if (o && o.rev) {
      const s = ctx.createGain(); s.gain.value = o.rev;
      last.connect(s); s.connect(revIn); v.nodes.push(s);
    }
    voices.push(v);
    return v;
  }
  const at = (v, rel) => v.t0 + rel / v.p;
  function finish(v) {
    const c = ctx.createConstantSource();
    c.offset.value = 0;
    c.connect(v.out);
    c.start(v.t0);
    c.stop(v.end + 0.05);
    c.onended = () => kill(v);
    v.nodes.push(c);
    v.srcs.push(c);
    v.tail = c;
  }
  function kill(v) {
    if (v.done) return;
    v.done = true;
    for (let i = 0; i < v.nodes.length; i++) { try { v.nodes[i].disconnect(); } catch (e) { /* déjà déconnecté */ } }
    v.nodes.length = 0; v.srcs.length = 0;
    const i = voices.indexOf(v);
    if (i >= 0) voices.splice(i, 1);
  }
  function steal() {
    const v = voices.shift();
    if (!v) return;
    const t = now();
    try {
      v.out.gain.cancelScheduledValues(t);
      v.out.gain.setValueAtTime(v.out.gain.value, t);
      v.out.gain.linearRampToValueAtTime(0, t + 0.02);
    } catch (e) { /* ignore */ }
    for (let i = 0; i < v.srcs.length; i++) { try { v.srcs[i].stop(t + 0.03); } catch (e) { /* ignore */ } }
    if (!v.tail) setTimeout(() => kill(v), 100);
  }
  function G(v, val) { const n = ctx.createGain(); n.gain.value = val === undefined ? 0 : val; v.nodes.push(n); return n; }
  function F(v, type, hz, Q) {
    const n = ctx.createBiquadFilter(); n.type = type;
    n.frequency.value = clamp(hz * v.p, 10, 20000); n.Q.value = Q === undefined ? 0.707 : Q;
    v.nodes.push(n); return n;
  }
  function OSC(v, type, hz, rel0, rel1) {
    const o = ctx.createOscillator();
    if (type === 'glottal') o.setPeriodicWave(glottalWave); else o.type = type;
    o.frequency.value = hz * v.p;
    const t1 = at(v, rel1);
    o.start(at(v, rel0)); o.stop(t1 + 0.02);
    if (t1 + 0.02 > v.end) v.end = t1 + 0.02;
    v.nodes.push(o); v.srcs.push(o);
    return o;
  }
  function NOISE(v, buf, rel0, durRel, rate, loop) {
    const s = ctx.createBufferSource();
    s.buffer = buf;
    s.playbackRate.value = (rate || 1) * v.p;
    const t = at(v, rel0), t1 = t + durRel / v.p;
    if (loop) { s.loop = true; s.start(t, R() * (buf.duration - 0.1)); s.stop(t1 + 0.02); }
    else {
      const need = (durRel / v.p) * s.playbackRate.value + 0.05;
      const off = Math.max(0, R() * (buf.duration - need));
      s.start(t, off); s.stop(t1 + 0.02);
    }
    if (t1 + 0.02 > v.end) v.end = t1 + 0.02;
    v.nodes.push(s); v.srcs.push(s);
    return s;
  }
  // Enveloppe : attaque linéaire puis décroissance exponentielle jusqu'au silence.
  function ENV(v, param, rel0, a, peak, d) {
    const t = at(v, rel0), ta = t + Math.max(0.0008, a / v.p), te = ta + Math.max(0.004, d / v.p);
    param.setValueAtTime(0, t);
    param.linearRampToValueAtTime(peak, ta);
    param.exponentialRampToValueAtTime(Math.max(1e-5, peak * 3e-4), te);
    param.linearRampToValueAtTime(0, te + 0.01);
    if (te + 0.02 > v.end) v.end = te + 0.02;
  }
  // Glissement exponentiel d'une fréquence (Hz non encore mis à l'échelle).
  function SWEEP(v, param, pts) {
    param.setValueAtTime(clamp(pts[0][1] * v.p, 1, 22000), at(v, pts[0][0]));
    for (let i = 1; i < pts.length; i++) {
      param.exponentialRampToValueAtTime(clamp(pts[i][1] * v.p, 1, 22000), at(v, pts[i][0]));
    }
  }
  function chain() { for (let i = 0; i < arguments.length - 1; i++) arguments[i].connect(arguments[i + 1]); return arguments[arguments.length - 1]; }

  // Blocs sonores réutilisables -------------------------------------------------
  function thump(v, rel, f0, f1, a, d, peak, type) {
    const o = OSC(v, type || 'sine', f0, rel, rel + a + d);
    SWEEP(v, o.frequency, [[rel, f0], [rel + Math.min(d * 0.6, 0.25), f1]]);
    const e = G(v); ENV(v, e.gain, rel, a, peak, d);
    o.connect(e); e.connect(v.out);
    return e;
  }
  function burst(v, rel, buf, type, hz, Q, a, d, peak, rate, dest) {
    const s = NOISE(v, buf, rel, a + d + 0.02, rate || 1);
    const fl = F(v, type, hz, Q);
    const e = G(v); ENV(v, e.gain, rel, a, peak, d);
    chain(s, fl, e, dest || v.out);
    return fl;
  }
  function grains(v, rel0, span, n, hzLo, hzHi, peak, Q, decay) {
    for (let i = 0; i < n; i++) {
      const k = i / Math.max(1, n - 1);
      const t = rel0 + span * Math.pow(R(), 1.4);
      burst(v, t, noiseW, 'bandpass', rnd(hzLo, hzHi), Q || 1.4, 0.001, rnd(0.006, decay || 0.03), peak * rnd(0.4, 1) * (1 - 0.5 * k));
    }
  }
  function subBoom(v, rel, s, len) {
    thump(v, rel, 62, 28, 0.006, len || 0.9, 0.65 * s, 'sine');
  }

  // ───────────────────────── initialisation ─────────────────────────
  function makeNoise(kind, seconds, noFade) {
    const sr = ctx.sampleRate, n = Math.floor(sr * seconds);
    const b = ctx.createBuffer(1, n, sr), d = b.getChannelData(0);
    let b0 = 0, b1 = 0, b2 = 0, b3 = 0, b4 = 0, b5 = 0, b6 = 0, last = 0, peak = 0;
    for (let i = 0; i < n; i++) {
      const w = R() * 2 - 1;
      let x;
      if (kind === 'white') x = w;
      else if (kind === 'pink') {
        b0 = 0.99886 * b0 + w * 0.0555179; b1 = 0.99332 * b1 + w * 0.0750759;
        b2 = 0.969 * b2 + w * 0.153852; b3 = 0.8665 * b3 + w * 0.3104856;
        b4 = 0.55 * b4 + w * 0.5329522; b5 = -0.7616 * b5 - w * 0.016898;
        x = b0 + b1 + b2 + b3 + b4 + b5 + b6 + w * 0.5362; b6 = w * 0.115926;
      } else { last = (last + 0.02 * w) / 1.02; x = last; }
      d[i] = x;
      const ax = x < 0 ? -x : x; if (ax > peak) peak = ax;
    }
    if (!noFade) {
      const fade = Math.floor(sr * 0.02);
      for (let i = 0; i < fade; i++) { const g = i / fade; d[i] *= g; d[n - 1 - i] *= g; }
    }
    const k = 0.95 / (peak || 1);
    for (let i = 0; i < n; i++) d[i] *= k;
    return b;
  }
  // Boucle sans couture : le début est un fondu à puissance constante avec la suite de la fin.
  function makeLoopNoise(kind, seconds) {
    const sr = ctx.sampleRate, n = Math.floor(sr * seconds), x = Math.floor(sr * 0.25);
    const b = makeNoise(kind, seconds + 0.3, true);
    const out = ctx.createBuffer(1, n, sr), s = b.getChannelData(0), d = out.getChannelData(0);
    for (let i = 0; i < n; i++) d[i] = s[i];
    for (let i = 0; i < x; i++) { const g = i / x; d[i] = s[i] * Math.sqrt(g) + s[n + i] * Math.sqrt(1 - g); }
    return out;
  }
  function makeIR(seconds) {
    const sr = ctx.sampleRate, n = Math.floor(sr * seconds);
    const ir = ctx.createBuffer(2, n, sr);
    const taps = [0.011, 0.023, 0.037, 0.058, 0.083, 0.121, 0.19, 0.29, 0.43, 0.62];
    for (let c = 0; c < 2; c++) {
      const d = ir.getChannelData(c);
      let lp = 0;
      for (let i = 0; i < n; i++) {
        const t = i / sr;
        const env = Math.exp(-t * 3.2) * Math.min(1, t / 0.025);
        const coef = 0.25 + 0.7 * Math.min(1, t / seconds);   // la queue s'assombrit
        lp = lp * coef + (R() * 2 - 1) * (1 - coef);
        d[i] = lp * env * 0.6;
      }
      // Réflexions précoces et écho lointain de vallée.
      for (let k = 0; k < taps.length; k++) {
        const i = Math.floor((taps[k] * (1 + (c ? 0.07 : -0.05) * R())) * sr);
        if (i < n) d[i] += (R() < 0.5 ? -1 : 1) * 0.55 * Math.exp(-taps[k] * 3.5);
      }
    }
    return ir;
  }
  function makeNWave() {
    const sr = ctx.sampleRate, len = 0.11, n = Math.floor(sr * 0.2);
    const b = ctx.createBuffer(1, n, sr), d = b.getChannelData(0);
    const n1 = Math.floor(sr * len);
    for (let i = 0; i < n; i++) {
      let x = 0;
      if (i < n1) x = 1 - 2 * (i / n1);        // N : saut brusque, descente linéaire
      else x = -1 * Math.exp(-(i - n1) / (sr * 0.004)); // retour brusque
      d[i] = x * 0.95;
    }
    d[0] = 0;
    return b;
  }
  function makeGlottal() {
    // Spectre proche d'une onde glottale (pente ~ -12 dB/oct, léger creux sur l'harmonique 3).
    const N = 48, re = new Float32Array(N), im = new Float32Array(N);
    for (let k = 1; k < N; k++) im[k] = (1 / Math.pow(k, 1.35)) * (k === 3 ? 0.7 : 1) * (k % 2 ? 1 : -1);
    return ctx.createPeriodicWave(re, im);
  }
  function makeCrunch(k) {
    const n = 2048, c = new Float32Array(n);
    for (let i = 0; i < n; i++) { const x = (i / (n - 1)) * 2 - 1; c[i] = Math.tanh(x * k) / Math.tanh(k); }
    return c;
  }

  function build() {
    master = ctx.createGain(); master.gain.value = muted ? 0 : volume;
    slowLP = ctx.createBiquadFilter(); slowLP.type = 'lowpass'; slowLP.frequency.value = 20000; slowLP.Q.value = 0.5;
    comp = ctx.createDynamicsCompressor();
    comp.threshold.value = -16; comp.knee.value = 10; comp.ratio.value = 4; comp.attack.value = 0.004; comp.release.value = 0.22;
    limiter = ctx.createDynamicsCompressor();
    limiter.threshold.value = -3; limiter.knee.value = 0; limiter.ratio.value = 20; limiter.attack.value = 0.001; limiter.release.value = 0.08;
    const trim = ctx.createGain(); trim.gain.value = 0.85; // marge après le maquillage automatique du compresseur
    master.connect(slowLP); slowLP.connect(comp); comp.connect(limiter); limiter.connect(trim); trim.connect(ctx.destination);

    sfxBus = ctx.createGain(); sfxBus.gain.value = 0.6; sfxBus.connect(master);
    ambBus = ctx.createGain(); ambBus.gain.value = 1; ambBus.connect(master);
    musicBus = ctx.createGain(); musicBus.gain.value = 0.45;
    musicDuck = ctx.createGain(); musicDuck.gain.value = 1;
    musicBus.connect(musicDuck); musicDuck.connect(master);

    noiseW = makeLoopNoise('white', 2.5);
    noiseP = makeLoopNoise('pink', 3.0);
    noiseB = makeLoopNoise('brown', 3.0);
    nwaveBuf = makeNWave();
    glottalWave = makeGlottal();
    crunchCurve = makeCrunch(2.6);
    softCurve = makeCrunch(1.1);

    revIn = ctx.createGain(); revIn.gain.value = 1;
    const conv = ctx.createConvolver(); conv.buffer = makeIR(2.2);
    const revHP = ctx.createBiquadFilter(); revHP.type = 'highpass'; revHP.frequency.value = 180;
    revOut = ctx.createGain(); revOut.gain.value = 0.45;
    revIn.connect(revHP); revHP.connect(conv); conv.connect(revOut); revOut.connect(master);

    buildWind();
    buildAmbient();
  }

  function loopSrc(buf, rate) {
    const s = ctx.createBufferSource(); s.buffer = buf; s.loop = true; s.playbackRate.value = rate || 1;
    s.start(now(), R() * (buf.duration - 0.1));
    return s;
  }
  function biq(type, hz, Q) { const n = ctx.createBiquadFilter(); n.type = type; n.frequency.value = hz; n.Q.value = Q === undefined ? 0.707 : Q; return n; }
  function gain(v) { const n = ctx.createGain(); n.gain.value = v; return n; }

  function buildWind() {
    const w = {};
    w.src = loopSrc(noiseP);
    w.src2 = loopSrc(noiseW);
    w.src3 = loopSrc(noiseB);
    w.bp = biq('bandpass', 400, 0.6);
    w.lp = biq('lowpass', 900, 0.4);
    w.body = gain(0);
    w.whBP = biq('bandpass', 1200, 9);
    w.whistle = gain(0);
    w.rumLP = biq('lowpass', 140, 0.8);
    w.rumble = gain(0);
    w.flutter = gain(1);
    w.flLFO = ctx.createOscillator(); w.flLFO.frequency.value = 14;
    w.flDepth = gain(0);
    w.out = gain(1);
    w.pan = ctx.createStereoPanner();
    w.src.connect(w.bp); w.bp.connect(w.lp); w.lp.connect(w.body); w.body.connect(w.flutter);
    w.src2.connect(w.whBP); w.whBP.connect(w.whistle); w.whistle.connect(w.flutter);
    w.src3.connect(w.rumLP); w.rumLP.connect(w.rumble); w.rumble.connect(w.flutter);
    w.flLFO.connect(w.flDepth); w.flDepth.connect(w.flutter.gain);
    w.flutter.connect(w.out); w.out.connect(w.pan); w.pan.connect(sfxBus);
    w.flLFO.start();
    wind = w;
  }
  function buildAmbient() {
    const a = {};
    a.src = loopSrc(noiseP, 0.9);
    a.hp = biq('highpass', 220, 0.5);
    a.lp = biq('lowpass', 1600, 0.5);
    a.air = gain(0);
    a.rsrc = loopSrc(noiseW);
    a.rhp = biq('bandpass', 3800, 0.7);
    a.rustle = gain(0);
    a.muffle = biq('lowpass', 20000, 0.5);
    a.out = gain(1);
    a.src.connect(a.hp); a.hp.connect(a.lp); a.lp.connect(a.air); a.air.connect(a.muffle);
    a.rsrc.connect(a.rhp); a.rhp.connect(a.rustle); a.rustle.connect(a.muffle);
    a.muffle.connect(a.out); a.out.connect(ambBus);
    amb = a;
  }

  // ───────────────────────── cycle de vie ─────────────────────────
  function onVisibility() {
    if (!ctx || offline) return;
    try {
      if (document.hidden) {
        if (ctx.state === 'running') { hiddenSuspended = true; ctx.suspend().catch(() => {}); }
      } else if (ready) {
        hiddenSuspended = false;
        ctx.resume().catch(() => {});
      }
    } catch (e) { /* ignore */ }
  }
  function onGestureResume() {
    if (ctx && !offline && ctx.state !== 'running' && !(typeof document !== 'undefined' && document.hidden)) {
      ctx.resume().catch(() => {});
    }
  }
  function onStateChange() {
    if (!ctx || offline) return;
    const st = ctx.state;
    // iOS/Android : 'interrupted' (appel, autre appli) ou suspendu par le système.
    if ((st === 'interrupted' || st === 'suspended') && !hiddenSuspended) {
      const tryResume = () => ctx.resume().catch(() => {});
      setTimeout(tryResume, 400);
      hookGesture();
    }
  }
  function hookGesture() {
    if (gestureHooked || typeof window === 'undefined') return;
    gestureHooked = true;
    const evs = ['pointerdown', 'touchend', 'keydown', 'click'];
    for (let i = 0; i < evs.length; i++) window.addEventListener(evs[i], onGestureResume, { passive: true });
  }

  function unlock() {
    if (!ctx) {
      if (opts.context) ctx = opts.context;
      else {
        const AC = typeof window !== 'undefined' && (window.AudioContext || window.webkitAudioContext);
        if (!AC) return;
        try { ctx = new AC({ latencyHint: 'interactive' }); } catch (e) { ctx = new AC(); }
      }
      offline = typeof OfflineAudioContext !== 'undefined' && ctx instanceof OfflineAudioContext;
      LAT = offline ? 0 : 0.01;
      build();
      if (!offline) {
        if (typeof document !== 'undefined') document.addEventListener('visibilitychange', onVisibility);
        ctx.onstatechange = onStateChange;
        hookGesture();
      }
      ready = true;
    }
    if (!offline && ctx.state !== 'running' && !(typeof document !== 'undefined' && document.hidden)) {
      const p = ctx.resume();
      if (p && p.catch) p.catch(() => {});
    }
  }

  function setMuted(b) {
    muted = !!b;
    if (!ready) return;
    master.gain.setTargetAtTime(muted ? 0 : volume, now(), 0.03);
  }
  function setVolume(v) {
    volume = clamp(+v || 0, 0, 1);
    if (!ready) return;
    if (!muted) master.gain.setTargetAtTime(volume, now(), 0.03);
  }

  function setTimeScale(s) {
    s = clamp(+s || 1, 0.15, 1);
    timeScale = s;
    pf = Math.pow(s, 0.45);                      // 0,2 → ~0,48 (une octave plus bas)
    if (!ready) return;
    const t = now();
    const cutoff = s >= 0.995 ? 20000 : clamp(900 * Math.pow(20000 / 900, (s - 0.2) / 0.8), 400, 20000);
    slowLP.frequency.setTargetAtTime(cutoff, t, 0.07);
    slowLP.Q.setTargetAtTime(s < 0.9 ? 1.1 : 0.5, t, 0.1);
    // Musique : désaccord léger + atténuation.
    const k = (1 - s) / 0.8;
    musicDetune = -45 * clamp(k, 0, 1.1);
    musicDuck.gain.setTargetAtTime(1 - 0.55 * clamp(k, 0, 1), t, 0.15);
    if (music) for (let i = 0; i < music.drones.length; i++) music.drones[i].detune.setTargetAtTime(musicDetune, t, 0.2);
    // Boucles continues ralenties.
    const cents = 1200 * Math.log2(pf);
    if (wind) { wind.src.playbackRate.setTargetAtTime(pf, t, 0.1); wind.src2.playbackRate.setTargetAtTime(pf, t, 0.1); wind.src3.playbackRate.setTargetAtTime(pf, t, 0.1); }
    if (amb) amb.src.playbackRate.setTargetAtTime(0.9 * pf, t, 0.1);
    if (beam && !beam.stopping) for (let i = 0; i < beam.oscs.length; i++) beam.oscs[i].detune.setTargetAtTime(beam.det[i] + cents, t, 0.1);
  }

  // ───────────────────────── continu : vent, ambiance, oiseaux ─────────────────────────
  function update(dt, st) {
    if (!ready || !st) return;
    dt = clamp(+dt || 0, 0, 0.25);
    windClock += dt;
    gustPhase += dt;
    birdTimer -= dt;
    upAcc += dt;
    if (upAcc >= 0.05) {
      upAcc = 0;
      const t = now();
      const speed = Math.max(0, +st.speed || 0);
      const s = clamp(speed / 70, 0, 1.3);
      const alt = Math.max(0, +st.altitude || 0);
      const gust = 0.5 + 0.5 * vnoise(gustPhase * 0.35) * (0.7 + 0.3 * vnoise(gustPhase * 1.7 + 9));
      const air = st.flying ? 1 : 0.6;
      const water = !!st.inWater;
      // Vent de vitesse
      const body = (0.015 + 0.06 * gust * (0.4 + 0.6 * Math.min(1, alt / 60))) + 0.42 * Math.pow(Math.min(s, 1.2), 1.5) * air;
      wind.body.gain.setTargetAtTime(water ? body * 0.15 : body, t, 0.12);
      wind.bp.frequency.setTargetAtTime(260 + 1500 * Math.min(s, 1.2) + 250 * gust, t, 0.15);
      wind.lp.frequency.setTargetAtTime(water ? 300 : 700 + 5500 * Math.min(s, 1.2) * (0.8 + 0.2 * gust), t, 0.15);
      wind.bp.Q.setTargetAtTime(0.5 + 0.6 * (1 - Math.min(s, 1)), t, 0.2);
      const wh = s > 0.35 ? 0.06 * (s - 0.35) * (0.5 + gust) : 0.004 * gust;
      wind.whistle.gain.setTargetAtTime(water ? 0 : wh, t, 0.2);
      wind.whBP.frequency.setTargetAtTime(900 + 1400 * Math.min(s, 1.2) + 600 * vnoise(gustPhase * 0.9 + 3), t, 0.25);
      wind.rumble.gain.setTargetAtTime(water ? 0 : 0.5 * Math.pow(Math.max(0, s - 0.45), 1.3) * air, t, 0.15);
      // Battement à haute vitesse
      wind.flLFO.frequency.setTargetAtTime(9 + 16 * Math.min(s, 1.2) + 4 * gust, t, 0.2);
      wind.flDepth.gain.setTargetAtTime(s > 0.6 ? 0.45 * Math.min(1, (s - 0.6) / 0.5) : 0, t, 0.2);
      wind.pan.pan.setTargetAtTime(0.35 * vnoise(gustPhase * 0.23 + 40), t, 0.3);
      // Ambiance de vallée
      const high = clamp((alt - 25) / 90, 0, 1);
      amb.air.gain.setTargetAtTime(water ? 0.02 : 0.05 * (1 - 0.6 * high) * (0.7 + 0.3 * gust), t, 0.4);
      amb.rustle.gain.setTargetAtTime(water ? 0 : 0.012 * (1 - high) * gust * gust, t, 0.3);
      amb.muffle.frequency.setTargetAtTime(water ? 450 : 20000, t, 0.1);
      // Oiseaux
      if (birdTimer <= 0) {
        const rare = 1 + high * 4 + (st.flying ? 1 : 0) + s * 2;
        birdTimer = rnd(1.2, 5.5) * rare;
        if (!water && high < 0.95 && R() < 1 / (0.5 + 0.5 * rare)) bird(high);
      }
    }
  }

  function bird(high) {
    const kind = (R() * 4) | 0;
    const pan = rnd(-0.85, 0.85);
    const lvl = rnd(0.15, 0.4) * (1 - 0.6 * high);
    const v = voice(2, lvl, { bus: ambBus, pan, rev: 0.3 });
    const base = rnd(2600, 4200);
    const note = (rel, f0, f1, d, amp, modRatio, modIdx) => {
      const o = OSC(v, 'sine', f0, rel, rel + d);
      SWEEP(v, o.frequency, [[rel, f0], [rel + d, f1]]);
      if (modIdx) {
        const m = OSC(v, 'sine', f0 * modRatio, rel, rel + d);
        const mg = G(v, modIdx * v.p); m.connect(mg); mg.connect(o.frequency);
      }
      const e = G(v); ENV(v, e.gain, rel, d * 0.15, amp, d * 0.85);
      o.connect(e); e.connect(v.out);
    };
    let t = 0;
    if (kind === 0) { // série de sifflements montants
      const n = 2 + ((R() * 4) | 0), up = R() < 0.6;
      for (let i = 0; i < n; i++) { const d = rnd(0.06, 0.11); note(t, up ? base : base * 1.4, up ? base * 1.35 : base, d, 0.25, 0, 0); t += d + rnd(0.04, 0.09); }
    } else if (kind === 1) { // trille FM
      const d = rnd(0.25, 0.55);
      const o = OSC(v, 'sine', base, 0, d);
      const m = OSC(v, 'sine', rnd(22, 38), 0, d);
      const mg = G(v, rnd(350, 700) * v.p); m.connect(mg); mg.connect(o.frequency);
      const e = G(v); ENV(v, e.gain, 0, 0.03, 0.18, d);
      o.connect(e); e.connect(v.out);
    } else if (kind === 2) { // « fi-u » deux notes
      note(0, base * 1.25, base * 1.2, 0.16, 0.22, 2.01, 60);
      note(0.2, base * 0.95, base * 0.8, 0.22, 0.2, 2.01, 60);
    } else { // pépiements descendants
      const n = 3 + ((R() * 5) | 0);
      for (let i = 0; i < n; i++) { note(t, base * 1.6, base * 0.95, rnd(0.025, 0.045), 0.2, 3.0, 300); t += rnd(0.05, 0.12); }
    }
    finish(v);
  }

  // ───────────────────────── impacts ─────────────────────────
  function impact(strength01, material) {
    if (!ready) return;
    let s = c01(strength01);
    const t = now();
    // Limiteur : au plus 12 impacts par 100 ms, les autres sont fusionnés dans le suivant.
    const oldest = impTimes[impIdx];
    if (t - oldest < 0.1 && oldest > 0) { impMerged = Math.max(impMerged, s); return; }
    impTimes[impIdx] = t || 1e-6; impIdx = (impIdx + 1) % impTimes.length;
    if (impMerged > 0) { s = Math.min(1, Math.max(s, impMerged * 0.9) + 0.1); impMerged = 0; }
    const strong = s > 0.55 ? (s - 0.55) / 0.45 : 0;
    const lvl = 0.25 + 0.75 * Math.pow(s, 0.8);
    const v = voice(0.5, lvl, { pan: rnd(-0.15, 0.15), rev: 0.06 + 0.3 * strong });
    const drop = 1.4 + 1.8 * s;
    switch (material) {
      case 'rock':
        burst(v, 0, noiseW, 'highpass', 2600, 0.8, 0.0005, 0.025 + 0.02 * s, 2.2);
        burst(v, 0, noiseW, 'bandpass', rnd(800, 1100), 3, 0.001, 0.07, 1.4);
        burst(v, 0, noiseW, 'bandpass', rnd(1900, 2600), 6, 0.0005, 0.04, 1.2);
        thump(v, 0, 85 * drop, 42, 0.002, 0.18 + 0.25 * s, 0.9, 'triangle');
        thump(v, 0, 160 * drop, 90, 0.001, 0.05, 0.4, 'sine');
        grains(v, 0.03, 0.25 + 0.3 * s, 3 + ((6 * s) | 0), 2500, 6500, 0.55, 2.5, 0.02);
        break;
      case 'wood': {
        const f = rnd(170, 240);
        thump(v, 0, f * 1.25, f, 0.001, 0.22, 0.6, 'sine');
        thump(v, 0, f * 2.3 * 1.1, f * 2.3, 0.001, 0.12, 0.3, 'sine');
        thump(v, 0, f * 3.9, f * 3.85, 0.001, 0.07, 0.18, 'sine');
        const modes = [rnd(420, 520), rnd(1050, 1250), rnd(2100, 2600)];
        for (let i = 0; i < 3; i++) burst(v, 0, noiseW, 'bandpass', modes[i], 14, 0.001, 0.09 + 0.08 * (2 - i) / 2, 1.8 / (i + 1));
        thump(v, 0, 110 * drop * 0.7, 60, 0.002, 0.15, 0.5 * s, 'sine');
        if (s > 0.4) { // craquement : éclats rapides
          const n = 4 + ((10 * s) | 0);
          for (let i = 0; i < n; i++) burst(v, rnd(0, 0.06 + 0.1 * s), noiseW, 'bandpass', rnd(1500, 4500), 4, 0.0005, rnd(0.004, 0.015), rnd(0.4, 0.9));
        }
        break;
      }
      case 'water':
        splashCore(v, s);
        break;
      case 'body':
        thump(v, 0, 95 * (1 + s), 50, 0.003, 0.16 + 0.12 * s, 1, 'sine');
        thump(v, 0, 60, 38, 0.006, 0.2, 0.5 * s, 'sine');
        burst(v, 0, noiseP, 'lowpass', 520, 1.2, 0.002, 0.1 + 0.05 * s, 0.9);
        burst(v, 0, noiseW, 'bandpass', 1700, 0.9, 0.0008, 0.03, 0.8 + 0.5 * s);
        break;
      case 'metal': {
        const f = rnd(300, 520);
        const ratios = [1, 2.76, 5.4, 8.93, 13.34, 2.02], amps = [1, 0.6, 0.45, 0.28, 0.16, 0.35], dec = [1.3, 0.85, 0.55, 0.38, 0.22, 1.0];
        for (let i = 0; i < ratios.length; i++) {
          const fr = f * ratios[i] * rnd(0.995, 1.005);
          const o = OSC(v, 'sine', fr, 0, dec[i] * (0.5 + s));
          const e = G(v); ENV(v, e.gain, 0, 0.001, amps[i] * 0.35, dec[i] * (0.5 + s));
          o.connect(e); e.connect(v.out);
        }
        burst(v, 0, noiseW, 'highpass', 4000, 0.7, 0.0005, 0.03, 0.6);
        thump(v, 0, 140 * drop * 0.6, 70, 0.002, 0.1, 0.5 * s, 'sine');
        break;
      }
      default: // ground / terrain
        thump(v, 0, 70 * drop, 38, 0.003, 0.2 + 0.3 * s, 1, 'sine');
        burst(v, 0, noiseB, 'lowpass', 750, 0.9, 0.002, 0.12 + 0.12 * s, 1.0);
        burst(v, 0, noiseP, 'bandpass', 1400, 0.8, 0.001, 0.05, 0.35);
        grains(v, 0.02, 0.15 + 0.35 * s, 5 + ((12 * s) | 0), 1500, 4200, 0.6, 1.2, 0.03);
    }
    if (strong > 0) {
      subBoom(v, 0, strong, 0.6 + 0.5 * strong);
      if (material !== 'water') burst(v, 0.01, noiseB, 'lowpass', 300, 0.7, 0.01, 0.5 + 0.4 * strong, 0.6 * strong);
    }
    finish(v);
  }

  function splashCore(v, s) {
    // claque de surface + bulles + gerbe d'eau
    burst(v, 0, noiseW, 'bandpass', 1100, 0.9, 0.002, 0.06, 0.8);
    thump(v, 0, 140 * (1 + s), 60, 0.002, 0.12, 0.5 * (0.4 + s), 'sine');
    const sp = burst(v, 0.01, noiseW, 'bandpass', 2500, 0.7, 0.03, 0.35 + 0.7 * s, 0.7);
    SWEEP(v, sp.frequency, [[0.01, 1500], [0.12, 4200], [0.4 + 0.7 * s, 2400]]);
    burst(v, 0.0, noiseP, 'lowpass', 900, 0.7, 0.01, 0.15 + 0.25 * s, 0.6 * s);
    const nb = 4 + ((10 * s) | 0);
    for (let i = 0; i < nb; i++) {
      const tt = rnd(0.03, 0.25 + 0.6 * s), f0 = rnd(500, 1400);
      const o = OSC(v, 'sine', f0, tt, tt + 0.05);
      SWEEP(v, o.frequency, [[tt, f0], [tt + 0.04, f0 * rnd(1.6, 2.4)]]);
      const e = G(v); ENV(v, e.gain, tt, 0.003, rnd(0.08, 0.22), 0.04);
      o.connect(e); e.connect(v.out);
    }
    grains(v, 0.15, 0.4 + 0.8 * s, 4 + ((10 * s) | 0), 3000, 8000, 0.18, 2, 0.02); // gouttes qui retombent
  }

  // ───────────────────────── voix « Aïe » ─────────────────────────
  const VOW = {
    a: [760, 1250, 2550], e: [500, 1850, 2550], i: [300, 2200, 2950],
    o: [470, 860, 2450], u: [330, 760, 2300], oe: [520, 1350, 2400], ah: [680, 1080, 2500],
  };
  function ouch(voice01, strength01) {
    if (!ready) return;
    const vo = c01(voice01), st = c01(strength01 === undefined ? 0.5 : strength01);
    const r = R();
    const pat = st > 0.6 ? (r < 0.55 ? 'aie' : r < 0.8 ? 'ouh' : 'oh') : (r < 0.45 ? 'oof' : r < 0.7 ? 'ouh' : r < 0.85 ? 'aie' : 'oh');
    const dur = (pat === 'oof' ? 0.2 : 0.28) + st * 0.38 * rnd(0.8, 1.2);
    const f0 = (98 + vo * 150) * rnd(0.92, 1.08);
    const fs = (1 + vo * 0.2) * rnd(0.96, 1.05);       // conduit vocal plus court → formants plus hauts
    const v = voice(dur + 0.3, 0.5 + 0.3 * st, { pan: rnd(-0.25, 0.25), rev: 0.1 });
    const T = (x) => x * dur;

    // Source glottique
    const src = OSC(v, 'glottal', f0, 0, dur + 0.04);
    const peakF = f0 * (1.18 + 0.55 * st) * rnd(0.95, 1.08);
    if (pat === 'oof') SWEEP(v, src.frequency, [[0, f0 * 1.3], [T(0.15), peakF], [dur, f0 * 0.72]]);
    else if (pat === 'ouh') SWEEP(v, src.frequency, [[0, f0 * 0.95], [T(0.35), peakF], [dur, f0 * 0.7]]);
    else SWEEP(v, src.frequency, [[0, f0 * 1.02], [T(0.22), peakF], [T(0.55), peakF * 0.92], [dur, f0 * 0.68]]);
    if (st > 0.6 && R() < 0.35) { // voix qui se casse, burlesque
      const tb = at(v, T(0.25));
      src.frequency.setValueAtTime(peakF * 1.45 * v.p, tb);
      src.frequency.setValueAtTime(peakF * v.p, tb + 0.06 / v.p);
    }
    // Jitter (bruit lent) et vibrato
    const jit = NOISE(v, noiseB, 0, dur + 0.04, 0.5);
    const jlp = F(v, 'lowpass', 30, 0.5);
    const jg = G(v, f0 * 0.06 * v.p);
    chain(jit, jlp, jg, src.frequency);
    const vib = OSC(v, 'sine', rnd(5, 6.5), 0, dur + 0.04);
    const vg = G(v, 0); vg.gain.setValueAtTime(0, v.t0); vg.gain.linearRampToValueAtTime(f0 * 0.025 * v.p, at(v, dur));
    vib.connect(vg); vg.connect(src.frequency);

    // Pente spectrale + niveau de voisement
    const tilt = F(v, 'lowpass', 3200 * fs, 0.5);
    const vox = G(v, 0);
    const tv = v.t0, a = 0.014 / v.p;
    vox.gain.setValueAtTime(0, tv);
    vox.gain.linearRampToValueAtTime(1, tv + a);
    vox.gain.setValueAtTime(1, at(v, T(pat === 'oof' ? 0.55 : 0.7)));
    vox.gain.exponentialRampToValueAtTime(0.002, at(v, dur));
    vox.gain.linearRampToValueAtTime(0, at(v, dur) + 0.01);
    src.connect(tilt); tilt.connect(vox);

    // Souffle (aspiration) passant aussi par les formants
    const br = NOISE(v, noiseW, 0, dur + 0.15, 1);
    const brHP = F(v, 'highpass', 400, 0.5);
    const breath = G(v, 0);
    const bAmt = 0.05 + 0.04 * vo;
    breath.gain.setValueAtTime(pat === 'ouh' ? bAmt * 6 : bAmt * 2, tv);
    breath.gain.linearRampToValueAtTime(bAmt, tv + (pat === 'ouh' ? 0.07 : 0.025) / v.p);
    breath.gain.setValueAtTime(bAmt, at(v, T(0.7)));
    breath.gain.linearRampToValueAtTime(bAmt * 2.5, at(v, dur));
    breath.gain.linearRampToValueAtTime(0, at(v, dur + 0.12));
    chain(br, brHP, breath);

    // Formants : 3 passe-bandes parallèles qui glissent entre voyelles
    const seq = pat === 'aie' ? [['a', 0], ['a', 0.3], ['e', 0.6], ['i', 1]]
      : pat === 'oof' ? [['o', 0], ['u', 0.6], ['u', 1]]
        : pat === 'ouh' ? [['u', 0], ['o', 0.45], ['oe', 1]]
          : [['ah', 0], ['o', 0.5], ['u', 1]];
    const bw = [90, 120, 170], fg = [1.0, 0.6, 0.32];
    const sum = G(v, 1.4);
    for (let k = 0; k < 3; k++) {
      const bp = F(v, 'bandpass', VOW[seq[0][0]][k] * fs, (VOW[seq[0][0]][k] * fs) / bw[k]);
      const pts = [];
      for (let j = 0; j < seq.length; j++) pts.push([T(seq[j][1]), VOW[seq[j][0]][k] * fs]);
      SWEEP(v, bp.frequency, pts);
      const g = G(v, fg[k]);
      vox.connect(bp); breath.connect(bp); bp.connect(g); g.connect(sum);
    }
    // Corps grave (évite le côté « fin » des filtres passe-bande seuls)
    const lowB = F(v, 'lowpass', 600 * fs, 0.7); const lg = G(v, 0.22);
    vox.connect(lowB); lowB.connect(lg); lg.connect(sum);
    const sat = ctx.createWaveShaper(); sat.curve = softCurve; v.nodes.push(sat);
    sum.connect(sat); sat.connect(v.out);
    // « f » final pour « oof »
    if (pat === 'oof') burst(v, T(0.75), noiseW, 'highpass', 1700, 0.5, 0.04, 0.12, 0.18);
    finish(v);
  }

  // ───────────────────────── mouvements, pouvoirs ─────────────────────────
  function whoosh(s01) {
    if (!ready) return;
    const s = c01(s01);
    const d = 0.35 + 0.45 * s;
    const p0 = rnd(-0.6, -0.2) * (R() < 0.5 ? -1 : 1);
    const v = voice(d, 0.35 + 0.5 * s, { pan: 0, rev: 0.08 });
    const sv = NOISE(v, noiseP, 0, d, 1);
    const bp = F(v, 'bandpass', 400, 1.6);
    SWEEP(v, bp.frequency, [[0, 350], [d * 0.45, 1200 + 2200 * s], [d, 500]]);
    const e = G(v); e.gain.setValueAtTime(0, v.t0);
    e.gain.linearRampToValueAtTime(1, at(v, d * 0.45));
    e.gain.exponentialRampToValueAtTime(0.001, at(v, d)); e.gain.linearRampToValueAtTime(0, at(v, d) + 0.01);
    const pn = ctx.createStereoPanner(); v.nodes.push(pn);
    pn.pan.setValueAtTime(p0, v.t0); pn.pan.linearRampToValueAtTime(-p0, at(v, d));
    chain(sv, bp, e, pn, v.out);
    burst(v, 0, noiseB, 'lowpass', 250, 0.8, d * 0.4, d * 0.6, 0.5 * s);
    finish(v);
  }

  function boom() {
    if (!ready) return;
    const v = voice(2.6, 1, { rev: 0.55 });
    // N-wave double : nez et queue de l'appareil… ici du héros.
    for (let k = 0; k < 2; k++) {
      const s = ctx.createBufferSource(); s.buffer = nwaveBuf; s.playbackRate.value = v.p;
      const t = at(v, k * 0.13);
      s.start(t); s.stop(t + 0.25 / v.p); v.nodes.push(s); v.srcs.push(s);
      const lp = F(v, 'lowpass', 5200, 0.6); const g = G(v, k ? 0.7 : 0.95);
      chain(s, lp, g, v.out);
    }
    burst(v, 0, noiseW, 'highpass', 1800, 0.6, 0.0005, 0.05, 0.6);
    burst(v, 0.13, noiseW, 'highpass', 1800, 0.6, 0.0005, 0.05, 0.45);
    thump(v, 0, 70, 30, 0.004, 0.9, 0.9, 'sine');
    // Grondement qui roule dans la vallée
    const rum = burst(v, 0.02, noiseB, 'lowpass', 220, 0.7, 0.12, 2.3, 1.6);
    SWEEP(v, rum.frequency, [[0.02, 380], [2.3, 90]]);
    burst(v, 0.35, noiseP, 'bandpass', 500, 0.7, 0.25, 1.6, 0.4);
    // Écho de la crête d'en face
    burst(v, 0.62, noiseW, 'bandpass', 1400, 0.8, 0.002, 0.08, 0.3);
    thump(v, 0.62, 60, 35, 0.01, 0.5, 0.35, 'sine');
    finish(v);
  }

  function jump() {
    if (!ready) return;
    const v = voice(0.4, 0.5, { rev: 0.04 });
    thump(v, 0, 120, 55, 0.002, 0.09, 0.7, 'sine');
    burst(v, 0, noiseB, 'lowpass', 500, 0.8, 0.002, 0.06, 0.6);
    const b = burst(v, 0.01, noiseP, 'bandpass', 600, 1.4, 0.06, 0.2, 0.5);
    SWEEP(v, b.frequency, [[0.01, 500], [0.25, 2200]]);
    grains(v, 0, 0.1, 4, 2000, 4500, 0.2, 1.2, 0.02);
    finish(v);
  }

  function land(s01) {
    if (!ready) return;
    const s = c01(s01);
    const v = voice(0.5, 0.35 + 0.6 * s, { rev: 0.05 + 0.15 * s });
    thump(v, 0, 90 * (1 + s), 45, 0.003, 0.15 + 0.2 * s, 1, 'sine');
    burst(v, 0, noiseB, 'lowpass', 650, 0.9, 0.002, 0.1 + 0.15 * s, 0.9);
    burst(v, 0.01, noiseW, 'bandpass', 2200, 1, 0.001, 0.05, 0.25);
    grains(v, 0.02, 0.12 + 0.3 * s, 3 + ((10 * s) | 0), 1600, 4500, 0.28, 1.2, 0.03);
    if (s > 0.7) subBoom(v, 0, (s - 0.7) / 0.3, 0.6);
    finish(v);
  }

  function footstep(surface) {
    if (!ready) return;
    const v = voice(0.3, rnd(0.3, 0.42), { pan: rnd(-0.08, 0.08) });
    switch (surface) {
      case 'grass':
        thump(v, 0, 85, 55, 0.004, 0.05, 0.35, 'sine');
        grains(v, 0, 0.07, 6, 2500, 7000, 0.45, 1.5, 0.025);
        burst(v, 0, noiseW, 'highpass', 3000, 0.5, 0.01, 0.06, 0.25);
        break;
      case 'rock':
        burst(v, 0, noiseW, 'highpass', 3000, 0.8, 0.0005, 0.015, 0.7);
        thump(v, 0, 180, 110, 0.001, 0.045, 0.5, 'triangle');
        grains(v, 0.01, 0.06, 2, 3500, 6000, 0.25, 3, 0.01);
        break;
      case 'wood': {
        const f = rnd(150, 210);
        thump(v, 0, f * 1.1, f, 0.001, 0.12, 0.8, 'sine');
        burst(v, 0, noiseW, 'bandpass', rnd(600, 800), 8, 0.001, 0.07, 1.2);
        burst(v, 0, noiseW, 'highpass', 2500, 0.7, 0.0005, 0.012, 0.35);
        break;
      }
      case 'sand':
        burst(v, 0, noiseW, 'bandpass', 1800, 0.6, 0.02, 0.12, 0.6);
        burst(v, 0, noiseP, 'lowpass', 600, 0.7, 0.01, 0.08, 0.4);
        break;
      case 'water': {
        burst(v, 0, noiseW, 'bandpass', 1300, 1, 0.005, 0.12, 0.7);
        const o = OSC(v, 'sine', 600, 0.02, 0.08);
        SWEEP(v, o.frequency, [[0.02, rnd(500, 700)], [0.07, rnd(1200, 1600)]]);
        const e = G(v); ENV(v, e.gain, 0.02, 0.003, 0.25, 0.05); o.connect(e); e.connect(v.out);
        grains(v, 0.03, 0.15, 4, 3000, 7000, 0.2, 2, 0.015);
        break;
      }
      default: // dirt
        thump(v, 0, 95, 55, 0.003, 0.06, 0.5, 'sine');
        burst(v, 0, noiseB, 'lowpass', 900, 0.8, 0.002, 0.06, 0.8);
        grains(v, 0.005, 0.06, 3, 1800, 4000, 0.3, 1.2, 0.02);
    }
    finish(v);
  }

  function punch(hit) {
    if (!ready) return;
    const v = voice(0.45, 0.8, { pan: rnd(-0.1, 0.1), rev: 0.06 });
    const sw = burst(v, 0, noiseP, 'bandpass', 700, 2, 0.05, 0.08, 1.8);
    SWEEP(v, sw.frequency, [[0, 600], [0.07, 3200], [0.13, 1500]]);
    if (hit) {
      const t = 0.075;
      thump(v, t, 170, 55, 0.001, 0.14, 1, 'sine');
      burst(v, t, noiseW, 'bandpass', 2200, 0.9, 0.0005, 0.03, 0.9);
      burst(v, t, noiseP, 'lowpass', 600, 1, 0.002, 0.1, 0.8);
      thump(v, t, 300, 160, 0.0005, 0.03, 0.4, 'triangle');
    }
    finish(v);
  }

  function shockwave() {
    if (!ready) return;
    const v = voice(2.4, 1, { rev: 0.45 });
    thump(v, 0, 90, 26, 0.004, 1.4, 1, 'sine');
    thump(v, 0, 180, 55, 0.002, 0.25, 0.5, 'triangle');
    burst(v, 0, noiseB, 'lowpass', 400, 0.8, 0.003, 0.5, 0.9);
    burst(v, 0, noiseW, 'highpass', 1500, 0.6, 0.0005, 0.04, 0.5);
    // Souffle d'air qui monte puis s'éloigne
    const rush = NOISE(v, noiseP, 0.02, 1.2, 1);
    const bp = F(v, 'bandpass', 300, 1.1);
    SWEEP(v, bp.frequency, [[0.02, 250], [0.6, 3800], [1.2, 1800]]);
    const e = G(v); e.gain.setValueAtTime(0, at(v, 0.02));
    e.gain.linearRampToValueAtTime(0.9, at(v, 0.45));
    e.gain.exponentialRampToValueAtTime(0.001, at(v, 1.2)); e.gain.linearRampToValueAtTime(0, at(v, 1.21));
    chain(rush, bp, e, v.out);
    // Débris qui crépitent
    grains(v, 0.15, 1.3, 26, 1500, 6500, 0.35, 1.8, 0.03);
    for (let i = 0; i < 6; i++) thump(v, rnd(0.2, 1.2), rnd(120, 220), 70, 0.001, 0.06, rnd(0.15, 0.3), 'triangle');
    finish(v);
  }

  function beamStart() {
    if (!ready) return;
    if (beam && !beam.stopping) return;
    const t = now() + LAT;
    const b = { stopping: false, oscs: [], det: [], nodes: [] };
    const out = gain(0); b.out = out; b.nodes.push(out);
    const lp = biq('lowpass', 300, 9); b.nodes.push(lp);
    const cents = 1200 * Math.log2(pf);
    const specs = [[110, -9, 'sawtooth'], [110, 8, 'sawtooth'], [220, 4, 'sawtooth'], [55, 0, 'square']];
    const mix = gain(0.16); b.nodes.push(mix);
    for (let i = 0; i < specs.length; i++) {
      const o = ctx.createOscillator(); o.type = specs[i][2]; o.frequency.value = specs[i][0];
      o.detune.value = specs[i][1] + cents; b.det.push(specs[i][1]);
      const og = gain(i === 3 ? 0.35 : 1); o.connect(og); og.connect(mix); o.start(t);
      b.oscs.push(o); b.nodes.push(o, og);
    }
    mix.connect(lp);
    // Oscillation lente du filtre (wobble)
    const lfo = ctx.createOscillator(); lfo.frequency.value = 5.5; const ld = gain(500);
    lfo.connect(ld); ld.connect(lp.frequency); lfo.start(t); b.nodes.push(lfo, ld); b.srcs = [lfo];
    lp.frequency.setValueAtTime(300, t); lp.frequency.exponentialRampToValueAtTime(1500, t + 0.25);
    // Miroitement FM
    const car = ctx.createOscillator(); car.frequency.value = 1320; car.detune.value = cents;
    const mod = ctx.createOscillator(); mod.frequency.value = 1320 * 1.503;
    const mg = gain(700); mod.connect(mg); mg.connect(car.frequency);
    const shbp = biq('bandpass', 2400, 1.2); const shg = gain(0.05);
    car.connect(shbp); shbp.connect(shg); shg.connect(out);
    car.start(t); mod.start(t);
    b.oscs.push(car); b.det.push(0);
    b.nodes.push(car, mod, mg, shbp, shg);
    // Crépitement d'énergie
    const cr = ctx.createBufferSource(); cr.buffer = noiseW; cr.loop = true; cr.start(t, R() * 2);
    const crbp = biq('bandpass', 3500, 1.5); const crg = gain(0.05);
    cr.connect(crbp); crbp.connect(crg); crg.connect(out);
    b.nodes.push(cr, crbp, crg);
    b.srcs.push(cr, mod, ...b.oscs);
    lp.connect(out);
    out.connect(sfxBus);
    const send = gain(0.25); out.connect(send); send.connect(revIn); b.nodes.push(send);
    out.gain.setValueAtTime(0, t);
    out.gain.linearRampToValueAtTime(0.55, t + 0.12);
    out.gain.setTargetAtTime(0.38, t + 0.12, 0.15);
    b.lp = lp;
    beam = b;
    // Attaque : petit « zap »
    const v = voice(0.3, 0.4, { rev: 0.1 });
    const z = OSC(v, 'sawtooth', 1800, 0, 0.18);
    SWEEP(v, z.frequency, [[0, 2400], [0.15, 300]]);
    const zl = F(v, 'lowpass', 4000, 2); const ze = G(v); ENV(v, ze.gain, 0, 0.003, 0.35, 0.16);
    chain(z, zl, ze, v.out);
    finish(v);
  }
  function beamStop() {
    if (!ready || !beam || beam.stopping) return;
    const b = beam; b.stopping = true; beam = null;
    const t = now();
    b.out.gain.cancelScheduledValues(t);
    b.out.gain.setValueAtTime(b.out.gain.value, t);
    b.out.gain.setTargetAtTime(0, t, 0.07);
    b.lp.frequency.cancelScheduledValues(t);
    b.lp.frequency.setValueAtTime(b.lp.frequency.value, t);
    b.lp.frequency.exponentialRampToValueAtTime(200, t + 0.3);
    for (let i = 0; i < b.oscs.length; i++) b.oscs[i].detune.setTargetAtTime(-300, t, 0.15);
    const tEnd = t + 0.45;
    for (let i = 0; i < b.srcs.length; i++) { try { b.srcs[i].stop(tEnd); } catch (e) { /* ignore */ } }
    b.srcs[0].onended = () => { for (let i = 0; i < b.nodes.length; i++) { try { b.nodes[i].disconnect(); } catch (e) { /* ignore */ } } };
  }

  function grab() {
    if (!ready) return;
    const v = voice(0.9, 0.45, { rev: 0.25 });
    const o = OSC(v, 'sine', 180, 0, 0.8);
    SWEEP(v, o.frequency, [[0, 160], [0.5, 330]]);
    const o2 = OSC(v, 'triangle', 362, 0, 0.8);
    SWEEP(v, o2.frequency, [[0, 322], [0.5, 664]]);
    const trem = OSC(v, 'sine', 11, 0, 0.8); const tg = G(v, 0.4); const am = G(v, 0.6);
    trem.connect(tg); tg.connect(am.gain);
    const e = G(v); e.gain.setValueAtTime(0, v.t0); e.gain.linearRampToValueAtTime(0.7, at(v, 0.15));
    e.gain.setValueAtTime(0.7, at(v, 0.5)); e.gain.exponentialRampToValueAtTime(0.001, at(v, 0.8)); e.gain.linearRampToValueAtTime(0, at(v, 0.81));
    const og = G(v, 0.35); o2.connect(og);
    o.connect(am); og.connect(am); am.connect(e); e.connect(v.out);
    const sh = burst(v, 0, noiseW, 'bandpass', 2500, 6, 0.2, 0.5, 0.4);
    SWEEP(v, sh.frequency, [[0, 1800], [0.6, 4200]]);
    finish(v);
  }

  function throwSfx() {
    if (!ready) return;
    const v = voice(0.6, 0.7, { rev: 0.08 });
    const b = burst(v, 0, noiseP, 'bandpass', 600, 1.8, 0.04, 0.35, 0.9);
    SWEEP(v, b.frequency, [[0, 2600], [0.4, 450]]);
    thump(v, 0, 130, 60, 0.003, 0.12, 0.6, 'sine');
    const o = OSC(v, 'sine', 500, 0, 0.3);
    SWEEP(v, o.frequency, [[0, 520], [0.3, 180]]);
    const e = G(v); ENV(v, e.gain, 0, 0.01, 0.15, 0.28); o.connect(e); e.connect(v.out);
    finish(v);
  }

  function explosion() {
    if (!ready) return;
    const v = voice(3, 1, { rev: 0.5 });
    // Souffle principal légèrement saturé
    const n = NOISE(v, noiseW, 0, 1.6, 1);
    const lp = F(v, 'lowpass', 6000, 0.7);
    SWEEP(v, lp.frequency, [[0, 7000], [0.15, 1800], [1.5, 260]]);
    const e = G(v); ENV(v, e.gain, 0, 0.002, 1, 1.5);
    const sh = ctx.createWaveShaper(); sh.curve = crunchCurve; v.nodes.push(sh);
    chain(n, lp, e, sh, v.out);
    thump(v, 0, 55, 24, 0.004, 1.6, 1, 'sine');
    thump(v, 0, 120, 40, 0.002, 0.4, 0.7, 'triangle');
    burst(v, 0, noiseB, 'lowpass', 300, 0.7, 0.01, 1.8, 0.9);
    burst(v, 0, noiseW, 'highpass', 2500, 0.6, 0.0005, 0.03, 0.8);
    // Queue de débris crépitants
    grains(v, 0.1, 2.0, 40, 1200, 7000, 0.3, 1.5, 0.025);
    for (let i = 0; i < 8; i++) thump(v, rnd(0.3, 2), rnd(100, 260), 60, 0.001, 0.05, rnd(0.1, 0.25), 'triangle');
    finish(v);
  }

  function splash(s01) {
    if (!ready) return;
    const s = c01(s01);
    const v = voice(1.5, 0.45 + 0.55 * s, { pan: rnd(-0.1, 0.1), rev: 0.15 });
    splashCore(v, s);
    finish(v);
  }

  function uiClick() {
    if (!ready) return;
    const v = voice(0.1, 0.35, { noScale: true });
    const o = OSC(v, 'sine', 1400, 0, 0.05);
    SWEEP(v, o.frequency, [[0, 1700], [0.04, 1100]]);
    const e = G(v); ENV(v, e.gain, 0, 0.001, 0.6, 0.045); o.connect(e); e.connect(v.out);
    burst(v, 0, noiseW, 'highpass', 5000, 0.7, 0.0005, 0.008, 0.3);
    finish(v);
  }

  function slowmoIn() {
    if (!ready) return;
    const v = voice(1.4, 0.9, { noScale: true, rev: 0.4 });
    // « Whoomp » cinématique
    thump(v, 0, 160, 32, 0.01, 0.9, 1, 'sine');
    const n = burst(v, 0, noiseP, 'lowpass', 3000, 2, 0.02, 0.7, 0.8);
    SWEEP(v, n.frequency, [[0, 4000], [0.6, 120]]);
    burst(v, 0, noiseB, 'lowpass', 200, 0.8, 0.05, 0.9, 0.5);
    // Battement de cœur sourd (lub-dub)
    thump(v, 0.32, 70, 40, 0.006, 0.18, 0.75, 'sine');
    thump(v, 0.52, 62, 36, 0.006, 0.22, 0.55, 'sine');
    finish(v);
  }
  function slowmoOut() {
    if (!ready) return;
    const v = voice(0.8, 0.7, { noScale: true, rev: 0.2 });
    const d = 0.55;
    const s = NOISE(v, noiseP, 0, d, 1);
    const hp = F(v, 'bandpass', 200, 1.2);
    SWEEP(v, hp.frequency, [[0, 180], [d, 5000]]);
    const e = G(v); e.gain.setValueAtTime(0.0001, v.t0); e.gain.exponentialRampToValueAtTime(0.9, at(v, d)); e.gain.linearRampToValueAtTime(0, at(v, d + 0.03));
    chain(s, hp, e, v.out);
    const o = OSC(v, 'sine', 40, 0, d + 0.03);
    SWEEP(v, o.frequency, [[0, 38], [d, 140]]);
    const oe = G(v); oe.gain.setValueAtTime(0.0001, v.t0); oe.gain.exponentialRampToValueAtTime(0.6, at(v, d)); oe.gain.linearRampToValueAtTime(0, at(v, d + 0.03));
    o.connect(oe); oe.connect(v.out);
    finish(v);
  }

  // ───────────────────────── musique procédurale ─────────────────────────
  // La mineur, 72 bpm. Progressions i–VI–III–VII et i–iv–VI–V, voicings à voix conduites.
  const BPM = 72, EIGHTH = 60 / BPM / 2, CHORD_STEPS = 16;
  const CH = {
    i: { pad: [57, 60, 64, 69], bass: 33, arp: [69, 72, 76, 79, 81] },
    VI: { pad: [57, 60, 65, 69], bass: 29, arp: [69, 72, 77, 79, 81] },
    III: { pad: [55, 60, 64, 67], bass: 36, arp: [67, 72, 74, 76, 79] },
    VII: { pad: [55, 59, 62, 67], bass: 31, arp: [67, 71, 74, 79, 81] },
    iv: { pad: [57, 62, 65, 69], bass: 38, arp: [69, 74, 77, 81, 84] },
    V: { pad: [56, 59, 64, 68], bass: 40, arp: [68, 71, 76, 80, 83] },
  };
  const PROGS = [['i', 'VI', 'III', 'VII'], ['i', 'VI', 'III', 'VII'], ['i', 'iv', 'VI', 'V'], ['VI', 'III', 'VII', 'i']];
  const ARP_PATTERNS = [
    [0, -1, 1, -1, 2, -1, 3, -1, 2, -1, 1, -1, 3, -1, 4, -1],
    [0, 2, 1, 3, 2, 4, 3, 1, 0, 2, 1, 3, 2, 4, 3, 1],
    [0, -1, -1, 2, -1, -1, 4, -1, 3, -1, -1, 1, -1, -1, 2, -1],
    [4, -1, 3, -1, 2, -1, 1, -1, 0, -1, 1, -1, 2, -1, 3, -1],
  ];

  function startMusic() {
    if (!ready || music) return;
    const t = now() + 0.05;
    const m = { sess: gain(0), drones: [], nodes: [], step: 0, next: t, chordIdx: 0, prog: PROGS[0], section: 0, arpPat: ARP_PATTERNS[0], arpOn: false, bassOn: false, timer: 0 };
    m.sess.connect(musicBus);
    m.sess.gain.setValueAtTime(0, t); m.sess.gain.linearRampToValueAtTime(1, t + 3);
    // Écho (pour les notes pincées)
    m.delay = ctx.createDelay(2); m.delay.delayTime.value = EIGHTH * 3;
    m.fb = gain(0.32); m.dlp = biq('lowpass', 2200, 0.5); m.dOut = gain(0.35);
    m.delay.connect(m.dlp); m.dlp.connect(m.fb); m.fb.connect(m.delay); m.dlp.connect(m.dOut); m.dOut.connect(m.sess);
    m.revSend = gain(0.6); m.sess.connect(m.revSend); m.revSend.connect(revIn);
    // Bourdon chaud continu (La1 + Mi2) avec filtre qui respire
    m.droneLP = biq('lowpass', 420, 0.6); m.droneG = gain(0.07);
    const dl = ctx.createOscillator(); dl.frequency.value = 0.05; const dlg = gain(160);
    dl.connect(dlg); dlg.connect(m.droneLP.frequency); dl.start(t);
    const dnotes = [[33, 'triangle', 1], [33, 'sawtooth', 0.25], [40, 'sine', 0.6], [45, 'sine', 0.3]];
    for (let i = 0; i < dnotes.length; i++) {
      const o = ctx.createOscillator(); o.type = dnotes[i][1]; o.frequency.value = mtof(dnotes[i][0]);
      o.detune.value = musicDetune + (i === 1 ? 6 : 0);
      const g = gain(dnotes[i][2]); o.connect(g); g.connect(m.droneLP); o.start(t);
      m.drones.push(o); m.nodes.push(o, g);
    }
    m.droneLP.connect(m.droneG); m.droneG.connect(m.sess);
    m.nodes.push(dl, dlg, m.droneLP, m.droneG, m.delay, m.fb, m.dlp, m.dOut, m.revSend);
    m.lfo = dl;
    music = m;
    if (offline) schedule(ctx.length / ctx.sampleRate);
    else m.timer = setInterval(() => { try { schedule(LOOKAHEAD); } catch (e) { /* ignore */ } }, TICK_MS);
    schedule(LOOKAHEAD);
  }

  function schedule(ahead) {
    const m = music;
    if (!m || !ctx) return;
    const t = now();
    if (m.next < t - 0.2) m.next = t + 0.05; // rattrapage après une mise en veille : pas de rafale
    const horizon = t + ahead;
    while (m.next < horizon) {
      const st = m.step % CHORD_STEPS;
      if (st === 0) {
        if (m.chordIdx % 4 === 0) {
          // Nouvelle section : évolution lente
          m.section++;
          m.prog = m.section > 2 && R() < 0.35 ? pick(PROGS) : PROGS[0];
          m.arpOn = m.section >= 2 && R() < 0.85;
          m.bassOn = m.section >= 3 && R() < 0.8;
          m.arpPat = pick(ARP_PATTERNS);
        }
        if (m.section === 1 && m.chordIdx === 2) { m.arpOn = true; m.arpPat = ARP_PATTERNS[2]; } // entrée douce
        const name = m.prog[m.chordIdx % 4];
        m.chord = CH[name];
        padChord(m, m.chord, m.next, CHORD_STEPS * EIGHTH);
        if (m.bassOn) bassNote(m, m.chord.bass + 12, m.next, CHORD_STEPS * EIGHTH);
        m.chordIdx++;
      }
      if (m.arpOn && m.chord) {
        const k = m.arpPat[st];
        if (k >= 0 && R() > 0.12) pluck(m, m.chord.arp[k] + (R() < 0.08 ? 12 : 0), m.next, st % 4 === 0 ? 1 : 0.7);
      }
      m.next += EIGHTH;
      m.step++;
    }
  }

  function mvoice() {
    const nodes = [];
    return {
      nodes,
      add(n) { nodes.push(n); return n; },
      done(src) { src.onended = () => { for (let i = 0; i < nodes.length; i++) { try { nodes[i].disconnect(); } catch (e) { /* ignore */ } } }; },
    };
  }
  function padChord(m, ch, t, len) {
    const att = 2.2, rel = 2.6, end = t + len + rel;
    const mv = mvoice();
    const lp = mv.add(biq('lowpass', 900, 0.4));
    lp.frequency.setValueAtTime(600, t);
    lp.frequency.linearRampToValueAtTime(rnd(1100, 1700), t + len * 0.6);
    lp.frequency.linearRampToValueAtTime(700, end);
    const env = mv.add(gain(0));
    env.gain.setValueAtTime(0, t);
    env.gain.linearRampToValueAtTime(1, t + att);
    env.gain.setValueAtTime(1, t + len);
    env.gain.linearRampToValueAtTime(0, end);
    lp.connect(env); env.connect(m.sess);
    let last = null;
    const notes = ch.pad.slice();
    if (R() < 0.3) notes.push(notes[notes.length - 1] + (R() < 0.5 ? 2 : 3)); // couleur (9e / 11e)
    for (let i = 0; i < notes.length; i++) {
      const pan = mv.add(ctx.createStereoPanner()); pan.pan.value = (i / (notes.length - 1) - 0.5) * 0.9;
      const g = mv.add(gain(0.035));
      for (let k = 0; k < 2; k++) {
        const o = mv.add(ctx.createOscillator());
        o.type = k ? 'sawtooth' : 'triangle';
        o.frequency.value = mtof(notes[i]);
        o.detune.value = musicDetune + (k ? 7 : -7) + rnd(-3, 3);
        o.connect(g); o.start(t); o.stop(end + 0.05); last = o;
      }
      g.connect(pan); pan.connect(lp);
    }
    mv.done(last);
  }
  function bassNote(m, midi, t, len) {
    const mv = mvoice();
    const o = mv.add(ctx.createOscillator()); o.type = 'sine'; o.frequency.value = mtof(midi); o.detune.value = musicDetune;
    const o2 = mv.add(ctx.createOscillator()); o2.type = 'triangle'; o2.frequency.value = mtof(midi); o2.detune.value = musicDetune + 4;
    const g = mv.add(gain(0)); const lp = mv.add(biq('lowpass', 400, 0.5));
    g.gain.setValueAtTime(0, t); g.gain.linearRampToValueAtTime(0.09, t + 0.4); g.gain.setTargetAtTime(0.05, t + 0.4, 1.5);
    g.gain.setValueAtTime(0.05, t + len - 0.1); g.gain.linearRampToValueAtTime(0, t + len + 0.6);
    o.connect(lp); o2.connect(lp); lp.connect(g); g.connect(m.sess);
    o.start(t); o2.start(t); o.stop(t + len + 0.7); o2.stop(t + len + 0.7);
    mv.done(o);
  }
  function pluck(m, midi, t, vel) {
    const mv = mvoice();
    const f = mtof(midi);
    const o = mv.add(ctx.createOscillator()); o.type = 'triangle'; o.frequency.value = f; o.detune.value = musicDetune;
    const o2 = mv.add(ctx.createOscillator()); o2.type = 'sine'; o2.frequency.value = f * 2; o2.detune.value = musicDetune + 3;
    const g2 = mv.add(gain(0.3));
    const lp = mv.add(biq('lowpass', 3000, 1.5));
    lp.frequency.setValueAtTime(3200, t); lp.frequency.exponentialRampToValueAtTime(500, t + 0.5);
    const e = mv.add(gain(0));
    e.gain.setValueAtTime(0, t); e.gain.linearRampToValueAtTime(0.07 * vel, t + 0.004);
    e.gain.exponentialRampToValueAtTime(0.0005, t + 1.1); e.gain.linearRampToValueAtTime(0, t + 1.12);
    const pan = mv.add(ctx.createStereoPanner()); pan.pan.value = rnd(-0.5, 0.5);
    o.connect(lp); o2.connect(g2); g2.connect(lp); lp.connect(e); e.connect(pan); pan.connect(m.sess); pan.connect(m.delay);
    o.start(t); o2.start(t); o.stop(t + 1.15); o2.stop(t + 1.15);
    mv.done(o);
  }

  function stopMusic() {
    if (!ready || !music) return;
    const m = music; music = null;
    if (m.timer) clearInterval(m.timer);
    const t = now();
    m.sess.gain.cancelScheduledValues(t);
    m.sess.gain.setValueAtTime(m.sess.gain.value, t);
    m.sess.gain.linearRampToValueAtTime(0, t + 1.5);
    for (let i = 0; i < m.drones.length; i++) { try { m.drones[i].stop(t + 1.6); } catch (e) { /* ignore */ } }
    try { m.lfo.stop(t + 1.6); } catch (e) { /* ignore */ }
    m.drones[0].onended = () => {
      for (let i = 0; i < m.nodes.length; i++) { try { m.nodes[i].disconnect(); } catch (e) { /* ignore */ } }
      setTimeout(() => { try { m.sess.disconnect(); } catch (e) { /* ignore */ } }, 4000);
    };
  }

  function stats() {
    return { ready, state: ctx ? ctx.state : 'locked', voices: voices.length, beam: !!beam, music: !!music, timeScale,
      longestVoiceLeft: ctx && voices.length ? +Math.max.apply(null, voices.map((v) => v.end - ctx.currentTime)).toFixed(2) : 0 };
  }

  // Toutes les méthodes publiques sont protégées : jamais d'exception vers le jeu.
  const api = {
    unlock, setMuted, setVolume, setTimeScale, update, impact, ouch, whoosh, boom, jump, land, footstep,
    punch, shockwave, beamStart, beamStop, grab, throwSfx, explosion, splash, uiClick, slowmoIn, slowmoOut,
    startMusic, stopMusic, stats,
  };
  const safe = {};
  for (const k of Object.keys(api)) {
    const fn = api[k];
    safe[k] = function () {
      try { return fn.apply(null, arguments); } catch (e) {
        if (typeof console !== 'undefined' && console.warn) console.warn('[audio] ' + k + ' :', e && e.message);
        return undefined;
      }
    };
  }
  return safe;
}
