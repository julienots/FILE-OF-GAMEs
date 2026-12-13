// CASSE-COU · Monde : vallée sauvage à l'heure dorée.
// Terrain (rendu + collider trimesh identiques), lac, forêts, herbe, rochers,
// terrain de jeu (tour, rampes, objets dynamiques), ciel, nuages, oiseaux, poussière.
// Contrat : voir src/CONTRACTS.md (createWorld).
import * as THREE from 'three';
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js';
import { GR_STATIC, GR_PROP } from './groups.js';
import { mulberry32, clamp, lerp, smoothstep } from './util.js';

// ---------------------------------------------------------------------------
// Réglages par qualité (fixés à la création pour la géométrie ; setQuality ne
// touche qu'aux effets visuels : ombres, herbe, poussière).
// ---------------------------------------------------------------------------
const QUALITY = {
  low:    { seg: 120, trees: 380, farTrees: 120, bigRocks: 46, smallRocks: 130, shadow: 0,    grass: 0,    grassTile: 40, dust: 0,   props: 'low' },
  medium: { seg: 160, trees: 600, farTrees: 200, bigRocks: 62, smallRocks: 210, shadow: 1024, grass: 2800, grassTile: 46, dust: 160, props: 'high' },
  high:   { seg: 160, trees: 800, farTrees: 260, bigRocks: 72, smallRocks: 270, shadow: 2048, grass: 5600, grassTile: 64, dust: 320, props: 'high' },
};
const GRASS_MAX = QUALITY.high.grass, DUST_MAX = QUALITY.high.dust;

// ---------------------------------------------------------------------------
// Géographie de la vallée (mètres). Tout est déterministe.
// ---------------------------------------------------------------------------
const BOUNDS = 300;
const HALF = 340;                       // demi-taille de la grille fine
const OUT_CELL = 34, OUT_CELLS_HALF = 37; // grille lointaine : 37 cellules de 34 m au-delà de HALF
const OUT_HALF = HALF + OUT_CELL * OUT_CELLS_HALF; // 1598
const WATER = 2.5;                      // niveau du lac
const PG = { x: 10, z: 10 };            // terrain de jeu
const PEAK = { x: 45, z: -95 };         // pic / falaise
const PIN2 = { x: 70, z: -128 };        // épaulement arrière du pic
const LAKE = { x: -95, z: 40, r: 46 };
const HILL = { x: -5, z: 62 };          // colline du point de départ
const KNOLL = { x: 50, z: 28 };         // butte des rochers roulants
const FRONT = (() => { const dx = PG.x - PEAK.x, dz = PG.z - PEAK.z, l = Math.hypot(dx, dz); return { x: dx / l, z: dz / l }; })();
const SUN_DIR = new THREE.Vector3(-0.88, 0.25, 0.33).normalize(); // vers le soleil
const SUN_XZ = (() => { const l = Math.hypot(SUN_DIR.x, SUN_DIR.z); return { x: SUN_DIR.x / l, z: SUN_DIR.z / l }; })();

// Palette (sRGB → linéaire via THREE.Color).
const C = (hex) => new THREE.Color(hex);
const PAL = {
  zenith: C(0x4a7cc0), horCool: C(0xc6cdd0), horWarm: C(0xffc387), sunGlow: C(0xffa95a),
  fog: C(0xcfc4b0), sunFog: C(0xffc48a),
  sunLight: C(0xffd3a0), hemiSky: C(0xb3c9e6), hemiGround: C(0x6a5a3e),
  grassA: C(0x4d6e27), grassB: C(0x6f8a30), dry: C(0x9e9257), dirt: C(0x6e5538),
  rockL: C(0x9d978e), rockD: C(0x4a4743), sand: C(0xd2bd8f), forest: C(0x26391f), snow: C(0xf2eee8),
  waterDeep: C(0x1d4a50), waterShallow: C(0x4f8a7a),
};

// ---------------------------------------------------------------------------
// Bruit de Perlin 2D côté JS (terrain, placement).
// ---------------------------------------------------------------------------
function makePerlin(seed) {
  const rnd = mulberry32(seed);
  const p = new Uint16Array(256), perm = new Uint16Array(512);
  for (let i = 0; i < 256; i++) p[i] = i;
  for (let i = 255; i > 0; i--) { const j = Math.floor(rnd() * (i + 1)); const t = p[i]; p[i] = p[j]; p[j] = t; }
  for (let i = 0; i < 512; i++) perm[i] = p[i & 255];
  const gx = new Float32Array(256), gy = new Float32Array(256);
  for (let i = 0; i < 256; i++) { const a = rnd() * Math.PI * 2; gx[i] = Math.cos(a); gy[i] = Math.sin(a); }
  return (x, y) => {
    const xi = Math.floor(x), yi = Math.floor(y), xf = x - xi, yf = y - yi;
    const X = xi & 255, Y = yi & 255;
    const a = perm[X + perm[Y]], b = perm[X + 1 + perm[Y]], c = perm[X + perm[Y + 1]], d = perm[X + 1 + perm[Y + 1]];
    const d00 = gx[a] * xf + gy[a] * yf, d10 = gx[b] * (xf - 1) + gy[b] * yf;
    const d01 = gx[c] * xf + gy[c] * (yf - 1), d11 = gx[d] * (xf - 1) + gy[d] * (yf - 1);
    const u = xf * xf * xf * (xf * (xf * 6 - 15) + 10), v = yf * yf * yf * (yf * (yf * 6 - 15) + 10);
    return ((d00 + (d10 - d00) * u) + ((d01 + (d11 - d01) * u) - (d00 + (d10 - d00) * u)) * v) * 1.414;
  };
}
const nA = makePerlin(11), nB = makePerlin(23), nC = makePerlin(37), nD = makePerlin(41), nE = makePerlin(53);
function fbm(n, x, y, oct) { let s = 0, a = 1, f = 1, t = 0; for (let i = 0; i < oct; i++) { s += a * n(x * f, y * f); t += a; a *= 0.5; f *= 2.03; } return s / t; }
function ridged(n, x, y, oct) { let s = 0, a = 1, f = 1, t = 0; for (let i = 0; i < oct; i++) { const r = 1 - Math.abs(n(x * f, y * f)); s += a * r * r; t += a; a *= 0.5; f *= 2.1; } return s / t; }
const gauss = (x, z, c, sig) => { const dx = x - c.x, dz = z - c.z; return Math.exp(-(dx * dx + dz * dz) / (2 * sig * sig)); };

function lakeDist(x, z) {
  const dx = x - LAKE.x, dz = z - LAKE.z, d = Math.hypot(dx, dz) + 1e-6;
  const ca = dx / d, sa = dz / d;
  return d * (1 + 0.13 * nE(ca * 1.3 + 4.1, sa * 1.3 - 2.7) + 0.05 * nE(ca * 3.1, sa * 3.1 + 9));
}

function peakShape(x, z) {
  // Grand pic : table rocheuse, falaise quasi verticale côté terrain de jeu,
  // flancs en gradins (vires herbeuses), contreforts ravinés, crête douce à l'arrière.
  const dx = x - PEAK.x, dz = z - PEAK.z, d = Math.hypot(dx, dz) + 1e-6;
  const ca = dx / d, sa = dz / d;
  const cosA = ca * FRONT.x + sa * FRONT.z;
  const wF = smoothstep(-0.15, 0.55, cosA), wB = smoothstep(-0.35, -0.9, cosA);
  // plan irrégulier + contreforts (colonnes) sur la face avant
  const ang0 = Math.atan2(sa, ca);
  const butt = ridged(nB, Math.cos(ang0) * 9 + 5, Math.sin(ang0) * 9 - 3, 2);
  const R = lerp(lerp(44, 36, wF), 60, wB) * (1 + 0.2 * nE(ca * 1.7 + 20, sa * 1.7) + 0.06 * nE(ca * 5 + 3, sa * 5) + 0.12 * (butt - 0.5) * wF);
  const W = lerp(lerp(55, 22, wF), 150, wB);
  const dn = d + nC(x * 0.06, z * 0.06) * 3.5;
  const s = clamp((R + W - dn) / W, 0, 1);
  const prof = lerp(lerp(Math.pow(s, 1.6), Math.pow(s, 2.6), wF), s * s * (3 - 2 * s), wB);
  let h = 104 * prof;
  // gradins : vires + ressauts
  const t = h / 13, ft = t - Math.floor(t);
  const terr = (Math.floor(t) + smoothstep(0.55, 1.0, ft)) * 13;
  h = lerp(h, terr, 0.7 * (1 - wB) * smoothstep(0.02, 0.15, s));
  // contreforts verticaux (cannelures) + ravines sur les pentes
  const slopeBand = s * (1 - s) * 4;
  const ang = Math.atan2(sa, ca);
  const flute = ridged(nE, Math.cos(ang) * 7 + 31, Math.sin(ang) * 7 + d * 0.012, 3);
  h += (flute - 0.5) * 22 * slopeBand * (1 - 0.7 * wB);
  h += (ridged(nD, x * 0.045, z * 0.045, 3) - 0.45) * 12 * slopeBand * (1 - 0.6 * wB);
  // sommet : bosses rocheuses + épaulement arrière plus haut
  h += (fbm(nD, x * 0.05, z * 0.05, 3) * 0.5 + 0.5) * 6 * smoothstep(R + 6, R - 10, dn);
  h += 22 * gauss(x, z, PIN2, 22) * smoothstep(0.3, 0.9, s);
  return h;
}

function heightPre(x, z) {
  const r = Math.hypot(x, z) + 1e-6;
  const sunSide = Math.pow(Math.max((x * SUN_XZ.x + z * SUN_XZ.z) / r, 0), 3);
  let h = 7 + fbm(nA, x * 0.0065 + 11.3, z * 0.0065 - 7.1, 4) * 9 + fbm(nB, x * 0.021, z * 0.021, 3) * 2.2;
  const w = smoothstep(150, 345, r);
  h += w * w * (58 + 46 * ridged(nC, x * 0.006, z * 0.006, 4)) * (1 - 0.55 * sunSide);
  const m = smoothstep(330, 780, r);
  if (m > 0) h += m * (140 + 240 * ridged(nD, x * 0.0026 + 3, z * 0.0026 + 9, 5)) * (1 - 0.82 * sunSide);
  h += peakShape(x, z);
  h += 9 * gauss(x, z, HILL, 19) + 12 * gauss(x, z, KNOLL, 14);
  // lac : fond à -2 m max, plage en pente douce
  const dl = lakeDist(x, z);
  if (dl < LAKE.r + 42) {
    const prof = dl < LAKE.r
      ? WATER - 0.05 - 1.95 * smoothstep(1.0, 0.45, dl / LAKE.r)
      : WATER - 0.05 + (dl - LAKE.r) * 0.07;
    h = lerp(h, prof, smoothstep(LAKE.r + 42, LAKE.r + 6, dl));
  }
  return h;
}
const FLAT_H = heightPre(PG.x, PG.z);
function heightFn(x, z) {
  const h = heightPre(x, z);
  const dp = Math.hypot(x - PG.x, z - PG.z);
  return lerp(FLAT_H, h, smoothstep(22, 46, dp));
}

// Échantillonnage exact d'une grille triangulée (diagonale v10–v01), identique au trimesh.
function sampleGrid(h, n1, x0, cell, x, z) {
  let fx = (x - x0) / cell, fz = (z - x0) / cell;
  let i = Math.floor(fx), j = Math.floor(fz);
  if (i < 0) i = 0; else if (i > n1 - 2) i = n1 - 2;
  if (j < 0) j = 0; else if (j > n1 - 2) j = n1 - 2;
  fx = clamp(fx - i, 0, 1); fz = clamp(fz - j, 0, 1);
  const k = j * n1 + i;
  const h00 = h[k], h10 = h[k + 1], h01 = h[k + n1], h11 = h[k + n1 + 1];
  if (fx + fz <= 1) return h00 + (h10 - h00) * fx + (h01 - h00) * fz;
  return h11 + (h01 - h11) * (1 - fx) + (h10 - h11) * (1 - fz);
}
function gridIndex(n1, skip) {
  const idx = [];
  for (let j = 0; j < n1 - 1; j++) for (let i = 0; i < n1 - 1; i++) {
    if (skip && skip(i, j)) continue;
    const a = j * n1 + i, b = a + 1, c = a + n1, d = c + 1;
    idx.push(a, c, b, b, c, d);
  }
  return idx;
}

// ---------------------------------------------------------------------------
// Texture de bruit tuilable (RGBA : 4 échelles), partagée par tous les shaders.
// ---------------------------------------------------------------------------
function makeNoiseTexture(size = 256) {
  const data = new Uint8Array(size * size * 4);
  const chan = (seed, f0, oct, c) => {
    const rnd = mulberry32(seed), out = new Float32Array(size * size);
    let amp = 1, f = f0;
    for (let o = 0; o < oct; o++) {
      const lat = new Float32Array(f * f); for (let i = 0; i < lat.length; i++) lat[i] = rnd();
      for (let y = 0; y < size; y++) {
        const v = y / size * f, j = Math.floor(v), fy = v - j, sy = fy * fy * (3 - 2 * fy), j1 = (j + 1) % f;
        for (let x = 0; x < size; x++) {
          const u = x / size * f, i = Math.floor(u), fx = u - i, sx = fx * fx * (3 - 2 * fx), i1 = (i + 1) % f;
          const a = lat[j * f + i], b = lat[j * f + i1], cc = lat[j1 * f + i], d = lat[j1 * f + i1];
          out[y * size + x] += amp * ((a + (b - a) * sx) * (1 - sy) + (cc + (d - cc) * sx) * sy);
        }
      }
      amp *= 0.5; f *= 2;
    }
    let mn = 1e9, mx = -1e9; for (const v of out) { if (v < mn) mn = v; if (v > mx) mx = v; }
    for (let i = 0; i < out.length; i++) data[i * 4 + c] = Math.round((out[i] - mn) / (mx - mn) * 255);
  };
  chan(101, 4, 5, 0); chan(202, 8, 4, 1); chan(303, 16, 4, 2); chan(404, 4, 5, 3);
  const tex = new THREE.DataTexture(data, size, size, THREE.RGBAFormat);
  tex.wrapS = tex.wrapT = THREE.RepeatWrapping;
  tex.magFilter = THREE.LinearFilter; tex.minFilter = THREE.LinearMipmapLinearFilter;
  tex.generateMipmaps = true; tex.anisotropy = 4; tex.needsUpdate = true;
  return tex;
}

// ---------------------------------------------------------------------------
// Fragments GLSL partagés
// ---------------------------------------------------------------------------
const SKY_FN = /* glsl */`
uniform vec3 uSunDir; uniform vec3 uZenith; uniform vec3 uHorCool; uniform vec3 uHorWarm; uniform vec3 uSunGlow;
vec3 skyCol(vec3 d){
  float h = clamp(d.y, -1.0, 1.0);
  float sd = dot(d, uSunDir);
  float sa = sd * 0.5 + 0.5;
  vec3 hor = mix(uHorCool, uHorWarm, pow(sa, 2.5));
  float hh = max(h, 0.0);
  vec3 col = mix(hor, uZenith, pow(hh, 0.55));
  col += uSunGlow * pow(max(sd, 0.0), 8.0) * 0.5 * (1.0 - hh);
  col += uSunGlow * pow(max(sd, 0.0), 90.0) * 1.0;
  col = mix(col, uHorCool * 0.9, smoothstep(0.0, -0.25, h));
  return col;
}`;

// Brouillard atmosphérique : diffusion solaire + brume de vallée (plus dense en bas).
const ATM_DECL_V = /* glsl */`varying vec3 vAtmW;`;
const ATM_DECL_F = /* glsl */`varying vec3 vAtmW; uniform vec3 uSunDir; uniform vec3 uSunFog; uniform vec4 uHaze;`;
const ATM_VERT = /* glsl */`
#ifdef USE_INSTANCING
  vAtmW = (modelMatrix * instanceMatrix * vec4(transformed, 1.0)).xyz;
#else
  vAtmW = (modelMatrix * vec4(transformed, 1.0)).xyz;
#endif`;
const ATM_FRAG = /* glsl */`
#ifdef USE_FOG
{
  vec3 fv = vAtmW - cameraPosition;
  float fd = length(fv);
  vec3 fdir = fv / max(fd, 1e-3);
  #ifdef FOG_EXP2
    float ff = 1.0 - exp(-fogDensity * fogDensity * fd * fd);
  #else
    float ff = smoothstep(fogNear, fogFar, fd);
  #endif
  float hz = (1.0 - exp(-fd * uHaze.x)) * exp(-max(vAtmW.y - uHaze.y, 0.0) / uHaze.z) * uHaze.w;
  ff = clamp(max(ff, hz), 0.0, 1.0);
  float sf = pow(max(dot(fdir, uSunDir), 0.0), 5.0);
  gl_FragColor.rgb = mix(gl_FragColor.rgb, mix(fogColor, uSunFog, sf * 0.85), ff);
}
#endif`;

const WIND_DECL = /* glsl */`uniform float uTime;`;
const WIND_VERT = /* glsl */`
{
#ifdef USE_INSTANCING
  vec3 iP = vec3(instanceMatrix[3][0], instanceMatrix[3][1], instanceMatrix[3][2]);
#else
  vec3 iP = vec3(0.0);
#endif
  float hN = max(position.y - 1.0, 0.0) / 11.0;
  float ph = iP.x * 0.071 + iP.z * 0.053;
  float gust = 0.55 + 0.45 * sin(uTime * 0.31 + iP.x * 0.013 + iP.z * 0.007);
  float sw = (sin(uTime * 1.21 + ph) * 0.65 + sin(uTime * 2.07 + ph * 1.7) * 0.25) * gust;
  transformed.x += sw * hN * hN * 0.38;
  transformed.z += sw * hN * hN * 0.21;
  transformed += normal * (sin(uTime * 5.3 + position.x * 2.7 + position.z * 2.1 + ph) * 0.045 * hN);
}`;

function patchMaterial(mat, key, opts) {
  // opts : { uniforms, vDecl, fDecl, vAfterBegin, vAfterFog, fAfterColor, fRough, fAfterNormal, atmos }
  mat.customProgramCacheKey = () => key;
  mat.onBeforeCompile = (sh) => {
    Object.assign(sh.uniforms, opts.uniforms || {});
    let vd = opts.vDecl || '', fd = opts.fDecl || '';
    if (opts.atmos) { vd += '\n' + ATM_DECL_V; fd += '\n' + ATM_DECL_F; }
    sh.vertexShader = sh.vertexShader.replace('#include <common>', '#include <common>\n' + vd);
    sh.fragmentShader = sh.fragmentShader.replace('#include <common>', '#include <common>\n' + fd);
    if (opts.vBeginNormal) sh.vertexShader = sh.vertexShader.replace('#include <beginnormal_vertex>', opts.vBeginNormal);
    if (opts.vBegin) sh.vertexShader = sh.vertexShader.replace('#include <begin_vertex>', opts.vBegin);
    if (opts.vAfterBegin) sh.vertexShader = sh.vertexShader.replace('#include <begin_vertex>', '#include <begin_vertex>\n' + opts.vAfterBegin);
    if (opts.atmos) sh.vertexShader = sh.vertexShader.replace('#include <fog_vertex>', '#include <fog_vertex>\n' + ATM_VERT);
    if (opts.fAfterColor) sh.fragmentShader = sh.fragmentShader.replace('#include <color_fragment>', '#include <color_fragment>\n' + opts.fAfterColor);
    if (opts.fRough) sh.fragmentShader = sh.fragmentShader.replace('#include <roughnessmap_fragment>', '#include <roughnessmap_fragment>\n' + opts.fRough);
    if (opts.fAfterNormal) sh.fragmentShader = sh.fragmentShader.replace('#include <normal_fragment_maps>', '#include <normal_fragment_maps>\n' + opts.fAfterNormal);
    if (opts.atmos) sh.fragmentShader = sh.fragmentShader.replace('#include <fog_fragment>', ATM_FRAG);
  };
}

// ---------------------------------------------------------------------------
// Outils de géométrie
// ---------------------------------------------------------------------------
const _m4 = new THREE.Matrix4(), _q = new THREE.Quaternion(), _e = new THREE.Euler(), _v = new THREE.Vector3(), _s = new THREE.Vector3();
function prep(g, color) {
  if (g.index) g = g.toNonIndexed();
  if (g.attributes.uv) g.deleteAttribute('uv');
  if (g.attributes.uv1) g.deleteAttribute('uv1');
  if (!g.attributes.normal) g.computeVertexNormals();
  if (!g.attributes.color) {
    const n = g.attributes.position.count, a = new Float32Array(n * 3);
    const c = color || new THREE.Color(1, 1, 1);
    for (let i = 0; i < n; i++) { a[i * 3] = c.r; a[i * 3 + 1] = c.g; a[i * 3 + 2] = c.b; }
    g.setAttribute('color', new THREE.BufferAttribute(a, 3));
  }
  return g;
}
function place(g, x, y, z, rx = 0, ry = 0, rz = 0, sx = 1, sy = 1, sz = 1) {
  _m4.compose(_v.set(x, y, z), _q.setFromEuler(_e.set(rx, ry, rz)), _s.set(sx, sy, sz));
  g.applyMatrix4(_m4); return g;
}
function shadeColor(c, k) { return new THREE.Color(c.r * k, c.g * k, c.b * k); }
function noise3(x, y, z) { return nA(x + 0.71 * z, y - 0.37 * z) * 0.6 + nB(y + z * 0.9 + 3.1, x - z * 0.6) * 0.4; }

// Rocher : icosphère déformée, facettes taillées, mousse sur le dessus.
function makeRockGeometry(seed, rough = 1, detail = 2) {
  const rnd = mulberry32(seed);
  let g = new THREE.IcosahedronGeometry(1, detail);
  const pos = g.attributes.position, o = rnd() * 50;
  const planes = [];
  for (let i = 0; i < 4; i++) { const v = new THREE.Vector3(rnd() * 2 - 1, rnd() * 1.2 - 0.2, rnd() * 2 - 1).normalize(); planes.push([v, 0.62 + rnd() * 0.2]); }
  for (let i = 0; i < pos.count; i++) {
    _v.fromBufferAttribute(pos, i);
    const d = 1 + rough * (0.26 * noise3(_v.x * 1.3 + o, _v.y * 1.3, _v.z * 1.3) + 0.09 * noise3(_v.x * 3.3, _v.y * 3.3 + o, _v.z * 3.3));
    _v.multiplyScalar(d);
    for (const [n, k] of planes) { const t = _v.dot(n); if (t > k) _v.addScaledVector(n, -(t - k) * 0.85 * rough); }
    _v.y *= 0.78;
    if (_v.y < -0.3) _v.y = -0.3 + (_v.y + 0.3) * 0.25;
    pos.setXYZ(i, _v.x, _v.y, _v.z);
  }
  g.computeVertexNormals();
  const col = new Float32Array(pos.count * 3), nrm = g.attributes.normal;
  const base = PAL.rockL, dark = PAL.rockD, moss = C(0x5a6b2e);
  const tmp = new THREE.Color();
  for (let i = 0; i < pos.count; i += 3) {
    // couleur par face (flat) pour un rendu taillé
    let ny = 0, px = 0, py = 0, pz = 0;
    for (let k = 0; k < 3; k++) { ny += nrm.getY(i + k) / 3; px += pos.getX(i + k) / 3; py += pos.getY(i + k) / 3; pz += pos.getZ(i + k) / 3; }
    const nz = noise3(px * 2.1 + o, py * 2.1, pz * 2.1) * 0.5 + 0.5;
    tmp.copy(dark).lerp(base, clamp(0.25 + nz * 0.8 + py * 0.25, 0, 1));
    if (ny > 0.55) tmp.lerp(moss, smoothstep(0.55, 0.9, ny) * (0.25 + 0.5 * nz));
    for (let k = 0; k < 3; k++) { col[(i + k) * 3] = tmp.r; col[(i + k) * 3 + 1] = tmp.g; col[(i + k) * 3 + 2] = tmp.b; }
  }
  g.setAttribute('color', new THREE.BufferAttribute(col, 3));
  g.deleteAttribute('uv');
  return g;
}

function makePineGeometry(seed, tall) {
  const rnd = mulberry32(seed), parts = [];
  const H = tall ? 13.5 : 11.5;
  const bark = C(0x4d3626);
  const trunk = new THREE.CylinderGeometry(0.08, 0.33, H * 0.92, 7, 3);
  trunk.translate(0, H * 0.46, 0);
  parts.push(prep(trunk, bark));
  const layers = tall ? 7 : 6;
  const dark = C(0x1c3420), mid = C(0x2f4d27), tip = C(0x557a34);
  for (let k = 0; k < layers; k++) {
    const t = k / (layers - 1);
    const y0 = lerp(2.2, H * 0.84, t), r = lerp(tall ? 2.6 : 3.0, 0.7, t) * (0.9 + rnd() * 0.2), h = lerp(3.8, 2.3, t);
    const cone = new THREE.ConeGeometry(r, h, 8, 1, false);
    const pos = cone.attributes.position, ph = rnd() * 10;
    for (let i = 0; i < pos.count; i++) {
      let x = pos.getX(i), y = pos.getY(i), z = pos.getZ(i);
      const rr = Math.hypot(x, z);
      if (rr > 0.01) {
        const a = Math.atan2(z, x);
        const jag = 1 + 0.2 * Math.sin(a * 5 + ph) * (y < 0 ? 1 : 0.4) + 0.08 * Math.sin(a * 11 + ph * 2);
        x *= jag; z *= jag;
        if (y <= -h / 2 + 0.01) y -= 0.32 * (rr / r) * (1 + 0.5 * Math.sin(a * 3 + ph));
      }
      pos.setXYZ(i, x, y, z);
    }
    cone.computeVertexNormals();
    const nrm = cone.attributes.normal, colA = new Float32Array(pos.count * 3), tmp = new THREE.Color();
    for (let i = 0; i < pos.count; i++) {
      const x = pos.getX(i), y = pos.getY(i), z = pos.getZ(i), rr = Math.hypot(x, z);
      _v.set(x, (y + h * 0.2) * 0.6, z).normalize();
      _s.fromBufferAttribute(nrm, i).lerp(_v, 0.55).normalize();
      nrm.setXYZ(i, _s.x, _s.y, _s.z);
      const out = clamp(rr / r, 0, 1), up = clamp((y + h / 2) / h, 0, 1);
      tmp.copy(dark).lerp(mid, out * 0.8 + up * 0.2);
      if (out > 0.7) tmp.lerp(tip, (out - 0.7) * 2.2 * (0.5 + 0.5 * t));
      colA[i * 3] = tmp.r; colA[i * 3 + 1] = tmp.g; colA[i * 3 + 2] = tmp.b;
    }
    cone.setAttribute('color', new THREE.BufferAttribute(colA, 3));
    cone.rotateY(rnd() * Math.PI * 2);
    cone.translate((rnd() - 0.5) * 0.2, y0 + h / 2, (rnd() - 0.5) * 0.2);
    parts.push(prep(cone));
  }
  const g = mergeGeometries(parts);
  g.userData = { trunkR: 0.3, trunkH: H * 0.5, height: H };
  return g;
}

function makeBroadleafGeometry(seed, birch) {
  const rnd = mulberry32(seed), parts = [];
  const bark = birch ? C(0xb9b2a2) : C(0x4f3a28);
  const trunk = new THREE.CylinderGeometry(0.15, 0.36, 5.4, 7, 3);
  const tp = trunk.attributes.position;
  for (let i = 0; i < tp.count; i++) { const y = tp.getY(i) + 2.7; tp.setX(i, tp.getX(i) + Math.sin(y * 0.5 + seed) * 0.12); }
  trunk.translate(0, 2.7, 0);
  parts.push(prep(trunk, bark));
  const nb = 3 + Math.floor(rnd() * 2);
  for (let b = 0; b < nb; b++) {
    const br = new THREE.CylinderGeometry(0.05, 0.13, 2.6, 5, 1);
    br.translate(0, 1.3, 0);
    const a = b / nb * Math.PI * 2 + rnd();
    place(br, 0, 3.4 + rnd() * 1.2, 0, Math.cos(a) * 0.75, 0, Math.sin(a) * 0.75);
    parts.push(prep(br, shadeColor(bark, 0.9)));
  }
  const cy = 6.6;
  const dark = birch ? C(0x4f5f22) : C(0x2a4219), light = birch ? C(0x9c9a42) : C(0x66862c);
  const blobs = [[0, cy + 1.0, 0, 3.0]];
  const n = 5;
  for (let i = 0; i < n; i++) {
    const a = i / n * Math.PI * 2 + rnd() * 0.6, rr = 2.0 + rnd() * 0.6;
    blobs.push([Math.cos(a) * rr, cy - 0.4 + rnd() * 1.6, Math.sin(a) * rr, 2.0 + rnd() * 0.6]);
  }
  const tmp = new THREE.Color(), o = rnd() * 30;
  for (const [bx, by, bz, br] of blobs) {
    const s = new THREE.IcosahedronGeometry(br, 1);
    const pos = s.attributes.position;
    const nrm = new Float32Array(pos.count * 3), col = new Float32Array(pos.count * 3);
    for (let i = 0; i < pos.count; i++) {
      _v.fromBufferAttribute(pos, i);
      const dir = _s.copy(_v).normalize();
      const d = 1 + 0.22 * noise3(_v.x * 0.9 + o + bx, _v.y * 0.9 + by, _v.z * 0.9 + bz);
      _v.multiplyScalar(d);
      if (_v.y < -br * 0.45) _v.y = -br * 0.45 + (_v.y + br * 0.45) * 0.4; // dessous plus plat
      const wx = _v.x + bx, wy = _v.y + by, wz = _v.z + bz;
      pos.setXYZ(i, wx, wy, wz);
      // normale douce : mélange centre du bouquet / centre de la canopée
      const cx = wx, cyy = (wy - cy) * 1.2, cz = wz, cl = Math.hypot(cx, cyy, cz) + 1e-6;
      const nx = dir.x * 0.4 + cx / cl * 0.6, ny = dir.y * 0.4 + cyy / cl * 0.6, nz = dir.z * 0.4 + cz / cl * 0.6, nl = Math.hypot(nx, ny, nz);
      nrm[i * 3] = nx / nl; nrm[i * 3 + 1] = ny / nl; nrm[i * 3 + 2] = nz / nl;
      const up = clamp((wy - (cy - 2.5)) / 6, 0, 1), outw = clamp(cl / 4, 0, 1);
      tmp.copy(dark).lerp(light, clamp(up * 0.6 + outw * 0.4 + noise3(wx * 1.7, wy * 1.7, wz * 1.7) * 0.25, 0, 1));
      col[i * 3] = tmp.r; col[i * 3 + 1] = tmp.g; col[i * 3 + 2] = tmp.b;
    }
    s.setAttribute('normal', new THREE.BufferAttribute(nrm, 3));
    s.setAttribute('color', new THREE.BufferAttribute(col, 3));
    parts.push(prep(s));
  }
  const g = mergeGeometries(parts);
  g.userData = { trunkR: 0.32, trunkH: 4.6, height: 10.5 };
  return g;
}

// ---------------------------------------------------------------------------
// createWorld
// ---------------------------------------------------------------------------
export async function createWorld({ scene, renderer, camera, RAPIER, physics, quality }) {
  const qName = QUALITY[quality] ? quality : 'medium';
  const Q = QUALITY[qName];
  const rnd = mulberry32(20261213);
  const colliderInfo = new Map();
  const noiseTex = makeNoiseTexture(256);

  // Uniformes partagés (mêmes objets référencés par tous les matériaux).
  const U = {
    uTime: { value: 0 }, uSunDir: { value: SUN_DIR.clone() }, uSunFog: { value: PAL.sunFog },
    uHaze: { value: new THREE.Vector4(0.0035, 4.0, 28.0, 0.38) },
    uFocus: { value: new THREE.Vector3(PG.x, FLAT_H, PG.z) }, tNoise: { value: noiseTex },
    uZenith: { value: PAL.zenith }, uHorCool: { value: PAL.horCool }, uHorWarm: { value: PAL.horWarm }, uSunGlow: { value: PAL.sunGlow },
    uWater: { value: WATER },
  };

  const root = new THREE.Group(); root.name = 'world';
  scene.add(root);
  const fixedBody = physics.createRigidBody(RAPIER.RigidBodyDesc.fixed());
  const addStatic = (desc, kind, hardness) => {
    desc.setCollisionGroups(GR_STATIC);
    const col = physics.createCollider(desc, fixedBody);
    colliderInfo.set(col.handle, { kind, hardness });
    return col;
  };
  const staticMesh = (m) => { m.matrixAutoUpdate = false; m.updateMatrix(); root.add(m); return m; };

  // ======================= TERRAIN =========================================
  const SEG = Q.seg, N1 = SEG + 1, CELL = (2 * HALF) / SEG;
  const hIn = new Float32Array(N1 * N1);
  for (let j = 0; j < N1; j++) for (let i = 0; i < N1; i++) hIn[j * N1 + i] = heightFn(-HALF + i * CELL, -HALF + j * CELL);
  const ON1 = OUT_CELLS_HALF * 2 + 2 * HALF / OUT_CELL + 1; // 95
  const hOut = new Float32Array(ON1 * ON1);
  for (let j = 0; j < ON1; j++) for (let i = 0; i < ON1; i++) hOut[j * ON1 + i] = heightFn(-OUT_HALF + i * OUT_CELL, -OUT_HALF + j * OUT_CELL);
  {
    // Sommets du bord du trou : abaissés sous le bord fin voisin → aucune fissure visible.
    const A = OUT_CELLS_HALF, B = OUT_CELLS_HALF + 2 * HALF / OUT_CELL, r = Math.round(OUT_CELL / CELL);
    const inner = (ii, jj) => hIn[clamp(jj, 0, SEG) * N1 + clamp(ii, 0, SEG)];
    for (let j = A; j <= B; j++) for (let i = A; i <= B; i++) {
      if (i !== A && i !== B && j !== A && j !== B) continue;
      const ci = (i - A) * r, cj = (j - A) * r;
      let m = Infinity;
      for (let k = -r; k <= r; k++) {
        if (i === A || i === B) m = Math.min(m, inner(ci, cj + k));
        if (j === A || j === B) m = Math.min(m, inner(ci + k, cj));
      }
      hOut[j * ON1 + i] = m - 0.3;
    }
  }

  function heightAt(x, z) {
    if (x >= -HALF && x <= HALF && z >= -HALF && z <= HALF) return sampleGrid(hIn, N1, -HALF, CELL, x, z);
    return sampleGrid(hOut, ON1, -OUT_HALF, OUT_CELL, x, z);
  }
  function normalAt(x, z, out) {
    out = out || new THREE.Vector3();
    const e = 0.75;
    out.set(heightAt(x - e, z) - heightAt(x + e, z), 2 * e, heightAt(x, z - e) - heightAt(x, z + e));
    return out.normalize();
  }
  const waterAt = (x, z) => lakeDist(x, z) < LAKE.r * 1.25 && heightAt(x, z) < WATER;

  // Attribut de mélange (roche, sable, terre, sec) calculé par sommet.
  const _n = new THREE.Vector3();
  function mixAt(x, y, z, ny, out, o) {
    let rock = smoothstep(0.82, 0.62, ny) + 0.45 * smoothstep(82, 100, y) * smoothstep(0.0, 0.4, nB(x * 0.05, z * 0.05)) * smoothstep(0.99, 0.9, ny);
    const dl = lakeDist(x, z);
    const sand = Math.max(smoothstep(LAKE.r + 8 + 3 * nC(x * 0.1, z * 0.1), LAKE.r + 1, dl), y < WATER + 0.2 && dl < LAKE.r * 1.6 ? 1 : 0);
    const dp = Math.hypot(x - PG.x, z - PG.z);
    // scree au pied de la falaise
    const dx = x - PEAK.x, dz = z - PEAK.z, dd = Math.hypot(dx, dz), front = (dx * FRONT.x + dz * FRONT.z) / (dd + 1e-6);
    const scree = smoothstep(0.2, 0.7, front) * smoothstep(50, 62, dd) * smoothstep(92, 70, dd);
    let dirt = smoothstep(13, 3, dp) * (0.6 + 0.3 * nC(x * 0.3, z * 0.3)) + scree * 0.7 + 0.3 * smoothstep(0.5, 0.8, nD(x * 0.03 + 7, z * 0.03));
    rock += scree * 0.25;
    let dry = 0.3 + 0.45 * fbm(nA, x * 0.009 + 40, z * 0.009, 2) + clamp((y - 12) / 70, 0, 0.45) - 0.45 * smoothstep(LAKE.r + 45, LAKE.r, dl);
    out[o] = clamp(rock, 0, 1); out[o + 1] = clamp(sand, 0, 1); out[o + 2] = clamp(dirt, 0, 1); out[o + 3] = clamp(dry, 0, 1);
  }

  // Maillage fin + jupe verticale (cache les fissures avec la grille lointaine).
  const skirtN = SEG * 4;
  const vCount = N1 * N1 + skirtN * 2;
  const tPos = new Float32Array(vCount * 3), tNrm = new Float32Array(vCount * 3), tMix = new Float32Array(vCount * 4);
  const grassData = new Float32Array(N1 * N1 * 4);
  for (let j = 0; j < N1; j++) for (let i = 0; i < N1; i++) {
    const k = j * N1 + i, x = -HALF + i * CELL, z = -HALF + j * CELL, y = hIn[k];
    tPos[k * 3] = x; tPos[k * 3 + 1] = y; tPos[k * 3 + 2] = z;
    const hl = hIn[j * N1 + Math.max(i - 1, 0)], hr = hIn[j * N1 + Math.min(i + 1, SEG)];
    const hd = hIn[Math.max(j - 1, 0) * N1 + i], hu = hIn[Math.min(j + 1, SEG) * N1 + i];
    _n.set(hl - hr, 2 * CELL, hd - hu).normalize();
    tNrm[k * 3] = _n.x; tNrm[k * 3 + 1] = _n.y; tNrm[k * 3 + 2] = _n.z;
    mixAt(x, y, z, _n.y, tMix, k * 4);
    // densité d'herbe
    const dp = Math.hypot(x - PG.x, z - PG.z);
    let dens = (1 - tMix[k * 4] * 1.6) * (1 - tMix[k * 4 + 1] * 2) * (1 - smoothstep(9, 2, dp) * 0.85) * (y > WATER + 0.35 ? 1 : 0);
    dens *= 0.55 + 0.45 * smoothstep(-0.3, 0.3, nE(x * 0.05, z * 0.05));
    grassData[k * 4] = y; grassData[k * 4 + 1] = clamp(dens, 0, 1); grassData[k * 4 + 2] = tMix[k * 4 + 3]; grassData[k * 4 + 3] = 1;
  }
  const tIdx = gridIndex(N1);
  const physIdx = new Uint32Array(tIdx);
  // jupe
  const perim = [];
  for (let i = 0; i < SEG; i++) perim.push(i);                                // z = -HALF
  for (let j = 0; j < SEG; j++) perim.push(j * N1 + SEG);                     // x = +HALF
  for (let i = SEG; i > 0; i--) perim.push(SEG * N1 + i);                     // z = +HALF
  for (let j = SEG; j > 0; j--) perim.push(j * N1);                           // x = -HALF
  const sBase = N1 * N1;
  for (let p = 0; p < skirtN; p++) {
    const k = perim[p], top = sBase + p * 2, bot = top + 1;
    for (let c = 0; c < 3; c++) { tPos[top * 3 + c] = tPos[k * 3 + c]; tPos[bot * 3 + c] = tPos[k * 3 + c]; tNrm[top * 3 + c] = tNrm[bot * 3 + c] = tNrm[k * 3 + c]; }
    tPos[bot * 3 + 1] -= 30;
    for (let c = 0; c < 4; c++) tMix[top * 4 + c] = tMix[bot * 4 + c] = tMix[k * 4 + c];
  }
  for (let p = 0; p < skirtN; p++) {
    const a = sBase + p * 2, b = sBase + ((p + 1) % skirtN) * 2;
    tIdx.push(a, a + 1, b, b, a + 1, b + 1, a, b, a + 1, b, b + 1, a + 1); // double face
  }
  const terrGeo = new THREE.BufferGeometry();
  terrGeo.setAttribute('position', new THREE.BufferAttribute(tPos, 3));
  terrGeo.setAttribute('normal', new THREE.BufferAttribute(tNrm, 3));
  terrGeo.setAttribute('aMix', new THREE.BufferAttribute(tMix, 4));
  terrGeo.setIndex(tIdx.length > 65535 ? new THREE.Uint32BufferAttribute(tIdx, 1) : new THREE.Uint16BufferAttribute(tIdx, 1));
  terrGeo.computeBoundingSphere();

  const terrainMat = new THREE.MeshStandardMaterial({ roughness: 0.95, metalness: 0 });
  patchMaterial(terrainMat, 'cc-terrain', {
    atmos: true,
    uniforms: {
      tNoise: U.tNoise, uSunDir: U.uSunDir, uSunFog: U.uSunFog, uHaze: U.uHaze, uWater: U.uWater,
      uGrassA: { value: PAL.grassA }, uGrassB: { value: PAL.grassB }, uDry: { value: PAL.dry }, uDirt: { value: PAL.dirt },
      uRockL: { value: PAL.rockL }, uRockD: { value: PAL.rockD }, uSand: { value: PAL.sand }, uForest: { value: PAL.forest }, uSnow: { value: PAL.snow },
    },
    vDecl: 'attribute vec4 aMix; varying vec4 vMix; varying float vNy; varying vec3 vONrm;',
    fDecl: /* glsl */`varying vec4 vMix; varying float vNy; varying vec3 vONrm; uniform sampler2D tNoise; uniform float uWater;
      uniform vec3 uGrassA, uGrassB, uDry, uDirt, uRockL, uRockD, uSand, uForest, uSnow;
      vec3 ccPerturb(vec3 sp, vec3 sn, vec2 dH){
        vec3 sx = dFdx(sp), sy = dFdy(sp);
        vec3 r1 = cross(sy, sn), r2 = cross(sn, sx);
        float det = dot(sx, r1);
        vec3 grad = sign(det) * (dH.x * r1 + dH.y * r2);
        return normalize(abs(det) * sn - grad);
      }`,
    vAfterBegin: 'vMix = aMix; vNy = normal.y; vONrm = normal;',
    fAfterColor: /* glsl */`
      vec2 wp = vAtmW.xz;
      float tA = texture2D(tNoise, wp * 0.031).r;
      float tB = texture2D(tNoise, wp * 0.11).g;
      float tC = texture2D(tNoise, wp * 0.47).b;
      float tF = texture2D(tNoise, wp * 1.9).b;
      float tM = texture2D(tNoise, wp * 0.0037).a;
      float camD = length(vAtmW - cameraPosition);
      vec3 g1 = mix(uGrassA, uGrassB, smoothstep(0.25, 0.8, tB));
      float dryF = clamp(vMix.w + (tA - 0.5) * 0.8 + (tM - 0.5) * 0.9, 0.0, 1.0);
      vec3 col = mix(g1, uDry, smoothstep(0.38, 0.82, dryF));
      col *= 0.84 + 0.32 * mix(tC * 0.7 + tF * 0.3, 0.5, smoothstep(40.0, 200.0, camD));
      float dirtF = smoothstep(0.45, 0.65, vMix.z + (tB - 0.5) * 0.5 + (tC - 0.5) * 0.3);
      col = mix(col, uDirt * (0.75 + 0.5 * tC), dirtF);
      float rockF = smoothstep(0.42, 0.62, vMix.x + (tB - 0.5) * 0.45 + (tC - 0.5) * 0.25);
      float rB = tB, rC = tC, stain = 0.5;
      if (rockF > 0.01) {
        // projection triplanaire (2 plans verticaux) pour les parois raides
        vec3 an = abs(vONrm);
        float wy = smoothstep(0.6, 0.85, an.y), sm = an.x / (an.x + an.z + 1e-4);
        vec2 pX = vec2(vAtmW.z, vAtmW.y), pZ = vec2(vAtmW.x, vAtmW.y);
        rB = mix(mix(texture2D(tNoise, pZ * 0.09).g, texture2D(tNoise, pX * 0.09).g, sm), tB, wy);
        rC = mix(mix(texture2D(tNoise, pZ * vec2(0.35, 0.6)).b, texture2D(tNoise, pX * vec2(0.35, 0.6)).b, sm), tC, wy);
        stain = mix(mix(texture2D(tNoise, pZ * vec2(0.11, 0.009)).r, texture2D(tNoise, pX * vec2(0.11, 0.009)).r, sm), 0.5, wy);
      }
      float strata = 0.5 + 0.5 * sin(vAtmW.y * 0.42 + tA * 9.0 + rB * 4.0);
      float crack = smoothstep(0.0, 0.18, abs(rC - 0.5));
      vec3 rc = mix(uRockD, uRockL, clamp(rB * 0.65 + rC * 0.3 + strata * 0.15 - 0.05, 0.0, 1.0));
      rc *= (0.72 + 0.28 * crack) * (0.7 + 0.6 * stain) * mix(0.88 + 0.24 * tF, 1.0, smoothstep(20.0, 60.0, camD));
      rc = mix(rc, rc * vec3(0.85, 0.95, 0.8), smoothstep(60.0, 10.0, vAtmW.y) * 0.5);
      col = mix(col, rc, rockF);
      float sandF = smoothstep(0.4, 0.6, vMix.y + (tC - 0.5) * 0.35);
      float wet = smoothstep(uWater + 0.45, uWater - 0.05, vAtmW.y);
      vec3 sc = uSand * (0.88 + 0.24 * tF);
      sc = mix(sc, sc * vec3(0.58, 0.56, 0.52), wet);
      col = mix(col, sc, sandF);
      col = mix(col, col * vec3(0.42, 0.55, 0.5), smoothstep(uWater - 0.1, uWater - 1.8, vAtmW.y));
      float farF = smoothstep(335.0, 390.0, length(wp));
      float forest = farF * smoothstep(0.5, 0.6, texture2D(tNoise, wp * 0.0021).r + tB * 0.1) * smoothstep(0.72, 0.86, vNy) * smoothstep(240.0, 150.0, vAtmW.y);
      col = mix(col, uForest * (0.7 + 0.5 * tB), forest);
      float snow = smoothstep(250.0, 300.0, vAtmW.y + tA * 50.0) * smoothstep(0.45, 0.7, vNy);
      col = mix(col, uSnow, snow);
      diffuseColor.rgb = col;
      float ccRough = mix(mix(0.96, 0.86, rockF), 0.5, wet * sandF);
      float ccBump = mix(tC * 0.7 + tB * 0.3, rC * 0.6 + rB * 0.4 - (1.0 - crack) * 0.3, rockF) * (0.12 + 0.88 * rockF) * smoothstep(70.0, 8.0, camD);`,
    fRough: 'roughnessFactor = ccRough;',
    fAfterNormal: 'normal = ccPerturb(-vViewPosition, normal, vec2(dFdx(ccBump), dFdy(ccBump)) * 0.45);',
  });
  const terrain = staticMesh(new THREE.Mesh(terrGeo, terrainMat));
  terrain.name = 'terrain'; terrain.receiveShadow = true; terrain.castShadow = true;

  // Collider terrain : EXACTEMENT les sommets de la grille rendue.
  const trimeshFlags = RAPIER.TriMeshFlags ? RAPIER.TriMeshFlags.FIX_INTERNAL_EDGES : undefined;
  const physPos = new Float32Array(N1 * N1 * 3); physPos.set(tPos.subarray(0, N1 * N1 * 3));
  addStatic(RAPIER.ColliderDesc.trimesh(physPos, physIdx, trimeshFlags).setFriction(0.85).setRestitution(0.05), 'terrain', 0.35);

  // Grille lointaine (montagnes de l'horizon), avec trou au centre.
  const oPos = new Float32Array(ON1 * ON1 * 3), oMix = new Float32Array(ON1 * ON1 * 4);
  for (let j = 0; j < ON1; j++) for (let i = 0; i < ON1; i++) {
    const k = j * ON1 + i;
    oPos[k * 3] = -OUT_HALF + i * OUT_CELL; oPos[k * 3 + 1] = hOut[k]; oPos[k * 3 + 2] = -OUT_HALF + j * OUT_CELL;
  }
  const holeA = OUT_CELLS_HALF, holeB = OUT_CELLS_HALF + 2 * HALF / OUT_CELL;
  const oIdx = gridIndex(ON1, (i, j) => i >= holeA && i < holeB && j >= holeA && j < holeB);
  const outGeo = new THREE.BufferGeometry();
  outGeo.setAttribute('position', new THREE.BufferAttribute(oPos, 3));
  outGeo.setIndex(new THREE.Uint32BufferAttribute(oIdx, 1));
  outGeo.computeVertexNormals();
  const oN = outGeo.attributes.normal;
  for (let k = 0; k < ON1 * ON1; k++) mixAt(oPos[k * 3], oPos[k * 3 + 1], oPos[k * 3 + 2], oN.getY(k), oMix, k * 4);
  outGeo.setAttribute('aMix', new THREE.BufferAttribute(oMix, 4));
  const outer = staticMesh(new THREE.Mesh(outGeo, terrainMat));
  outer.name = 'mountains'; outer.receiveShadow = false;
  addStatic(RAPIER.ColliderDesc.trimesh(new Float32Array(oPos), new Uint32Array(oIdx), trimeshFlags).setFriction(0.85), 'terrain', 0.35);

  // Texture hauteur + densité d'herbe pour les shaders (herbe, poussière).
  const hData = new Uint16Array(N1 * N1 * 4);
  for (let i = 0; i < grassData.length; i++) hData[i] = THREE.DataUtils.toHalfFloat(grassData[i]);
  const heightTex = new THREE.DataTexture(hData, N1, N1, THREE.RGBAFormat, THREE.HalfFloatType);
  heightTex.magFilter = heightTex.minFilter = THREE.LinearFilter; heightTex.generateMipmaps = false;
  heightTex.wrapS = heightTex.wrapT = THREE.ClampToEdgeWrapping; heightTex.needsUpdate = true;
  const uHMap = { value: new THREE.Vector4(-HALF, CELL, N1, 0) };

  // ======================= POINTS CLÉS ======================================
  const playground = new THREE.Vector3(PG.x, heightAt(PG.x, PG.z), PG.z);
  // sommet de falaise : dernier point haut avant le vide, en avançant vers le terrain de jeu
  let topY = heightAt(PEAK.x, PEAK.z), lipD = 0;
  for (let d = 0; d < 80; d += 0.5) {
    const h = heightAt(PEAK.x + FRONT.x * d, PEAK.z + FRONT.z * d);
    if (d < 12) topY = Math.max(topY, h);
    if (h > topY - 6) lipD = d; else if (d > 12) break;
  }
  const ctD = Math.max(lipD - 3, 0);
  const cliffTop = new THREE.Vector3(PEAK.x + FRONT.x * ctD, 0, PEAK.z + FRONT.z * ctD);
  cliffTop.y = heightAt(cliffTop.x, cliffTop.z);
  const spawn = new THREE.Vector3(HILL.x, heightAt(HILL.x, HILL.z), HILL.z);

  // ======================= LUMIÈRE & CIEL ===================================
  scene.fog = new THREE.FogExp2(PAL.fog.clone(), 0.00125);
  const hemi = new THREE.HemisphereLight(PAL.hemiSky, PAL.hemiGround, 0.55);
  root.add(hemi);
  const sun = new THREE.DirectionalLight(PAL.sunLight, 3.4);
  sun.name = 'sun';
  sun.position.copy(SUN_DIR).multiplyScalar(250).add(playground);
  sun.target.position.copy(playground);
  root.add(sun); root.add(sun.target);
  const SH = 60;
  Object.assign(sun.shadow.camera, { left: -SH, right: SH, top: SH, bottom: -SH, near: 1, far: 600 });
  sun.shadow.camera.updateProjectionMatrix();
  sun.shadow.bias = -0.0004; sun.shadow.normalBias = 0.05;

  const skyMat = new THREE.ShaderMaterial({
    uniforms: { uTime: U.uTime, tNoise: U.tNoise, uSunDir: U.uSunDir, uZenith: U.uZenith, uHorCool: U.uHorCool, uHorWarm: U.uHorWarm, uSunGlow: U.uSunGlow, uClouds: { value: 1 } },
    vertexShader: /* glsl */`varying vec3 vDir;
      void main(){ vDir = position; gl_Position = projectionMatrix * modelViewMatrix * vec4(position, 1.0); gl_Position.z = gl_Position.w * 0.99999; }`,
    fragmentShader: /* glsl */`varying vec3 vDir; uniform float uTime; uniform sampler2D tNoise; uniform float uClouds;
      ${SKY_FN}
      void main(){
        vec3 d = normalize(vDir);
        vec3 col = skyCol(d);
        float sd = dot(d, uSunDir);
        col += uSunGlow * 14.0 * smoothstep(0.99950, 0.99975, sd);
        if (d.y > 0.0) {
          vec2 uv = d.xz / (d.y + 0.18);
          uv = uv * 0.33 + vec2(uTime * 0.0021, uTime * 0.0007);
          float c1 = texture2D(tNoise, uv * vec2(0.55, 1.7)).r;
          float c2 = texture2D(tNoise, uv * 1.9 + 0.37).g;
          float cl = smoothstep(0.52, 0.9, c1 * 0.72 + c2 * 0.42) * smoothstep(0.03, 0.3, d.y) * 0.7 * uClouds;
          vec3 cc = mix(vec3(1.0, 0.9, 0.82), uSunGlow * 1.3 + vec3(0.25, 0.12, 0.05), pow(sd * 0.5 + 0.5, 5.0));
          col = mix(col, cc, cl);
        }
        gl_FragColor = vec4(col, 1.0);
        #include <tonemapping_fragment>
        #include <colorspace_fragment>
      }`,
    depthWrite: false, depthTest: false, side: THREE.BackSide, fog: false,
  });
  const skyGeo = new THREE.SphereGeometry(50, 32, 16);
  const sky = new THREE.Mesh(skyGeo, skyMat);
  sky.name = 'sky'; sky.frustumCulled = false; sky.renderOrder = -1000;
  sky.onBeforeRender = (r, s, cam) => { sky.position.copy(cam.position); sky.updateMatrixWorld(); };
  root.add(sky);

  // Environnement PBR : PMREM du ciel (sans nuages hauts), une seule fois.
  {
    const envScene = new THREE.Scene();
    const envMat = skyMat.clone(); envMat.uniforms.uClouds = { value: 0 };
    envMat.uniforms.tNoise = U.tNoise; envMat.uniforms.uTime = { value: 0 };
    const envSky = new THREE.Mesh(skyGeo, envMat); envScene.add(envSky);
    // sol chaud sous l'horizon pour l'éclairage indirect
    const g = new THREE.Mesh(new THREE.CircleGeometry(40, 24).rotateX(-Math.PI / 2), new THREE.MeshBasicMaterial({ color: 0x5c5434 }));
    g.position.y = -2; envScene.add(g);
    const pmrem = new THREE.PMREMGenerator(renderer);
    const rt = pmrem.fromScene(envScene, 0.04);
    scene.environment = rt.texture;
    if ('environmentIntensity' in scene) scene.environmentIntensity = 0.55;
    pmrem.dispose(); envMat.dispose(); g.geometry.dispose(); g.material.dispose();
  }

  // ======================= EAU ==============================================
  const WS = LAKE.r * 2.7, WSEG = 72;
  const waterGeo = new THREE.PlaneGeometry(WS, WS, WSEG, WSEG).rotateX(-Math.PI / 2);
  waterGeo.deleteAttribute('uv'); waterGeo.deleteAttribute('normal');
  {
    const p = waterGeo.attributes.position, dep = new Float32Array(p.count);
    for (let i = 0; i < p.count; i++) dep[i] = WATER - heightAt(p.getX(i) + LAKE.x, p.getZ(i) + LAKE.z);
    waterGeo.setAttribute('aDepth', new THREE.BufferAttribute(dep, 1));
  }
  const waterMat = new THREE.ShaderMaterial({
    uniforms: THREE.UniformsUtils.merge([THREE.UniformsLib.fog, {
      uDeep: { value: PAL.waterDeep }, uShallow: { value: PAL.waterShallow }, uSunCol: { value: PAL.sunLight },
    }]),
    vertexShader: /* glsl */`attribute float aDepth; varying float vDepth; varying vec3 vW;
      #include <fog_pars_vertex>
      void main(){ vDepth = aDepth; vec4 w = modelMatrix * vec4(position, 1.0); vW = w.xyz;
        vec4 mvPosition = viewMatrix * w; gl_Position = projectionMatrix * mvPosition;
        #include <fog_vertex>
      }`,
    fragmentShader: /* glsl */`varying float vDepth; varying vec3 vW; uniform float uTime; uniform sampler2D tNoise;
      uniform vec3 uDeep, uShallow, uSunCol;
      ${SKY_FN}
      #include <fog_pars_fragment>
      void main(){
        if (vDepth < -0.05) discard;
        vec3 V = normalize(cameraPosition - vW);
        vec2 p = vW.xz;
        vec4 a = texture2D(tNoise, p * 0.045 + vec2(uTime * 0.011, uTime * 0.006));
        vec4 b = texture2D(tNoise, p * 0.11 + vec2(-uTime * 0.017, uTime * 0.013));
        vec4 c = texture2D(tNoise, p * 0.37 + vec2(uTime * 0.03, -uTime * 0.021));
        float dist = length(cameraPosition - vW);
        vec2 slope = (a.rg - 0.5) * 0.28 + (b.gb - 0.5) * 0.16 + (c.rb - 0.5) * 0.07 * smoothstep(25.0, 5.0, dist);
        slope *= mix(1.0, 0.45, smoothstep(30.0, 250.0, dist));
        vec3 N = normalize(vec3(slope.x, 1.0, slope.y));
        float ndv = max(dot(N, V), 0.0);
        float fres = 0.02 + 0.7 * pow(1.0 - ndv, 5.0);
        vec3 R = reflect(-V, N); R.y = abs(R.y);
        vec3 sky = skyCol(R) * 0.75;
        float sd = max(dot(R, uSunDir), 0.0);
        vec3 spec = uSunCol * (pow(sd, 350.0) * 9.0 + pow(sd, 40.0) * 0.45);
        float dz = clamp(vDepth / 2.0, 0.0, 1.0);
        vec3 body = mix(uShallow, uDeep, smoothstep(0.0, 1.0, dz));
        body *= 0.55 + 0.45 * max(dot(vec3(0.0, 1.0, 0.0), uSunDir), 0.0) + 0.25;
        vec3 col = mix(body, sky, fres) + spec;
        float fn = texture2D(tNoise, p * 0.6 + vec2(uTime * 0.04, 0.0)).b;
        float foam = (1.0 - smoothstep(0.0, 0.09, vDepth + (fn - 0.5) * 0.06)) * (0.55 + 0.45 * sin(uTime * 1.7 - vDepth * 60.0 + fn * 4.0));
        col = mix(col, vec3(0.95, 0.92, 0.86), clamp(foam, 0.0, 1.0) * 0.7);
        float alpha = clamp(0.2 + smoothstep(0.0, 1.4, vDepth) * 0.6 + fres * 0.55, 0.0, 0.95);
        alpha = max(alpha, foam * 0.85);
        alpha *= smoothstep(-0.05, 0.06, vDepth);
        gl_FragColor = vec4(col, alpha);
        #include <tonemapping_fragment>
        #include <colorspace_fragment>
        #include <fog_fragment>
      }`,
    transparent: true, depthWrite: false, fog: true,
  });
  Object.assign(waterMat.uniforms, { uTime: U.uTime, tNoise: U.tNoise, uSunDir: U.uSunDir, uZenith: U.uZenith, uHorCool: U.uHorCool, uHorWarm: U.uHorWarm, uSunGlow: U.uSunGlow });
  const water = new THREE.Mesh(waterGeo, waterMat);
  water.position.set(LAKE.x, WATER, LAKE.z); water.renderOrder = 2; water.name = 'lake';
  staticMesh(water);

  // ======================= ARBRES ===========================================
  const treeMat = new THREE.MeshStandardMaterial({ vertexColors: true, roughness: 0.88, metalness: 0 });
  patchMaterial(treeMat, 'cc-tree', { atmos: true, uniforms: { uTime: U.uTime, uSunDir: U.uSunDir, uSunFog: U.uSunFog, uHaze: U.uHaze }, vDecl: WIND_DECL, vAfterBegin: WIND_VERT });
  const treeDepth = new THREE.MeshDepthMaterial({ depthPacking: THREE.RGBADepthPacking });
  patchMaterial(treeDepth, 'cc-tree-depth', { uniforms: { uTime: U.uTime }, vDecl: WIND_DECL, vAfterBegin: WIND_VERT });
  const treeGeos = [makePineGeometry(7, false), makePineGeometry(8, true), makeBroadleafGeometry(9, false), makeBroadleafGeometry(10, true)];
  const treeLists = [[], [], [], []];
  const forestN = (x, z) => fbm(nC, x * 0.011 + 50, z * 0.011 - 20, 3);
  const nearOk = (x, z, y, ny) => {
    if (ny < 0.8) return false;
    if (y < WATER + 0.9 || lakeDist(x, z) < LAKE.r + 7) return false;
    if (Math.hypot(x - PG.x, z - PG.z) < 36) return false;
    if (Math.hypot(x - HILL.x, z - HILL.z) < 13) return false;
    if (Math.hypot(x - KNOLL.x, z - KNOLL.z) < 16) return false;
    if (Math.hypot(x - cliffTop.x, z - cliffTop.z) < 16) return false;
    // couloir de vue dégagé depuis le départ vers la falaise
    { const ax = cliffTop.x - HILL.x, az = cliffTop.z - HILL.z, l2 = ax * ax + az * az;
      const t = clamp(((x - HILL.x) * ax + (z - HILL.z) * az) / l2, 0, 1);
      if (t < 0.45 && Math.hypot(x - HILL.x - ax * t, z - HILL.z - az * t) < 9 + t * 30) return false; }
    return true;
  };
  function pickTree(x, z, y, ny, inner) {
    const pineP = clamp(0.35 + (y - 14) / 55 + (1 - ny) * 2.5, 0.12, 0.96);
    const isPine = rnd() < pineP;
    const v = isPine ? (rnd() < 0.5 ? 0 : 1) : (rnd() < 0.8 ? 2 : 3);
    const s = (isPine ? 0.7 + rnd() * 0.75 : 0.75 + rnd() * 0.55) * (inner ? 1 : 1.15);
    treeLists[v].push({ x, y, z, s, ry: rnd() * Math.PI * 2, tx: (rnd() - 0.5) * 0.08, tz: (rnd() - 0.5) * 0.08, inner });
  }
  {
    let placed = 0;
    for (let t = 0; t < Q.trees * 14 && placed < Q.trees; t++) {
      const x = (rnd() * 2 - 1) * (HALF - 4), z = (rnd() * 2 - 1) * (HALF - 4);
      const y = heightAt(x, z), ny = normalAt(x, z, _n).y;
      if (!nearOk(x, z, y, ny)) continue;
      const f = forestN(x, z);
      const p = smoothstep(-0.08, 0.22, f) * 0.92 + 0.03 + (y > 25 && y < 140 ? 0.08 : 0);
      if (rnd() > p) continue;
      pickTree(x, z, y - 0.15, ny, true); placed++;
    }
    placed = 0;
    for (let t = 0; t < Q.farTrees * 20 && placed < Q.farTrees; t++) {
      const a = rnd() * Math.PI * 2, r = HALF + 8 + rnd() * 330;
      const x = Math.cos(a) * r, z = Math.sin(a) * r;
      if (Math.abs(x) < HALF + 4 && Math.abs(z) < HALF + 4) continue;
      const y = heightAt(x, z), ny = normalAt(x, z, _n).y;
      if (ny < 0.78 || y > 210) continue;
      if (rnd() > smoothstep(-0.1, 0.2, forestN(x, z))) continue;
      pickTree(x, z, y - 0.3, ny, false); placed++;
    }
  }
  const treeMeshes = [];
  const tmpCol = new THREE.Color();
  // Deux lots par variante : arbres de l'aire de jeu (projettent des ombres) et arbres lointains.
  const inShadowZone = (t) => Math.abs(t.x) < BOUNDS + 10 && Math.abs(t.z) < BOUNDS + 10;
  const treeBatches = [];
  treeLists.forEach((list, v) => {
    treeBatches.push([v, list.filter(inShadowZone), true]);
    treeBatches.push([v, list.filter((t) => !inShadowZone(t)), false]);
  });
  treeBatches.forEach(([v, list, near]) => {
    if (!list.length) return;
    const g = treeGeos[v];
    const im = new THREE.InstancedMesh(g, treeMat, list.length);
    im.customDepthMaterial = treeDepth;
    im.castShadow = near; im.receiveShadow = true; im.name = 'trees' + v + (near ? '' : '-far');
    list.forEach((t, i) => {
      _m4.compose(_v.set(t.x, t.y, t.z), _q.setFromEuler(_e.set(t.tx, t.ry, t.tz)), _s.set(t.s, t.s * (0.9 + rnd() * 0.2), t.s));
      im.setMatrixAt(i, _m4);
      const k = 0.85 + rnd() * 0.3;
      tmpCol.setRGB(k * (0.92 + rnd() * 0.16), k, k * (0.9 + rnd() * 0.12));
      im.setColorAt(i, tmpCol);
      if (t.inner) {
        const ud = g.userData, hh = ud.trunkH * t.s * 0.5, r = ud.trunkR * t.s;
        addStatic(RAPIER.ColliderDesc.cylinder(hh, r).setTranslation(t.x, t.y + hh, t.z).setFriction(0.6), 'tree', 0.7);
      }
    });
    im.instanceMatrix.needsUpdate = true; if (im.instanceColor) im.instanceColor.needsUpdate = true;
    im.computeBoundingSphere();
    staticMesh(im); treeMeshes.push(im);
  });

  // ======================= ROCHERS ==========================================
  const rockMat = new THREE.MeshStandardMaterial({ vertexColors: true, roughness: 0.9, metalness: 0, flatShading: true });
  patchMaterial(rockMat, 'cc-rock', {
    atmos: true, uniforms: { tNoise: U.tNoise, uSunDir: U.uSunDir, uSunFog: U.uSunFog, uHaze: U.uHaze },
    fDecl: 'uniform sampler2D tNoise;',
    fAfterColor: 'diffuseColor.rgb *= 0.78 + 0.44 * texture2D(tNoise, vAtmW.xz * 0.35 + vAtmW.y * 0.27).b;',
  });
  const rockGeos = [makeRockGeometry(1), makeRockGeometry(2), makeRockGeometry(3, 1.3), makeRockGeometry(4, 1, 1)];
  const rockLists = [[], [], [], []];
  const rockOk = (x, z) => {
    if (lakeDist(x, z) < LAKE.r - 3) return false;
    if (Math.hypot(x - PG.x, z - PG.z) < 28) return false;
    if (Math.hypot(x - HILL.x, z - HILL.z) < 8) return false;
    if (Math.hypot(x - cliffTop.x, z - cliffTop.z) < 8) return false;
    return true;
  };
  function addRock(x, z, scale, big) {
    const y = heightAt(x, z), ny = normalAt(x, z, _n).y;
    const v = big ? Math.floor(rnd() * 3) : 3;
    const sx = scale * (0.8 + rnd() * 0.5), sy = scale * (0.6 + rnd() * 0.5), sz = scale * (0.8 + rnd() * 0.5);
    rockLists[v].push({ x, y: y - sy * (0.18 + (1 - ny) * 0.8), z, sx, sy, sz, ry: rnd() * Math.PI * 2, tx: (rnd() - 0.5) * 0.3, tz: (rnd() - 0.5) * 0.3, big });
  }
  {
    let n = 0;
    // éboulis au pied de la falaise
    for (let t = 0; n < Math.floor(Q.bigRocks * 0.45) && t < 4000; t++) {
      const a = Math.atan2(FRONT.z, FRONT.x) + (rnd() - 0.5) * 2.2, d = 60 + rnd() * 30;
      const x = PEAK.x + Math.cos(a) * d, z = PEAK.z + Math.sin(a) * d;
      if (!rockOk(x, z)) continue;
      if (normalAt(x, z, _n).y < 0.8) continue;
      addRock(x, z, 1.2 + rnd() * rnd() * 4, true); n++;
    }
    for (let t = 0; n < Q.bigRocks && t < 6000; t++) {
      const x = (rnd() * 2 - 1) * (BOUNDS - 10), z = (rnd() * 2 - 1) * (BOUNDS - 10);
      if (!rockOk(x, z)) continue;
      const ny = normalAt(x, z, _n).y;
      if (ny < 0.72 || rnd() > 0.25 + (1 - ny) * 3) continue;
      addRock(x, z, 1.1 + rnd() * rnd() * 5, true); n++;
    }
    // quelques gros blocs au bord du lac
    for (let k = 0; k < 6; k++) {
      const a = rnd() * Math.PI * 2, d = LAKE.r + 2 + rnd() * 8;
      const x = LAKE.x + Math.cos(a) * d, z = LAKE.z + Math.sin(a) * d;
      if (Math.hypot(x - PG.x, z - PG.z) < 30) continue;
      addRock(x, z, 1.2 + rnd() * 1.8, true);
    }
    // petits cailloux (sans collider)
    for (let t = 0, m = 0; m < Q.smallRocks && t < 8000; t++) {
      let x, z;
      if (rnd() < 0.5) { const a = Math.atan2(FRONT.z, FRONT.x) + (rnd() - 0.5) * 2.4, d = 55 + rnd() * 40; x = PEAK.x + Math.cos(a) * d; z = PEAK.z + Math.sin(a) * d; }
      else { x = (rnd() * 2 - 1) * (BOUNDS + 20); z = (rnd() * 2 - 1) * (BOUNDS + 20); }
      if (lakeDist(x, z) < LAKE.r - 1) continue;
      if (Math.hypot(x - PG.x, z - PG.z) < 18) continue;
      if (normalAt(x, z, _n).y < 0.7) continue;
      addRock(x, z, 0.25 + rnd() * 0.7, false); m++;
    }
  }
  const rockMeshes = [];
  const rockPts = rockGeos.map((g) => g.attributes.position.array);
  rockLists.forEach((list, v) => {
    const im = new THREE.InstancedMesh(rockGeos[v], rockMat, Math.max(list.length, 1));
    im.count = list.length; im.castShadow = v < 3; im.receiveShadow = true; im.name = v < 3 ? 'rocks' + v : 'pebbles';
    const pts = rockPts[v], hull = new Float32Array(pts.length);
    list.forEach((r, i) => {
      _q.setFromEuler(_e.set(r.tx, r.ry, r.tz));
      _m4.compose(_v.set(r.x, r.y, r.z), _q, _s.set(r.sx, r.sy, r.sz));
      im.setMatrixAt(i, _m4);
      const k = 0.85 + rnd() * 0.3; tmpCol.setRGB(k, k * (0.97 + rnd() * 0.05), k * (0.93 + rnd() * 0.08)); im.setColorAt(i, tmpCol);
      if (r.big && Math.abs(r.x) < HALF && Math.abs(r.z) < HALF) {
        // enveloppe convexe des sommets transformés (rotation + échelle), translation à part
        const rm = _m4.compose(_v.set(0, 0, 0), _q, _s.set(r.sx, r.sy, r.sz));
        for (let p = 0; p < pts.length; p += 3) {
          _v.set(pts[p], pts[p + 1], pts[p + 2]).applyMatrix4(rm);
          hull[p] = _v.x; hull[p + 1] = _v.y; hull[p + 2] = _v.z;
        }
        const desc = RAPIER.ColliderDesc.convexHull(hull);
        if (desc) addStatic(desc.setTranslation(r.x, r.y, r.z).setFriction(0.8), 'rock', 1);
      }
    });
    im.instanceMatrix.needsUpdate = true; if (im.instanceColor) im.instanceColor.needsUpdate = true;
    im.computeBoundingSphere();
    staticMesh(im); rockMeshes.push(im);
  });

  // ======================= HERBE ANIMÉE =====================================
  const grassMat = new THREE.MeshStandardMaterial({ vertexColors: true, roughness: 0.82, metalness: 0, side: THREE.DoubleSide });
  const grass = (() => {
    const r2 = mulberry32(77), pos = [], col = [], nrm = [];
    const base = C(0x45652a), tipC = C(0xb7bd6c);
    for (let b = 0; b < 4; b++) {
      const a = r2() * Math.PI * 2, off = r2() * 0.22, bx = Math.cos(a) * off, bz = Math.sin(a) * off;
      const h = 0.35 + r2() * 0.45, w = 0.045 + r2() * 0.03, fa = r2() * Math.PI, lean = 0.12 + r2() * 0.22, la = r2() * Math.PI * 2;
      const px = Math.cos(fa) * w, pz = Math.sin(fa) * w;
      const pts = [];
      for (let s = 0; s <= 2; s++) {
        const t = s / 2.5, ww = 1 - t;
        const lx = Math.cos(la) * lean * t * t * h, lz = Math.sin(la) * lean * t * t * h;
        pts.push([bx + lx - px * ww, t * h, bz + lz - pz * ww, t], [bx + lx + px * ww, t * h, bz + lz + pz * ww, t]);
      }
      const tipT = 1, tip = [bx + Math.cos(la) * lean * h, h, bz + Math.sin(la) * lean * h, tipT];
      const tri = (p) => { pos.push(p[0], p[1], p[2]); nrm.push(0, 1, 0); const c = base.clone().lerp(tipC, Math.pow(p[3], 1.3)); col.push(c.r, c.g, c.b); };
      for (let s = 0; s < 2; s++) {
        const a0 = pts[s * 2], a1 = pts[s * 2 + 1], b0 = pts[s * 2 + 2], b1 = pts[s * 2 + 3];
        tri(a0); tri(a1); tri(b0); tri(b0); tri(a1); tri(b1);
      }
      tri(pts[4]); tri(pts[5]); tri(tip);
    }
    const g = new THREE.InstancedBufferGeometry();
    g.setAttribute('position', new THREE.Float32BufferAttribute(pos, 3));
    g.setAttribute('normal', new THREE.Float32BufferAttribute(nrm, 3));
    g.setAttribute('color', new THREE.Float32BufferAttribute(col, 3));
    const off = new Float32Array(GRASS_MAX * 3);
    for (let i = 0; i < GRASS_MAX; i++) {   // suite R2 : tout préfixe reste bien réparti
      off[i * 3] = (0.5 + (i + 1) * 0.7548776662) % 1; off[i * 3 + 1] = (0.5 + (i + 1) * 0.5698402910) % 1; off[i * 3 + 2] = mulberry32(i * 7 + 3)();
    }
    g.setAttribute('aOff', new THREE.InstancedBufferAttribute(off, 3));
    g.instanceCount = Q.grass;
    return g;
  })();
  const uGrassTile = { value: Q.grassTile };
  patchMaterial(grassMat, 'cc-grass', {
    uniforms: { uTime: U.uTime, uFocus: U.uFocus, tHeight: { value: heightTex }, uHMap, uTile: uGrassTile, tNoise: U.tNoise, uDryC: { value: PAL.dry } },
    vDecl: /* glsl */`attribute vec3 aOff; uniform float uTime; uniform vec3 uFocus; uniform sampler2D tHeight; uniform vec4 uHMap; uniform float uTile;
      uniform sampler2D tNoise; uniform vec3 uDryC;`,
    vBeginNormal: 'vec3 objectNormal = vec3(0.0, 1.0, 0.0);',
    fAfterNormal: 'normal = normalize(vNormal);',
    vBegin: /* glsl */`
      vec2 loc = aOff.xy * uTile;
      vec2 wxz = uFocus.xz + mod(loc - uFocus.xz + 0.5 * uTile, uTile) - 0.5 * uTile;
      vec2 huv = ((wxz - uHMap.x) / uHMap.y + 0.5) / uHMap.z;
      vec4 hs = texture2D(tHeight, huv);
      float dist = length(wxz - uFocus.xz);
      float fade = smoothstep(uTile * 0.5, uTile * 0.32, dist);
      float keep = step(aOff.z, hs.g * 1.15) * fade;
      float sc = (0.65 + 0.7 * fract(aOff.z * 13.17)) * keep;
      float ang = aOff.z * 81.3;
      float ca = cos(ang), sa = sin(ang);
      vec3 p = position;
      p.xz = vec2(ca * p.x - sa * p.z, sa * p.x + ca * p.z);
      p *= sc;
      float h01 = clamp(position.y / 0.8, 0.0, 1.0);
      float gust = 0.5 + 0.5 * sin(uTime * 0.7 + wxz.x * 0.05 + wxz.y * 0.03);
      vec2 wind = vec2(sin(uTime * 1.9 + wxz.x * 0.21 + wxz.y * 0.09), cos(uTime * 1.5 + wxz.y * 0.17 + wxz.x * 0.05)) * (0.35 + 0.65 * gust);
      p.xz += (wind * 0.22 + vec2(0.12, 0.05) * gust) * h01 * h01 * sc;
      p.y -= h01 * h01 * 0.08 * gust * sc;
      vec3 transformed = vec3(wxz.x, hs.r - 0.06, wxz.y) + p;
      #if defined( USE_COLOR )
        float dryF = clamp(hs.b + (texture2D(tNoise, wxz * 0.031).r - 0.5) * 0.8 + (texture2D(tNoise, wxz * 0.0037).a - 0.5) * 0.9, 0.0, 1.0);
        vec3 tint = mix(vec3(1.0), uDryC * 2.0, smoothstep(0.38, 0.82, dryF) * 0.7);
        vColor.rgb *= tint * (0.85 + 0.3 * fract(aOff.z * 7.31));
      #endif
    `,
  });
  const grassMesh = new THREE.Mesh(grass, grassMat);
  grassMesh.frustumCulled = false; grassMesh.receiveShadow = true; grassMesh.name = 'grass';
  grassMesh.visible = Q.grass > 0;
  root.add(grassMesh);

  // ======================= TERRAIN DE JEU : structures statiques ============
  const woodA = C(0x7a5636), woodB = C(0x8f6a43), woodC = C(0x5c4029), roofC = C(0x6b3426);
  const sParts = [];
  const wood = () => [woodA, woodB, woodC][Math.floor(rnd() * 3)].clone().multiplyScalar(0.9 + rnd() * 0.2);
  const box = (w, h, d, x, y, z, rx = 0, ry = 0, rz = 0, c) => { sParts.push(prep(place(new THREE.BoxGeometry(w, h, d), x, y, z, rx, ry, rz), c || wood())); };
  const cyl = (r0, r1, h, x, y, z, rx = 0, ry = 0, rz = 0, c, seg = 8) => { sParts.push(prep(place(new THREE.CylinderGeometry(r0, r1, h, seg), x, y, z, rx, ry, rz), c || wood())); };
  const gy = playground.y;
  const structCol = (hx, hy, hz, x, y, z, rot) => {
    const d = RAPIER.ColliderDesc.cuboid(hx, hy, hz).setTranslation(x, y, z).setFriction(0.7);
    if (rot) d.setRotation(rot);
    addStatic(d, 'structure', 0.6);
  };
  // Tour de guet (~12 m)
  const TW = { x: PG.x - 12, z: PG.z - 10 };
  {
    const dh = 9, leg = 1.9;
    for (const sx of [-1, 1]) for (const sz of [-1, 1]) {
      cyl(0.17, 0.22, 12.6, TW.x + sx * (leg - 0.15), gy + 6.3, TW.z + sz * (leg - 0.15), sz * 0.025, 0, -sx * 0.025, woodC, 7);
      structCol(0.2, 6.3, 0.2, TW.x + sx * (leg - 0.15), gy + 6.3, TW.z + sz * (leg - 0.15));
    }
    // croisillons
    for (const lvl of [2.2, 5.6]) for (let s = 0; s < 4; s++) {
      const a = s * Math.PI / 2, nx = Math.round(Math.cos(a)), nz = Math.round(Math.sin(a));
      const cx = TW.x + nx * leg, cz = TW.z + nz * leg;
      const len = Math.hypot(leg * 2, 3.4);
      box(0.12, len, 0.12, cx, gy + lvl + 1.7, cz, (s % 2 ? 0 : 1) * Math.atan2(leg * 2, 3.4) * (s === 0 ? 1 : -1), 0, (s % 2 ? 1 : 0) * Math.atan2(leg * 2, 3.4) * (s === 1 ? 1 : -1));
      box(nz !== 0 ? 4.0 : 0.14, 0.14, nx !== 0 ? 4.0 : 0.14, cx, gy + lvl, cz);
    }
    // plancher en planches
    for (let p = 0; p < 9; p++) box(4.6, 0.14, 0.49, TW.x, gy + dh, TW.z - 2.1 + p * 0.525, 0, 0, (rnd() - 0.5) * 0.01);
    box(4.4, 0.25, 0.25, TW.x, gy + dh - 0.2, TW.z - 2.1, 0, 0, 0, woodC); box(4.4, 0.25, 0.25, TW.x, gy + dh - 0.2, TW.z + 2.1, 0, 0, 0, woodC);
    structCol(2.35, 0.2, 2.35, TW.x, gy + dh, TW.z);
    // garde-corps
    for (const sx of [-1, 1]) for (const sz of [-1, 1]) cyl(0.1, 0.1, 3.4, TW.x + sx * 2.2, gy + dh + 1.7, TW.z + sz * 2.2, 0, 0, 0, woodC, 6);
    for (const hgt of [0.55, 1.1]) {
      box(4.5, 0.12, 0.12, TW.x, gy + dh + hgt, TW.z - 2.2); box(4.5, 0.12, 0.12, TW.x, gy + dh + hgt, TW.z + 2.2);
      box(0.12, 0.12, 4.5, TW.x - 2.2, gy + dh + hgt, TW.z);
      if (hgt > 1) box(0.12, 0.12, 2.6, TW.x + 2.2, gy + dh + hgt, TW.z - 0.95);
    }
    for (let p = 0; p < 7; p++) box(0.6, 0.6, 0.04, TW.x - 1.8 + p * 0.6, gy + dh + 0.45, TW.z + 2.24, 0, 0, 0, shadeColor(woodB, 0.9 + rnd() * 0.2));
    structCol(2.3, 0.6, 0.08, TW.x, gy + dh + 0.65, TW.z - 2.2); structCol(2.3, 0.6, 0.08, TW.x, gy + dh + 0.65, TW.z + 2.2);
    structCol(0.08, 0.6, 2.3, TW.x - 2.2, gy + dh + 0.65, TW.z);
    // toit
    sParts.push(prep(place(new THREE.ConeGeometry(3.7, 2.2, 4, 1), TW.x, gy + dh + 4.5, TW.z, 0, Math.PI / 4, 0), roofC));
    box(4.9, 0.18, 4.9, TW.x, gy + dh + 3.42, TW.z, 0, 0, 0, woodC);
    structCol(2.5, 1.1, 2.5, TW.x, gy + dh + 4.3, TW.z);
    // échelle (côté +x)
    const lx = TW.x + 2.35, la = 0.2;
    for (const off of [-0.35, 0.35]) box(0.1, dh + 1.2, 0.12, lx + 0.9, gy + (dh + 1.2) / 2, TW.z + 0.95 + off, 0, 0, la);
    for (let r = 0; r < 14; r++) { const y = 0.4 + r * 0.68; box(0.08, 0.08, 0.8, lx + 0.9 + Math.sin(la) * (dh / 2 - y) * 1.0, gy + y, TW.z + 0.95); }
  }
  // Deux rampes en bois
  function ramp(cx, cz, yaw, len, wid, rise) {
    const ang = Math.atan2(rise, len), hyp = Math.hypot(len, rise);
    const fx = Math.cos(yaw), fz = -Math.sin(yaw);
    const nPl = Math.floor(hyp / 0.42);
    for (let p = 0; p < nPl; p++) {
      const t = (p + 0.5) / nPl;
      box(0.4, 0.1, wid, cx + fx * (t - 0.5) * len, gy + t * rise + 0.12, cz + fz * (t - 0.5) * len, 0, yaw, ang, null);
    }
    for (const side of [-1, 1]) {
      const ox = -fz * side * (wid / 2 - 0.2), oz = fx * side * (wid / 2 - 0.2);
      box(hyp, 0.25, 0.2, cx + ox, gy + rise / 2, cz + oz, 0, yaw, ang, woodC);
      for (let k = 1; k <= 3; k++) { const t = k / 3, h = t * rise; box(0.22, h, 0.22, cx + ox + fx * (t - 0.5) * len * 0.96, gy + h / 2, cz + oz + fz * (t - 0.5) * len * 0.96, 0, 0, 0, woodC); }
    }
    _q.setFromEuler(_e.set(0, yaw, ang));
    structCol(hyp / 2, 0.15, wid / 2, cx, gy + rise / 2 + 0.05, cz, { x: _q.x, y: _q.y, z: _q.z, w: _q.w });
  }
  ramp(PG.x + 13, PG.z - 9, 0, 10, 3.6, 3.2);
  ramp(PG.x - 15, PG.z + 12, Math.PI / 2, 9, 3.2, 2.6);
  const structGeo = mergeGeometries(sParts);
  const structMat = new THREE.MeshStandardMaterial({ vertexColors: true, roughness: 0.85, metalness: 0 });
  const structMesh = staticMesh(new THREE.Mesh(structGeo, structMat));
  structMesh.castShadow = true; structMesh.receiveShadow = true; structMesh.name = 'structures';

  // ======================= OBJETS DYNAMIQUES =================================
  const propMat = new THREE.MeshStandardMaterial({ vertexColors: true, roughness: 0.78, metalness: 0 });
  const PG_DEF = {};
  // caisse
  {
    const parts = [], core = C(0xb48a52), frame = C(0x7d5631), diag = C(0x9a7140);
    parts.push(prep(new THREE.BoxGeometry(0.94, 0.94, 0.94), core));
    const e = 0.5 - 0.06;
    for (const a of [-1, 1]) for (const b of [-1, 1]) {
      parts.push(prep(place(new THREE.BoxGeometry(1.0, 0.12, 0.12), 0, a * e, b * e), frame));
      parts.push(prep(place(new THREE.BoxGeometry(0.12, 1.0, 0.12), a * e, 0, b * e), frame));
      parts.push(prep(place(new THREE.BoxGeometry(0.12, 0.12, 1.0), a * e, b * e, 0), frame));
    }
    for (const s of [-1, 1]) {
      parts.push(prep(place(new THREE.BoxGeometry(1.1, 0.1, 0.04), 0, 0, s * 0.485, 0, 0, s * Math.PI / 4), diag));
      parts.push(prep(place(new THREE.BoxGeometry(0.04, 0.1, 1.1), s * 0.485, 0, 0, s * Math.PI / 4, 0, 0), diag));
    }
    PG_DEF.crate = mergeGeometries(parts);
  }
  // tonneaux
  function barrelGeo(body, band, hoop) {
    const prof = [[0, -0.55], [0.33, -0.55], [0.35, -0.52], [0.37, -0.4], [0.395, -0.15], [0.4, 0], [0.395, 0.15], [0.37, 0.4], [0.35, 0.52], [0.33, 0.55], [0, 0.55]];
    const g = new THREE.LatheGeometry(prof.map(([r, y]) => new THREE.Vector2(r, y)), 16);
    const ng = g.toNonIndexed();
    const p = ng.attributes.position, col = new Float32Array(p.count * 3), tmp = new THREE.Color();
    for (let i = 0; i < p.count; i += 3) {
      const y = (p.getY(i) + p.getY(i + 1) + p.getY(i + 2)) / 3, x = (p.getX(i) + p.getX(i + 1) + p.getX(i + 2)) / 3, z = (p.getZ(i) + p.getZ(i + 1) + p.getZ(i + 2)) / 3;
      const a = Math.atan2(z, x), stave = Math.floor((a + Math.PI) / (Math.PI * 2) * 16);
      tmp.copy(body).multiplyScalar(stave % 2 ? 1 : 0.9);
      const ay = Math.abs(y);
      if ((ay > 0.36 && ay < 0.44) || ay > 0.5) tmp.copy(hoop);
      if (band && ay < 0.1) tmp.copy(band);
      if (Math.hypot(x, z) < 0.3 && ay > 0.53) tmp.copy(body).multiplyScalar(0.75);
      for (let k = 0; k < 3; k++) col.set([tmp.r, tmp.g, tmp.b], (i + k) * 3);
    }
    ng.setAttribute('color', new THREE.BufferAttribute(col, 3)); ng.deleteAttribute('uv');
    return ng;
  }
  PG_DEF.barrel = barrelGeo(C(0x8a5f36), null, C(0x3a3a3c));
  PG_DEF.explosive = barrelGeo(C(0xb3221b), C(0xf2c230), C(0x2a2a2c));
  // rondin
  {
    let g = new THREE.CylinderGeometry(0.3, 0.3, 4, 12, 4);
    let p = g.attributes.position;
    for (let i = 0; i < p.count; i++) {
      const x = p.getX(i), y = p.getY(i), z = p.getZ(i), r = Math.hypot(x, z);
      if (r > 0.29 && Math.abs(y) < 1.99) { const k = 1 + 0.06 * nA(y * 1.7, Math.atan2(z, x) * 2); p.setXYZ(i, x * k, y, z * k); }
    }
    g.computeVertexNormals(); g = g.toNonIndexed(); p = g.attributes.position;
    const col = new Float32Array(p.count * 3), bark = C(0x4a3526), cut = C(0xc79a62), tmp = new THREE.Color();
    for (let i = 0; i < p.count; i++) {
      const y = p.getY(i), r = Math.hypot(p.getX(i), p.getZ(i));
      if (Math.abs(y) > 1.99) tmp.copy(cut).multiplyScalar(r < 0.05 ? 0.75 : r > 0.25 ? 0.7 : 1);
      else tmp.copy(bark).multiplyScalar(0.8 + 0.4 * (nB(y * 3, i * 0.01) * 0.5 + 0.5));
      col.set([tmp.r, tmp.g, tmp.b], i * 3);
    }
    g.setAttribute('color', new THREE.BufferAttribute(col, 3)); g.deleteAttribute('uv');
    g.rotateZ(Math.PI / 2);
    PG_DEF.log = g;
  }
  // quille géante (2,2 m)
  const PIN_PROF = [[0, 0], [0.2, 0], [0.25, 0.06], [0.31, 0.22], [0.35, 0.45], [0.36, 0.62], [0.34, 0.85], [0.28, 1.06], [0.2, 1.25], [0.155, 1.4], [0.155, 1.5], [0.175, 1.65], [0.2, 1.8], [0.2, 1.92], [0.17, 2.05], [0.11, 2.15], [0.05, 2.195], [0, 2.2]];
  {
    const g = new THREE.LatheGeometry(PIN_PROF.map(([r, y]) => new THREE.Vector2(r, y)), 18).toNonIndexed();
    const p = g.attributes.position, col = new Float32Array(p.count * 3), white = C(0xf4f0e8), red = C(0xc8191f), tmp = new THREE.Color();
    for (let i = 0; i < p.count; i += 3) {
      const y = (p.getY(i) + p.getY(i + 1) + p.getY(i + 2)) / 3;
      tmp.copy((y > 1.3 && y < 1.37) || (y > 1.45 && y < 1.52) ? red : white);
      for (let k = 0; k < 3; k++) col.set([tmp.r, tmp.g, tmp.b], (i + k) * 3);
    }
    g.setAttribute('color', new THREE.BufferAttribute(col, 3)); g.deleteAttribute('uv');
    PG_DEF.pin = g;
  }
  PG_DEF.boulder = makeRockGeometry(91, 0.45);
  const pinHull = new Float32Array(PIN_PROF.length * 10 * 3);
  PIN_PROF.forEach(([r, y], i) => { for (let a = 0; a < 10; a++) { const an = a / 10 * Math.PI * 2; pinHull.set([Math.cos(an) * r, y, Math.sin(an) * r], (i * 10 + a) * 3); } });

  const PROP_SPEC = {
    crate:     { mass: 30,  radius: 0.87, hard: 0.5,  fric: 0.7, rest: 0.15, ccd: true },
    barrel:    { mass: 45,  radius: 0.68, hard: 0.6,  fric: 0.6, rest: 0.2,  ccd: true },
    explosive: { mass: 35,  radius: 0.68, hard: 0.6,  fric: 0.6, rest: 0.2,  ccd: true },
    log:       { mass: 110, radius: 2.05, hard: 0.6,  fric: 0.8, rest: 0.1,  ccd: false },
    pin:       { mass: 18,  radius: 1.15, hard: 0.45, fric: 0.8, rest: 0.2,  ccd: true },
    boulder:   { mass: 900, radius: 1.6,  hard: 1.0,  fric: 0.9, rest: 0.1,  ccd: false },
  };
  const propPlan = []; // { kind, x, y, z, rx, ry, rz, scale }
  const lowP = Q.props === 'low';
  const pyramid = (cx, cz, yaw) => {
    const fx = Math.cos(yaw), fz = -Math.sin(yaw);
    for (let row = 0; row < 4; row++) for (let c = 0; c < 4 - row; c++) {
      const o = (c - (3 - row) / 2) * 1.03;
      propPlan.push({ kind: 'crate', x: cx + fx * o, y: gy + 0.5 + row * 1.0 + 0.005, z: cz + fz * o, ry: yaw });
    }
  };
  pyramid(PG.x + 1, PG.z - 2, 0.3);
  if (!lowP) pyramid(PG.x - 7, PG.z + 6, -0.5);
  if (!lowP) for (const [dx, dz, ry] of [[4, 9, 0.2], [5.2, 9.4, 0.9], [4.6, 9.2, 0.5, 1], [-3, -12, 0.4]]) propPlan.push({ kind: 'crate', x: PG.x + dx, y: gy + 0.5, z: PG.z + dz, ry });
  if (!lowP) propPlan[propPlan.length - 2].y += 1.0;
  // tonneaux
  const barrels = lowP ? [[5, -8], [5.85, -8.3], [5.4, -7.4], [4.4, -7.1]] : [[5, -8], [5.85, -8.3], [5.4, -7.4], [4.4, -7.1], [6.3, -7.3], [-9, -4], [-9.8, -3.6]];
  for (const [dx, dz] of barrels) propPlan.push({ kind: 'barrel', x: PG.x + dx, y: gy + 0.55, z: PG.z + dz, ry: rnd() * 6 });
  if (!lowP) propPlan.push({ kind: 'barrel', x: PG.x + 7.6, y: gy + 0.4, z: PG.z - 6, rx: Math.PI / 2, ry: 0.4 });
  const exps = lowP ? [[-2, 3], [-6, -7], [8, 2]] : [[-2, 3], [-1.2, 3.6], [-6, -7], [8, 2], [-14, -5], [3, -14]];
  for (const [dx, dz] of exps) propPlan.push({ kind: 'explosive', x: PG.x + dx, y: gy + 0.55, z: PG.z + dz, ry: rnd() * 6 });
  // rondins en pile
  const logs = lowP ? [[0, 0], [0.62, 0], [0.31, 0.54]] : [[0, 0], [0.62, 0], [1.24, 0], [0.31, 0.54], [0.93, 0.54]];
  for (const [o, h] of logs) propPlan.push({ kind: 'log', x: PG.x - 18 + o, y: gy + 0.31 + h, z: PG.z + 1, ry: Math.PI / 2 });
  // 10 quilles en triangle (pointe vers la colline de départ)
  {
    const dx = HILL.x - (PG.x + 10), dz = HILL.z - (PG.z + 8), l = Math.hypot(dx, dz), ux = dx / l, uz = dz / l, vx = -uz, vz = ux;
    const sp = 1.55;
    for (let row = 0; row < 4; row++) for (let c = 0; c <= row; c++) {
      const back = row * sp * 0.866, side = (c - row / 2) * sp;
      const px = PG.x + 10 - ux * back + vx * side, pz = PG.z + 8 - uz * back + vz * side;
      // chaque quille posée sur le sol réel (la base est étroite : un décalage de hauteur la fait basculer)
      propPlan.push({ kind: 'pin', x: px, y: heightAt(px, pz) + 0.004, z: pz, ry: rnd() * 6 });
    }
  }
  // rochers sur la butte
  {
    const dx = PG.x - KNOLL.x, dz = PG.z - KNOLL.z, l = Math.hypot(dx, dz), ux = dx / l, uz = dz / l;
    const bl = lowP ? [[5, -3], [6, 3], [8.5, 0]] : [[5, -3], [6, 3], [8.5, 0], [4.5, 6.5]];
    for (const [d, s] of bl) {
      const x = KNOLL.x + ux * d - uz * s, z = KNOLL.z + uz * d + ux * s, sc = 1.25 + rnd() * 0.5;
      const ny = normalAt(x, z, _n).y;
      propPlan.push({ kind: 'boulder', x, y: heightAt(x, z) + (sc * 0.95) / ny + 0.03, z, ry: rnd() * 6, scale: sc });
    }
  }

  const props = [];
  const propMeshes = {};
  const kinds = ['crate', 'barrel', 'explosive', 'log', 'pin', 'boulder'];
  for (const kind of kinds) {
    const n = propPlan.filter((p) => p.kind === kind).length;
    const im = new THREE.InstancedMesh(PG_DEF[kind], kind === 'boulder' ? rockMat : propMat, Math.max(n, 1));
    im.count = n; im.castShadow = true; im.receiveShadow = true; im.name = 'props-' + kind;
    im.frustumCulled = false; im.instanceMatrix.setUsage(THREE.DynamicDrawUsage);
    im._n = 0; propMeshes[kind] = im; root.add(im);
  }
  for (const pl of propPlan) {
    const spec = PROP_SPEC[pl.kind], im = propMeshes[pl.kind], index = im._n++;
    const sc = pl.scale || 1;
    _q.setFromEuler(_e.set(pl.rx || 0, pl.ry || 0, pl.rz || 0));
    const bd = RAPIER.RigidBodyDesc.dynamic().setTranslation(pl.x, pl.y, pl.z).setRotation({ x: _q.x, y: _q.y, z: _q.z, w: _q.w })
      .setLinearDamping(0.05).setAngularDamping(pl.kind === 'boulder' ? 0.25 : pl.kind === 'pin' ? 0.5 : 0.12).setCanSleep(true).setCcdEnabled(spec.ccd).setSleeping(true);
    const body = physics.createRigidBody(bd);
    let cd;
    switch (pl.kind) {
      case 'crate': cd = RAPIER.ColliderDesc.cuboid(0.5, 0.5, 0.5); break;
      case 'barrel': case 'explosive': cd = RAPIER.ColliderDesc.cylinder(0.55, 0.39); break;
      case 'log': cd = RAPIER.ColliderDesc.cylinder(2.0, 0.3).setRotation({ x: 0, y: 0, z: Math.SQRT1_2, w: Math.SQRT1_2 }); break;
      case 'pin': cd = RAPIER.ColliderDesc.convexHull(pinHull) || RAPIER.ColliderDesc.capsule(0.8, 0.3).setTranslation(0, 1.1, 0); break;
      case 'boulder': cd = RAPIER.ColliderDesc.ball(sc * 0.95); break;
    }
    const mass = pl.kind === 'boulder' ? Math.round(spec.mass * sc * sc * sc / 2) : spec.mass;
    cd.setMass(mass).setFriction(spec.fric).setRestitution(spec.rest).setCollisionGroups(GR_PROP);
    const col = physics.createCollider(cd, body);
    body.sleep(); // createCollider réveille le corps : les objets attendent d'être touchés
    const mesh = new THREE.Object3D(); // proxy : sa transformation pilote l'instance
    mesh.name = 'prop-' + pl.kind; mesh.matrixAutoUpdate = false;
    mesh.position.set(pl.x, pl.y, pl.z); mesh.quaternion.copy(_q); mesh.scale.setScalar(sc); mesh.updateMatrix();
    im.setMatrixAt(index, mesh.matrix);
    const k = 0.88 + rnd() * 0.24; tmpCol.setRGB(k, k, k); im.setColorAt(index, tmpCol);
    const prop = { body, mesh, kind: pl.kind, mass, radius: spec.radius * sc, alive: true, collider: col,
      instanced: im, index, home: { x: pl.x, y: pl.y, z: pl.z, q: { x: _q.x, y: _q.y, z: _q.z, w: _q.w } }, _hidden: false };
    colliderInfo.set(col.handle, { kind: 'prop', hardness: spec.hard, prop });
    props.push(prop);
  }
  for (const kind of kinds) { const im = propMeshes[kind]; im.instanceMatrix.needsUpdate = true; if (im.instanceColor) im.instanceColor.needsUpdate = true; }

  // ======================= NUAGES ===========================================
  const cloudGeo = (() => {
    const r2 = mulberry32(5), parts = [];
    const blobs = [[0, 0, 0, 1], [0.9, -0.1, 0.2, 0.75], [-0.95, -0.15, -0.1, 0.7], [0.4, 0.45, -0.2, 0.7], [-0.4, 0.35, 0.3, 0.65], [1.6, -0.3, -0.2, 0.5], [-1.6, -0.3, 0.1, 0.5], [0.1, -0.2, 0.8, 0.6], [0.2, -0.25, -0.8, 0.6]];
    for (const [x, y, z, r] of blobs) {
      const s = new THREE.IcosahedronGeometry(r, 1);
      const p = s.attributes.position;
      for (let i = 0; i < p.count; i++) {
        _v.fromBufferAttribute(p, i); const k = 1 + 0.12 * noise3(_v.x * 2 + x * 3, _v.y * 2, _v.z * 2 + z * 3);
        _v.multiplyScalar(k); if (_v.y < -r * 0.3) _v.y = -r * 0.3 + (_v.y + r * 0.3) * 0.5;
        p.setXYZ(i, _v.x + x, _v.y + y, _v.z + z);
      }
      s.computeVertexNormals(); s.deleteAttribute('uv'); parts.push(s);
    }
    void r2;
    return mergeGeometries(parts);
  })();
  const cloudMat = new THREE.ShaderMaterial({
    uniforms: { uTime: U.uTime, uSunDir: U.uSunDir, uSunGlow: U.uSunGlow, uFogC: { value: PAL.fog }, uShade: { value: C(0xb4b0c0) }, uLit: { value: C(0xfff1e0) } },
    vertexShader: /* glsl */`uniform float uTime; varying vec3 vN; varying vec3 vW; varying float vY;
      void main(){
        mat4 im = mat4(1.0);
        #ifdef USE_INSTANCING
          im = instanceMatrix;
        #endif
        vec4 w = modelMatrix * im * vec4(position, 1.0);
        float a = uTime * 0.0035; float ca = cos(a), sa = sin(a);
        w.xz = vec2(ca * w.x - sa * w.z, sa * w.x + ca * w.z);
        vec3 n = normalize(mat3(modelMatrix * im) * normal);
        n.xz = vec2(ca * n.x - sa * n.z, sa * n.x + ca * n.z);
        vN = n; vW = w.xyz; vY = position.y;
        gl_Position = projectionMatrix * viewMatrix * w;
      }`,
    fragmentShader: /* glsl */`uniform vec3 uSunDir, uSunGlow, uFogC, uShade, uLit; varying vec3 vN; varying vec3 vW; varying float vY;
      void main(){
        vec3 N = normalize(vN); vec3 V = normalize(cameraPosition - vW);
        float l = dot(N, uSunDir) * 0.5 + 0.5;
        vec3 col = mix(uShade, uLit, smoothstep(0.15, 0.9, l));
        col *= 0.8 + 0.25 * smoothstep(-0.3, 0.6, vY);
        float rim = pow(1.0 - max(dot(N, V), 0.0), 2.0);
        float back = pow(max(dot(-V, uSunDir), 0.0), 6.0);
        col += uSunGlow * rim * (0.35 + back * 1.5);
        float d = length(vW - cameraPosition);
        col = mix(col, uFogC, clamp(d / 2600.0, 0.0, 0.6));
        float alpha = smoothstep(0.05, 0.75, max(dot(N, V), 0.0)) * 0.85;
        gl_FragColor = vec4(col, alpha);
        #include <tonemapping_fragment>
        #include <colorspace_fragment>
      }`,
    transparent: true, depthWrite: false, fog: false,
  });
  const NCLOUD = 14;
  const clouds = new THREE.InstancedMesh(cloudGeo, cloudMat, NCLOUD);
  {
    const r2 = mulberry32(99);
    for (let i = 0; i < NCLOUD; i++) {
      const a = i / NCLOUD * Math.PI * 2 + r2() * 0.3, d = 700 + r2() * 900, s = 45 + r2() * 60;
      _m4.compose(_v.set(Math.cos(a) * d, 260 + r2() * 220, Math.sin(a) * d), _q.setFromEuler(_e.set(0, r2() * 6, 0)), _s.set(s * (1.2 + r2() * 0.6), s * (0.45 + r2() * 0.25), s));
      clouds.setMatrixAt(i, _m4);
    }
  }
  clouds.frustumCulled = false; clouds.renderOrder = 1; clouds.name = 'clouds';
  staticMesh(clouds);

  // ======================= OISEAUX ==========================================
  const NB = 22;
  const birdGeo = new THREE.BufferGeometry();
  {
    const p = [0, 0, 0.35, 0, 0.02, -0.25, 1.0, 0.05, -0.15, 0, 0, 0.35, -1.0, 0.05, -0.15, 0, 0.02, -0.25,
      0, 0, 0.35, 0, -0.05, -0.1, 0, 0.02, -0.25];
    birdGeo.setAttribute('position', new THREE.Float32BufferAttribute(p, 3));
    birdGeo.setAttribute('normal', new THREE.Float32BufferAttribute(new Array(27).fill(0).map((_, i) => (i % 3 === 1 ? 1 : 0)), 3));
  }
  const birdMat = new THREE.MeshBasicMaterial({ color: 0x1d1a1a, side: THREE.DoubleSide });
  const birds = new THREE.InstancedMesh(birdGeo, birdMat, NB);
  {
    const r2 = mulberry32(31);
    const data = new Float32Array(NB * 4);
    for (let i = 0; i < NB; i++) {
      const grp = i < 14 ? 0 : 1;
      data.set([grp ? 55 + r2() * 20 : 90 + r2() * 30, (grp ? 3 : 0) + r2() * 0.9, grp ? 135 + r2() * 12 : 150 + r2() * 30, (grp ? -0.12 : 0.09) * (0.9 + r2() * 0.2)], i * 4);
      birds.setMatrixAt(i, _m4.identity());
    }
    birdGeo.setAttribute('aBird', new THREE.InstancedBufferAttribute(data, 4));
  }
  patchMaterial(birdMat, 'cc-birds', {
    uniforms: { uTime: U.uTime },
    vDecl: 'attribute vec4 aBird; uniform float uTime;',
    vBegin: /* glsl */`
      float ang = uTime * aBird.w + aBird.y;
      vec3 c = vec3(40.0 + sin(aBird.y * 3.0) * 25.0, aBird.z + sin(uTime * 0.25 + aBird.y * 2.0) * 6.0, -40.0 + cos(aBird.y * 2.0) * 25.0);
      vec3 pos = c + vec3(cos(ang) * aBird.x, 0.0, sin(ang) * aBird.x);
      vec3 fwd = normalize(vec3(-sin(ang), 0.0, cos(ang)) * sign(aBird.w));
      vec3 rgt = normalize(cross(vec3(0.0, 1.0, 0.0), fwd));
      float flap = sin(uTime * 7.0 + aBird.y * 17.0);
      flap = flap * step(0.0, sin(uTime * 0.6 + aBird.y * 5.0)) ;
      vec3 lp = position * 1.6;
      lp.y += abs(position.x) * flap * 0.9 * 1.6;
      float bank = 0.35 * sign(aBird.w);
      vec3 up = normalize(vec3(0.0, 1.0, 0.0) + rgt * bank);
      vec3 transformed = pos + rgt * lp.x + up * lp.y + fwd * lp.z;
    `,
  });
  birds.frustumCulled = false; birds.name = 'birds';
  staticMesh(birds);

  // ======================= POUSSIÈRE DANS LA LUMIÈRE =========================
  const dustGeo = new THREE.BufferGeometry();
  {
    const a = new Float32Array(DUST_MAX * 3), r2 = mulberry32(17);
    for (let i = 0; i < DUST_MAX; i++) a.set([r2(), r2(), r2()], i * 3);
    dustGeo.setAttribute('position', new THREE.BufferAttribute(a, 3));
    dustGeo.setDrawRange(0, Q.dust);
  }
  const dustMat = new THREE.ShaderMaterial({
    uniforms: { uTime: U.uTime, uFocus: U.uFocus, uSunDir: U.uSunDir, uCol: { value: C(0xffe2b0) }, uScale: { value: 1 } },
    vertexShader: /* glsl */`uniform float uTime; uniform vec3 uFocus; uniform float uScale; varying float vA;
      void main(){
        vec3 T = vec3(36.0, 14.0, 36.0);
        vec3 p = position * T + vec3(uTime * 0.35, sin(uTime * 0.2 + position.x * 20.0) * 0.6, uTime * 0.15);
        p = uFocus + mod(p - uFocus + 0.5 * T, T) - 0.5 * T + vec3(0.0, 3.0, 0.0);
        vec4 mv = viewMatrix * vec4(p, 1.0);
        gl_Position = projectionMatrix * mv;
        float d = length(p - uFocus);
        vA = smoothstep(18.0, 8.0, d) * (0.5 + 0.5 * sin(uTime * 1.3 + position.y * 40.0));
        gl_PointSize = uScale * 70.0 / max(-mv.z, 1.0);
      }`,
    fragmentShader: /* glsl */`uniform vec3 uCol; varying float vA;
      void main(){ vec2 c = gl_PointCoord - 0.5; float a = smoothstep(0.5, 0.0, length(c)) * vA * 0.55; gl_FragColor = vec4(uCol * 1.6, a);
        #include <tonemapping_fragment>
        #include <colorspace_fragment>
      }`,
    transparent: true, depthWrite: false, blending: THREE.AdditiveBlending, fog: false,
  });
  const dust = new THREE.Points(dustGeo, dustMat);
  dust.frustumCulled = false; dust.renderOrder = 3; dust.name = 'dust'; dust.visible = Q.dust > 0;
  root.add(dust);

  // ======================= POINTS D'APPARITION PNJ ===========================
  const npcSpawns = [];
  {
    const r2 = mulberry32(4242);
    for (let i = 0, tries = 0; npcSpawns.length < 10 && tries < 2000; tries++) {
      const a = (i / 10) * Math.PI * 2 + (r2() - 0.5) * 0.4, d = 22 + r2() * 12 + Math.floor(tries / 50) * 2;
      const x = PG.x + Math.cos(a) * d, z = PG.z + Math.sin(a) * d;
      if (waterAt(x, z)) continue;
      if (normalAt(x, z, _n).y < Math.cos(30 * Math.PI / 180)) continue;
      if (Math.hypot(x - TW.x, z - TW.z) < 5) continue;
      if (propPlan.some((p) => Math.hypot(p.x - x, p.z - z) < 3)) continue;
      npcSpawns.push(new THREE.Vector3(x, heightAt(x, z), z)); i++;
    }
  }

  // ======================= QUALITÉ ==========================================
  let curQ = qName;
  function setQuality(q) {
    if (!QUALITY[q]) return;
    curQ = q; const P = QUALITY[q];
    const shadows = P.shadow > 0;
    renderer.shadowMap.enabled = shadows;
    renderer.shadowMap.type = THREE.PCFShadowMap;
    sun.castShadow = shadows;
    if (shadows && sun.shadow.mapSize.x !== P.shadow) {
      sun.shadow.mapSize.set(P.shadow, P.shadow);
      if (sun.shadow.map) { sun.shadow.map.dispose(); sun.shadow.map = null; }
    }
    grass.instanceCount = P.grass; uGrassTile.value = P.grassTile; grassMesh.visible = P.grass > 0;
    dustGeo.setDrawRange(0, P.dust); dust.visible = P.dust > 0;
    dustMat.uniforms.uScale.value = renderer.getPixelRatio();
  }
  setQuality(qName);

  // ======================= MISE À JOUR ======================================
  const shRight = new THREE.Vector3().crossVectors(new THREE.Vector3(0, 1, 0), SUN_DIR).normalize();
  const shUp = new THREE.Vector3().crossVectors(SUN_DIR, shRight).normalize();
  const _c = new THREE.Vector3();
  const dirty = {};
  function update(dt, t, focus) {
    U.uTime.value = t;
    if (focus) U.uFocus.value.copy(focus);
    const f = U.uFocus.value;
    // ombre qui suit le point focal, alignée sur les texels (pas de scintillement)
    if (sun.castShadow) {
      const texel = (2 * SH) / sun.shadow.mapSize.x;
      const a = Math.round(f.dot(shRight) / texel) * texel, b = Math.round(f.dot(shUp) / texel) * texel, c = f.dot(SUN_DIR);
      _c.copy(shRight).multiplyScalar(a).addScaledVector(shUp, b).addScaledVector(SUN_DIR, c);
      sun.target.position.copy(_c);
      sun.position.copy(_c).addScaledVector(SUN_DIR, 250);
      sun.target.updateMatrixWorld();
    }
    // synchro des objets physiques → instances
    for (let k = 0; k < kinds.length; k++) dirty[kinds[k]] = false;
    for (let i = 0; i < props.length; i++) {
      const p = props[i], m = p.mesh;
      if (!p.alive || !m.visible) {
        if (!p._hidden) { _m4.makeScale(0, 0, 0); p.instanced.setMatrixAt(p.index, _m4); p._hidden = true; dirty[p.kind] = true; }
        continue;
      }
      let force = false;
      if (p._hidden) { p._hidden = false; force = true; }
      if (!force && p.body.isSleeping()) continue;
      const tr = p.body.translation(), ro = p.body.rotation();
      m.position.set(tr.x, tr.y, tr.z); m.quaternion.set(ro.x, ro.y, ro.z, ro.w); m.updateMatrix();
      p.instanced.setMatrixAt(p.index, m.matrix); dirty[p.kind] = true;
    }
    for (let k = 0; k < kinds.length; k++) if (dirty[kinds[k]]) propMeshes[kinds[k]].instanceMatrix.needsUpdate = true;
  }

  function resetProps() {
    for (const p of props) {
      if (!p.alive) continue;
      const h = p.home;
      p.body.setTranslation(h, false); p.body.setRotation(h.q, false);
      p.body.setLinvel({ x: 0, y: 0, z: 0 }, false); p.body.setAngvel({ x: 0, y: 0, z: 0 }, false);
      p.body.sleep(); p._hidden = true; p.live = false; p.down = false; // forcera la resynchro
    }
  }

  update(0, 0, playground);

  return {
    heightAt, normalAt,
    waterLevel: WATER, waterAt,
    spawn, playground, cliffTop,
    npcSpawns,
    bounds: BOUNDS,
    sun,
    props,
    colliderInfo,
    update,
    setQuality,
    // extras (hors contrat, facultatifs)
    spawnLook: cliffTop.clone(),
    resetProps,
    get quality() { return curQ; },
    root,
  };
}
