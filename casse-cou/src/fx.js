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

// Traînée de condensation (vol rapide) : ruban face caméra, bords doux, s'élargit en vieillissant
class Ribbon {
  constructor(scene, count, color, width) {
    this.count = count; this.width = width;
    this.pts = Array.from({ length: count }, () => new THREE.Vector3());
    this.active = 0;
    const g = new THREE.BufferGeometry();
    this.posArr = new Float32Array(count * 2 * 3);
    this.alpha = new Float32Array(count * 2);
    const side = new Float32Array(count * 2);
    for (let i = 0; i < count; i++) { side[i * 2] = 1; side[i * 2 + 1] = -1; }
    g.setAttribute('position', new THREE.BufferAttribute(this.posArr, 3).setUsage(THREE.DynamicDrawUsage));
    g.setAttribute('alpha', new THREE.BufferAttribute(this.alpha, 1).setUsage(THREE.DynamicDrawUsage));
    g.setAttribute('side', new THREE.BufferAttribute(side, 1));
    const idx = [];
    for (let i = 0; i < count - 1; i++) { const a = i * 2; idx.push(a, a + 1, a + 2, a + 1, a + 3, a + 2); }
    g.setIndex(idx);
    this.geo = g;
    this.mat = new THREE.ShaderMaterial({
      uniforms: { uColor: { value: new THREE.Color(color) }, uOpacity: { value: 0 } },
      vertexShader: 'attribute float alpha; attribute float side; varying float vA; varying float vS; void main(){ vec4 mv = modelViewMatrix * vec4(position,1.0); vA = alpha * smoothstep(1.5, 5.0, -mv.z); vS = side; gl_Position = projectionMatrix * mv; }',
      fragmentShader: 'uniform vec3 uColor; uniform float uOpacity; varying float vA; varying float vS; void main(){ float e = 1.0 - vS * vS; gl_FragColor = vec4(uColor, vA * uOpacity * e * e); }',
      transparent: true, depthWrite: false, side: THREE.DoubleSide,
    });
    this.mesh = new THREE.Mesh(g, this.mat);
    this.mesh.frustumCulled = false; this.mesh.renderOrder = 3;
    scene.add(this.mesh);
    this._a = new THREE.Vector3(); this._b = new THREE.Vector3();
  }
  update(head, camPos, opacity) {
    for (let i = this.count - 1; i > 0; i--) this.pts[i].copy(this.pts[i - 1]);
    this.pts[0].copy(head);
    if (this.active < this.count) { for (let i = this.active; i < this.count; i++) this.pts[i].copy(head); this.active = this.count; }
    this.mat.uniforms.uOpacity.value = opacity * 0.55;
    this.mesh.visible = opacity > 0.01;
    if (!this.mesh.visible) { this.active = 0; return; }
    for (let i = 0; i < this.count; i++) {
      const p = this.pts[i], q = this.pts[Math.min(i + 1, this.count - 1)];
      const dir = this._a.copy(p).sub(i === this.count - 1 ? this.pts[i - 1] : q);
      if (i === this.count - 1) dir.negate();
      const side = this._b.copy(p).sub(camPos).cross(dir);
      if (side.lengthSq() < 1e-10) side.copy(this._last || this._b.set(0, 1, 0)); else side.normalize();
      this._last = (this._last || new THREE.Vector3()).copy(side);
      const k = i / (this.count - 1);
      const w = this.width * (0.35 + 2.2 * k);
      this.posArr.set([p.x + side.x * w, p.y + side.y * w, p.z + side.z * w, p.x - side.x * w, p.y - side.y * w, p.z - side.z * w], i * 6);
      const a = Math.min(1, k * 8) * Math.pow(1 - k, 1.3);
      this.alpha[i * 2] = a; this.alpha[i * 2 + 1] = a;
    }
    this.geo.attributes.position.needsUpdate = true;
    this.geo.attributes.alpha.needsUpdate = true;
  }
}

// Étincelles étirées selon la vitesse (une seule draw call) : métal chauffé qui refroidit
// du blanc-jaune vers l'orange puis le rouge. Rebond sur le sol si ground() est fourni.
class Streaks {
  constructor(scene, max) {
    this.max = max; this.n = 0;
    this.pos = new Float32Array(max * 3); this.vel = new Float32Array(max * 3);
    this.base = new Float32Array(max * 3); this.life = new Float32Array(max); this.maxLife = new Float32Array(max);
    this.w = new Float32Array(max); this.len = new Float32Array(max); this.a0 = new Float32Array(max);
    this.grav = new Float32Array(max); this.drag = new Float32Array(max); this.cool = new Float32Array(max);
    const g = new THREE.BufferGeometry();
    this.vp = new Float32Array(max * 4 * 3); this.vc = new Float32Array(max * 4 * 4);
    const q = new Float32Array(max * 4 * 2), idx = new Uint32Array(max * 6);
    for (let i = 0; i < max; i++) {
      q.set([-1, 0, 1, 0, -1, 1, 1, 1], i * 8);
      const v = i * 4; idx.set([v, v + 1, v + 2, v + 1, v + 3, v + 2], i * 6);
    }
    this.aP = new THREE.BufferAttribute(this.vp, 3).setUsage(THREE.DynamicDrawUsage);
    this.aC = new THREE.BufferAttribute(this.vc, 4).setUsage(THREE.DynamicDrawUsage);
    g.setAttribute('position', this.aP); g.setAttribute('col', this.aC); g.setAttribute('q', new THREE.BufferAttribute(q, 2));
    g.setIndex(new THREE.BufferAttribute(idx, 1)); g.setDrawRange(0, 0);
    this.geo = g;
    this.mesh = new THREE.Mesh(g, new THREE.ShaderMaterial({
      vertexShader: 'attribute vec4 col; attribute vec2 q; varying vec4 vC; varying vec2 vQ; void main(){ vC = col; vQ = q; vec4 mv = modelViewMatrix * vec4(position,1.0); vC.a *= smoothstep(0.8, 3.5, -mv.z); gl_Position = projectionMatrix * mv; }',
      fragmentShader: 'varying vec4 vC; varying vec2 vQ; void main(){ float a = (1.0 - vQ.x * vQ.x) * mix(0.25, 1.0, vQ.y); gl_FragColor = vec4(vC.rgb * vC.a * a, 1.0); }',
      transparent: true, depthWrite: false, blending: THREE.AdditiveBlending, side: THREE.DoubleSide,
    }));
    this.mesh.frustumCulled = false; this.mesh.renderOrder = 6; this.mesh.visible = false;
    scene.add(this.mesh);
    this._d = new THREE.Vector3(); this._s = new THREE.Vector3(); this._c = new THREE.Vector3();
  }
  // len : durée (s) de l'étirement le long de la vitesse ; cool : 1 = refroidit vers le rouge
  emit(x, y, z, vx, vy, vz, life, w, len, r, g, b, a, grav = 14, drag = 0.6, cool = 1) {
    let i = this.n;
    if (i >= this.max) i = (Math.random() * this.max) | 0; else this.n++;
    this.pos.set([x, y, z], i * 3); this.vel.set([vx, vy, vz], i * 3); this.base.set([r, g, b], i * 3);
    this.life[i] = this.maxLife[i] = life; this.w[i] = w; this.len[i] = len; this.a0[i] = a;
    this.grav[i] = grav; this.drag[i] = drag; this.cool[i] = cool;
  }
  update(dt, camPos, ground) {
    let n = this.n;
    const P = this.pos, V = this.vel;
    for (let i = 0; i < n; i++) {
      this.life[i] -= dt;
      if (this.life[i] <= 0) {
        n--;
        if (i !== n) {
          for (const arr of [P, V, this.base]) { arr[i * 3] = arr[n * 3]; arr[i * 3 + 1] = arr[n * 3 + 1]; arr[i * 3 + 2] = arr[n * 3 + 2]; }
          for (const arr of [this.life, this.maxLife, this.w, this.len, this.a0, this.grav, this.drag, this.cool]) arr[i] = arr[n];
        }
        i--; continue;
      }
      const dr = Math.max(0, 1 - this.drag[i] * dt), j = i * 3;
      V[j] *= dr; V[j + 1] = V[j + 1] * dr - this.grav[i] * dt; V[j + 2] *= dr;
      P[j] += V[j] * dt; P[j + 1] += V[j + 1] * dt; P[j + 2] += V[j + 2] * dt;
      if (ground && this.grav[i] > 2) {
        const gy = ground(P[j], P[j + 2]);
        if (P[j + 1] < gy + 0.02 && V[j + 1] < 0) { P[j + 1] = gy + 0.02; V[j + 1] *= -0.35; V[j] *= 0.6; V[j + 2] *= 0.6; }
      }
    }
    this.n = n;
    this.mesh.visible = n > 0;
    if (!n) return;
    const d = this._d, s = this._s, c = this._c;
    for (let i = 0; i < n; i++) {
      const j = i * 3, k = this.life[i] / this.maxLife[i];
      d.set(V[j], V[j + 1], V[j + 2]).multiplyScalar(this.len[i]);
      const L = d.length();
      if (L > 3) d.multiplyScalar(3 / L); else if (L < 0.04) d.multiplyScalar(0.04 / Math.max(L, 1e-4));
      c.set(P[j] - camPos.x, P[j + 1] - camPos.y, P[j + 2] - camPos.z);
      s.copy(d).cross(c).normalize().multiplyScalar(this.w[i] * (0.4 + 0.6 * k));
      const hx = P[j], hy = P[j + 1], hz = P[j + 2], tx = hx - d.x, ty = hy - d.y, tz = hz - d.z;
      this.vp.set([tx - s.x, ty - s.y, tz - s.z, tx + s.x, ty + s.y, tz + s.z, hx - s.x, hy - s.y, hz - s.z, hx + s.x, hy + s.y, hz + s.z], i * 12);
      const cl = this.cool[i], heat = 1 - cl * (1 - k);
      const r = this.base[j], g = this.base[j + 1] * (0.35 + 0.65 * heat * heat), b = this.base[j + 2] * heat * heat * heat;
      const a = this.a0[i] * Math.min(1, k * 3) * (k < 0.9 ? 1 : (1 - k) * 10 + 0.0001);
      for (let v = 0; v < 4; v++) this.vc.set([r, g, b, a], (i * 4 + v) * 4);
    }
    this.geo.setDrawRange(0, n * 6);
    this.aP.needsUpdate = true; this.aC.needsUpdate = true;
  }
}

// Débris de roche instanciés : balistique, rebond / arrêt sur le terrain, rotation, fondu par échelle
class Rocks {
  constructor(scene, max) {
    const g = new THREE.IcosahedronGeometry(1, 0);
    const p = g.attributes.position;
    for (let i = 0; i < p.count; i++) p.setXYZ(i, p.getX(i) * (0.75 + ((i * 37) % 11) / 22), p.getY(i) * (0.55 + ((i * 53) % 7) / 14), p.getZ(i) * (0.8 + ((i * 29) % 5) / 10));
    g.computeVertexNormals();
    this.mesh = new THREE.InstancedMesh(g, new THREE.MeshStandardMaterial({ color: 0xffffff, roughness: 0.95, metalness: 0, flatShading: true }), max);
    this.mesh.instanceMatrix.setUsage(THREE.DynamicDrawUsage);
    this.mesh.count = 0; this.mesh.visible = false; this.mesh.frustumCulled = false;
    const col = new THREE.Color();
    for (let i = 0; i < max; i++) { const v = 0.75 + Math.random() * 0.35; this.mesh.setColorAt(i, col.setRGB(0.2 * v, 0.175 * v, 0.15 * v)); }
    scene.add(this.mesh);
    this.max = max; this.n = 0;
    this.st = Array.from({ length: max }, () => ({ p: new THREE.Vector3(), v: new THREE.Vector3(), q: new THREE.Quaternion(), w: new THREE.Vector3(), s: 0.2, life: 0, rest: false }));
    this._m = new THREE.Matrix4(); this._q = new THREE.Quaternion(); this._sc = new THREE.Vector3(); this._e = new THREE.Euler();
  }
  emit(x, y, z, vx, vy, vz, size, life = 3) {
    let i = this.n;
    if (i >= this.max) i = (Math.random() * this.max) | 0; else this.n++;
    const r = this.st[i];
    r.p.set(x, y, z); r.v.set(vx, vy, vz); r.s = size; r.life = life; r.rest = false;
    r.q.setFromEuler(this._e.set(Math.random() * 6, Math.random() * 6, Math.random() * 6));
    r.w.set(Math.random() - 0.5, Math.random() - 0.5, Math.random() - 0.5).multiplyScalar(18);
  }
  update(dt, ground) {
    let n = this.n;
    for (let i = 0; i < n; i++) {
      const r = this.st[i];
      r.life -= dt;
      if (r.life <= 0) { n--; const t = this.st[i]; this.st[i] = this.st[n]; this.st[n] = t; i--; continue; }
      if (!r.rest) {
        r.v.y -= 24 * dt;
        r.p.addScaledVector(r.v, dt);
        const gy = ground ? ground(r.p.x, r.p.z) + r.s * 0.45 : -1e9;
        if (r.p.y < gy) {
          r.p.y = gy;
          if (r.v.y < -3) { r.v.y *= -0.3; r.v.x *= 0.55; r.v.z *= 0.55; r.w.multiplyScalar(0.6); }
          else { r.v.set(0, 0, 0); r.rest = true; }
        }
        this._q.setFromEuler(this._e.set(r.w.x * dt, r.w.y * dt, r.w.z * dt));
        r.q.multiply(this._q);
      }
      const s = r.s * Math.min(1, r.life / 0.6);
      this._m.compose(r.p, r.q, this._sc.set(s, s, s));
      this.mesh.setMatrixAt(i, this._m);
    }
    this.n = n; this.mesh.count = n; this.mesh.visible = n > 0;
    if (n) this.mesh.instanceMatrix.needsUpdate = true;
  }
}

// Fissures en étoile (rouge = fissure nette, vert = lueur diffuse)
function crackTexture() {
  const S = 256, mk = () => { const c = document.createElement('canvas'); c.width = c.height = S; return c; };
  const a = mk(), b = mk(), ga = a.getContext('2d'), gb = b.getContext('2d');
  ga.fillStyle = gb.fillStyle = '#000'; ga.fillRect(0, 0, S, S); gb.fillRect(0, 0, S, S);
  ga.strokeStyle = gb.strokeStyle = '#fff'; ga.lineCap = gb.lineCap = 'round';
  gb.shadowColor = '#fff'; gb.shadowBlur = 10;
  const branch = (x, y, ang, len, w, depth) => {
    let r = 0;
    while (r < len) {
      const st = 6 + Math.random() * 9;
      ang += (Math.random() - 0.5) * 0.55;
      const nx = x + Math.cos(ang) * st, ny = y + Math.sin(ang) * st;
      const ww = Math.max(0.6, w * (1 - r / len));
      for (const [g, k] of [[ga, 1], [gb, 2.6]]) { g.lineWidth = ww * k; g.beginPath(); g.moveTo(x, y); g.lineTo(nx, ny); g.stroke(); }
      x = nx; y = ny; r += st;
      if (depth < 2 && Math.random() < 0.16) branch(x, y, ang + (Math.random() < 0.5 ? -1 : 1) * (0.5 + Math.random() * 0.5), (len - r) * 0.6, ww * 0.7, depth + 1);
    }
  };
  const N = 11;
  for (let i = 0; i < N; i++) {
    const ang = (i / N) * Math.PI * 2 + Math.random() * 0.4;
    branch(S / 2 + Math.cos(ang) * 8, S / 2 + Math.sin(ang) * 8, ang, 70 + Math.random() * 50, 4.2, 0);
  }
  // cœur écrasé
  const grd = ga.createRadialGradient(S / 2, S / 2, 0, S / 2, S / 2, 26);
  grd.addColorStop(0, 'rgba(255,255,255,0.9)'); grd.addColorStop(1, 'rgba(255,255,255,0)');
  ga.fillStyle = grd; ga.fillRect(0, 0, S, S);
  gb.shadowBlur = 0; const grd2 = gb.createRadialGradient(S / 2, S / 2, 0, S / 2, S / 2, 40);
  grd2.addColorStop(0, 'rgba(255,255,255,1)'); grd2.addColorStop(1, 'rgba(255,255,255,0)'); gb.fillStyle = grd2; gb.fillRect(0, 0, S, S);
  const da = ga.getImageData(0, 0, S, S).data, db = gb.getImageData(0, 0, S, S).data;
  const out = new Uint8Array(S * S * 4);
  for (let i = 0; i < S * S; i++) { out[i * 4] = da[i * 4]; out[i * 4 + 1] = db[i * 4]; out[i * 4 + 2] = 0; out[i * 4 + 3] = 255; }
  const t = new THREE.DataTexture(out, S, S, THREE.RGBAFormat);
  t.flipY = false; t.magFilter = THREE.LinearFilter; t.minFilter = THREE.LinearMipmapLinearFilter; t.generateMipmaps = true; t.needsUpdate = true;
  return t;
}

const CRACK_FRAG = /* glsl */`
uniform sampler2D map; uniform float uHeat, uFade;
varying vec2 vUv;
void main(){
  vec4 t = texture2D(map, vUv);
  float rad = length(vUv - 0.5) * 2.0;
  // la lave s'éteint d'abord en bout de fissure, puis vers le cœur
  float hot = uHeat * (1.0 - smoothstep(0.15, 0.95, rad + (1.0 - uHeat) * 0.7));
  vec3 lava = mix(vec3(1.4, 0.18, 0.02), vec3(4.2, 1.7, 0.45), t.r * hot);
  vec3 col = mix(vec3(0.035, 0.028, 0.022), lava, clamp(hot * 1.4, 0.0, 1.0) * t.r);
  col += lava * t.g * hot * 0.5;
  float edge = 1.0 - smoothstep(0.82, 1.0, rad);
  float a = max(t.r * 0.95, t.g * hot * 0.7) * uFade * edge;
  gl_FragColor = vec4(col, a);
}`;

// Brûlure de lance thermique : refroidit du jaune au rouge puis au noir (âge par instance)
const BURN_VERT = /* glsl */`
attribute float aAge; attribute float aSeed;
varying vec2 vUv; varying float vAge; varying float vSeed;
void main(){ vUv = uv; vAge = aAge; vSeed = aSeed; gl_Position = projectionMatrix * modelViewMatrix * instanceMatrix * vec4(position, 1.0); }`;
const BURN_FRAG = /* glsl */`
varying vec2 vUv; varying float vAge; varying float vSeed;
void main(){
  vec2 c = vUv - 0.5; float r = length(c) * 2.0;
  float ang = atan(c.y, c.x);
  float n = 0.5 + 0.25 * sin(ang * 5.0 + vSeed * 6.0) + 0.15 * sin(ang * 11.0 - vSeed * 9.0);
  float heat = exp(-vAge * 0.85);
  float hot = heat * (1.0 - smoothstep(0.0, 0.75, r + (1.0 - heat) * 0.45));
  vec3 em = mix(vec3(1.3, 0.12, 0.02), vec3(3.6, 2.3, 0.8), smoothstep(0.35, 0.9, hot));
  vec3 col = mix(vec3(0.025, 0.02, 0.018), em, smoothstep(0.03, 0.35, hot));
  float a = (1.0 - smoothstep(0.45, 1.0, r + (n - 0.5) * 0.35)) * (1.0 - smoothstep(16.0, 22.0, vAge));
  gl_FragColor = vec4(col, a * 0.9);
}`;

// Faisceau en couches sur un seul cylindre : cœur blanc-jaune, gaine orange, halo
const BEAM_VERT = /* glsl */`
varying vec3 vN; varying vec3 vV; varying float vZ;
void main(){ vZ = position.z; vec4 mv = modelViewMatrix * vec4(position, 1.0); vV = -mv.xyz; vN = normalMatrix * normal; gl_Position = projectionMatrix * mv; }`;
const BEAM_FRAG = /* glsl */`
uniform float uTime, uLen, uFlick;
varying vec3 vN; varying vec3 vV; varying float vZ;
void main(){
  float ndv = abs(dot(normalize(vN), normalize(vV)));
  float d = sqrt(max(0.0, 1.0 - ndv * ndv));
  float z = vZ * uLen;
  float rip = 0.5 + 0.5 * sin(z * 2.3 - uTime * 47.0) * sin(z * 0.7 + uTime * 13.0);
  float core = 1.0 - smoothstep(0.05, 0.12, d);
  float sheath = exp(-d * d * 26.0);
  float halo = exp(-d * d * 5.0) * (0.4 + 0.6 * rip) * 0.6;
  float ends = smoothstep(0.0, 0.35, z) * (1.0 - smoothstep(uLen - 0.15, uLen, z) * 0.5);
  vec3 col = core * vec3(5.0, 4.4, 3.0) + sheath * vec3(2.3, 0.95, 0.24) * (0.85 + 0.3 * rip) + halo * vec3(0.55, 0.17, 0.035);
  gl_FragColor = vec4(col * ends * uFlick, 1.0);
}`;

// Coque conique translucide bruitée : cône de vapeur (Mach) et air comprimé (frappe)
const CONE_VERT = /* glsl */`
varying float vAlong; varying float vAng; varying vec3 vN; varying vec3 vV;
void main(){ vAlong = -position.z; vAng = atan(position.y, position.x); vec4 mv = modelViewMatrix * vec4(position, 1.0); vV = -mv.xyz; vN = normalMatrix * normal; gl_Position = projectionMatrix * mv; }`;
const CONE_FRAG = /* glsl */`
uniform float uI, uTime, uSeed; uniform vec3 uColor;
varying float vAlong; varying float vAng; varying vec3 vN; varying vec3 vV;
float hh(vec2 p){ return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vn(vec2 p){ vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
  return mix(mix(hh(i), hh(i + vec2(1.0, 0.0)), f.x), mix(hh(i + vec2(0.0, 1.0)), hh(i + vec2(1.0, 1.0)), f.x), f.y); }
void main(){
  float a = vAng * 3.0 / 3.14159;
  float n = vn(vec2(a * 4.0 + uSeed, vAlong * 3.0 - uTime * 1.5)) * 0.6 + vn(vec2(a * 11.0 - uSeed, vAlong * 9.0)) * 0.4;
  float prof = smoothstep(0.2, 0.85, vAlong) * (1.0 - smoothstep(0.9, 1.0, vAlong));
  float ndv = abs(dot(normalize(vN), normalize(vV)));
  float soft = 1.0 - ndv * 0.55;
  float al = prof * smoothstep(0.25, 0.75, n) * soft * uI * smoothstep(1.2, 3.5, length(vV));
  gl_FragColor = vec4(uColor * (0.85 + 0.25 * n), al);
}`;

// Coque d'emprise : bandes d'ondulation très discrètes sur le pourtour
const FIELD_FRAG = /* glsl */`
uniform float uI, uTime;
varying vec3 vN; varying vec3 vV; varying vec3 vP;
void main(){
  float ndv = abs(dot(normalize(vN), normalize(vV)));
  float rim = pow(1.0 - ndv, 2.5);
  float bands = 0.5 + 0.5 * sin(vP.y * 9.0 - uTime * 6.0 + sin(vP.x * 5.0 + uTime * 3.0));
  gl_FragColor = vec4(vec3(0.85, 0.9, 1.0) * rim * (0.35 + 0.65 * bands) * uI, 1.0);
}`;

// Filaments fins main -> objet (bandes face caméra, une draw call)
class Filaments {
  constructor(scene, strands = 3, pts = 14) {
    this.S = strands; this.P = pts;
    const nv = strands * pts * 2;
    this.pos = new Float32Array(nv * 3); this.al = new Float32Array(nv);
    const idx = [];
    for (let s = 0; s < strands; s++) for (let i = 0; i < pts - 1; i++) { const a = (s * pts + i) * 2; idx.push(a, a + 1, a + 2, a + 1, a + 3, a + 2); }
    const g = new THREE.BufferGeometry();
    this.aP = new THREE.BufferAttribute(this.pos, 3).setUsage(THREE.DynamicDrawUsage);
    this.aA = new THREE.BufferAttribute(this.al, 1).setUsage(THREE.DynamicDrawUsage);
    g.setAttribute('position', this.aP); g.setAttribute('alpha', this.aA); g.setIndex(idx);
    this.mesh = new THREE.Mesh(g, new THREE.ShaderMaterial({
      uniforms: { uI: { value: 0 } },
      vertexShader: 'attribute float alpha; varying float vA; void main(){ vA = alpha; gl_Position = projectionMatrix * modelViewMatrix * vec4(position,1.0); }',
      fragmentShader: 'uniform float uI; varying float vA; void main(){ gl_FragColor = vec4(vec3(0.8, 0.88, 1.0) * vA * uI, 1.0); }',
      transparent: true, depthWrite: false, blending: THREE.AdditiveBlending, side: THREE.DoubleSide,
    }));
    this.mesh.frustumCulled = false; this.mesh.visible = false; this.mesh.renderOrder = 6;
    scene.add(this.mesh);
    this._a = new THREE.Vector3(); this._b = new THREE.Vector3(); this._c = new THREE.Vector3(); this._d = new THREE.Vector3(); this._u = new THREE.Vector3(); this._w = new THREE.Vector3();
  }
  update(from, to, camPos, t, on) {
    this.mesh.visible = on > 0.01;
    if (!this.mesh.visible) return;
    this.mesh.material.uniforms.uI.value = on;
    const dir = this._d.copy(to).sub(from), L = dir.length(); dir.divideScalar(Math.max(L, 1e-4));
    const u = this._u.set(0, 1, 0).cross(dir); if (u.lengthSq() < 1e-4) u.set(1, 0, 0); u.normalize();
    const w = this._w.copy(dir).cross(u);
    for (let s = 0; s < this.S; s++) {
      const ph = s * 2.1, flick = 0.55 + 0.45 * Math.sin(t * (9 + s * 3) + ph);
      for (let i = 0; i < this.P; i++) {
        const k = i / (this.P - 1), env = Math.sin(Math.PI * k);
        const p = this._a.copy(from).addScaledVector(dir, L * k);
        p.addScaledVector(u, env * L * 0.07 * Math.sin(k * 7 + t * 5 + ph)).addScaledVector(w, env * L * 0.06 * Math.cos(k * 5 - t * 4 + ph * 1.7));
        const side = this._c.copy(p).sub(camPos).cross(dir).normalize().multiplyScalar(0.012 + 0.01 * env);
        const o = (s * this.P + i) * 6;
        this.pos[o] = p.x + side.x; this.pos[o + 1] = p.y + side.y; this.pos[o + 2] = p.z + side.z;
        this.pos[o + 3] = p.x - side.x; this.pos[o + 4] = p.y - side.y; this.pos[o + 5] = p.z - side.z;
        const a = (0.25 + 0.75 * env) * flick * 0.6 * smoothstep01(k * 6);
        this.al[(s * this.P + i) * 2] = a; this.al[(s * this.P + i) * 2 + 1] = a;
      }
    }
    this.aP.needsUpdate = true; this.aA.needsUpdate = true;
  }
}
function smoothstep01(x) { x = Math.min(1, Math.max(0, x)); return x * x * (3 - 2 * x); }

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
    this.quality = quality;
    const big = quality === 'low' ? 0.5 : 1;
    const tier = quality === 'low' ? 0 : quality === 'medium' ? 1 : 2;
    this.tier = tier;
    this.smoke = new Pool(scene, Math.floor(1400 * big), false);
    this.glow = new Pool(scene, Math.floor(1400 * big), true);
    this.density = big;
    this.ground = null; // (x, z) => hauteur du terrain, fourni par le jeu

    // anneaux d'onde de choc
    this.rings = [];
    const ringGeo = new THREE.RingGeometry(0.82, 1, 64, 1);
    for (let i = 0; i < 8; i++) {
      const m = new THREE.Mesh(ringGeo, new THREE.MeshBasicMaterial({ color: 0x9ff6ff, transparent: true, opacity: 0, blending: THREE.AdditiveBlending, depthWrite: false, side: THREE.DoubleSide }));
      m.visible = false; m.renderOrder = 4; scene.add(m);
      this.rings.push({ mesh: m, t: 0, dur: 1, r0: 1, r1: 10, a: 1 });
    }

    // lance thermique : un seul cylindre, profil en couches dans le shader
    const cyl = new THREE.CylinderGeometry(1, 1, 1, 14, 24, true); cyl.translate(0, 0.5, 0); cyl.rotateX(Math.PI / 2);
    this.beamU = { uTime: { value: 0 }, uLen: { value: 1 }, uFlick: { value: 1 } };
    this.beam = new THREE.Mesh(cyl, new THREE.ShaderMaterial({ uniforms: this.beamU, vertexShader: BEAM_VERT, fragmentShader: BEAM_FRAG, transparent: true, depthWrite: false, blending: THREE.AdditiveBlending, side: THREE.DoubleSide }));
    this.beam.visible = false; this.beam.renderOrder = 5; this.beam.frustumCulled = false;
    scene.add(this.beam);
    this.beamCore = this.beamGlow = this.beam; // compatibilité
    this.beamOn = false; this.heat = { on: false, a: new THREE.Vector3(), b: new THREE.Vector3(), s: 0 };
    this.lastBurn = new THREE.Vector3(1e9, 0, 0); this.burnT = 0;

    // lumière d'éclair (toujours présente pour éviter les recompilations de shaders)
    this.flash = new THREE.PointLight(0x9ff6ff, 0, 30, 2);
    scene.add(this.flash);
    this.flashI = 0;

    // traînées de condensation : mains et pieds
    this.trails = [new Ribbon(scene, 22, 0xe8eef5, 0.035), new Ribbon(scene, 22, 0xe8eef5, 0.035), new Ribbon(scene, 18, 0xe8eef5, 0.03), new Ribbon(scene, 18, 0xe8eef5, 0.03)];

    // cratères
    this.craterTex = craterTexture();
    const cg = new THREE.PlaneGeometry(1, 1); cg.rotateX(-Math.PI / 2);
    this.craters = new THREE.InstancedMesh(cg, new THREE.MeshStandardMaterial({ map: this.craterTex, transparent: true, depthWrite: false, roughness: 1, polygonOffset: true, polygonOffsetFactor: -2, polygonOffsetUnits: -2 }), 24);
    this.craters.count = 0; this.craters.receiveShadow = true; this.craters.renderOrder = 1;
    this.craters.frustumCulled = false; this.craters.visible = false;
    scene.add(this.craters);
    this.craterIdx = 0;
    this._m = new THREE.Matrix4(); this._q = new THREE.Quaternion(); this._v = new THREE.Vector3(); this._s = new THREE.Vector3();
    this._v2 = new THREE.Vector3(); this._v3 = new THREE.Vector3();

    // étincelles étirées et débris de roche
    this.streaks = new Streaks(scene, [90, 180, 260][tier]);
    this.rocks = new Rocks(scene, [14, 30, 44][tier]);

    // fissures de Séisme (maillage plaqué sur le terrain)
    this.crackTex = crackTexture();
    this.cracks = [];
    const cseg = tier === 0 ? 12 : 20;
    for (let i = 0; i < 2; i++) {
      const g = new THREE.PlaneGeometry(1, 1, cseg, cseg); g.rotateX(-Math.PI / 2);
      g.attributes.position.setUsage(THREE.DynamicDrawUsage);
      const u = { map: { value: this.crackTex }, uHeat: { value: 0 }, uFade: { value: 0 } };
      const m = new THREE.Mesh(g, new THREE.ShaderMaterial({ uniforms: u, vertexShader: 'varying vec2 vUv; void main(){ vUv = uv; gl_Position = projectionMatrix * modelViewMatrix * vec4(position,1.0); }', fragmentShader: CRACK_FRAG, transparent: true, depthWrite: false, polygonOffset: true, polygonOffsetFactor: -3, polygonOffsetUnits: -3 }));
      m.visible = false; m.frustumCulled = false; m.renderOrder = 1;
      scene.add(m);
      this.cracks.push({ mesh: m, u, t: 99, base: g.attributes.position.array.slice() });
    }
    this.crackIdx = 0;

    // brûlures de lance (instances avec âge)
    const bg = new THREE.PlaneGeometry(1, 1); bg.rotateX(-Math.PI / 2);
    const NB = 32;
    this.burnAge = new Float32Array(NB).fill(99);
    const seed = new Float32Array(NB); for (let i = 0; i < NB; i++) seed[i] = Math.random();
    this.aBurnAge = new THREE.InstancedBufferAttribute(this.burnAge, 1).setUsage(THREE.DynamicDrawUsage);
    bg.setAttribute('aAge', this.aBurnAge); bg.setAttribute('aSeed', new THREE.InstancedBufferAttribute(seed, 1));
    this.burns = new THREE.InstancedMesh(bg, new THREE.ShaderMaterial({ vertexShader: BURN_VERT, fragmentShader: BURN_FRAG, transparent: true, depthWrite: false, polygonOffset: true, polygonOffsetFactor: -4, polygonOffsetUnits: -4 }), NB);
    this.burns.count = 0; this.burns.visible = false; this.burns.frustumCulled = false; this.burns.renderOrder = 1;
    scene.add(this.burns);
    this.burnIdx = 0;

    // cônes : vapeur de Prandtl-Glauert (Mach) et air comprimé (frappe chargée)
    const cone = new THREE.ConeGeometry(1, 1, 32, 6, true); cone.rotateX(Math.PI / 2); cone.translate(0, 0, -0.5);
    const mkCone = (color) => {
      const u = { uI: { value: 0 }, uTime: { value: 0 }, uSeed: { value: Math.random() * 10 }, uColor: { value: new THREE.Color(color) } };
      const m = new THREE.Mesh(cone, new THREE.ShaderMaterial({ uniforms: u, vertexShader: CONE_VERT, fragmentShader: CONE_FRAG, transparent: true, depthWrite: false, side: THREE.DoubleSide }));
      m.visible = false; m.frustumCulled = false; m.renderOrder = 7; scene.add(m);
      return { mesh: m, u, t: 99, dur: 0.3 };
    };
    this.vapor = mkCone(0xf2f5f8); this.vapor.boom = 0;
    this.airCones = [mkCone(0xf4efe6), mkCone(0xf4efe6)];

    // emprise : coque, filaments, particules aspirées
    this.fieldU = { uI: { value: 0 }, uTime: { value: 0 } };
    this.fieldMesh = new THREE.Mesh(new THREE.SphereGeometry(1, 24, 16), new THREE.ShaderMaterial({
      uniforms: this.fieldU,
      vertexShader: 'varying vec3 vN; varying vec3 vV; varying vec3 vP; void main(){ vP = position; vec4 mv = modelViewMatrix * vec4(position,1.0); vV = -mv.xyz; vN = normalMatrix * normal; gl_Position = projectionMatrix * mv; }',
      fragmentShader: FIELD_FRAG, transparent: true, depthWrite: false, blending: THREE.AdditiveBlending,
    }));
    this.fieldMesh.visible = false; this.fieldMesh.renderOrder = 6; scene.add(this.fieldMesh);
    this.filaments = new Filaments(scene, tier === 0 ? 2 : 3, 14);
    this.field = { on: 0, p: new THREE.Vector3(), r: 1, hand: new THREE.Vector3() };

    // ondes de distorsion d'écran (projetées dans main.js)
    this.waves = [];
    this.time = 0;
  }

  setViewport(heightPx, fovDeg) {
    const s = heightPx / (2 * Math.tan(THREE.MathUtils.degToRad(fovDeg) / 2));
    this.smoke.uniforms.uScale.value = s; this.glow.uniforms.uScale.value = s;
  }

  setGround(fn) { this.ground = fn; }

  // onde de distorsion : réfraction de l'image au front d'onde (4 au plus)
  distort(p, strength = 1, speed = 30, { maxR = speed * 0.5, thick = 0.3 } = {}) {
    let w;
    if (this.waves.length < 4) { w = { p: new THREE.Vector3() }; this.waves.push(w); }
    else w = this.waves.reduce((a, b) => (a.t / a.dur > b.t / b.dur ? a : b));
    w.p.copy(p); w.t = 0; w.dur = Math.max(0.15, maxR / speed); w.maxR = maxR; w.strength = strength; w.thick = thick; w.r = 0; w.fade = 1;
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

  // gerbe d'étincelles métalliques étirées (refroidissent en vol)
  hotSparks(p, n, dir = null, speed = 10, spread = 1, color = [1.6, 1.15, 0.6]) {
    n = Math.floor(n * (0.5 + this.tier * 0.25));
    const v = this._hs || (this._hs = new THREE.Vector3());
    for (let i = 0; i < n; i++) {
      v.randomDirection();
      if (dir) v.multiplyScalar(spread).add(dir).normalize();
      v.multiplyScalar(speed * (0.35 + Math.random() * 0.9));
      this.streaks.emit(p.x, p.y, p.z, v.x, v.y + 1.5, v.z, 0.25 + Math.random() * 0.55, 0.012 + Math.random() * 0.012, 0.035, color[0], color[1], color[2], 1.2, 16, 0.8, 1);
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
    this.sparks(p, 30, [1, 0.7, 0.3], 18);
    this.hotSparks(this._v2.copy(p).setY(p.y + 0.5), 40, null, 22, 1);
    for (let i = 0; i < 6 + this.tier * 3; i++) {
      const v = this._v.randomDirection(); v.y = Math.abs(v.y) + 0.6;
      v.multiplyScalar(8 + Math.random() * 10);
      this.rocks.emit(p.x, p.y + 0.4, p.z, v.x, v.y, v.z, 0.08 + Math.random() * 0.14, 3 + Math.random() * 2);
    }
    this.ring(p, 1, 14, 0.6, 0.9, 0xffb36b, true);
    this.flashAt(p, 60, 0xffa050);
    this.distort(this._v2.copy(p).setY(p.y + 0.8), 2.2, 46, { maxR: 16, thick: 0.28 });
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

  // Séisme : fissures en étoile incandescentes, roches projetées, mur de poussière annulaire
  quake(p0, power = 1.2) {
    const p = this._v3.copy(p0);
    const gy = this.ground ? this.ground(p.x, p.z) : p.y;
    p.y = gy;
    // fissures plaquées sur le relief
    const c = this.cracks[this.crackIdx++ % this.cracks.length];
    const size = 7.5 * power, ang = Math.random() * Math.PI * 2, ca = Math.cos(ang), sa = Math.sin(ang);
    const arr = c.mesh.geometry.attributes.position.array, base = c.base;
    for (let i = 0; i < arr.length; i += 3) {
      const lx = base[i] * size, lz = base[i + 2] * size;
      const x = p.x + lx * ca - lz * sa, z = p.z + lx * sa + lz * ca;
      arr[i] = x; arr[i + 2] = z; arr[i + 1] = (this.ground ? this.ground(x, z) : gy) + 0.05;
    }
    c.mesh.geometry.attributes.position.needsUpdate = true;
    c.t = 0; c.mesh.visible = true; c.u.uHeat.value = 1; c.u.uFade.value = 1;
    // roches projetées en balistique
    const nr = Math.round([8, 16, 22][this.tier] * Math.min(power, 1.8));
    for (let i = 0; i < nr; i++) {
      const a = Math.random() * Math.PI * 2, r = 0.6 + Math.random() * 2.2, sp = 4 + Math.random() * 9;
      this.rocks.emit(p.x + Math.cos(a) * r, gy + 0.2, p.z + Math.sin(a) * r, Math.cos(a) * sp, 6 + Math.random() * 10 * power, Math.sin(a) * sp, 0.06 + Math.random() * Math.random() * 0.22, 5 + Math.random() * 3);
    }
    // mur de poussière annulaire (bas, rapide puis freiné)
    const nd = Math.floor((40 + this.tier * 22) * this.density * power);
    for (let i = 0; i < nd; i++) {
      const a = (i / nd) * Math.PI * 2 + Math.random() * 0.1, sp = 15 + Math.random() * 9;
      const sh = 0.8 + Math.random() * 0.3;
      this.smoke.emit(p.x + Math.cos(a) * 1.2, gy + 0.3 + Math.random() * 0.4, p.z + Math.sin(a) * 1.2, Math.cos(a) * sp * power, 0.4 + Math.random() * 2.2, Math.sin(a) * sp * power,
        1.5 + Math.random() * 1.1, 0.9, 3.2 + Math.random() * 1.2, 0.6 * sh, 0.53 * sh, 0.43 * sh, 0.34, -0.25, 2.6);
    }
    // poussière et gravillons qui retombent
    for (let i = 0; i < 26 * this.density * power; i++) {
      const a = Math.random() * Math.PI * 2, sp = Math.random() * 4;
      this.smoke.emit(p.x + Math.cos(a) * 1.5, gy + 0.4, p.z + Math.sin(a) * 1.5, Math.cos(a) * sp, 7 + Math.random() * 8, Math.sin(a) * sp,
        2.2 + Math.random() * 1.2, 0.5, 2.2, 0.5, 0.44, 0.36, 0.35, 5, 0.9);
      this.smoke.emit(p.x + Math.cos(a) * 1.2, gy + 0.3, p.z + Math.sin(a) * 1.2, Math.cos(a) * sp * 1.5, 8 + Math.random() * 9, Math.sin(a) * sp * 1.5,
        1.3 + Math.random() * 0.8, 0.09, 0.07, 0.22, 0.18, 0.14, 0.95, 18, 0.15);
    }
    // braises sorties des fissures
    this.hotSparks(this._v2.set(p.x, gy + 0.3, p.z), 26, this._v.set(0, 1, 0), 11, 0.9, [1.6, 0.8, 0.3]);
    this.dust(this._v2.set(p.x, gy, p.z), 0.6 + power * 0.4);
    this.flashAt(this._v2.set(p.x, gy - 1.2, p.z), 5 * power, 0xff7a30);
    this.distort(this._v2.set(p.x, gy + 0.6, p.z), 1.7 * power, 30, { maxR: 13 * power, thick: 0.3 });
  }

  // coup de poing : petite onde et étincelles ; frappe chargée : cône d'air comprimé, éclats, lignes de vitesse, éclair
  punch(p, dir, mul = 1, hit = false) {
    if (mul <= 1) {
      this.distort(p, hit ? 0.7 : 0.35, 16, { maxR: hit ? 1.8 : 1.1, thick: 0.4 });
      if (hit) { this.hotSparks(p, 12, dir, 7, 1.1, [1.5, 1.2, 0.8]); this.flashAt(p, 2.5, 0xffe0b0); }
      return;
    }
    const k = Math.min(1, (mul - 2) / 2.5);
    const c = this.airCones.find((x) => x.t >= x.dur) || this.airCones[0];
    c.t = 0; c.dur = 0.32; c.p = (c.p || new THREE.Vector3()).copy(p); c.d = (c.d || new THREE.Vector3()).copy(dir); c.len = 3.5 + mul * 1.2; c.rad = 1.0 + mul * 0.35;
    c.u.uSeed.value = Math.random() * 10; c.mesh.visible = true;
    this.distort(this._v2.copy(p).addScaledVector(dir, 1.2), 1.4 + k * 1.1, 34, { maxR: 3 + mul * 1.4, thick: 0.35 });
    // lignes de vitesse : traits parallèles à la frappe, très brefs
    const nl = 10 + this.tier * 5;
    const u = this._v.set(0, 1, 0).cross(dir); if (u.lengthSq() < 1e-4) u.set(1, 0, 0); u.normalize();
    const w = this._v3.copy(dir).cross(u);
    for (let i = 0; i < nl; i++) {
      const a = Math.random() * Math.PI * 2, r = 0.35 + Math.random() * (0.9 + mul * 0.2), sp = 38 + Math.random() * 30;
      const x = p.x + u.x * Math.cos(a) * r + w.x * Math.sin(a) * r, y = p.y + u.y * Math.cos(a) * r + w.y * Math.sin(a) * r, z = p.z + u.z * Math.cos(a) * r + w.z * Math.sin(a) * r;
      this.streaks.emit(x, y, z, dir.x * sp, dir.y * sp, dir.z * sp, 0.1 + Math.random() * 0.08, 0.008 + Math.random() * 0.006, 0.05, 0.55, 0.55, 0.52, 0.8, 0, 0, 0);
    }
    // éclats et étincelles projetés vers l'avant
    this.hotSparks(p, 22 + mul * 4, dir, 16 + mul * 3, 0.5);
    const near = this.ground ? p.y - this.ground(p.x, p.z) < 1.8 : false;
    if (hit || near) {
      for (let i = 0; i < 4 + this.tier * 3; i++) {
        const v = this._v.randomDirection().multiplyScalar(0.6).add(dir).normalize().multiplyScalar(10 + Math.random() * 10);
        this.rocks.emit(p.x, p.y, p.z, v.x, v.y + 3, v.z, 0.05 + Math.random() * 0.09, 2 + Math.random());
      }
      if (near) this.dust(this._v2.set(p.x, this.ground(p.x, p.z), p.z), 0.6);
    }
    this.flashAt(p, 7 + mul * 3, 0xffe6c4);
  }

  // bang supersonique : cône de vapeur bref, distorsion, collerette de condensation
  sonicBoom(p, dir) {
    this.vapor.boom = 1;
    this.distort(p, 2.0, 42, { maxR: 13, thick: 0.25 });
    const u = this._v.set(0, 1, 0).cross(dir); if (u.lengthSq() < 1e-4) u.set(1, 0, 0); u.normalize();
    const w = this._v3.copy(dir).cross(u);
    const n = Math.floor(28 * this.density + this.tier * 8);
    for (let i = 0; i < n; i++) {
      const a = (i / n) * Math.PI * 2, r = 1.2;
      const ox = u.x * Math.cos(a) + w.x * Math.sin(a), oy = u.y * Math.cos(a) + w.y * Math.sin(a), oz = u.z * Math.cos(a) + w.z * Math.sin(a);
      this.smoke.emit(p.x + ox * r - dir.x, p.y + oy * r - dir.y, p.z + oz * r - dir.z, ox * 7, oy * 7, oz * 7, 0.6 + Math.random() * 0.4, 0.8, 2.6, 0.93, 0.95, 0.97, 0.38, 0, 3.5);
    }
  }

  // vol : cône de vapeur près du mur du son (appelé chaque image)
  setMach(on, p, dir, speed) {
    const v = this.vapor;
    const trans = on ? clamp(1 - Math.abs(speed - 60) / 8, 0, 1) * 0.35 : 0;
    const I = Math.max(trans, v.boom);
    v.mesh.visible = on && I > 0.01;
    if (!v.mesh.visible) return;
    v.u.uI.value = I * 0.75;
    v.mesh.position.copy(p).addScaledVector(dir, 0.85);
    v.mesh.lookAt(this._v.copy(v.mesh.position).add(dir));
    const s = 1 + 0.25 * (1 - v.boom);
    v.mesh.scale.set(1.55 * s, 1.55 * s, 2.7 * s);
  }

  // emprise : champ cinétique visible autour de l'objet tenu
  setField(on, p, radius, hand) {
    const f = this.field;
    f.on = on ? Math.min(1, f.on + 0.15) : Math.max(0, f.on - 0.2);
    if (on) { f.p.copy(p); f.r = radius; f.hand.copy(hand); }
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
    this.craters.visible = true;
    this.craters.instanceMatrix.needsUpdate = true;
  }

  // brûlure au sol de la lance thermique
  burn(p, normal, size = 0.9) {
    const i = this.burnIdx++ % this.burnAge.length;
    this._q.setFromUnitVectors(this._v.set(0, 1, 0), normal);
    this._q.multiply(new THREE.Quaternion().setFromAxisAngle(this._v.set(0, 1, 0), Math.random() * 6.28));
    this._m.compose(this._s.copy(p).addScaledVector(normal, 0.03), this._q, this._v2.set(size, 1, size));
    this.burns.setMatrixAt(i, this._m);
    this.burnAge[i] = 0;
    this.burns.count = Math.min(this.burnAge.length, Math.max(this.burns.count, i + 1));
    this.burns.visible = true;
    this.burns.instanceMatrix.needsUpdate = true;
  }

  // lance thermique ; hit (optionnel) = { normal, solid } pour le métal fondu et la brûlure
  setBeam(on, from, to, t, hit = null) {
    this.beam.visible = on; this.beamOn = on; this.heat.on = on;
    if (!on) return;
    const len = from.distanceTo(to);
    const fl = 0.86 + 0.14 * Math.sin(t * 71) * Math.sin(t * 23.3);
    const r = 0.26 + Math.sin(t * 37) * 0.018;
    this.beam.position.copy(from); this.beam.lookAt(to); this.beam.scale.set(r, r, len);
    this.beamU.uTime.value = t; this.beamU.uLen.value = len; this.beamU.uFlick.value = fl;
    this.heat.a.copy(from); this.heat.b.copy(to); this.heat.s = 1;
    // point d'impact : métal fondu incandescent, gerbe, braises, fumée
    const n = hit && hit.normal ? hit.normal : this._v3.copy(from).sub(to).normalize();
    this.glow.emit(to.x, to.y, to.z, 0, 0, 0, 0.09, 0.9 + Math.random() * 0.3, 0.6, 1.0, 0.62, 0.25, 1.5, 0, 0);
    this.glow.emit(from.x, from.y, from.z, 0, 0, 0, 0.06, 0.35, 0.25, 1.0, 0.75, 0.4, 1.3, 0, 0);
    if (Math.random() < 0.85) this.hotSparks(to, 3 + this.tier, n, 9, 0.9);
    if (Math.random() < 0.35) this.glow.emit(to.x + (Math.random() - 0.5) * 0.3, to.y + 0.1, to.z + (Math.random() - 0.5) * 0.3, (Math.random() - 0.5) * 1.2, 1 + Math.random() * 1.5, (Math.random() - 0.5) * 1.2, 0.8 + Math.random() * 0.8, 0.12, 0.05, 1.0, 0.45, 0.12, 1.4, -0.6, 0.6);
    if (Math.random() < 0.5) { const g = 0.14 + Math.random() * 0.08; this.smoke.emit(to.x, to.y + 0.1, to.z, (Math.random() - 0.5) * 0.6, 1.4 + Math.random(), (Math.random() - 0.5) * 0.6, 1.4 + Math.random(), 0.35, 2.0, g, g, g, 0.45, -0.6, 0.8); }
    if (hit && hit.solid) {
      this.burnT -= 1;
      if (this.lastBurn.distanceTo(to) > 0.35 || this.burnT <= 0) { this.burn(to, n, 1.0 + Math.random() * 0.5); this.lastBurn.copy(to); this.burnT = 14; }
    }
    this.flashAt(to, 10, 0xffa45a);
  }

  update(dt, camPos, trailHeads, trailOn) {
    this.time += dt;
    this.smoke.update(dt); this.glow.update(dt);
    this.streaks.update(dt, camPos, this.ground);
    this.rocks.update(dt, this.ground);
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
    // fissures : la lave s'éteint en ~3 s, la fissure reste puis s'efface
    for (const c of this.cracks) {
      if (!c.mesh.visible) continue;
      c.t += dt;
      c.u.uHeat.value = Math.exp(-c.t * 0.5) * (c.t < 0.08 ? c.t / 0.08 : 1);
      c.u.uFade.value = 1 - clamp((c.t - 10) / 4, 0, 1);
      if (c.t > 14) c.mesh.visible = false;
    }
    // brûlures
    if (this.burns.count) {
      let any = false;
      for (let i = 0; i < this.burns.count; i++) { if (this.burnAge[i] < 30) { this.burnAge[i] += dt; any = true; } }
      this.aBurnAge.needsUpdate = true;
      this.burns.visible = any;
    }
    // cônes d'air comprimé
    for (const c of this.airCones) {
      if (!c.mesh.visible) continue;
      c.t += dt;
      const k = c.t / c.dur;
      if (k >= 1) { c.mesh.visible = false; continue; }
      const e = 1 - Math.pow(1 - k, 2.5);
      c.mesh.position.copy(c.p);
      c.mesh.lookAt(this._v.copy(c.p).sub(c.d));
      c.mesh.scale.set(c.rad * (0.3 + e), c.rad * (0.3 + e), c.len * (0.25 + 0.75 * e));
      c.u.uI.value = 0.42 * (1 - k) * Math.min(1, k * 8);
      c.u.uTime.value = this.time;
    }
    // vapeur
    this.vapor.boom = Math.max(0, this.vapor.boom - dt * 2.4);
    this.vapor.u.uTime.value = this.time;
    // ondes
    for (let i = this.waves.length - 1; i >= 0; i--) {
      const w = this.waves[i];
      w.t += dt;
      if (w.t >= w.dur) { this.waves.splice(i, 1); continue; }
      const k = w.t / w.dur;
      w.r = w.maxR * (1 - (1 - k) * (1 - k));
      w.fade = (1 - k) * (1 - k);
    }
    // emprise
    const f = this.field;
    this.fieldMesh.visible = f.on > 0.01;
    if (this.fieldMesh.visible) {
      this.fieldMesh.position.copy(f.p);
      const s = f.r * (1.25 + 0.04 * Math.sin(this.time * 7));
      this.fieldMesh.scale.set(s, s, s);
      this.fieldU.uI.value = f.on * 0.32; this.fieldU.uTime.value = this.time;
      if (Math.random() < dt * (14 + this.tier * 10)) {
        const d = this._v.randomDirection(), R = f.r * (2.2 + Math.random()), life = 0.5 + Math.random() * 0.3;
        const x = f.p.x + d.x * R, y = f.p.y + d.y * R, z = f.p.z + d.z * R;
        this.smoke.emit(x, y, z, (f.p.x - x) / life, (f.p.y - y) / life, (f.p.z - z) / life, life, 0.07, 0.03, 0.72, 0.68, 0.6, 0.6, 0, 0);
      }
    }
    this.filaments.update(f.hand, f.p, camPos, this.time, f.on);
    this.flashI *= Math.exp(-dt * 9);
    this.flash.intensity = this.flashI < 0.05 ? 0 : this.flashI;
    for (let i = 0; i < this.trails.length; i++) this.trails[i].update(trailHeads[i] || trailHeads[0], camPos, clamp(trailOn[i] || 0, 0, 1));
  }
}
