// CASSE-COU — effets : particules (fumée/poussière, étincelles/énergie), ondes de choc,
// rayon d'énergie, traînées, cratères, éclair lumineux.
import * as THREE from 'three';
import { clamp } from './util.js';

const PVERT = /* glsl */`
attribute float size; attribute vec4 col;
varying vec4 vCol;
varying float vNear;
uniform float uScale;
#include <fog_pars_vertex>
void main(){
  vCol = col;
  vec4 mvPosition = modelViewMatrix * vec4(position, 1.0);
  gl_PointSize = min(size * uScale / max(-mvPosition.z, 0.1), 220.0);
  vNear = smoothstep(0.6, 4.5, -mvPosition.z);
  gl_Position = projectionMatrix * mvPosition;
  #include <fog_vertex>
}`;
const PFRAG_SOFT = /* glsl */`
varying vec4 vCol;
varying float vNear;
#include <fog_pars_fragment>
void main(){
  vec2 c = gl_PointCoord - 0.5;
  float d = length(c) * 2.0;
  if (d > 1.0) discard;
  float a = (1.0 - d * d); a *= a;
  // léger relief pour la fumée : plus sombre en bas
  float shade = 0.82 + 0.18 * (0.5 - c.y);
  gl_FragColor = vec4(vCol.rgb * shade, vCol.a * a * vNear);
  #include <fog_fragment>
}`;
const PFRAG_GLOW = /* glsl */`
varying vec4 vCol;
varying float vNear;
#include <fog_pars_fragment>
void main(){
  float d = length(gl_PointCoord - 0.5) * 2.0;
  float a = exp(-d * d * 3.5) * (1.0 - smoothstep(0.85, 1.0, d));
  gl_FragColor = vec4(vCol.rgb * a * vCol.a * vNear, 1.0);
  #include <fog_fragment>
}`;

class Pool {
  constructor(scene, max, additive) {
    this.max = max; this.n = 0;
    this.pos = new Float32Array(max * 3); this.vel = new Float32Array(max * 3);
    this.col = new Float32Array(max * 4); this.size = new Float32Array(max);
    this.life = new Float32Array(max); this.maxLife = new Float32Array(max);
    this.s0 = new Float32Array(max); this.s1 = new Float32Array(max);
    this.a0 = new Float32Array(max); this.grav = new Float32Array(max); this.drag = new Float32Array(max);
    this.base = new Float32Array(max * 3);
    const g = new THREE.BufferGeometry();
    this.aPos = new THREE.BufferAttribute(this.pos, 3).setUsage(THREE.DynamicDrawUsage);
    this.aCol = new THREE.BufferAttribute(this.col, 4).setUsage(THREE.DynamicDrawUsage);
    this.aSize = new THREE.BufferAttribute(this.size, 1).setUsage(THREE.DynamicDrawUsage);
    g.setAttribute('position', this.aPos); g.setAttribute('col', this.aCol); g.setAttribute('size', this.aSize);
    g.setDrawRange(0, 0);
    this.uniforms = THREE.UniformsUtils.merge([THREE.UniformsLib.fog, { uScale: { value: 400 } }]);
    const m = new THREE.ShaderMaterial({
      vertexShader: PVERT, fragmentShader: additive ? PFRAG_GLOW : PFRAG_SOFT, uniforms: this.uniforms,
      transparent: true, depthWrite: false, fog: true,
      blending: additive ? THREE.AdditiveBlending : THREE.NormalBlending,
    });
    this.points = new THREE.Points(g, m);
    this.points.frustumCulled = false;
    this.points.renderOrder = additive ? 3 : 2;
    scene.add(this.points);
    this.geo = g;
  }
  emit(x, y, z, vx, vy, vz, life, s0, s1, r, gc, b, a, grav = 0, drag = 0) {
    let i = this.n;
    if (i >= this.max) { i = (Math.random() * this.max) | 0; } else this.n++;
    this.pos[i * 3] = x; this.pos[i * 3 + 1] = y; this.pos[i * 3 + 2] = z;
    this.vel[i * 3] = vx; this.vel[i * 3 + 1] = vy; this.vel[i * 3 + 2] = vz;
    this.life[i] = life; this.maxLife[i] = life; this.s0[i] = s0; this.s1[i] = s1;
    this.base[i * 3] = r; this.base[i * 3 + 1] = gc; this.base[i * 3 + 2] = b; this.a0[i] = a;
    this.grav[i] = grav; this.drag[i] = drag;
  }
  update(dt) {
    let n = this.n;
    for (let i = 0; i < n; i++) {
      this.life[i] -= dt;
      if (this.life[i] <= 0) {
        // retire en échangeant avec le dernier
        n--;
        if (i !== n) {
          for (const arr of [this.pos, this.vel, this.base]) { arr[i * 3] = arr[n * 3]; arr[i * 3 + 1] = arr[n * 3 + 1]; arr[i * 3 + 2] = arr[n * 3 + 2]; }
          for (const arr of [this.life, this.maxLife, this.s0, this.s1, this.a0, this.grav, this.drag]) arr[i] = arr[n];
        }
        i--; continue;
      }
      const k = 1 - this.life[i] / this.maxLife[i];
      const dr = Math.max(0, 1 - this.drag[i] * dt);
      this.vel[i * 3] *= dr; this.vel[i * 3 + 1] = this.vel[i * 3 + 1] * dr - this.grav[i] * dt; this.vel[i * 3 + 2] *= dr;
      this.pos[i * 3] += this.vel[i * 3] * dt; this.pos[i * 3 + 1] += this.vel[i * 3 + 1] * dt; this.pos[i * 3 + 2] += this.vel[i * 3 + 2] * dt;
      this.size[i] = this.s0[i] + (this.s1[i] - this.s0[i]) * k;
      const fade = k < 0.1 ? k / 0.1 : 1 - (k - 0.1) / 0.9;
      this.col[i * 4] = this.base[i * 3]; this.col[i * 4 + 1] = this.base[i * 3 + 1]; this.col[i * 4 + 2] = this.base[i * 3 + 2];
      this.col[i * 4 + 3] = this.a0[i] * Math.max(0, fade);
    }
    this.n = n;
    this.geo.setDrawRange(0, n);
    this.aPos.needsUpdate = true; this.aCol.needsUpdate = true; this.aSize.needsUpdate = true;
  }
}

// Ruban de traînée (vol rapide)
class Ribbon {
  constructor(scene, count, color, width) {
    this.count = count; this.width = width;
    this.pts = Array.from({ length: count }, () => new THREE.Vector3());
    this.active = 0;
    const g = new THREE.BufferGeometry();
    this.posArr = new Float32Array(count * 2 * 3);
    this.alpha = new Float32Array(count * 2);
    g.setAttribute('position', new THREE.BufferAttribute(this.posArr, 3).setUsage(THREE.DynamicDrawUsage));
    g.setAttribute('alpha', new THREE.BufferAttribute(this.alpha, 1).setUsage(THREE.DynamicDrawUsage));
    const idx = [];
    for (let i = 0; i < count - 1; i++) { const a = i * 2; idx.push(a, a + 1, a + 2, a + 1, a + 3, a + 2); }
    g.setIndex(idx);
    this.geo = g;
    this.mat = new THREE.ShaderMaterial({
      uniforms: { uColor: { value: new THREE.Color(color) }, uOpacity: { value: 0 } },
      vertexShader: 'attribute float alpha; varying float vA; void main(){ vec4 mv = modelViewMatrix * vec4(position,1.0); vA = alpha * smoothstep(2.5, 7.0, -mv.z); gl_Position = projectionMatrix * mv; }',
      fragmentShader: 'uniform vec3 uColor; uniform float uOpacity; varying float vA; void main(){ gl_FragColor = vec4(uColor * vA * uOpacity, 1.0); }',
      transparent: true, depthWrite: false, blending: THREE.AdditiveBlending, side: THREE.DoubleSide,
    });
    this.mesh = new THREE.Mesh(g, this.mat);
    this.mesh.frustumCulled = false;
    scene.add(this.mesh);
    this._a = new THREE.Vector3(); this._b = new THREE.Vector3();
  }
  update(head, camPos, opacity) {
    for (let i = this.count - 1; i > 0; i--) this.pts[i].copy(this.pts[i - 1]);
    this.pts[0].copy(head);
    if (this.active < this.count) { for (let i = this.active; i < this.count; i++) this.pts[i].copy(head); this.active = this.count; }
    this.mat.uniforms.uOpacity.value = opacity * 0.75;
    this.mesh.visible = opacity > 0.01;
    if (!this.mesh.visible) { this.active = 0; return; }
    for (let i = 0; i < this.count; i++) {
      const p = this.pts[i], q = this.pts[Math.min(i + 1, this.count - 1)];
      const dir = this._a.copy(p).sub(i === this.count - 1 ? this.pts[i - 1] : q);
      if (i === this.count - 1) dir.negate();
      const side = this._b.copy(p).sub(camPos).cross(dir).normalize();
      const w = this.width * (1 - i / this.count);
      this.posArr.set([p.x + side.x * w, p.y + side.y * w, p.z + side.z * w, p.x - side.x * w, p.y - side.y * w, p.z - side.z * w], i * 6);
      const a = Math.pow(1 - i / (this.count - 1), 1.6);
      this.alpha[i * 2] = a; this.alpha[i * 2 + 1] = a;
    }
    this.geo.attributes.position.needsUpdate = true;
    this.geo.attributes.alpha.needsUpdate = true;
  }
}

function craterTexture() {
  const c = document.createElement('canvas'); c.width = c.height = 128;
  const g = c.getContext('2d');
  const grd = g.createRadialGradient(64, 64, 4, 64, 64, 64);
  grd.addColorStop(0, 'rgba(25,18,12,0.95)');
  grd.addColorStop(0.45, 'rgba(45,33,22,0.85)');
  grd.addColorStop(0.62, 'rgba(70,52,34,0.7)');
  grd.addColorStop(0.78, 'rgba(120,96,64,0.35)');
  grd.addColorStop(1, 'rgba(120,96,64,0)');
  g.fillStyle = grd; g.fillRect(0, 0, 128, 128);
  // fissures rayonnantes
  g.strokeStyle = 'rgba(20,14,10,0.6)'; g.lineWidth = 1.5;
  for (let i = 0; i < 14; i++) {
    const a = (i / 14) * Math.PI * 2 + Math.random() * 0.3;
    g.beginPath(); g.moveTo(64 + Math.cos(a) * 18, 64 + Math.sin(a) * 18);
    let r = 18, x = 64, y = 64;
    while (r < 58) { r += 6 + Math.random() * 6; x = 64 + Math.cos(a + (Math.random() - 0.5) * 0.4) * r; y = 64 + Math.sin(a + (Math.random() - 0.5) * 0.4) * r; g.lineTo(x, y); }
    g.stroke();
  }
  const t = new THREE.CanvasTexture(c);
  t.colorSpace = THREE.SRGBColorSpace;
  return t;
}

export class FX {
  constructor(scene, quality = 'high') {
    this.scene = scene;
    const big = quality === 'low' ? 0.5 : 1;
    this.smoke = new Pool(scene, Math.floor(1400 * big), false);
    this.glow = new Pool(scene, Math.floor(1400 * big), true);
    this.density = big;

    // anneaux d'onde de choc
    this.rings = [];
    const ringGeo = new THREE.RingGeometry(0.82, 1, 64, 1);
    for (let i = 0; i < 8; i++) {
      const m = new THREE.Mesh(ringGeo, new THREE.MeshBasicMaterial({ color: 0x9ff6ff, transparent: true, opacity: 0, blending: THREE.AdditiveBlending, depthWrite: false, side: THREE.DoubleSide }));
      m.visible = false; m.renderOrder = 4; scene.add(m);
      this.rings.push({ mesh: m, t: 0, dur: 1, r0: 1, r1: 10, a: 1 });
    }

    // rayon
    const cyl = new THREE.CylinderGeometry(1, 1, 1, 12, 1, true); cyl.translate(0, 0.5, 0); cyl.rotateX(Math.PI / 2);
    this.beamCore = new THREE.Mesh(cyl, new THREE.MeshBasicMaterial({ color: 0xffffff, transparent: true, opacity: 0.95, blending: THREE.AdditiveBlending, depthWrite: false }));
    this.beamGlow = new THREE.Mesh(cyl, new THREE.MeshBasicMaterial({ color: 0x3fd8ff, transparent: true, opacity: 0.45, blending: THREE.AdditiveBlending, depthWrite: false }));
    this.beamCore.visible = this.beamGlow.visible = false;
    this.beamCore.renderOrder = this.beamGlow.renderOrder = 5;
    scene.add(this.beamCore, this.beamGlow);

    // lumière d'éclair (toujours présente pour éviter les recompilations de shaders)
    this.flash = new THREE.PointLight(0x9ff6ff, 0, 30, 2);
    scene.add(this.flash);
    this.flashI = 0;

    // traînées
    this.trails = [new Ribbon(scene, 12, 0x5ff0ff, 0.05), new Ribbon(scene, 12, 0x9ff6ff, 0.035), new Ribbon(scene, 12, 0x9ff6ff, 0.035)];

    // cratères
    this.craterTex = craterTexture();
    const cg = new THREE.PlaneGeometry(1, 1); cg.rotateX(-Math.PI / 2);
    this.craters = new THREE.InstancedMesh(cg, new THREE.MeshStandardMaterial({ map: this.craterTex, transparent: true, depthWrite: false, roughness: 1, polygonOffset: true, polygonOffsetFactor: -2, polygonOffsetUnits: -2 }), 24);
    this.craters.count = 0; this.craters.receiveShadow = true; this.craters.renderOrder = 1;
    this.craters.frustumCulled = false;
    scene.add(this.craters);
    this.craterIdx = 0;
    this._m = new THREE.Matrix4(); this._q = new THREE.Quaternion(); this._v = new THREE.Vector3(); this._s = new THREE.Vector3();
  }

  setViewport(heightPx, fovDeg) {
    const s = heightPx / (2 * Math.tan(THREE.MathUtils.degToRad(fovDeg) / 2));
    this.smoke.uniforms.uScale.value = s; this.glow.uniforms.uScale.value = s;
  }

  // poussière soulevée (atterrissage, impact)
  dust(p, strength = 1, color = [0.62, 0.54, 0.42]) {
    strength = Math.min(strength, 1.6);
    const n = Math.floor((8 + 26 * strength) * this.density);
    for (let i = 0; i < n; i++) {
      const a = Math.random() * Math.PI * 2, sp = (3 + Math.random() * 8) * (0.5 + strength);
      const sh = 0.85 + Math.random() * 0.3;
      this.smoke.emit(p.x + Math.cos(a) * 0.3, p.y + 0.15, p.z + Math.sin(a) * 0.3,
        Math.cos(a) * sp, Math.random() * 2.2 * (0.4 + strength), Math.sin(a) * sp,
        1.0 + Math.random() * 1.4, 0.5 + strength * 0.5, 1.6 + strength * 2.4, color[0] * sh, color[1] * sh, color[2] * sh, 0.38, -0.4, 2.4);
    }
    // mottes de terre
    for (let i = 0; i < n * 0.4; i++) {
      const a = Math.random() * Math.PI * 2, sp = (3 + Math.random() * 6) * strength;
      this.smoke.emit(p.x, p.y + 0.1, p.z, Math.cos(a) * sp, 3 + Math.random() * 7 * strength, Math.sin(a) * sp,
        0.8 + Math.random() * 0.6, 0.18, 0.12, 0.25, 0.19, 0.13, 0.95, 15, 0.2);
    }
  }

  splash(p, strength = 1) {
    const n = Math.floor((20 + 60 * strength) * this.density);
    for (let i = 0; i < n; i++) {
      const a = Math.random() * Math.PI * 2, sp = Math.random() * 4 * strength + 1;
      this.smoke.emit(p.x, p.y, p.z, Math.cos(a) * sp, 4 + Math.random() * 9 * strength, Math.sin(a) * sp,
        0.7 + Math.random() * 0.7, 0.25, 0.7, 0.85, 0.93, 1.0, 0.7, 14, 0.5);
    }
    this.ring(p, 0.5, 4 + strength * 4, 0.9, 0.6, 0xdff6ff, false);
  }

  sparks(p, n = 20, color = [0.6, 0.95, 1.0], speed = 8) {
    n = Math.floor(n * this.density);
    for (let i = 0; i < n; i++) {
      const v = this._v.randomDirection().multiplyScalar(speed * (0.3 + Math.random()));
      this.glow.emit(p.x, p.y, p.z, v.x, v.y + 2, v.z, 0.25 + Math.random() * 0.5, 0.25, 0.05, color[0], color[1], color[2], 1.4, 12, 1.5);
    }
  }

  energyBurst(p, n = 40) {
    n = Math.floor(n * this.density);
    for (let i = 0; i < n; i++) {
      const v = this._v.randomDirection().multiplyScalar(2 + Math.random() * 10);
      this.glow.emit(p.x, p.y, p.z, v.x, v.y, v.z, 0.4 + Math.random() * 0.6, 0.6, 0.1, 0.4, 0.9, 1.0, 1.2, 0, 3);
    }
  }

  explosion(p) {
    for (let i = 0; i < 60 * this.density; i++) {
      const v = this._v.randomDirection().multiplyScalar(4 + Math.random() * 14);
      this.glow.emit(p.x, p.y + 0.5, p.z, v.x, Math.abs(v.y) + 2, v.z, 0.35 + Math.random() * 0.5, 2.2, 0.6, 1.0, 0.55 + Math.random() * 0.3, 0.15, 1.6, 2, 3);
    }
    for (let i = 0; i < 50 * this.density; i++) {
      const v = this._v.randomDirection().multiplyScalar(1.5 + Math.random() * 5);
      const g = 0.12 + Math.random() * 0.12;
      this.smoke.emit(p.x, p.y + 0.8, p.z, v.x, Math.abs(v.y) * 1.5 + 2, v.z, 2.5 + Math.random() * 2.5, 1.8, 6.5, g, g, g * 0.95, 0.75, -1.2, 0.9);
    }
    this.sparks(p, 50, [1, 0.7, 0.3], 18);
    this.ring(p, 1, 14, 0.6, 0.9, 0xffb36b, true);
    this.flashAt(p, 60, 0xffa050);
  }

  // anneau horizontal (sol) ou orienté (bang supersonique)
  ring(p, r0, r1, dur, alpha, color = 0x9ff6ff, ground = true, normal = null) {
    const r = this.rings.find((x) => !x.mesh.visible) || this.rings[0];
    r.mesh.visible = true; r.t = 0; r.dur = dur; r.r0 = r0; r.r1 = r1; r.a = alpha;
    r.mesh.material.color.set(color);
    r.mesh.position.copy(p);
    if (ground || !normal) r.mesh.quaternion.setFromAxisAngle(this._v.set(1, 0, 0), -Math.PI / 2);
    else r.mesh.quaternion.setFromUnitVectors(this._v.set(0, 0, 1), normal);
    if (ground) r.mesh.position.y += 0.25;
  }

  shockwave(p, power = 1) {
    this.ring(p, 0.5, 10 * power, 0.55, 1.0, 0x9ff6ff, true);
    this.ring(p, 0.5, 15 * power, 0.9, 0.5, 0xffffff, true);
    this.dust(p, 0.8 + power * 0.7);
    this.energyBurst(this._v.copy(p).setY(p.y + 0.5), 50 * power);
    this.flashAt(p, 25 * power, 0x9ff6ff);
  }

  flashAt(p, intensity, color = 0x9ff6ff) {
    this.flash.position.copy(p); this.flash.position.y += 1.5;
    this.flash.color.set(color);
    this.flashI = Math.max(this.flashI, intensity);
  }

  crater(p, normal, size) {
    const i = this.craterIdx++ % 24;
    this._q.setFromUnitVectors(this._v.set(0, 1, 0), normal);
    const rot = new THREE.Quaternion().setFromAxisAngle(this._v.set(0, 1, 0), Math.random() * 6.28);
    this._q.multiply(rot);
    this._m.compose(this._s.copy(p).addScaledVector(normal, 0.04), this._q, new THREE.Vector3(size, 1, size));
    this.craters.setMatrixAt(i, this._m);
    this.craters.count = Math.min(24, Math.max(this.craters.count, i + 1));
    this.craters.instanceMatrix.needsUpdate = true;
  }

  setBeam(on, from, to, t) {
    this.beamCore.visible = this.beamGlow.visible = on;
    if (!on) return;
    const len = from.distanceTo(to);
    const w = 0.05 + Math.sin(t * 60) * 0.01;
    for (const [m, r] of [[this.beamCore, w], [this.beamGlow, w * 4 + Math.sin(t * 37) * 0.03]]) {
      m.position.copy(from);
      m.lookAt(to);
      m.scale.set(r, r, len);
    }
    if (Math.random() < 0.7) this.sparks(to, 4, [0.6, 0.95, 1], 6);
    this.flashAt(to, 12, 0x7fe9ff);
  }

  update(dt, camPos, trailHeads, trailOn) {
    this.smoke.update(dt); this.glow.update(dt);
    for (const r of this.rings) {
      if (!r.mesh.visible) continue;
      r.t += dt;
      const k = r.t / r.dur;
      if (k >= 1) { r.mesh.visible = false; continue; }
      const e = 1 - Math.pow(1 - k, 3);
      const s = r.r0 + (r.r1 - r.r0) * e;
      r.mesh.scale.set(s, s, s);
      r.mesh.material.opacity = r.a * (1 - k) * (1 - k);
    }
    this.flashI *= Math.exp(-dt * 9);
    this.flash.intensity = this.flashI < 0.05 ? 0 : this.flashI;
    for (let i = 0; i < this.trails.length; i++) this.trails[i].update(trailHeads[i], camPos, clamp(trailOn[i], 0, 1));
  }
}
