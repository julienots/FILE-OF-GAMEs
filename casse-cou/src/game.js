// CASSE-COU — logique de jeu : héros (sol, saut, vol, turbo), crashs en ragdoll, ralenti automatique,
// pouvoirs, mannequins, caméra, statistiques et défis.
import * as THREE from 'three';
import { Character, GRAVITY, PELVIS, CHEST, HEAD, LAR, LAL, SHL, SHR, FOOTL, FOOTR } from './character.js';
import { G_WORLD, G_PROP, G_RAGDOLL } from './groups.js';
import { clamp, lerp, smooth, noise1, angleLerp } from './util.js';
import { Monsters } from './monsters.js';

const UP = new THREE.Vector3(0, 1, 0);
const _v = new THREE.Vector3(), _v2 = new THREE.Vector3(), _v3 = new THREE.Vector3(), _v4 = new THREE.Vector3();
const KMH = 3.6;

const CHALLENGES = [
  { id: 'impact150', label: 'Choc à plus de 150 km/h', test: (s) => s.maxImpact >= 150 },
  { id: 'bounce3', label: '3 rebonds sur un seul crash', test: (s) => s.maxBounces >= 3 },
  { id: 'alt200', label: 'Atteindre 200 m d\'altitude', test: (s) => s.maxAlt >= 200 },
  { id: 'pins', label: 'Faire tomber les 10 quilles', test: (s) => s.pinsDown >= 10 },
  { id: 'dummies20', label: 'Projeter 20 mannequins', test: (s) => s.dummiesLaunched >= 20 },
  { id: 'lake', label: 'Plonger dans le lac depuis 100 m', test: (s) => s.lakeDive },
  { id: 'lowfly', label: '1 km en rase-mottes', test: (s) => s.lowFly >= 1000 },
];

export class Game {
  constructor({ scene, camera, physics, RAPIER, world, fx, audio, input, ui, quality, settings }) {
    Object.assign(this, { scene, camera, physics, RAPIER, world, fx, audio, input, ui, quality, settings });
    if (fx.setGround) fx.setGround((x, z) => world.heightAt(x, z));
    this.coreSurge = 0;
    this.eventQueue = new RAPIER.EventQueue(true);
    this.charByCollider = new Map();

    const spawn = world.spawn.clone();
    spawn.y = world.heightAt(spawn.x, spawn.z) + 0.95;
    this.hero = new Character({ scene, physics, RAPIER, world, style: 'hero', slot: 0, position: spawn });
    this.hero.loco = 'ground';
    // regarde vers l'aire de jeu au départ
    const toPg = _v.copy(world.playground).sub(spawn);
    this.hero.yaw = Math.atan2(toPg.x, toPg.z);

    this.npcs = [];
    const nNpc = quality === 'low' ? 5 : quality === 'medium' ? 8 : 10;
    for (let i = 0; i < nNpc && i < world.npcSpawns.length; i++) {
      const p = world.npcSpawns[i].clone(); p.y = world.heightAt(p.x, p.z) + 0.95;
      const c = new Character({ scene, physics, RAPIER, world, style: 'dummy', slot: i + 1, position: p });
      c.loco = 'ground';
      c.ai = { state: 'idle', t: Math.random() * 3, target: new THREE.Vector3().copy(p), speed: 1.4, voice: 0.3 + Math.random() * 0.7, fleeT: 0 };
      c.yaw = Math.random() * 6.28;
      this.npcs.push(c);
    }
    this.chars = [this.hero, ...this.npcs];

    // événements de contact des objets (sons, barils explosifs, quilles)
    for (const p of world.props) {
      for (let i = 0; i < p.body.numColliders(); i++) {
        const c = p.body.collider(i);
        c.setActiveEvents(RAPIER.ActiveEvents.CONTACT_FORCE_EVENTS);
        c.setContactForceEventThreshold(Math.max(40, p.mass * 25));
      }
      // p.home vient de world.js : { x, y, z, q } (même format que world.resetProps)
      p.sfxT = 0;
    }

    // caméra
    this.cam = { yaw: this.hero.yaw, pitch: 0.22, dist: 4.8, target: new THREE.Vector3().copy(spawn), fov: 62, shake: 0, idleT: 0, roll: 0 };
    this.camPos = new THREE.Vector3();
    this.aimPoint = new THREE.Vector3();
    this.aimDir = new THREE.Vector3(0, 0, 1);

    // état du héros
    this.energy = 100; this.energyDelay = 0;
    this.airT = 0; this.jumpBoost = 0; this.jumpCount = 0; this.punchSide = 0; this.punchT = 0;
    this.prevVy = 0; this.lastFlyT = 0; this.boomCd = 0; this.slamming = false; this.hitstop = 0; this.frozen = false;
    this.held = null; // { kind: 'prop'|'npc', prop?, ch? }
    this.beamOn = false;
    this.crashStart = null;

    // temps
    this.timeScale = 1; this.slow = { auto: 0, hold: 0, manual: false, cd: 0 };
    this.simT = 0; this.acc = 0;

    // stats
    const saved = JSON.parse(localStorage.getItem('cassecou.stats') || '{}');
    this.stats = Object.assign({ maxImpact: 0, maxBounces: 0, maxAlt: 0, pinsDown: 0, dummiesLaunched: 0, lakeDive: false, lowFly: 0, totalOuch: 0, done: [] }, saved);
    this.stats.pinsDown = 0;
    this.sessionOuch = 0;
    this.saveT = 0;
    this.lastFallStartY = spawn.y;

    // prédicat : en vol rapide, le héros traverse les petits objets (on les percute à la main)
    this.hero.movePredicate = (col) => {
      if (this.hero.vel.lengthSq() < 100) return true;
      const info = world.colliderInfo.get(col.handle);
      return !(info && info.kind === 'prop' || (info && info.prop));
    };
    // les Fendus (monstres) : vagues, IA, dégâts
    this.monsters = new Monsters(this);
  }

  // -------------------------------------------------------------------------
  // Boucle
  // -------------------------------------------------------------------------
  update(realDt) {
    const inp = this.input;
    inp.poll();
    this.updateTimeScale(realDt);
    const dt = realDt * this.timeScale * (this.frozen ? 0.04 : 1);
    this.simT += dt;

    // physique à pas fixe, en temps simulé
    this.acc += dt;
    const step = 1 / 60;
    let steps = 0;
    this.hero.inWater = false;
    while (this.acc >= step && steps < 4) {
      this.prePhysics(step);
      this.physics.step(this.eventQueue);
      this.handleContacts();
      for (const c of this.chars) c.postPhysics(step);
      this.acc -= step; steps++;
    }
    if (steps === 4) this.acc = 0;

    this.updateHero(dt, realDt);
    for (const c of this.npcs) this.updateNpc(c, dt);
    this.monsters.update(dt);
    this.updateHeld(dt);
    this.checkProximityHits();

    for (const c of this.chars) c.updateVisual(dt, this.simT);
    this.updateCamera(realDt, dt);
    this.updateFxAndAudio(dt, realDt);
    this.updateStats(dt);
    inp.endFrame();
  }

  prePhysics(dt) {
    for (const c of this.chars) c.prePhysics(dt);
    // télékinésie : ressort vers le point de maintien
    if (this.held) {
      const hp = this.holdPoint(_v4);
      const body = this.held.kind === 'prop' ? this.held.prop.body : (this.held.ch.bodies && this.held.ch.bodies[CHEST]);
      if (body) {
        if (this.held.kind === 'prop') this.held.prop.live = true;
        const t = body.translation(), v = body.linvel();
        const m = this.held.kind === 'prop' ? this.held.prop.mass : 20;
        const k = 60, c = 12;
        const ax = (hp.x - t.x) * k - v.x * c, ay = (hp.y - t.y) * k - v.y * c + (this.held.kind === 'prop' ? GRAVITY : GRAVITY * 3.7), az = (hp.z - t.z) * k - v.z * c;
        body.applyImpulse({ x: ax * m * dt, y: ay * m * dt, z: az * m * dt }, true);
        body.applyTorqueImpulse({ x: Math.sin(this.simT * 2) * m * 0.02, y: m * 0.03, z: 0 }, true);
      }
    }
  }

  // -------------------------------------------------------------------------
  // Ralenti
  // -------------------------------------------------------------------------
  triggerSlowmo(severity) {
    if (!this.settings.autoSlowmo) return;
    if (this.slow.cd > 0 && severity < 0.9) return;
    const target = lerp(0.35, 0.15, clamp(severity, 0, 1));
    this.slow.auto = this.slow.hold > 0 ? Math.min(this.slow.auto, target) : target;
    this.slow.hold = lerp(0.45, 1.0, clamp(severity, 0, 1));
    this.slow.cd = 2.2;
    this.audio.slowmoIn();
    this.ui.slowmo(true);
  }

  updateTimeScale(realDt) {
    const s = this.slow;
    s.cd -= realDt;
    if (this.input.pressed.slowmo) { s.manual = !s.manual; s.manual ? this.audio.slowmoIn() : this.audio.slowmoOut(); this.ui.slowmo(s.manual); }
    let target = 1;
    if (s.hold > 0) { s.hold -= realDt; target = s.auto; if (s.hold <= 0) { this.audio.slowmoOut(); if (!s.manual) this.ui.slowmo(false); } }
    if (s.manual) target = Math.min(target, 0.3);
    const k = target < this.timeScale ? 18 : 3.2;
    this.timeScale = lerp(this.timeScale, target, smooth(k, realDt));
    if (Math.abs(this.timeScale - target) < 0.005) this.timeScale = target;
    this.audio.setTimeScale(this.timeScale);
    // arrêt sur impact (hitstop) : quelques centièmes de seconde quasi figés, sans toucher au ralenti lissé
    this.frozen = false;
    if (this.hitstop > 0) { this.hitstop -= realDt; this.frozen = true; }
  }

  // -------------------------------------------------------------------------
  // Héros
  // -------------------------------------------------------------------------
  camBasis() {
    const y = this.cam.yaw, p = this.cam.pitch;
    const fwdFlat = _v.set(Math.sin(y), 0, Math.cos(y));
    const right = _v2.set(-Math.cos(y), 0, Math.sin(y));
    const fwd3 = _v3.set(Math.sin(y) * Math.cos(p), -Math.sin(p), Math.cos(y) * Math.cos(p));
    return { fwdFlat, right, fwd3 };
  }

  updateHero(dt, realDt) {
    const h = this.hero, inp = this.input, P = inp.pressed, H = inp.held;
    this.energyDelay -= dt;
    if (this.energyDelay <= 0) this.energy = Math.min(100, this.energy + 20 * dt);
    this.boomCd -= dt;

    if (h.mode === 'ragdoll') {
      this.updateCrash(dt);
      // reprise de contrôle en l'air
      if (P.jump && h.ragT > 0.35) {
        const pel = h.bodies[PELVIS].translation();
        if (pel.y - this.world.heightAt(pel.x, pel.z) > 2.5) {
          this.endCrash();
          h.recoverToFlight();
          this.audio.whoosh(0.6);
          this.lastFlyT = 0;
        }
      }
      if (h.readyToRecover()) { this.endCrash(); h.forceRecover(); this.ui.hint('Relève-toi, champion…'); }
      if (P.ragdoll) h.ragStill = 9; // abréger
      return;
    }
    if (h.mode === 'getup') return;

    const { fwdFlat, right, fwd3 } = this.camBasis();
    const mx = inp.move.x, my = inp.move.y;
    const mag = Math.min(1, Math.hypot(mx, my));
    const wish = _v4.set(0, 0, 0).addScaledVector(fwdFlat, my).addScaledVector(right, mx);
    if (wish.lengthSq() > 1) wish.normalize();

    // lâcher volontaire
    if (P.ragdoll) {
      const v = h.vel.clone().add(_v.set(0, 1.5, 0)).addScaledVector(fwdFlat, 2);
      h.goRagdoll(v, { strength: 0.08 });
      this.beginCrash(h.vel.length(), 'drop');
      this.audio.ouch(0.15, 0.4);
      return;
    }

    const turbo = H.turbo && this.energy > 1;
    if (h.loco === 'ground') {
      const maxSp = turbo ? 19 : lerp(1.4, 7.2, clamp((mag - 0.15) / 0.75, 0, 1)) * (mag > 0.05 ? 1 : 0);
      const target = _v.copy(wish).multiplyScalar(maxSp / Math.max(mag, 0.001) * mag);
      const acc = turbo ? 45 : 26;
      const dx = target.x - h.vel.x, dz = target.z - h.vel.z, dl = Math.hypot(dx, dz), mxd = acc * dt;
      if (dl > mxd) { h.vel.x += dx / dl * mxd; h.vel.z += dz / dl * mxd; } else { h.vel.x = target.x; h.vel.z = target.z; }
      h.vel.y -= GRAVITY * dt;
      if (turbo && Math.hypot(h.vel.x, h.vel.z) > 6) this.useEnergy(10 * dt);
      const hv = Math.hypot(h.vel.x, h.vel.z);
      // pendant un coup encaissé, le recul ne doit pas faire pivoter le héros
      if (hv > 0.3 && (h.flinchT > 0.45 || mag > 0.3)) h.yaw = angleLerp(h.yaw, Math.atan2(h.vel.x, h.vel.z), smooth(turbo ? 8 : 11, dt));
      // inclinaison dans les virages : on se penche vers l'intérieur, proportionnel à vitesse × virage
      const yr = (h.yaw - (this.prevGroundYaw ?? h.yaw)); this.prevGroundYaw = h.yaw;
      const turn = Math.atan2(Math.sin(yr), Math.cos(yr)) / Math.max(dt, 1e-4);
      h.bodyRoll = lerp(h.bodyRoll, clamp(-turn * hv * 0.012, -0.32, 0.32), smooth(6, dt)); h.bodyPitch = lerp(h.bodyPitch, 0, smooth(8, dt));
      h.turbo = turbo ? 1 : 0;
      if (P.jump) {
        h.vel.y = 9.5; h.loco = 'air'; this.airT = 0; this.jumpBoost = 0; this.jumpCount = 1;
        this.audio.jump(); this.lastFallStartY = h.pos.y;
        this.fx.dust(_v.set(h.pos.x, h.feetY(), h.pos.z), 0.15);
      }
    } else if (h.loco === 'air') {
      this.airT += dt;
      if (this.slamming && this.slamDelay > 0) { this.slamDelay -= dt; if (this.slamDelay <= 0) { h.vel.y = -38; this.audio.whoosh(1); } }
      // saut puissant si on garde le bouton
      if (H.jump && this.airT < 0.42 && this.jumpCount === 1) { h.vel.y = Math.min(h.vel.y + 62 * dt, 30); this.jumpBoost += dt; }
      const ac = 12;
      h.vel.x += wish.x * ac * dt; h.vel.z += wish.z * ac * dt;
      h.vel.y -= GRAVITY * dt;
      const hv = Math.hypot(h.vel.x, h.vel.z);
      if (hv > 1) h.yaw = angleLerp(h.yaw, Math.atan2(h.vel.x, h.vel.z), smooth(4, dt));
      if (h.vel.y > 0) this.lastFallStartY = Math.max(this.lastFallStartY, h.pos.y);
      if (P.jump && this.airT > 0.12) this.startFlight();
    } else if (h.loco === 'fly') {
      this.lastFlyT += dt;
      const flySp = turbo ? 78 : 26;
      const target = _v.set(0, 0, 0).addScaledVector(fwd3, my).addScaledVector(right, mx);
      if (target.lengthSq() > 1) target.normalize();
      target.multiplyScalar(flySp * Math.max(mag, turbo ? 1 : 0));
      if (turbo && mag < 0.05) target.copy(fwd3).multiplyScalar(flySp);
      if (H.jump) target.y += 16;
      if (H.down) target.y -= 18;
      const acc = turbo ? 60 : 24;
      const d = _v2.copy(target).sub(h.vel), dl = d.length(), mxd = acc * dt;
      if (dl > mxd) h.vel.addScaledVector(d, mxd / dl); else h.vel.copy(target);
      if (turbo) this.useEnergy(9 * dt);
      h.turbo = turbo ? 1 : 0;
      const spd = h.vel.length(), hv = Math.hypot(h.vel.x, h.vel.z);
      // orientation : face au mouvement, tangage selon la montée
      const prevYaw = h.yaw;
      if (hv > 4) h.yaw = angleLerp(h.yaw, Math.atan2(h.vel.x, h.vel.z), smooth(6, dt));
      else h.yaw = angleLerp(h.yaw, this.cam.yaw, smooth(3, dt));
      const climb = Math.atan2(h.vel.y, Math.max(hv, 0.001));
      const f = clamp((spd - 4) / 18, 0, 1);
      h.bodyPitch = lerp(h.bodyPitch, f * (Math.PI / 2 - climb * 0.92) + (1 - f) * 0.12 * mag, smooth(5, dt));
      const turnRate = (h.yaw - prevYaw) / Math.max(dt, 1e-4);
      h.bodyRoll = lerp(h.bodyRoll, clamp(-turnRate * 0.35 * f, -1.1, 1.1), smooth(4, dt));
      // bang supersonique
      if (spd > 60 && this.boomCd <= 0) { this.boomCd = 4; this.audio.boom(); this.fx.sonicBoom(h.pos, _v.copy(h.vel).normalize()); this.cam.shake = Math.max(this.cam.shake, 0.35); }
      // atterrissage volontaire
      if (h.grounded && H.down) { this.land(h, false); }
      else if (h.grounded && spd < 6 && !H.jump) { this.land(h, false); }
    }

    // pouvoirs (personnage animé)
    this.updatePowers(dt);

    // déplacement + collisions
    h.setFlightCollider(h.loco === 'fly' && h.flyBlend > 0.4);
    const preVel = _v3.copy(h.vel);
    const hit = h.move(dt);
    const spd = preVel.length();

    // crash en vol
    if (hit && h.loco === 'fly' && hit.speed > 17) { this.crash(hit, preVel); return; }
    if (hit && h.loco === 'air' && hit.speed > 24 && hit.normal.y < 0.6) { this.crash(hit, preVel); return; }
    // choc moyen contre un obstacle : on encaisse sans tomber
    if (hit && hit.normal.y < 0.6 && hit.speed > 6.5 && h.loco !== 'fly') this.heroFlinch(hit.normal, (hit.speed - 6.5) / 12, hit.speed);
    else if (hit && hit.normal.y < 0.6 && hit.speed > 9 && h.loco === 'fly') this.heroFlinch(hit.normal, (hit.speed - 9) / 9, hit.speed);

    // réception
    if (h.loco !== 'ground' && h.grounded && !(h.loco === 'fly' && spd > 6)) {
      const impactV = -preVel.y;
      if (this.slamming) { this.slamImpact(); }
      else if (impactV > 31) { this.crash({ speed: impactV, normal: UP.clone(), collider: null }, preVel); return; }
      else this.land(h, impactV > 15, impactV);
    }
    if (h.loco === 'ground' && !h.grounded) {
      // a quitté le sol (falaise)
      this.coyote = (this.coyote || 0) + dt;
      if (this.coyote > 0.12) { h.loco = 'air'; this.airT = 0.5; this.jumpCount = 1; this.lastFallStartY = h.pos.y; }
    } else this.coyote = 0;
    // pas
    if (h.loco === 'ground' && h.grounded) {
      const ph = Math.floor(h.phase / Math.PI);
      if (ph !== this.lastStep && Math.hypot(h.vel.x, h.vel.z) > 1) { this.lastStep = ph; this.audio.footstep(this.surfaceAt(h.pos)); if (h.turbo) this.fx.dust(_v.set(h.pos.x, h.feetY(), h.pos.z), 0.08); }
    }
    // limites de la carte
    const b = this.world.bounds;
    if (Math.abs(h.pos.x) > b || Math.abs(h.pos.z) > b) {
      h.vel.x -= Math.sign(h.pos.x) * Math.max(0, Math.abs(h.pos.x) - b) * 4 * dt;
      h.vel.z -= Math.sign(h.pos.z) * Math.max(0, Math.abs(h.pos.z) - b) * 4 * dt;
    }
    if (h.pos.y > 420) h.vel.y = Math.min(h.vel.y, 0);
    if (h.pos.y < this.world.heightAt(h.pos.x, h.pos.z) - 5) h.teleport(_v.set(h.pos.x, this.world.heightAt(h.pos.x, h.pos.z) + 3, h.pos.z));

    // regard
    const rel = Math.atan2(this.aimDir.x, this.aimDir.z) - h.yaw;
    h.lookYaw = Math.atan2(Math.sin(rel), Math.cos(rel));
    h.lookPitch = Math.asin(clamp(this.aimDir.y, -1, 1));
  }

  startFlight() {
    const h = this.hero;
    h.loco = 'fly'; this.lastFlyT = 0;
    h.vel.y = Math.max(h.vel.y, 3);
    this.audio.whoosh(0.8);
    this.fx.ring(_v.set(h.pos.x, h.feetY() + 0.2, h.pos.z), 0.3, 3.5, 0.45, 0.7, 0x9ff6ff, true);
    this.ui.hint('Vol ! Glisse pour viser, Turbo pour foncer.');
  }

  land(h, heavy, impactV = 0) {
    h.loco = 'ground'; h.landT = heavy ? 0.6 : 0.3; h.landHeavy = heavy ? 1 : 0;
    this.jumpCount = 0;
    const feet = _v.set(h.pos.x, h.feetY(), h.pos.z);
    this.audio.land(clamp(impactV / 30, 0.1, 1));
    if (heavy) {
      this.fx.dust(feet, clamp(impactV / 30, 0.3, 1));
      this.fx.distort(_v2.copy(feet).setY(feet.y + 0.3), 0.8, 22, { maxR: 3 + impactV * 0.12 });
      this.fx.crater(_v2.set(h.pos.x, this.world.heightAt(h.pos.x, h.pos.z), h.pos.z), this.world.normalAt(h.pos.x, h.pos.z, new THREE.Vector3()), 2 + impactV * 0.08);
      this.cam.shake = Math.max(this.cam.shake, clamp(impactV / 40, 0.2, 0.7));
      this.radialPush(feet, 6, impactV * 0.5, 0.3);
      if (this.world.waterAt(h.pos.x, h.pos.z)) this.fx.splash(feet, 1);
    } else if (this.world.waterAt(h.pos.x, h.pos.z)) this.fx.splash(feet, 0.3);
  }

  // percussion : passe en ragdoll avec la vitesse d'avant l'impact
  crash(hit, preVel) {
    const h = this.hero;
    const n = hit.normal;
    const into = Math.max(0, -preVel.dot(n));
    // rebond partiel + glissement
    const v = preVel.clone().addScaledVector(n, into * 1.25);
    v.multiplyScalar(0.75);
    const spin = new THREE.Vector3().crossVectors(n, preVel).multiplyScalar(0.35);
    h.goRagdoll(v, { strength: 0.3, spin });
    const kmh = preVel.length() * KMH;
    this.beginCrash(kmh, 'crash');
    const info = hit.collider ? this.world.colliderInfo.get(hit.collider.handle) : { kind: 'terrain', hardness: 0.4 };
    const mat = info ? (info.kind === 'rock' ? 'rock' : info.kind === 'tree' || info.kind === 'structure' ? 'wood' : 'ground') : 'ground';
    const p = _v.copy(h.pos);
    this.audio.impact(clamp(into / 40, 0.3, 1), this.world.waterAt(p.x, p.z) && p.y < this.world.waterLevel + 2 ? 'water' : mat);
    this.audio.ouch(0.15, clamp(into / 35, 0.4, 1));
    this.fx.dust(p, clamp(into / 35, 0.4, 1.4), mat === 'rock' ? [0.55, 0.53, 0.5] : undefined);
    if (mat === 'ground' && into > 26) this.fx.crater(_v2.set(p.x, this.world.heightAt(p.x, p.z), p.z), this.world.normalAt(p.x, p.z, new THREE.Vector3()), 2.5 + into * 0.06);
    if (mat === 'wood') this.fx.sparks(p, 10, [0.9, 0.7, 0.45], 6);
    this.cam.shake = Math.max(this.cam.shake, clamp(into / 30, 0.35, 1));
    this.triggerSlowmo(clamp((into - 15) / 35, 0, 1));
    if (this.world.waterAt(p.x, p.z)) { this.fx.splash(p, 1.2); this.audio.splash(1); }
    this.ui.ouch(Math.round(kmh), 'crash');
    this.vibrate(Math.min(220, 40 + into * 4));
    this.dropHeld();
    this.setBeam(false);
  }

  beginCrash(kmh, kind) {
    this.crashStart = { kmh, kind, t: 0, bounces: 0, lastBounce: -1 };
    if (kmh > this.stats.maxImpact) { this.stats.maxImpact = Math.round(kmh); }
    this.stats.totalOuch++; this.sessionOuch++;
    // Retour de force : l'Éclat absorbe le choc et recharge l'énergie
    if (kind !== 'drop') { this.energy = Math.min(100, this.energy + clamp(kmh * 0.18, 4, 45)); this.coreSurge = 1; }
  }

  updateCrash(dt) {
    const c = this.crashStart;
    if (!c) return;
    c.t += dt;
  }

  endCrash() {
    const c = this.crashStart;
    if (c) this.stats.maxBounces = Math.max(this.stats.maxBounces, c.bounces);
    this.crashStart = null;
  }

  // -------------------------------------------------------------------------
  // Pouvoirs
  // -------------------------------------------------------------------------
  useEnergy(n) { this.energy = Math.max(0, this.energy - n); this.energyDelay = 0.7; }

  updatePowers(dt) {
    const h = this.hero, P = this.input.pressed, H = this.input.held;
    // coup de poing (alterné), en vol : coup volant
    this.punchT -= dt;
    if (P.punch && this.punchT <= 0) {
      this.punchSide ^= 1;
      h.startAction(this.punchSide ? 'punchR' : 'punchL', 0.34);
      this.punchT = 0.2;
      this.pendingPunch = 0.07;
      this.audio.punch(false);
    }
    // Frappe d'impact chargée : garder le bouton, relâcher après 0,45 s
    if (H.punch) {
      this.punchHold = (this.punchHold || 0) + dt;
      if (this.punchHold > 0.45) {
        if (!this.charging) { this.charging = true; this.audio.whoosh(0.5); h.startAction('punchR', 1); h.action.hold = true; h.action.t = 0; }
        if (Math.random() < dt * 30) this.fx.sparks(_v.copy(h.pivW[5] || h.pos).add(_v2.set(0, 0, 0)), 2, [1, 0.6, 0.25], 2.5);
        this.cam.shake = Math.max(this.cam.shake, Math.min(0.15, (this.punchHold - 0.45) * 0.2));
      }
    } else {
      if (this.charging) {
        const k = clamp((this.punchHold - 0.45) / 0.8, 0, 1);
        this.charging = false;
        h.action = null; h.startAction('punchR', 0.42);
        this.pendingPunch = 0.06; this.punchMul = 2 + k * 2.5; this.punchT = 0.45;
        if (h.loco !== 'fly') { const f = _v.set(Math.sin(h.yaw), 0, Math.cos(h.yaw)); h.vel.addScaledVector(f, 5 + k * 6); }
        this.audio.whoosh(1);
      }
      this.punchHold = 0;
    }
    if (this.pendingPunch !== undefined && this.pendingPunch !== null) {
      this.pendingPunch -= dt;
      if (this.pendingPunch <= 0) { this.pendingPunch = null; this.doPunch(this.punchMul || 1); this.punchMul = 1; }
    }
    // onde de choc
    if (P.shock && this.energy >= 25) {
      this.useEnergy(25);
      // Séisme : petit bond bras levés, puis on s'écrase au sol à deux mains (l'onde part à l'impact)
      if (h.loco === 'ground') { this.slamming = true; this.slamDelay = 0.26; this.slamPower = 1.2; h.loco = 'air'; this.airT = 0.5; h.vel.set(h.vel.x * 0.3, 7.5, h.vel.z * 0.3); h.startAction('slam', 0.6); h.action.hold = true; this.audio.whoosh(0.6); }
      else { this.slamming = true; this.slamDelay = 0; this.slamPower = 1.7; h.loco = 'air'; h.vel.set(h.vel.x * 0.2, -55, h.vel.z * 0.2); h.startAction('slam', 0.5); h.action.hold = true; this.audio.whoosh(1); }
    }
    // télékinésie
    if (P.tk) { if (this.held) this.throwHeld(); else this.grab(); }
    // rayon
    const wantBeam = H.beam && this.energy > 2;
    this.setBeam(wantBeam);
    if (this.beamOn) { this.useEnergy(22 * dt); this.updateBeam(dt); }
    else if (h.action && h.action.name === 'beam') h.action = null;
    if (this.held && h.action === null) { h.startAction('grab', 1); h.action.hold = true; }
  }

  setBeam(on) {
    if (on === this.beamOn) return;
    this.beamOn = on;
    if (on) { this.audio.beamStart(); this.hero.startAction('beam', 1); this.hero.action.hold = true; }
    else { this.audio.beamStop(); this.fx.setBeam(false); if (this.hero.action && this.hero.action.name === 'beam') this.hero.action = null; }
  }

  // rayon depuis les mains vers le point visé
  updateBeam(dt) {
    const h = this.hero;
    const from = _v.setFromMatrixPosition(h.bones[LAR].matrixWorld).add(_v2.setFromMatrixPosition(h.bones[LAL].matrixWorld)).multiplyScalar(0.5);
    from.addScaledVector(this.aimDir, 0.35);
    const dir = _v2.copy(this.aimPoint).sub(from).normalize();
    const res = this.raycast(from, dir, 160, true);
    const to = res ? _v3.copy(from).addScaledVector(dir, res.toi) : _v3.copy(from).addScaledVector(dir, 160);
    this.fx.setBeam(true, from, to, this.simT, res ? { normal: res.normal || UP, solid: !res.ch && !res.prop } : null);
    if (!res) return;
    const push = _v4.copy(dir);
    if (res.ch && res.ch.monster) this.monsters.onBeam(res.ch, push, dt, res.seg);
    else if (res.ch) {
      const c = res.ch;
      if (c.mode !== 'ragdoll') { c.goRagdoll(_v.copy(push).multiplyScalar(8).add(c.vel), { strength: 0.4 }); this.onNpcLaunched(c, 10); }
      else c.applyRagImpulse(push.multiplyScalar(74 * 45 * dt), res.seg ?? CHEST);
    } else if (res.prop) {
      const p = res.prop;
      p.live = true;
      p.body.applyImpulse({ x: push.x * p.mass * 40 * dt, y: push.y * p.mass * 40 * dt + p.mass * 4 * dt, z: push.z * p.mass * 40 * dt }, true);
      if (p.kind === 'explosive') { p.heat = (p.heat || 0) + dt; if (p.heat > 0.4) this.explode(p); }
    }
  }

  doPunch(mul = 1) {
    const h = this.hero;
    const fwd = _v.set(Math.sin(h.yaw), 0, Math.cos(h.yaw));
    if (h.loco === 'fly') fwd.copy(this.aimDir);
    const speed = h.vel.length();
    const reach = (1.9 + speed * 0.05) * (mul > 1 ? 1.5 : 1);
    const center = _v2.copy(h.pos).addScaledVector(fwd, reach * 0.6).add(_v3.set(0, h.loco === 'fly' ? 0 : 0.35, 0));
    let hitAny = false;
    const power = (13 + speed * 0.8) * mul;
    for (const c of this.npcs) {
      const p = c.mode === 'ragdoll' ? c.pivW[CHEST] : c.pos;
      if (p.distanceTo(center) > reach) continue;
      const dir = _v3.copy(p).sub(h.pos).setY(0).normalize().multiplyScalar(0.8).add(fwd).normalize();
      dir.y += 0.35;
      const imp = dir.multiplyScalar(74 * power);
      if (c.mode === 'ragdoll') c.applyRagImpulse(imp, CHEST);
      else c.goRagdoll(c.vel, { strength: 0.35, impulse: imp, at: Math.random() < 0.5 ? HEAD : CHEST });
      this.onNpcLaunched(c, power);
      hitAny = true;
    }
    if (this.monsters.onPunch(center, reach, fwd, power)) hitAny = true;
    for (const pr of this.world.props) {
      const t = pr.body.translation();
      if (_v4.set(t.x, t.y, t.z).distanceTo(center) > reach + pr.radius) continue;
      const dir = _v4.sub(h.pos).normalize().add(fwd).normalize();
      dir.y += 0.25;
      const s = Math.min(power, 6000 / pr.mass + 4);
      pr.live = true;
      pr.body.applyImpulse({ x: dir.x * pr.mass * s, y: dir.y * pr.mass * s, z: dir.z * pr.mass * s }, true);
      if (pr.kind === 'explosive') this.explode(pr);
      hitAny = true;
    }
    if (mul > 1) {
      // frappe chargée : onde conique devant le poing, même dans le vide
      const fp = _v4.copy(h.pos).addScaledVector(fwd, 1.2).add(_v3.set(0, 0.4, 0));
      this.fx.punch(fp, fwd, mul, hitAny);
      this.radialPush(_v4.copy(h.pos).addScaledVector(fwd, 4), 5 + mul, 6 * mul, 0.6);
      this.audio.boom(); this.cam.shake = Math.max(this.cam.shake, 0.6); this.hitstop = 0.09; this.triggerSlowmo(0.45);
    }
    else this.fx.punch(_v4.copy(h.pos).addScaledVector(fwd, 0.9).add(_v3.set(0, h.loco === 'fly' ? 0 : 0.45, 0)), fwd, 1, hitAny);
    if (hitAny) {
      this.audio.punch(true);
      this.cam.shake = Math.max(this.cam.shake, 0.25);
      this.hitstop = 0.05;
      if (speed > 20) this.triggerSlowmo(0.4);
    }
  }

  shockwave(p, power) {
    this.fx.quake(p, power);
    this.audio.shockwave();
    this.cam.shake = Math.max(this.cam.shake, 0.5 * power);
    this.radialPush(p, 12 * power, 22 * power, 1);
    if (this.world.waterAt(p.x, p.z)) this.fx.splash(p, 1.5);
    this.fx.crater(_v2.set(p.x, this.world.heightAt(p.x, p.z), p.z), this.world.normalAt(p.x, p.z, new THREE.Vector3()), 2.6 * power);
  }

  slamImpact() {
    const h = this.hero;
    this.slamming = false;
    if (h.action && h.action.name === 'slam') h.action = null;
    this.land(h, true, 30);
    const pw = this.slamPower || 1.7;
    this.shockwave(_v.set(h.pos.x, h.feetY(), h.pos.z), pw);
    this.hitstop = 0.07;
    this.triggerSlowmo(pw > 1.5 ? 0.6 : 0.35);
  }

  // souffle radial sur mannequins et objets
  radialPush(p, radius, strength, upward) {
    this.monsters.onRadial(p, radius, strength, upward);
    for (const c of this.npcs) {
      const q = c.mode === 'ragdoll' ? c.pivW[PELVIS] : c.pos;
      const d = q.distanceTo(p);
      if (d > radius) continue;
      const k = 1 - d / radius;
      const dir = _v3.copy(q).sub(p); dir.y = 0;
      if (dir.lengthSq() < 1e-4) dir.set(1, 0, 0);
      dir.normalize(); dir.y = 0.5 + upward * 0.6;
      const imp = dir.multiplyScalar(74 * strength * k);
      if (c.mode === 'ragdoll') c.applyRagImpulse(imp, PELVIS);
      else if (strength * k > 4) { c.goRagdoll(c.vel, { strength: 0.35, impulse: imp, at: PELVIS }); this.onNpcLaunched(c, strength * k); }
    }
    for (const pr of this.world.props) {
      const t = pr.body.translation();
      const d = _v3.set(t.x, t.y, t.z).distanceTo(p);
      if (d > radius) continue;
      const k = 1 - d / radius;
      const dir = _v3.sub(p); dir.y = Math.max(dir.y, 0) + 1.2 * upward; dir.normalize();
      const s = strength * k * Math.min(1, 300 / pr.mass + 0.3);
      pr.live = true;
      pr.body.applyImpulse({ x: dir.x * pr.mass * s, y: dir.y * pr.mass * s, z: dir.z * pr.mass * s }, true);
      pr.body.applyTorqueImpulse({ x: (Math.random() - 0.5) * pr.mass * s * 0.3, y: 0, z: (Math.random() - 0.5) * pr.mass * s * 0.3 }, true);
    }
  }

  explode(p) {
    if (!p.alive) return;
    p.alive = false;
    const t = p.body.translation();
    const pos = new THREE.Vector3(t.x, t.y, t.z);
    this.fx.explosion(pos);
    this.audio.explosion();
    this.cam.shake = Math.max(this.cam.shake, clamp(1 - pos.distanceTo(this.camPos) / 60, 0.2, 1));
    // retire le baril, réapparition plus tard
    p.body.setEnabled(false); p.mesh.visible = false;
    p.respawnT = 14;
    this.radialPush(pos, 10, 26, 1.2);
    const hd = this.hero.mode === 'ragdoll' ? this.hero.pivW[PELVIS] : this.hero.pos;
    const d = hd.distanceTo(pos);
    if (d < 7 && this.hero.mode === 'anim') {
      const dir = _v.copy(hd).sub(pos).normalize(); dir.y = 0.8;
      this.hero.goRagdoll(this.hero.vel, { strength: 0.25, impulse: dir.multiplyScalar(74 * 20 * (1 - d / 7)), at: PELVIS });
      this.beginCrash(20 * (1 - d / 7) * KMH, 'boom');
      this.audio.ouch(0.15, 0.9);
      this.ui.ouch(Math.round(20 * (1 - d / 7) * KMH), 'boom');
    }
    else if (d < 14 && this.hero.mode === 'anim') this.heroFlinch(_v.copy(hd).sub(pos), 1 - (d - 7) / 7, 12);
    this.fx.crater(_v2.set(pos.x, this.world.heightAt(pos.x, pos.z), pos.z), this.world.normalAt(pos.x, pos.z, new THREE.Vector3()), 5);
    this.triggerSlowmo(clamp(1 - d / 40, 0.3, 0.8));
  }

  holdPoint(out) {
    const h = this.hero;
    return out.copy(h.pos).addScaledVector(this.aimDir, 4.2).add(_v.set(0, 1.4, 0));
  }

  grab() {
    const h = this.hero;
    // cible : sous le viseur, sinon la plus proche dans un cône
    const res = this.raycast(this.camPos, _v.copy(this.aimDir), 70, false);
    let target = null;
    if (res && (res.ch || res.prop)) target = res;
    if (!target) {
      let best = 0.86, bd = 1e9;
      for (const c of this.npcs) {
        const q = c.mode === 'ragdoll' ? c.pivW[CHEST] : c.pos;
        const d = _v2.copy(q).sub(this.camPos); const dl = d.length(); if (dl > 45) continue;
        const dot = d.dot(this.aimDir) / dl; if (dot > best || (dot > 0.86 && dl < bd)) { best = Math.max(best, dot); bd = dl; target = { ch: c }; }
      }
      for (const pr of this.world.props) {
        if (!pr.alive || pr.mass > 1500) continue;
        const t = pr.body.translation();
        const d = _v2.set(t.x, t.y, t.z).sub(this.camPos); const dl = d.length(); if (dl > 45) continue;
        const dot = d.dot(this.aimDir) / dl; if (dot > best + 0.03) { best = dot; target = { prop: pr }; }
      }
    }
    if (!target) { this.ui.hint('Rien à attraper sous le viseur.'); return; }
    if (this.energy < 10) return;
    this.useEnergy(10);
    if (target.ch) {
      const c = target.ch;
      if (c.mode !== 'ragdoll') c.goRagdoll(c.vel.clone().setY(3), { strength: 0.2 });
      c.held = true;
      this.held = { kind: 'npc', ch: c };
      this.onNpcLaunched(c, 0);
      this.audio.ouch(c.ai.voice, 0.4);
    } else {
      const p = target.prop;
      if (p.mass > 1500) return;
      p.body.setGravityScale(0, true);
      this.held = { kind: 'prop', prop: p };
    }
    h.startAction('grab', 1); h.action.hold = true;
    this.audio.grab();
  }

  throwHeld() {
    const h = this.hero;
    if (!this.held) return;
    const dir = _v.copy(this.aimDir); dir.y += 0.08; dir.normalize();
    const sp = 42;
    if (this.held.kind === 'npc') {
      const c = this.held.ch;
      c.held = false;
      if (c.bodies) for (const b of c.bodies) b.setLinvel({ x: dir.x * sp, y: dir.y * sp, z: dir.z * sp }, true);
      this.onNpcLaunched(c, sp);
      this.audio.ouch(c.ai.voice, 1);
    } else {
      const p = this.held.prop;
      p.body.setGravityScale(1, true);
      p.body.setLinvel({ x: dir.x * sp, y: dir.y * sp, z: dir.z * sp }, true);
      p.body.setAngvel({ x: Math.random() * 6 - 3, y: Math.random() * 4, z: Math.random() * 6 - 3 }, true);
      p.thrownT = 3;
    }
    this.held = null;
    h.startAction('throw', 0.45);
    this.audio.throwSfx();
    this.cam.shake = Math.max(this.cam.shake, 0.15);
  }

  dropHeld() {
    if (!this.held) return;
    if (this.held.kind === 'npc') this.held.ch.held = false;
    else this.held.prop.body.setGravityScale(1, true);
    this.held = null;
  }

  updateHeld(dt) {
    if (!this.held) return;
    if (this.hero.mode !== 'anim') { this.dropHeld(); return; }
    if (this.held.kind === 'npc' && this.held.ch.mode !== 'ragdoll') { this.held.ch.held = false; this.held = null; return; }
    this.useEnergy(4 * dt);
    if (this.energy <= 0) this.dropHeld();
  }

  // rayon contre le monde, les objets et les personnages (hors héros)
  raycast(from, dir, max, solidOnly) {
    const R = this.RAPIER;
    const ray = new R.Ray({ x: from.x, y: from.y, z: from.z }, { x: dir.x, y: dir.y, z: dir.z });
    const heroCols = new Set();
    const h = this.hero;
    const hit = this.physics.castRayAndGetNormal(ray, max, true, undefined, undefined, undefined, h.kBody, (col) => {
      if (h.bodies && h.colliderToSeg.has(col.handle)) return false;
      if (heroCols.has(col.handle)) return false;
      return true;
    });
    if (!hit) return null;
    const out = { toi: hit.timeOfImpact, normal: new THREE.Vector3(hit.normal.x, hit.normal.y, hit.normal.z) };
    const handle = hit.collider.handle;
    for (const c of this.npcs) {
      if (c.capsule.handle === handle || c.ball.handle === handle) { out.ch = c; return out; }
      if (c.bodies && c.colliderToSeg.has(handle)) { out.ch = c; out.seg = c.colliderToSeg.get(handle); return out; }
    }
    const mh = this.monsters.rayHit(handle);
    if (mh) { out.ch = mh.m; out.seg = mh.seg; return out; }
    const info = this.world.colliderInfo.get(handle);
    if (info && info.prop) out.prop = info.prop;
    void solidOnly;
    return out;
  }

  // -------------------------------------------------------------------------
  // Contacts physiques : sons, « aïe », rebonds, explosifs, quilles
  // -------------------------------------------------------------------------
  handleContacts() {
    this.eventQueue.drainContactForceEvents((e) => {
      const f = e.totalForceMagnitude();
      const h1 = e.collider1(), h2 = e.collider2();
      for (const hh of [h1, h2]) {
        // personnages
        for (const c of this.chars) {
          if (c.mode !== 'ragdoll' || !c.colliderToSeg.has(hh)) continue;
          const now = this.simT;
          if (now - (c.lastOuch || -9) < 0.28) continue;
          const s = clamp(f / 25000, 0, 1);
          if (s < 0.12) continue;
          c.lastOuch = now;
          const other = hh === h1 ? h2 : h1;
          const info = this.world.colliderInfo.get(other);
          const mat = info ? (info.kind === 'rock' ? 'rock' : info.kind === 'tree' || info.kind === 'structure' || info.kind === 'prop' ? 'wood' : 'ground') : 'body';
          this.audio.impact(s, mat);
          if (c.monster) this.monsters.onRagdollImpact(c, s);
          else if (s > 0.3) this.audio.ouch(c.isHero ? 0.15 : c.ai.voice, s);
          if (c.isHero && this.crashStart && s > 0.3) {
            if (now - this.crashStart.lastBounce > 0.35) { this.crashStart.bounces++; this.crashStart.lastBounce = now; if (this.crashStart.bounces >= 2) this.ui.bounce(this.crashStart.bounces); }
            this.cam.shake = Math.max(this.cam.shake, s * 0.5);
          }
          if (s > 0.35) {
            const p = c.pivW[c.colliderToSeg.get(hh)];
            this.fx.dust(p, s * 0.5);
            if (this.world.waterAt(p.x, p.z) && p.y < this.world.waterLevel + 1) this.fx.splash(p, s);
          }
        }
        // objets
        const info = this.world.colliderInfo.get(hh);
        if (info && info.prop) {
          const p = info.prop;
          if (this.simT - p.sfxT > 0.12) {
            const s = clamp(f / (p.mass * 900), 0, 1);
            if (s > 0.08) { p.sfxT = this.simT; this.audio.impact(s * 0.8, p.kind === 'boulder' ? 'rock' : p.kind === 'barrel' || p.kind === 'explosive' ? 'metal' : 'wood'); }
          }
          if (p.kind === 'explosive' && f > p.mass * 2200) this.explode(p);
        }
      }
    });
  }

  // impacts par proximité (corps qui volent, objets lancés, héros en vol)
  // le héros encaisse un coup debout : pose de réaction, petit recul, son et secousse
  heroFlinch(dir, amp, speed) {
    const h = this.hero;
    if (h.mode !== 'anim' || amp <= 0.05) return;
    amp = clamp(amp, 0, 1);
    if (h.flinchT < 0.3 && amp <= h.flinchAmp) return;
    h.flinch(dir, amp);
    const l = Math.hypot(dir.x, dir.z) || 1;
    h.vel.x += dir.x / l * 3.5 * amp; h.vel.z += dir.z / l * 3.5 * amp;
    this.audio.impact(clamp(speed / 30, 0.2, 0.8), 'body');
    if (amp > 0.35) this.audio.ouch(0.15, 0.25 + amp * 0.3);
    this.cam.shake = Math.max(this.cam.shake, 0.15 + amp * 0.35);
  }

  checkProximityHits() {
    const h = this.hero;
    // objets rapides qui frappent le héros debout
    if (h.mode === 'anim' && !this.held) {
      for (const pr of this.world.props) {
        if (!pr.alive || (pr.heroHitT && this.simT - pr.heroHitT < 0.6)) continue;
        const lv = pr.body.linvel(), sp = Math.hypot(lv.x, lv.y, lv.z);
        if (sp < 8) continue;
        const t = pr.body.translation();
        if (_v.set(t.x, t.y, t.z).distanceTo(h.pos) > pr.radius + 0.7) continue;
        pr.heroHitT = this.simT;
        const e = sp * Math.min(1, pr.mass / 80);
        if (e > 14 && h.loco !== 'fly') {
          h.goRagdoll(_v2.set(lv.x, lv.y + 2, lv.z).multiplyScalar(Math.min(0.8, pr.mass / 120)).add(h.vel), { strength: 0.3 });
          this.beginCrash(e * KMH, 'crash'); this.audio.ouch(0.15, 0.8); this.ui.ouch(Math.round(e * KMH), 'crash');
          return;
        }
        this.heroFlinch(_v2.set(lv.x, 0, lv.z), e / 14, sp);
      }
    }
    const heroFast = h.mode === 'anim' && h.vel.length() > 9;
    const heroRag = h.mode === 'ragdoll' && h.ragSpeed > 6;
    for (const c of this.npcs) {
      if (c.mode !== 'anim' || c.held) continue;
      // héros en vol ou en ragdoll qui percute un mannequin
      const hp = h.mode === 'ragdoll' ? h.pivW[PELVIS] : h.pos;
      if ((heroFast || heroRag) && hp.distanceTo(c.pos) < 1.3) {
        const v = h.mode === 'ragdoll' ? h.ragdollVelocity(_v) : _v.copy(h.vel);
        c.goRagdoll(v.clone().multiplyScalar(0.9).add(_v2.set(0, 3, 0)), { strength: 0.35 });
        this.onNpcLaunched(c, v.length());
        this.audio.impact(clamp(v.length() / 30, 0.3, 1), 'body');
        if (v.length() > 20) this.triggerSlowmo(0.5);
        continue;
      }
      // objets rapides
      for (const pr of this.world.props) {
        if (!pr.alive) continue;
        const lv = pr.body.linvel();
        const sp = Math.hypot(lv.x, lv.y, lv.z);
        if (sp < 8) continue;
        const t = pr.body.translation();
        if (_v.set(t.x, t.y, t.z).distanceTo(c.pos) < pr.radius + 0.6) {
          c.goRagdoll(_v2.set(lv.x, lv.y + 2, lv.z).multiplyScalar(Math.min(1, pr.mass / 60)), { strength: 0.35 });
          this.onNpcLaunched(c, sp);
          this.audio.impact(0.7, 'body');
          break;
        }
      }
      // autres ragdolls lancés
      for (const o of this.npcs) {
        if (o === c || o.mode !== 'ragdoll' || o.ragSpeed < 9) continue;
        if (o.pivW[PELVIS].distanceTo(c.pos) < 1.1) {
          c.goRagdoll(o.ragdollVelocity(_v).multiplyScalar(0.7), { strength: 0.35 });
          this.onNpcLaunched(c, o.ragSpeed);
          this.audio.ouch(c.ai.voice, 0.8);
          break;
        }
      }
    }
    // héros en vol qui fonce dans les objets : on les éjecte
    if (heroFast) {
      for (const pr of this.world.props) {
        if (!pr.alive) continue;
        const t = pr.body.translation();
        if (_v.set(t.x, t.y, t.z).distanceTo(h.pos) < pr.radius + 1.0) {
          const k = Math.min(1.4, 400 / pr.mass + 0.2);
          pr.body.applyImpulse({ x: h.vel.x * pr.mass * k * 0.05, y: (h.vel.y * 0.05 + 1) * pr.mass * k, z: h.vel.z * pr.mass * k * 0.05 }, true);
          if (pr.kind === 'explosive') this.explode(pr);
        }
      }
    }
    // réapparition des barils, retour des objets perdus
    for (const pr of this.world.props) {
      if (pr.respawnT !== undefined && !pr.alive) {
        pr.respawnT -= 1 / 60;
        if (pr.respawnT <= 0 && pr.home && h.pos.distanceTo(_v.set(pr.home.x, pr.home.y, pr.home.z)) > 25) {
          pr.body.setTranslation(pr.home, true); pr.body.setRotation(pr.home.q, true);
          pr.body.setLinvel({ x: 0, y: 0, z: 0 }, true); pr.body.setAngvel({ x: 0, y: 0, z: 0 }, true);
          pr.body.setEnabled(true); pr.mesh.visible = true; pr.alive = true; pr.heat = 0; pr.respawnT = undefined;
        }
      }
      // quilles tombées
      // quilles verrouillées tant que rien ne les approche : le contact convexe/terrain de Rapier
      // les fait dériver toutes seules sinon (mesuré : 1 à 2 quilles tombées en 15 s sans joueur)
      if (pr.kind === 'pin' && !pr.live && pr.alive) {
        const t = pr.body.translation();
        if (this.somethingNear(t, 3.2)) pr.live = true;
        else if (!pr.body.isSleeping()) {
          pr.body.setTranslation(pr.home, false); pr.body.setRotation(pr.home.q, false);
          pr.body.setLinvel({ x: 0, y: 0, z: 0 }, false); pr.body.setAngvel({ x: 0, y: 0, z: 0 }, false);
          pr.body.sleep();
        }
      }
      if (pr.kind === 'pin' && !pr.down) {
        const r = pr.body.rotation();
        const upY = 1 - 2 * (r.x * r.x + r.z * r.z);
        if (upY < 0.5) { pr.down = true; this.stats.pinsDown++; if (this.stats.pinsDown === 10) this.ui.toast('STRIKE ! Les 10 quilles sont à terre.'); }
      }
    }
  }

  // un corps étranger (héros, mannequin, objet en mouvement) est-il à moins de r du point ?
  somethingNear(t, r) {
    const r2 = r * r, d2 = (p) => (p.x - t.x) ** 2 + (p.y - t.y) ** 2 + (p.z - t.z) ** 2;
    for (const c of [this.hero, ...this.npcs]) {
      if (d2(c.pos) < r2 * 2.5) return true;
      if (c.mode === 'ragdoll' && c.bodies) { const b = c.bodies[0].translation(); if (d2(b) < r2 * 2.5) return true; }
    }
    for (const q of this.world.props) {
      if (q.kind === 'pin' || !q.alive || q.body.isSleeping()) continue;
      if (d2(q.body.translation()) < r2) return true;
    }
    return false;
  }

  onNpcLaunched(c, speed) {
    if (c.monster) return;
    c.ai.state = 'down';
    if (!c.launched) { c.launched = true; }
    if (speed > 6) { this.stats.dummiesLaunched++; this.stats.totalOuch++; this.sessionOuch++; }
    if (speed > 0) this.audio.ouch(c.ai.voice, clamp(speed / 25, 0.3, 1));
  }

  // -------------------------------------------------------------------------
  // Mannequins
  // -------------------------------------------------------------------------
  updateNpc(c, dt) {
    const ai = c.ai;
    if (c.mode === 'ragdoll') {
      if (c.readyToRecover()) c.forceRecover();
      return;
    }
    if (c.mode === 'getup') { ai.state = 'idle'; ai.t = 1 + Math.random() * 2; return; }
    const h = this.hero;
    const toHero = _v.copy(h.pos).sub(c.pos); toHero.y = 0;
    const dHero = toHero.length();
    // fuite si le héros fonce à côté
    if (dHero < 9 && h.vel.length() > 12 && ai.state !== 'flee') { ai.state = 'flee'; ai.fleeT = 2.5 + Math.random(); }
    let desired = _v2.set(0, 0, 0), speed = 0;
    ai.t -= dt;
    if (ai.state === 'flee') {
      ai.fleeT -= dt;
      desired.copy(toHero).multiplyScalar(-1 / Math.max(dHero, 0.01)); speed = 5.2;
      if (ai.fleeT <= 0) { ai.state = 'idle'; ai.t = 1; }
    } else if (ai.state === 'walk') {
      const d = _v3.copy(ai.target).sub(c.pos); d.y = 0;
      if (d.length() < 1 || ai.t < 0) { ai.state = 'idle'; ai.t = 1.5 + Math.random() * 3; }
      else { desired.copy(d.normalize()); speed = ai.speed; }
    } else {
      if (ai.t < 0) {
        // nouvelle destination autour de l'aire de jeu, jamais dans l'eau
        const pg = this.world.playground;
        for (let k = 0; k < 8; k++) {
          const a = Math.random() * 6.28, r = 4 + Math.random() * 26;
          const x = pg.x + Math.cos(a) * r, z = pg.z + Math.sin(a) * r;
          if (!this.world.waterAt(x, z)) { ai.target.set(x, 0, z); break; }
        }
        if (c.pos.distanceTo(pg) > 80) ai.target.copy(pg);
        ai.state = 'walk'; ai.t = 12; ai.speed = 1.2 + Math.random() * 0.5;
      }
      // regarde le héros s'il est proche
      if (dHero < 12) c.yaw = angleLerp(c.yaw, Math.atan2(toHero.x, toHero.z), smooth(2, dt));
    }
    const tx = desired.x * speed, tz = desired.z * speed;
    c.vel.x = lerp(c.vel.x, tx, smooth(6, dt)); c.vel.z = lerp(c.vel.z, tz, smooth(6, dt));
    c.vel.y -= GRAVITY * dt;
    const hv = Math.hypot(c.vel.x, c.vel.z);
    if (hv > 0.3) c.yaw = angleLerp(c.yaw, Math.atan2(c.vel.x, c.vel.z), smooth(7, dt));
    c.move(dt);
    c.loco = c.grounded ? 'ground' : 'air';
    const rel = Math.atan2(toHero.x, toHero.z) - c.yaw;
    c.lookYaw = dHero < 14 ? clamp(Math.atan2(Math.sin(rel), Math.cos(rel)), -1, 1) : 0;
    if (c.pos.y < this.world.heightAt(c.pos.x, c.pos.z) - 4) c.teleport(_v.set(c.pos.x, this.world.heightAt(c.pos.x, c.pos.z) + 1.5, c.pos.z));
  }

  // -------------------------------------------------------------------------
  // Caméra
  // -------------------------------------------------------------------------
  updateCamera(realDt, dt) {
    const cam = this.cam, h = this.hero, look = this.input.consume();
    cam.yaw -= look.x; cam.pitch = clamp(cam.pitch + look.y, -1.15, 1.25);
    const manual = Math.abs(look.x) + Math.abs(look.y) > 0.0005;
    cam.idleT = manual ? 0 : cam.idleT + realDt;
    const rag = h.mode === 'ragdoll' || h.mode === 'getup';
    const spd = rag ? (h.ragSpeed || 0) : h.vel.length();
    // suivi automatique derrière la trajectoire en vol
    if (!rag && cam.idleT > 0.8 && h.loco === 'fly' && spd > 8) {
      const vy = Math.atan2(h.vel.x, h.vel.z);
      cam.yaw = angleLerp(cam.yaw, vy, smooth(1.6, realDt));
      const vp = clamp(-Math.atan2(h.vel.y, Math.hypot(h.vel.x, h.vel.z)) * 0.6 + 0.12, -0.8, 0.9);
      cam.pitch = lerp(cam.pitch, vp, smooth(1.0, realDt));
    } else if (!rag && cam.idleT > 1.5 && h.loco === 'ground' && Math.hypot(h.vel.x, h.vel.z) > 5) {
      cam.yaw = angleLerp(cam.yaw, h.yaw, smooth(0.7, realDt));
    }
    // cible
    const tgt = _v;
    if (rag) tgt.copy(h.pivW[PELVIS]).add(_v2.set(0, 0.5, 0));
    else {
      tgt.copy(h.pos).add(_v2.set(0, 0.75 - 0.35 * h.flyBlend + h.pelvisY * 0.5, 0));
      // épaule droite (visée)
      tgt.addScaledVector(_v2.set(-Math.cos(cam.yaw), 0, Math.sin(cam.yaw)), 0.42 * (1 - h.flyBlend * 0.6));
    }
    cam.target.lerp(tgt, smooth(rag ? 7 : 14, realDt));
    // distance
    let dist = 4.6;
    if (h.loco === 'fly' && !rag) dist = 5.5 + Math.min(spd * 0.07, 6);
    if (rag) dist = 6;
    if (this.timeScale < 0.6) dist -= 1.3 * (1 - this.timeScale);
    if (this.held) dist += 1.2;
    cam.dist = lerp(cam.dist, dist, smooth(3, realDt));
    const fwd = _v3.set(Math.sin(cam.yaw) * Math.cos(cam.pitch), -Math.sin(cam.pitch), Math.cos(cam.yaw) * Math.cos(cam.pitch));
    const desired = _v4.copy(cam.target).addScaledVector(fwd, -cam.dist);
    // collision caméra / décor
    const ray = new this.RAPIER.Ray({ x: cam.target.x, y: cam.target.y, z: cam.target.z }, { x: -fwd.x, y: -fwd.y, z: -fwd.z });
    const hit = this.physics.castRay(ray, cam.dist, true, this.RAPIER.QueryFilterFlags.EXCLUDE_DYNAMIC | this.RAPIER.QueryFilterFlags.EXCLUDE_KINEMATIC, ((G_WORLD) << 16) | G_WORLD);
    let lim = hit ? Math.max(0.6, hit.timeOfImpact - 0.25) : cam.dist;
    // objets physiques (caisses, barils, rochers) : on ne traverse pas, mais on lisse pour éviter les à-coups
    const hitP = this.physics.castRay(ray, lim, true, this.RAPIER.QueryFilterFlags.EXCLUDE_KINEMATIC, ((G_PROP) << 16) | G_PROP);
    const pLim = hitP ? Math.max(0.7, hitP.timeOfImpact - 0.3) : lim;
    cam.propLim = Math.min(pLim, lerp(cam.propLim ?? pLim, pLim, smooth(4, realDt)));
    lim = Math.min(lim, cam.propLim);
    if (lim < cam.dist) desired.copy(cam.target).addScaledVector(fwd, -lim);
    const gy = this.world.heightAt(desired.x, desired.z) + 0.45;
    if (desired.y < gy) desired.y = gy;
    if (this.world.waterAt(desired.x, desired.z) && desired.y < this.world.waterLevel + 0.4) desired.y = this.world.waterLevel + 0.4;
    this.camPos.copy(desired);
    // secousse
    cam.shake = Math.max(0, cam.shake - realDt * 1.6);
    const s = cam.shake * cam.shake * 0.35, t = performance.now() / 1000;
    this.camera.position.copy(desired).add(_v2.set(noise1(t * 23) * s, noise1(t * 21 + 5) * s, noise1(t * 19 + 9) * s));
    this.camera.lookAt(_v2.copy(cam.target).addScaledVector(fwd, 2));
    cam.roll = lerp(cam.roll, rag && this.timeScale < 0.6 ? 0.08 : (!rag && h.loco === 'fly' ? -h.bodyRoll * 0.12 : 0), smooth(3, realDt));
    this.camera.rotateZ(cam.roll + noise1(t * 17 + 3) * s * 0.3);
    // champ de vision selon la vitesse
    const fov = 62 + clamp((spd - 8) / 70, 0, 1) * 20 - (this.timeScale < 0.6 ? 6 : 0);
    cam.fov = lerp(cam.fov, fov, smooth(3, realDt));
    if (Math.abs(this.camera.fov - cam.fov) > 0.05) { this.camera.fov = cam.fov; this.camera.updateProjectionMatrix(); this.fx.setViewport(this.viewH || innerHeight, cam.fov); }
    // visée : rayon depuis la caméra
    this.aimDir.copy(fwd);
    const res = this.raycast(this.camera.position, fwd, 220, false);
    if (res) this.aimPoint.copy(this.camera.position).addScaledVector(fwd, res.toi); else this.aimPoint.copy(this.camera.position).addScaledVector(fwd, 220);
    this.aimTarget = res && (res.ch || res.prop) ? res : null;
  }

  // -------------------------------------------------------------------------
  // Effets continus, audio, HUD
  // -------------------------------------------------------------------------
  updateFxAndAudio(dt, realDt) {
    const h = this.hero;
    const fly = h.mode === 'anim' && h.loco === 'fly';
    const spd = h.mode === 'ragdoll' ? (h.ragSpeed || 0) : h.vel.length();
    // traînées de condensation : mains et pieds en vol rapide
    const on = fly ? clamp((spd - 32) / 22, 0, 1) : 0;
    const heads = this._heads || (this._heads = [new THREE.Vector3(), new THREE.Vector3(), new THREE.Vector3(), new THREE.Vector3()]);
    heads[0].setFromMatrixPosition(h.bones[LAR].matrixWorld);
    heads[1].setFromMatrixPosition(h.bones[LAL].matrixWorld);
    heads[2].setFromMatrixPosition(h.bones[FOOTL] ? h.bones[FOOTL].matrixWorld : h.bones[SHL].matrixWorld);
    heads[3].setFromMatrixPosition(h.bones[FOOTR] ? h.bones[FOOTR].matrixWorld : h.bones[SHR].matrixWorld);
    // Mach : cône de vapeur près du mur du son
    if (this.fx.setMach) this.fx.setMach(fly && spd > 45, _v.setFromMatrixPosition(h.bones[CHEST].matrixWorld), _v2.copy(h.vel).normalize(), spd);
    // Emprise : champ cinétique autour de l'objet tenu
    if (this.fx.setField) {
      let fp = null, fr = 1;
      if (this.held && this.held.kind === 'prop') { const t = this.held.prop.body.translation(); fp = _v3.set(t.x, t.y, t.z); fr = clamp(this.held.prop.radius || 0.8, 0.4, 2.2); }
      else if (this.held && this.held.ch && this.held.ch.pivW) { fp = _v3.copy(this.held.ch.pivW[CHEST]); fr = 0.9; }
      const hand = _v4.setFromMatrixPosition(h.bones[LAR].matrixWorld).add(_v.setFromMatrixPosition(h.bones[LAL].matrixWorld)).multiplyScalar(0.5);
      this.fx.setField(!!fp, fp || hand, fr, hand);
    }
    // L'Éclat : pulsation au sternum (énergie, charge de la Frappe, sursaut au Retour de force)
    const core = h.mesh && h.mesh.material && h.mesh.material.userData.uCore;
    if (core) {
      const e = this.energy / 100, ch = this.charging ? clamp((this.punchHold - 0.45) / 0.8, 0, 1) : 0;
      this.coreSurge = Math.max(0, this.coreSurge - realDt * 1.6);
      const pulse = 0.5 + 0.5 * Math.sin(this.simT * (2.2 + 2.5 * e + ch * 14));
      core.value = (0.55 + 1.1 * e) * (0.82 + 0.3 * pulse) + ch * (1.6 + 1.4 * pulse) + this.coreSurge * this.coreSurge * 5;
    }
    this.fx.update(dt, this.camera.position, heads, [on, on, on * 0.75, on * 0.75]);
    // rase-mottes : poussière soulevée
    if (fly && spd > 20) {
      const ground = this.world.heightAt(h.pos.x, h.pos.z);
      const alt = h.pos.y - ground;
      if (alt < 6) {
        const water = this.world.waterAt(h.pos.x, h.pos.z);
        const k = (1 - alt / 6) * Math.min(1, spd / 50);
        if (Math.random() < k * 1.5) {
          if (water) this.fx.smoke.emit(h.pos.x, this.world.waterLevel + 0.1, h.pos.z, -h.vel.x * 0.1 + (Math.random() - 0.5) * 3, 4 + Math.random() * 5, -h.vel.z * 0.1 + (Math.random() - 0.5) * 3, 0.9, 0.4, 1.4, 0.85, 0.93, 1, 0.6, 12, 0.6);
          else this.fx.dust(_v.set(h.pos.x, ground, h.pos.z), 0.2 * k);
        }
        this.stats.lowFly += spd * dt;
      }
    }
    if (h.pos.y > this.stats.maxAlt) this.stats.maxAlt = Math.round(h.pos.y - 0);
    // plongeon dans le lac
    if (h.mode === 'ragdoll' && this.crashStart && !this.stats.lakeDive) {
      const p = h.pivW[PELVIS];
      if (this.world.waterAt(p.x, p.z) && p.y < this.world.waterLevel + 0.5 && this.lastFallStartY - this.world.waterLevel > 100) { this.stats.lakeDive = true; }
    }
    this.audio.update(realDt, {
      speed: spd, flying: fly, altitude: h.pos.y - this.world.heightAt(h.pos.x, h.pos.z),
      grounded: h.grounded, inWater: !!h.inWater,
    });
    this.ui.hud({
      energy: this.energy, speed: Math.round(spd * KMH), alt: Math.max(0, Math.round(h.pos.y - this.world.heightAt(h.pos.x, h.pos.z) - 0.9)),
      ouch: this.sessionOuch, record: this.stats.maxImpact, fly, held: !!this.held, mode: h.mode, loco: h.loco,
      aim: !!this.aimTarget, slow: this.timeScale,
    });
    void realDt;
  }

  updateStats(dt) {
    this.saveT += dt;
    for (const c of CHALLENGES) {
      if (this.stats.done.includes(c.id)) continue;
      if (c.test(this.stats)) { this.stats.done.push(c.id); this.ui.toast('Défi réussi : ' + c.label); this.audio.uiClick(); }
    }
    if (this.saveT > 3) { this.saveT = 0; this.save(); }
  }

  save() { try { const s = { ...this.stats }; delete s.pinsDown; localStorage.setItem('cassecou.stats', JSON.stringify(s)); } catch { /* stockage plein */ } }

  surfaceAt(p) {
    if (this.world.waterAt(p.x, p.z)) return 'water';
    const n = this.world.normalAt(p.x, p.z, _v2);
    return n.y < 0.8 ? 'rock' : 'grass';
  }

  vibrate(ms) { if (this.settings.vibrate && navigator.vibrate) navigator.vibrate(ms); }

  challenges() { return CHALLENGES.map((c) => ({ ...c, done: this.stats.done.includes(c.id) })); }

  respawnHero() {
    const h = this.hero;
    if (h.mode === 'ragdoll') { h.destroyRagdoll(); h.mode = 'anim'; h.activeCol.setEnabled(true); }
    if (h.mode === 'getup') h.finishGetup();
    const p = this.world.spawn.clone(); p.y = this.world.heightAt(p.x, p.z) + 0.95;
    h.teleport(p); h.loco = 'ground'; h.setFlightCollider(false); h.activeCol.setEnabled(true);
    this.crashStart = null;
  }
}

export { CHALLENGES };
void G_PROP; void G_RAGDOLL; void HEAD;
