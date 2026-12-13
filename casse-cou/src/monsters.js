// CASSE-COU — monstres : créatures minérales humanoïdes que le héros combat.
// Chaque monstre est un Character (style 'monster') ajouté à game.chars (physique, contacts, rendu
// pris en charge par la boucle existante) mais PAS à game.npcs (aucune logique de mannequin).
// IA : rôder -> traquer (< 60 m) -> charger -> télégraphe (bras levés) -> frappe -> récupération.
import * as THREE from 'three';
import { Character, GRAVITY, PELVIS, CHEST, HEAD, UAL, LAL, UAR, LAR, THL, SHL, THR, SHR } from './character.js';
import { clamp, lerp, smooth, angleLerp } from './util.js';

const KMH = 3.6;
const HP = 100;
const TRACK_R = 60, LOSE_R = 75, MELEE_R = 2.2;
const WINDUP = 0.45, WINDUP_HEAVY = 0.6;
const _v = new THREE.Vector3(), _v2 = new THREE.Vector3(), _v3 = new THREE.Vector3(), _d = new THREE.Vector3(), _n = new THREE.Vector3();
const _hd = new THREE.Vector3(), _des = new THREE.Vector3(), _mp = new THREE.Vector3();
const GLOW = [1, 0.45, 0.12];

// Posture voûtée ajoutée à la pose procédurale (buste penché, tête relevée, bras écartés et avancés, genoux fléchis)
const HUNCH = [
  [CHEST, 0, 0.3], [HEAD, 0, -0.24],
  [UAL, 0, -0.14], [UAL, 2, 0.22], [UAR, 0, -0.14], [UAR, 2, -0.22], [LAL, 0, -0.25], [LAR, 0, -0.25],
  [THL, 0, -0.14], [THR, 0, -0.14], [SHL, 0, 0.24], [SHR, 0, 0.24],
];
const baseUpdatePose = Character.prototype.updatePose;
function hunchedUpdatePose(dt) {
  // retire l'offset de l'image précédente, laisse la pose de base s'intégrer, puis le réapplique
  const k0 = this._hunchK || 0;
  if (k0) { for (const [i, j, v] of HUNCH) this.cur[i * 3 + j] -= v * k0; this.pelvisY += 0.04 * k0; }
  baseUpdatePose.call(this, dt);
  const k = this.loco === 'ground' ? 1 : 0.4;
  for (const [i, j, v] of HUNCH) this.cur[i * 3 + j] += v * k;
  this.pelvisY -= 0.04 * k;
  this._hunchK = k;
}

export class Monsters {
  constructor(game) {
    this.game = game;
    this.list = [];
    this.enabled = true;
    this.maxAlive = game.quality === 'high' ? 4 : 3;
    this.wave = 0; this.pending = 0; this.spawnT = 8; this.kills = 0;
    this.t = 0;
    // slots libres : bits de ragdoll 1<<(4+slot), slot 0..11 (16 bits de groupe Rapier).
    // héros = 0, mannequins = 1..n ; les monstres prennent 11, 10, ... ; au-delà ils partagent le 11
    // (leurs ragdolls ne se heurtent alors pas entre eux, mais heurtent héros, mannequins, monde, objets).
    this.slotPool = [];
    for (let s = 11; s > game.npcs.length; s--) this.slotPool.push(s);
    if (!this.slotPool.length) this.slotPool.push(11);
  }

  get aliveCount() { let n = 0; for (const m of this.list) if (!m.mai.dead) n++; return n; }

  // -------------------------------------------------------------------------
  // Apparition / retrait
  // -------------------------------------------------------------------------
  pickSlot() {
    const used = new Set(this.list.map((m) => m.slot));
    return this.slotPool.find((s) => !used.has(s)) ?? this.slotPool[0];
  }

  findSpawn(out) {
    const g = this.game, w = g.world, h = g.hero;
    const camFwd = _v2.set(Math.sin(g.cam.yaw), 0, Math.cos(g.cam.yaw));
    let best = null, bestScore = -1e9;
    for (let k = 0; k < 16; k++) {
      const a = Math.random() * Math.PI * 2, r = 35 + Math.random() * 35;
      const x = h.pos.x + Math.cos(a) * r, z = h.pos.z + Math.sin(a) * r;
      if (Math.abs(x) > 320 || Math.abs(z) > 320 || w.waterAt(x, z)) continue;
      const ny = w.normalAt(x, z, _n).normalize().y;
      if (ny < 0.8) continue;
      // hors champ de préférence (derrière la caméra), loin des autres monstres
      let score = -(Math.cos(a) * camFwd.x + Math.sin(a) * camFwd.z) * 2;
      for (const m of this.list) if (Math.hypot(m.pos.x - x, m.pos.z - z) < 8) score -= 3;
      if (score > bestScore) { bestScore = score; best = out.set(x, w.heightAt(x, z), z); }
    }
    return best;
  }

  spawn() {
    const g = this.game;
    const ground = this.findSpawn(new THREE.Vector3());
    if (!ground) return null;
    const p = ground.clone(); p.y -= 1.6; // émerge du sol
    const m = new Character({ scene: g.scene, physics: g.physics, RAPIER: g.RAPIER, world: g.world, style: 'monster', slot: this.pickSlot(), position: p });
    m.monster = true;
    m.updatePose = hunchedUpdatePose;
    m.loco = 'ground';
    m.activeCol.setEnabled(false); // pas de collision pendant l'émergence
    const toHero = _v.copy(g.hero.pos).sub(ground);
    m.yaw = Math.atan2(toHero.x, toHero.z);
    m.ai = { voice: 0.02, state: 'monster' }; // compatibilité avec handleContacts / onNpcLaunched
    m.mai = {
      state: 'emerge', t: 1.3, hp: HP, stagger: 0, dead: false, deadT: 0, downT: 0,
      ground, target: ground.clone(), atkCd: 1.0, chargeCd: 2 + Math.random() * 3, heavy: false, strikes: 0,
      hitKeys: new Map(), sfxT: 0, stepPh: 0, farT: 0,
    };
    this.list.push(m);
    g.chars.push(m);
    // effets d'apparition
    const nrm = g.world.normalAt(ground.x, ground.z, new THREE.Vector3()).normalize();
    g.fx.crater(ground, nrm, 3.6);
    g.fx.ring(ground, 0.4, 7, 0.9, 0.8, 0xff6a2a, true);
    g.fx.dust(ground, 1.2, [0.33, 0.29, 0.31]);
    g.fx.sparks(_v.copy(ground).setY(ground.y + 0.3), 24, GLOW, 7);
    g.fx.flashAt(ground, 14, 0xff5a20);
    const d = ground.distanceTo(g.hero.pos);
    g.audio.impact(clamp(1 - d / 90, 0.15, 0.9), 'rock');
    return m;
  }

  remove(m) {
    const g = this.game;
    if (g.held && g.held.kind === 'npc' && g.held.ch === m) g.dropHeld();
    if (g.aimTarget && g.aimTarget.ch === m) g.aimTarget = null;
    m.dispose();
    let i = this.list.indexOf(m); if (i >= 0) this.list.splice(i, 1);
    i = g.chars.indexOf(m); if (i >= 0) g.chars.splice(i, 1);
  }

  clear() { for (const m of [...this.list]) this.remove(m); this.pending = 0; }

  // -------------------------------------------------------------------------
  // Dégâts
  // -------------------------------------------------------------------------
  // amount : points de vie ; dir : sens de la poussée (monde) ; source : 'punch'|'blast'|'beam'|'prop'|'body'|'impact'|...
  // Renvoie true si le coup a tué le monstre.
  damage(m, amount, dir, source = 'hit') {
    if (!m || !m.monster || !m.mai || m.mai.dead || m.mai.state === 'emerge' || !(amount > 0)) return false;
    const g = this.game, ai = m.mai;
    ai.hp -= amount; ai.stagger += amount;
    const d = _d.copy(dir || _v.set(0, 0, 1)); if (d.lengthSq() < 1e-6) d.set(0, 0, 1); d.normalize();
    const at = m.mode === 'ragdoll' ? m.pivW[CHEST] : _v3.copy(m.pos).setY(m.pos.y + 0.55);
    if (this.t - ai.sfxT > 0.12) {
      ai.sfxT = this.t;
      g.fx.sparks(at, clamp(amount, 6, 30), GLOW, 5 + amount * 0.15);
      g.audio.impact(clamp(amount / 40, 0.15, 1), 'rock');
    }
    if (ai.hp <= 0) { this.kill(m, d, amount); return true; }
    if (m.mode === 'ragdoll') {
      m.applyRagImpulse(_v.copy(d).multiplyScalar(74 * Math.min(amount, 40) * 0.5), CHEST);
    } else if (amount >= 24 || ai.stagger >= 40) {
      this.knockDown(m, d, amount);
    } else if (m.mode === 'anim') {
      m.flinch(d, clamp(amount / 20, 0.2, 1));
      m.vel.x += d.x * amount * 0.08; m.vel.z += d.z * amount * 0.08;
      // un coup franc pendant le télégraphe interrompt l'attaque
      if (ai.state === 'windup' && amount >= 10) { ai.state = 'recover'; ai.t = 0.5; m.action = null; }
    }
    void source;
    return false;
  }

  knockDown(m, d, amount) {
    const ai = m.mai;
    const imp = _v.copy(d); imp.y = Math.max(imp.y, 0.3);
    imp.multiplyScalar(74 * clamp(amount * 0.6, 8, 30));
    m.action = null;
    m.goRagdoll(m.vel, { strength: 0.4, impulse: imp, at: CHEST });
    ai.stagger = 0; ai.state = 'down'; ai.downT = 0;
    this.game.audio.impact(0.9, 'rock');
  }

  kill(m, d, amount) {
    const g = this.game, ai = m.mai;
    ai.dead = true; ai.deadT = 0; ai.state = 'dead'; ai.hp = 0;
    this.kills++;
    const imp = _v.copy(d); imp.y = Math.max(imp.y, 0.25);
    imp.multiplyScalar(74 * clamp(amount * 0.5, 6, 25));
    m.action = null;
    if (m.mode === 'ragdoll') m.applyRagImpulse(imp, CHEST);
    else m.goRagdoll(m.vel, { strength: 0.15, impulse: imp, at: CHEST });
    const p = m.pivW[CHEST];
    g.fx.flashAt(p, 10, 0xff5a20);
    g.fx.sparks(p, 30, GLOW, 9);
    g.audio.impact(1, 'rock');
    g.cam.shake = Math.max(g.cam.shake, 0.3);
  }

  // dissolution : explosion d'énergie puis retrait propre (ragdoll, corps cinématique, mesh)
  dissolve(m) {
    const g = this.game;
    const p = _v.copy(m.pivW[CHEST]);
    const gp = _v2.set(p.x, g.world.heightAt(p.x, p.z), p.z);
    g.fx.energyBurst(p, 60);
    g.fx.sparks(p, 40, GLOW, 9);
    g.fx.dust(gp, 0.8, [0.3, 0.27, 0.32]);
    g.fx.ring(gp, 0.3, 4.5, 0.6, 0.7, 0xff6a2a, true);
    g.fx.flashAt(p, 16, 0xff6a2a);
    g.audio.impact(0.6, 'rock');
    this.remove(m);
  }

  // anti double-compte : une même source ne touche un monstre qu'une fois par `cd` secondes
  hitOnce(m, key, cd) {
    const last = m.mai.hitKeys.get(key);
    if (last !== undefined && this.t - last < cd) return false;
    m.mai.hitKeys.set(key, this.t);
    return true;
  }

  // ---- hooks appelés par game.js ----
  // coup de poing du héros (mêmes center/reach/fwd/power que doPunch). Renvoie true si un monstre est touché.
  onPunch(center, reach, fwd, power) {
    const h = this.game.hero;
    let hit = false;
    for (const m of this.list) {
      const p = m.mode === 'ragdoll' ? m.pivW[CHEST] : m.pos;
      if (p.distanceTo(center) > reach + 0.35) continue;
      const dir = _v2.copy(p).sub(h.pos).setY(0).normalize().multiplyScalar(0.8).add(fwd).normalize();
      dir.y += 0.3;
      if (m.mai.dead) { if (m.mode === 'ragdoll') m.applyRagImpulse(dir.multiplyScalar(74 * power * 0.6), CHEST); }
      else this.damage(m, power * 1.1, dir, 'punch');
      hit = true;
    }
    return hit;
  }

  // souffle radial (onde de choc, atterrissage lourd, explosion de baril)
  onRadial(p, radius, strength, upward) {
    for (const m of this.list) {
      const q = m.mode === 'ragdoll' ? m.pivW[PELVIS] : m.pos;
      const d = q.distanceTo(p);
      if (d > radius) continue;
      const k = 1 - d / radius;
      const dir = _v2.copy(q).sub(p); dir.y = 0;
      if (dir.lengthSq() < 1e-4) dir.set(1, 0, 0);
      dir.normalize(); dir.y = 0.5 + upward * 0.6;
      if (m.mai.dead) { if (m.mode === 'ragdoll') m.applyRagImpulse(dir.multiplyScalar(74 * strength * k * 0.5), PELVIS); }
      else this.damage(m, strength * k * 1.5, dir, 'blast');
    }
  }

  // rayon : dégâts continus (le cumul finit par renverser le monstre)
  onBeam(m, dir, dt, seg) {
    if (!m || !m.monster) return;
    if (m.mai.dead) { if (m.mode === 'ragdoll') m.applyRagImpulse(_v.copy(dir).multiplyScalar(74 * 30 * dt), seg ?? CHEST); return; }
    this.damage(m, 45 * dt, dir, 'beam');
    if (m.mode === 'ragdoll') m.applyRagImpulse(_v.copy(dir).multiplyScalar(74 * 25 * dt), seg ?? CHEST);
  }

  // un membre du ragdoll d'un monstre heurte quelque chose (s = 0..1, cf. handleContacts)
  onRagdollImpact(m, s) {
    if (!m || !m.monster || s < 0.3) return;
    if (!this.hitOnce(m, 'contact', 0.3)) return;
    this.damage(m, s * 35, m.ragdollVelocity(_v).negate(), 'impact');
  }

  // collider -> { m, seg } (pour game.raycast)
  rayHit(handle) {
    for (const m of this.list) {
      if (m.capsule.handle === handle || m.ball.handle === handle) return { m, seg: undefined };
      if (m.bodies && m.colliderToSeg.has(handle)) return { m, seg: m.colliderToSeg.get(handle) };
    }
    return null;
  }

  // -------------------------------------------------------------------------
  // Boucle
  // -------------------------------------------------------------------------
  update(dt) {
    if (dt <= 0) return;
    this.t += dt;
    const g = this.game;
    // vagues
    if (this.enabled) {
      if (this.pending === 0 && this.list.length === 0) {
        this.wave++;
        this.pending = Math.min(this.maxAlive, 1 + this.wave);
        this.spawnT = this.wave === 1 ? Math.max(this.spawnT, 6) : 7;
        this.waveAnnounced = false;
        if (this.wave > 1) g.ui.toast(`Vague ${this.wave - 1} repoussée !`);
      }
      this.spawnT -= dt;
      if (this.pending > 0 && this.spawnT <= 0 && this.aliveCount < this.maxAlive && g.hero.mode !== 'getup') {
        if (this.spawn()) {
          this.pending--;
          if (!this.waveAnnounced) { this.waveAnnounced = true; g.ui.toast(`Vague ${this.wave} : des monstres approchent`); }
        }
        this.spawnT = 1.5 + Math.random() * 1.5;
      }
    }
    for (const m of [...this.list]) this.updateOne(m, dt);
    this.proximityHits();
    // séparation : les capsules des personnages ne se bloquent pas entre elles
    for (let i = 0; i < this.list.length; i++) {
      const a = this.list[i]; if (a.mode !== 'anim') continue;
      for (let j = i + 1; j < this.list.length; j++) {
        const b = this.list[j]; if (b.mode !== 'anim') continue;
        const dx = b.pos.x - a.pos.x, dz = b.pos.z - a.pos.z, d = Math.hypot(dx, dz);
        if (d < 1.8 && d > 1e-3) { const k = (1.8 - d) * 2 / d; a.vel.x -= dx * k; a.vel.z -= dz * k; b.vel.x += dx * k; b.vel.z += dz * k; }
      }
    }
    // pulsation des fissures (matériau partagé par tous les monstres)
    const mat = this.list.length && this.list[0].mesh.material;
    if (mat && mat.userData.uGlow) mat.userData.uGlow.value = 0.85 + 0.25 * Math.sin(this.t * 2.3) + 0.1 * Math.sin(this.t * 7.1);
  }

  updateOne(m, dt) {
    const g = this.game, ai = m.mai, h = g.hero, w = g.world;
    if (m.mode !== 'anim') m._hunchK = 0; // la pose sera réinitialisée (ragdoll / relevé)
    for (const [k, t] of ai.hitKeys) if (this.t - t > 2) ai.hitKeys.delete(k);
    ai.stagger = Math.max(0, ai.stagger - 12 * dt);

    if (ai.dead) {
      ai.deadT += dt;
      if (m.mode === 'ragdoll') m.ragStrength = Math.min(m.ragStrength, 0.04); // ragdoll mou
      if (ai.deadT > 2.6 && (!m.held || ai.deadT > 6) && m.mode === 'ragdoll') this.dissolve(m);
      else if (m.mode !== 'ragdoll' && ai.deadT > 0.1) this.dissolve(m);
      return;
    }

    if (m.mode === 'ragdoll') {
      ai.downT += dt;
      if (!m.held && ai.downT > 1.2 && m.readyToRecover()) m.forceRecover();
      return;
    }
    if (m.mode === 'getup') { ai.state = 'recover'; ai.t = 0.4; return; }

    // émergence : remonte du sol à travers la terre
    if (ai.state === 'emerge') {
      ai.t -= dt;
      const u = clamp(1 - ai.t / 1.3, 0, 1);
      const gy = w.heightAt(ai.ground.x, ai.ground.z);
      m.teleport(_v.set(ai.ground.x, gy - 1.6 + (1.6 + 0.95) * (1 - (1 - u) * (1 - u)), ai.ground.z));
      if (Math.random() < dt * 10) g.fx.dust(_v2.set(ai.ground.x, gy, ai.ground.z), 0.35, [0.33, 0.29, 0.31]);
      if (ai.t <= 0) { m.activeCol.setEnabled(true); m.grounded = true; ai.state = 'prowl'; ai.t = 0; }
      return;
    }

    const hp = h.pos;
    const toHero = _v.copy(hp).sub(m.pos); const dy = toHero.y; toHero.y = 0;
    const dHero = toHero.length();
    const heroDir = dHero > 1e-3 ? _hd.copy(toHero).multiplyScalar(1 / dHero) : _hd.set(Math.sin(m.yaw), 0, Math.cos(m.yaw));
    const heroOk = h.mode === 'anim';
    ai.t -= dt; ai.atkCd -= dt; ai.chargeCd -= dt;
    const desired = _des.set(0, 0, 0);
    let speed = 0, face = false, turn = 4;

    // trop loin : on le recycle plus près
    if (dHero > 160) { ai.farT += dt; if (ai.farT > 8) { this.remove(m); this.pending++; return; } } else ai.farT = 0;

    switch (ai.state) {
      case 'prowl': {
        if (dHero < TRACK_R) { ai.state = 'hunt'; break; }
        const d = _n.copy(ai.target).sub(m.pos); d.y = 0;
        if (d.length() < 1.5 || ai.t < 0) {
          for (let k = 0; k < 6; k++) {
            const a = Math.random() * 6.28, r = 6 + Math.random() * 20;
            const x = m.pos.x + Math.cos(a) * r, z = m.pos.z + Math.sin(a) * r;
            if (!w.waterAt(x, z)) { ai.target.set(x, 0, z); break; }
          }
          ai.t = 10;
        } else { desired.copy(d.normalize()); speed = 1.0; }
        break;
      }
      case 'hunt': {
        if (dHero > LOSE_R) { ai.state = 'prowl'; ai.t = 0; break; }
        face = dHero < 6;
        if (!heroOk) { if (dHero > 3.2) { desired.copy(heroDir); speed = 1.6; } break; } // héros à terre : il rôde autour
        if (dHero > 7 && dHero < 18 && ai.chargeCd <= 0 && Math.abs(dy) < 2.5) {
          ai.state = 'charge'; ai.t = 2.2; g.audio.whoosh(0.35); break;
        }
        if (dHero < MELEE_R && ai.atkCd <= 0 && Math.abs(dy) < 1.8) { this.startWindup(m, (ai.strikes % 3) === 2); break; }
        if (dHero > 1.8) { desired.copy(heroDir); speed = dHero < 4 ? 1.5 : 2.4; }
        break;
      }
      case 'charge': {
        desired.copy(heroDir); speed = 6.8; turn = 2.2;
        if (!heroOk || ai.t < 0) { ai.state = 'hunt'; ai.chargeCd = 5 + Math.random() * 3; break; }
        if (dHero < MELEE_R + 0.6 && Math.abs(dy) < 1.8) { ai.chargeCd = 6 + Math.random() * 3; this.startWindup(m, true); }
        break;
      }
      case 'windup': {
        face = true; turn = 10;
        if (ai.t <= 0) {
          ai.state = 'strike'; ai.t = 0.08;
          ai.strikeSide = !ai.strikeSide;
          m.startAction(ai.strikeSide ? 'punchR' : 'punchL', 0.36);
          g.audio.whoosh(ai.heavy ? 0.8 : 0.5);
        }
        break;
      }
      case 'strike': {
        face = true;
        if (ai.t <= 0) { this.resolveStrike(m, dHero, dy, heroDir); ai.state = 'recover'; ai.t = ai.heavy ? 0.8 : 0.55; ai.atkCd = 0.7; ai.strikes++; }
        break;
      }
      case 'recover': default: {
        face = dHero < 8;
        if (ai.t <= 0) ai.state = dHero < LOSE_R ? 'hunt' : 'prowl';
        break;
      }
    }

    // ne marche pas dans le lac
    if (speed > 0 && w.waterAt(m.pos.x + desired.x * 1.5, m.pos.z + desired.z * 1.5)) speed = 0;
    const tx = desired.x * speed, tz = desired.z * speed;
    const acc = ai.state === 'charge' ? 2.5 : ai.state === 'windup' ? 8 : 4;
    m.vel.x = lerp(m.vel.x, tx, smooth(acc, dt)); m.vel.z = lerp(m.vel.z, tz, smooth(acc, dt));
    m.vel.y -= GRAVITY * dt;
    const hv = Math.hypot(m.vel.x, m.vel.z);
    if (face) m.yaw = angleLerp(m.yaw, Math.atan2(heroDir.x, heroDir.z), smooth(turn, dt));
    else if (hv > 0.3) m.yaw = angleLerp(m.yaw, Math.atan2(m.vel.x, m.vel.z), smooth(turn, dt));
    m.move(dt);
    m.loco = m.grounded ? 'ground' : 'air';
    const rel = Math.atan2(heroDir.x, heroDir.z) - m.yaw;
    m.lookYaw = dHero < 25 ? clamp(Math.atan2(Math.sin(rel), Math.cos(rel)), -0.8, 0.8) : 0;
    if (m.pos.y < w.heightAt(m.pos.x, m.pos.z) - 4) m.teleport(_n.set(m.pos.x, w.heightAt(m.pos.x, m.pos.z) + 1.5, m.pos.z));

    // pas lourds : son sourd, poussière et légère secousse à proximité
    const ph = Math.floor(m.phase / Math.PI);
    if (ph !== ai.stepPh) {
      ai.stepPh = ph;
      if (m.grounded && hv > 0.7 && dHero < 40) {
        const run = clamp(hv / 6, 0, 1);
        g.audio.impact(clamp((0.32 + 0.3 * run) * (1 - dHero / 40), 0.04, 0.6), 'ground');
        if (dHero < 10) g.cam.shake = Math.max(g.cam.shake, (0.05 + 0.12 * run) * (1 - dHero / 10));
        if (run > 0.5 && g.quality !== 'low') g.fx.dust(_n.set(m.pos.x, m.feetY(), m.pos.z), 0.15);
      }
    }
  }

  startWindup(m, heavy) {
    const ai = m.mai, g = this.game;
    ai.state = 'windup'; ai.heavy = heavy; ai.t = heavy ? WINDUP_HEAVY : WINDUP;
    m.startAction('slam', ai.t + 0.1); // bras levés : télégraphe lisible
    g.fx.flashAt(_v.copy(m.pos).setY(m.pos.y + 0.2), heavy ? 8 : 4, 0xff6a2a);
  }

  resolveStrike(m, dHero, dy, heroDir) {
    const g = this.game, h = g.hero, ai = m.mai;
    const fwd = _n.set(Math.sin(m.yaw), 0, Math.cos(m.yaw));
    const ahead = heroDir.dot(fwd);
    const hitPoint = _v.copy(m.pos).addScaledVector(fwd, 1.4); hitPoint.y = g.world.heightAt(hitPoint.x, hitPoint.z);
    if (ai.heavy) {
      g.fx.dust(hitPoint, 0.7, [0.33, 0.29, 0.31]);
      g.fx.ring(hitPoint, 0.3, 3.5, 0.45, 0.6, 0xff6a2a, true);
      g.cam.shake = Math.max(g.cam.shake, clamp(0.5 - dHero / 30, 0.1, 0.5));
    }
    if (h.mode !== 'anim' || dHero > MELEE_R + 0.4 || Math.abs(dy) > 1.8 || ahead < 0.35) return; // esquivé
    const dir = _v2.copy(heroDir);
    if (ai.heavy) {
      // coup lourd : le héros part en ragdoll (sans que son vol de retour ne blesse aussitôt le monstre)
      this.hitOnce(m, 'hero', 0);
      const v = _v3.copy(h.vel).addScaledVector(dir, 11); v.y = 5.5;
      const spin = new THREE.Vector3(-dir.z, 0, dir.x).multiplyScalar(6);
      h.goRagdoll(v, { strength: 0.3, spin, impulse: dir.clone().multiplyScalar(74 * 4).setY(74 * 2), at: CHEST });
      const kmh = v.length() * KMH;
      g.beginCrash(kmh, 'crash');
      g.ui.ouch(Math.round(kmh), 'crash');
      g.dropHeld(); g.setBeam(false);
      g.audio.impact(1, 'body'); g.audio.ouch(0.15, 0.9);
      g.fx.dust(_v.copy(h.pos), 0.6);
      g.cam.shake = Math.max(g.cam.shake, 0.75);
      g.triggerSlowmo(0.45);
      if (g.vibrate) g.vibrate(120);
    } else {
      g.heroFlinch(dir, 0.85, 14);
      g.cam.shake = Math.max(g.cam.shake, 0.35);
      if (g.vibrate) g.vibrate(40);
    }
    g.fx.sparks(_v.copy(h.pos).setY(h.pos.y + 0.4), 12, GLOW, 6);
  }

  // impacts par proximité : objets lancés, héros en vol rapide ou en ragdoll, mannequins projetés
  proximityHits() {
    const g = this.game, h = g.hero;
    const heroFast = h.mode === 'anim' && h.vel.length() > 9;
    const heroRag = h.mode === 'ragdoll' && h.ragSpeed > 6;
    for (const m of this.list) {
      if (m.mai.dead || m.mai.state === 'emerge') continue;
      const mp = _mp.copy(m.mode === 'ragdoll' ? m.pivW[CHEST] : m.pos); if (m.mode !== 'ragdoll') mp.y += 0.3;
      // héros
      if (heroFast || heroRag) {
        const hp = h.mode === 'ragdoll' ? h.pivW[PELVIS] : h.pos;
        if (hp.distanceTo(mp) < 1.6 && this.hitOnce(m, 'hero', 0.6)) {
          const v = h.mode === 'ragdoll' ? h.ragdollVelocity(_v) : _v.copy(h.vel);
          const sp = v.length();
          this.damage(m, sp * 1.1, v, 'body');
          g.audio.impact(clamp(sp / 30, 0.3, 1), 'body');
          if (sp > 20) g.triggerSlowmo(0.5);
        }
      }
      // objets rapides
      for (const pr of g.world.props) {
        if (!pr.alive) continue;
        const lv = pr.body.linvel(), sp = Math.hypot(lv.x, lv.y, lv.z);
        if (sp < 8) continue;
        const t = pr.body.translation();
        if (_v.set(t.x, t.y, t.z).distanceTo(mp) > pr.radius + 0.8) continue;
        if (!this.hitOnce(m, pr, 0.5)) continue;
        this.damage(m, sp * Math.min(1.5, pr.mass / 60) * 0.9, _v2.set(lv.x, lv.y, lv.z), 'prop');
        if (pr.kind === 'explosive' && g.explode) g.explode(pr);
      }
      // mannequins projetés
      for (const o of g.npcs) {
        if (o.mode !== 'ragdoll' || o.ragSpeed < 9) continue;
        if (o.pivW[PELVIS].distanceTo(mp) < 1.3 && this.hitOnce(m, o, 0.6)) this.damage(m, o.ragSpeed * 0.8, o.ragdollVelocity(_v), 'body');
      }
      // autres monstres projetés
      for (const o of this.list) {
        if (o === m || o.mode !== 'ragdoll' || !(o.ragSpeed > 9)) continue;
        if (o.pivW[PELVIS].distanceTo(mp) < 1.4 && this.hitOnce(m, o, 0.6)) this.damage(m, o.ragSpeed * 0.9, o.ragdollVelocity(_v), 'body');
      }
    }
  }
}
