// CASSE-COU — personnage : squelette 11 segments, animation procédurale,
// ragdoll actif (Rapier) avec muscles PD, relevé animé depuis la pose au sol, cape en tissu verlet.
import * as THREE from 'three';
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js';
import { G_WORLD, G_PROP, G_RAGDOLL, GR_CHAR } from './groups.js';
import { clamp, lerp, smooth, smoothstep } from './util.js';

export const GRAVITY = 9.81 * 1.6;

// ---------------------------------------------------------------------------
// Définition des segments (pose de repos : personnage face à +Z, gauche = +X)
// piv : pivot (articulation) en espace modèle, pieds à y=0
// c   : centre du corps physique par rapport au pivot (repère du segment)
// ---------------------------------------------------------------------------
export const PELVIS = 0, CHEST = 1, HEAD = 2, UAL = 3, LAL = 4, UAR = 5, LAR = 6, THL = 7, SHL = 8, THR = 9, SHR = 10;
export const SEG = [
  { n: 'pelvis', p: -1, piv: [0, 1.0, 0], c: [0, 0.03, 0], col: { t: 'capX', r: 0.12, hh: 0.07 }, m: 12, L: 0.2 },
  { n: 'chest', p: PELVIS, piv: [0, 1.1, 0], c: [0, 0.22, 0], col: { t: 'box', hx: 0.12, hy: 0.17, hz: 0.07, br: 0.05 }, m: 20, L: 0.46 },
  { n: 'head', p: CHEST, piv: [0, 1.56, 0], c: [0, 0.13, 0.01], col: { t: 'ball', r: 0.115 }, m: 5, L: 0.26 },
  { n: 'uArmL', p: CHEST, piv: [0.235, 1.47, 0], c: [0, -0.15, 0], col: { t: 'cap', r: 0.055, hh: 0.095 }, m: 2.5, L: 0.3 },
  { n: 'lArmL', p: UAL, piv: [0.235, 1.17, 0], c: [0, -0.16, 0], col: { t: 'cap', r: 0.05, hh: 0.11 }, m: 2, L: 0.32 },
  { n: 'uArmR', p: CHEST, piv: [-0.235, 1.47, 0], c: [0, -0.15, 0], col: { t: 'cap', r: 0.055, hh: 0.095 }, m: 2.5, L: 0.3 },
  { n: 'lArmR', p: UAR, piv: [-0.235, 1.17, 0], c: [0, -0.16, 0], col: { t: 'cap', r: 0.05, hh: 0.11 }, m: 2, L: 0.32 },
  { n: 'thighL', p: PELVIS, piv: [0.1, 0.96, 0], c: [0, -0.22, 0], col: { t: 'cap', r: 0.075, hh: 0.15 }, m: 9, L: 0.45 },
  { n: 'shinL', p: THL, piv: [0.1, 0.51, 0], c: [0, -0.22, 0], col: { t: 'cap', r: 0.06, hh: 0.165 }, m: 5, L: 0.46, foot: true },
  { n: 'thighR', p: PELVIS, piv: [-0.1, 0.96, 0], c: [0, -0.22, 0], col: { t: 'cap', r: 0.075, hh: 0.15 }, m: 9, L: 0.45 },
  { n: 'shinR', p: THR, piv: [-0.1, 0.51, 0], c: [0, -0.22, 0], col: { t: 'cap', r: 0.06, hh: 0.165 }, m: 5, L: 0.46, foot: true },
];
const N = SEG.length;
// Articulations : charnière (genoux, coudes) avec limites, sinon rotule avec limites douces.
// swing : angle max entre l'axe du segment et celui du parent ; twist : torsion max.
const JOINT = [
  null,
  { type: 'ball', swing: 0.7, twist: 0.6 },   // taille
  { type: 'ball', swing: 0.75, twist: 1.1 },  // cou
  { type: 'ball', swing: 2.6, twist: 1.2 },   // épaule G
  { type: 'hinge', min: -2.5, max: 0.02 },    // coude G (l'avant-bras plie vers l'avant : X négatif)
  { type: 'ball', swing: 2.6, twist: 1.2 },   // épaule D
  { type: 'hinge', min: -2.5, max: 0.02 },    // coude D
  { type: 'ball', swing: 1.9, twist: 0.6 },   // hanche G
  { type: 'hinge', min: -0.02, max: 2.6 },    // genou G (le tibia plie vers l'arrière : X positif)
  { type: 'ball', swing: 1.9, twist: 0.6 },   // hanche D
  { type: 'hinge', min: -0.02, max: 2.6 },    // genou D
];
// Axe principal de chaque segment dans son repère (pour les limites de rotule)
const AXIS_UP = new Set([CHEST, HEAD]);

// Inerties approchées pour normaliser les gains des muscles
const INERTIA = SEG.map((s) => {
  const r = s.col.r || 0.12;
  return s.m * (s.L * s.L / 12 + r * r / 4);
});

// ---------------------------------------------------------------------------
// Géométrie skinnée (une seule draw call par personnage)
// ---------------------------------------------------------------------------
let BULK = 1;
function lathe(profile, segs = 14) {
  // profile : [[rayon, y], ...] du haut (y=0) vers le bas (y négatif)
  const pts = profile.map(([r, y]) => new THREE.Vector2(Math.max(r * BULK, 0.0001), y));
  return new THREE.LatheGeometry(pts, segs);
}

function paint(geo, color, emit = 0) {
  const n = geo.attributes.position.count;
  const col = new Float32Array(n * 3), em = new Float32Array(n);
  const c = new THREE.Color(color);
  for (let i = 0; i < n; i++) { col[i * 3] = c.r; col[i * 3 + 1] = c.g; col[i * 3 + 2] = c.b; em[i] = emit; }
  geo.setAttribute('color', new THREE.BufferAttribute(col, 3));
  geo.setAttribute('aEmit', new THREE.BufferAttribute(em, 1));
  if (geo.index) geo = geo.toNonIndexed();
  geo.deleteAttribute('uv');
  return geo;
}

// Place une pièce (définie dans le repère du segment) sur un segment, avec poids de peau.
function part(geo, segIndex, { pos = [0, 0, 0], rot = [0, 0, 0], scale = [1, 1, 1], blendTop = 0, axisDown = true } = {}) {
  geo.scale(scale[0], scale[1], scale[2]);
  geo.rotateX(rot[0]); geo.rotateY(rot[1]); geo.rotateZ(rot[2]);
  geo.translate(pos[0], pos[1], pos[2]);
  const s = SEG[segIndex];
  const n = geo.attributes.position.count;
  const si = new Uint16Array(n * 4), sw = new Float32Array(n * 4);
  const p = geo.attributes.position;
  for (let i = 0; i < n; i++) {
    const y = p.getY(i);
    const t = axisDown ? -y : y; // distance le long du segment depuis le pivot
    let wParent = 0;
    if (blendTop > 0 && s.p >= 0) wParent = 0.5 * clamp(1 - t / blendTop, 0, 1);
    si[i * 4] = segIndex; sw[i * 4] = 1 - wParent;
    si[i * 4 + 1] = Math.max(s.p, 0); sw[i * 4 + 1] = wParent;
  }
  geo.translate(s.piv[0], s.piv[1], s.piv[2]); // vers l'espace modèle
  geo.setAttribute('skinIndex', new THREE.Uint16BufferAttribute(si, 4));
  geo.setAttribute('skinWeight', new THREE.Float32BufferAttribute(sw, 4));
  return geo;
}

// ---- Monstre : peau minérale gris-violet, fissures incandescentes (aEmit), silhouette voûtée ----
// Même squelette/gabarit physique que les autres personnages (les colliders du ragdoll sont fixes) :
// la masse et la menace viennent du volume, du dos voûté, des épaules et des avant-bras griffus.
const M_GLOW = new THREE.Color(0xff5a1e);
let M_SEED = 0;
// tour à profil lissé (Catmull-Rom) et finement subdivisé pour porter le relief et les fissures par sommet
function latheM(profile, segs = 20, n = 16) {
  const pts = new THREE.SplineCurve(profile.map(([r, y]) => new THREE.Vector2(Math.max(r, 0.0001), y))).getPoints(n);
  return new THREE.LatheGeometry(pts, segs);
}
// relief rocheux + marbrure + réseau de fissures émissives, calculés en repère local de la pièce
function rockPaint(geo, color, { crack = 1, relief = 0.01, emit = 0 } = {}) {
  const seed = (M_SEED++) * 1.37;
  if (!geo.attributes.normal) geo.computeVertexNormals();
  const p = geo.attributes.position, nrm = geo.attributes.normal, n = p.count;
  const col = new Float32Array(n * 3), em = new Float32Array(n);
  const base = new THREE.Color(color), c = new THREE.Color();
  for (let i = 0; i < n; i++) {
    const x = p.getX(i), y = p.getY(i), z = p.getZ(i);
    const mottle = 0.5 + 0.25 * Math.sin(x * 23 + seed + Math.sin(z * 17)) * Math.sin(y * 19 + 2.1) + 0.25 * Math.sin((x + z) * 41 + y * 13 + seed);
    const v = Math.sin(x * 18 + 2.1 * Math.sin(y * 23 + seed)) * Math.sin(z * 16 + y * 11 + 1.7 * Math.sin(x * 21 + seed));
    const mask = smoothstep(0.3, 0.75, 0.5 + 0.5 * Math.sin(x * 5 + y * 3.3 - z * 4 + seed * 2.3));
    const k = crack * mask * (1 - smoothstep(0, 0.16, Math.abs(v)));       // cœur de fissure
    const rim = crack * mask * (1 - smoothstep(0.1, 0.4, Math.abs(v)));     // bord assombri
    const d = relief * (mottle - 0.5 - k * 0.9);
    p.setXYZ(i, x + nrm.getX(i) * d, y + nrm.getY(i) * d, z + nrm.getZ(i) * d);
    c.copy(base).multiplyScalar(0.78 + 0.42 * mottle - 0.35 * rim).lerp(M_GLOW, Math.min(1, k * 1.2));
    col[i * 3] = c.r; col[i * 3 + 1] = c.g; col[i * 3 + 2] = c.b;
    em[i] = emit + k * 2.6;
  }
  geo.computeVertexNormals();
  geo.setAttribute('color', new THREE.BufferAttribute(col, 3));
  geo.setAttribute('aEmit', new THREE.BufferAttribute(em, 1));
  if (geo.index) geo = geo.toNonIndexed();
  if (geo.attributes.uv) geo.deleteAttribute('uv');
  return geo;
}

function buildMonsterGeometry() {
  const skin = 0x3b3543, plate = 0x29242f, horn = 0x1c1716, bone = 0xa89c86, eye = 0xff8a2a, maw = 0xff4a14;
  const parts = [];
  const add = (g, color, seg, opt, emit = 0) => parts.push(part(paint(g, color, emit), seg, opt));
  const rock = (g, color, seg, opt, ro) => parts.push(part(rockPaint(g, color, ro), seg, opt));
  // cône orienté : base en `base`, pointe le long de la rotation (rx, rz) appliquée à +Y
  const spike = (r, h, color, seg, base, rx, rz = 0, emit = 0) => {
    const dir = new THREE.Vector3(0, 1, 0).applyEuler(new THREE.Euler(rx, 0, rz, 'XYZ'));
    const pos = [base[0] + dir.x * h / 2, base[1] + dir.y * h / 2, base[2] + dir.z * h / 2];
    add(new THREE.ConeGeometry(r, h, 7), color, seg, { rot: [rx, 0, rz], pos, axisDown: seg !== HEAD && seg !== CHEST && seg !== PELVIS }, emit);
  };

  // Bassin massif
  rock(latheM([[0.15, 0.13], [0.2, 0.06], [0.225, -0.02], [0.19, -0.1], [0.08, -0.145]]), skin, PELVIS, { scale: [1, 1, 0.8], axisDown: false });
  for (const sx of [1, -1]) rock(new THREE.IcosahedronGeometry(0.09, 1), plate, PELVIS, { pos: [0.17 * sx, 0.0, -0.03], scale: [0.7, 1.1, 1.2], axisDown: false }, { crack: 0.6, relief: 0.018 });
  // Torse : taille étroite, dorsaux et cage thoracique énormes
  rock(latheM([[0.15, 0], [0.17, 0.1], [0.22, 0.22], [0.27, 0.33], [0.25, 0.42], [0.12, 0.5]]), skin, CHEST, { scale: [1.08, 1, 0.8], pos: [0, 0, -0.015], axisDown: false });
  // bosse des trapèzes : la tête s'enfonce entre les épaules (dos voûté)
  rock(new THREE.SphereGeometry(0.2, 18, 12), skin, CHEST, { pos: [0, 0.42, -0.085], scale: [1.5, 0.78, 1.05], axisDown: false }, { relief: 0.012 });
  for (const sx of [1, -1]) {
    rock(new THREE.SphereGeometry(0.13, 14, 10), skin, CHEST, { pos: [0.11 * sx, 0.3, 0.1], scale: [1.1, 0.8, 0.6], axisDown: false }, { crack: 0.8 }); // pectoraux
    rock(new THREE.SphereGeometry(0.155, 14, 10), skin, CHEST, { pos: [0.27 * sx, 0.385, -0.005], scale: [1.1, 0.95, 1], axisDown: false }, { relief: 0.014 }); // épaules
    rock(new THREE.IcosahedronGeometry(0.115, 1), plate, CHEST, { pos: [0.3 * sx, 0.48, -0.03], scale: [1.25, 0.6, 1.05], axisDown: false }, { crack: 0.5, relief: 0.02 }); // plaques d'épaule
  }
  rock(new THREE.SphereGeometry(0.16, 14, 10), skin, CHEST, { pos: [0, 0.08, 0.06], scale: [1.1, 1, 0.7], axisDown: false }, { crack: 0.7 }); // ventre
  // cœur de lave : fissure centrale
  add(new THREE.OctahedronGeometry(0.05, 0), maw, CHEST, { pos: [0, 0.25, 0.16], scale: [0.45, 1.7, 0.3], axisDown: false }, 3.2);
  // crête d'épines le long de la colonne
  for (let i = 0; i < 5; i++) {
    const y = 0.16 + i * 0.085, z = -0.19 - Math.sin(i / 4 * Math.PI) * 0.04;
    spike(0.03 + i * 0.004, 0.11 + i * 0.012, horn, CHEST, [0, y, z], -1.15);
    if (i > 0 && i < 4) for (const sx of [1, -1]) spike(0.022, 0.08, horn, CHEST, [0.085 * sx, y + 0.02, z + 0.02], -1.2, -0.35 * sx);
  }
  // Tête : cou épais, crâne allongé enfoncé vers l'avant, arcade lourde, mâchoire, cornes
  rock(new THREE.CylinderGeometry(0.1, 0.13, 0.13, 16, 4), skin, HEAD, { pos: [0, 0.02, 0.03], rot: [0.35, 0, 0], axisDown: false }, { crack: 0.5 });
  rock(new THREE.SphereGeometry(0.12, 22, 16), skin, HEAD, { pos: [0, 0.13, 0.07], scale: [1, 0.85, 1.15], axisDown: false }, { crack: 0.6, relief: 0.008 });
  rock(new THREE.CapsuleGeometry(0.036, 0.13, 4, 10), plate, HEAD, { rot: [0, 0, Math.PI / 2], pos: [0, 0.158, 0.168], scale: [1, 1, 0.8], axisDown: false }, { crack: 0.3, relief: 0.006 });
  rock(new THREE.SphereGeometry(0.1, 18, 12), skin, HEAD, { pos: [0, 0.05, 0.13], scale: [1.15, 0.55, 1.1], axisDown: false }, { crack: 0.4, relief: 0.006 });
  for (const sx of [1, -1]) {
    add(new THREE.SphereGeometry(0.03, 10, 8), 0x0d0a0e, HEAD, { pos: [0.046 * sx, 0.132, 0.178], axisDown: false }); // orbites
    add(new THREE.SphereGeometry(0.018, 10, 8), eye, HEAD, { pos: [0.046 * sx, 0.133, 0.193], scale: [1.2, 0.75, 1], axisDown: false }, 4.5); // yeux
    spike(0.012, 0.05, bone, HEAD, [0.04 * sx, 0.07, 0.2], 0.15); // crocs
    spike(0.036, 0.25, horn, HEAD, [0.08 * sx, 0.2, 0.04], -0.8, -0.55 * sx); // cornes
  }
  add(new THREE.CapsuleGeometry(0.009, 0.08, 2, 8), maw, HEAD, { rot: [0, 0, Math.PI / 2], pos: [0, 0.078, 0.212], axisDown: false }, 2.8); // gueule incandescente
  // Bras : biceps lourds, avant-bras longs et épais, mains griffues
  for (const [ua, la, sx] of [[UAL, LAL, 1], [UAR, LAR, -1]]) {
    rock(latheM([[0.1, 0.03], [0.118, -0.05], [0.108, -0.16], [0.082, -0.3]], 16, 11), skin, ua, { blendTop: 0.06 });
    rock(new THREE.IcosahedronGeometry(0.07, 1), plate, ua, { pos: [0.075 * sx, -0.12, -0.02], scale: [0.6, 1.4, 1] }, { crack: 0.5, relief: 0.012 });
    rock(latheM([[0.085, 0.03], [0.102, -0.08], [0.094, -0.22], [0.072, -0.35]], 16, 11), skin, la, { blendTop: 0.05 });
    rock(new THREE.IcosahedronGeometry(0.065, 1), plate, la, { pos: [0.045 * sx, -0.13, -0.06], scale: [0.7, 1.6, 0.8] }, { crack: 0.6, relief: 0.012 });
    spike(0.022, 0.09, horn, la, [0.03 * sx, -0.06, -0.08], -2.1, 0.3 * sx); // éperon de coude
    rock(new THREE.SphereGeometry(0.085, 16, 12), skin, la, { pos: [0, -0.4, 0.012], scale: [0.95, 1.1, 0.95] }, { crack: 0.4, relief: 0.006 });
    for (const dx of [-0.045, -0.015, 0.015, 0.045]) spike(0.016, 0.14, horn, la, [dx, -0.465, 0.035], Math.PI - 0.45);
    spike(0.015, 0.1, horn, la, [-0.065 * sx, -0.42, 0.05], Math.PI - 0.9, 0.5 * sx); // pouce
  }
  // Jambes : cuisses massives, genouillères rocheuses, pieds larges à griffes
  for (const [th, sh] of [[THL, SHL], [THR, SHR]]) {
    rock(latheM([[0.13, 0.03], [0.148, -0.08], [0.122, -0.3], [0.092, -0.45]], 16, 12), skin, th, { blendTop: 0.08 });
    rock(latheM([[0.096, 0.02], [0.106, -0.1], [0.082, -0.3], [0.078, -0.4]], 16, 11), skin, sh, { blendTop: 0.06 });
    rock(new THREE.IcosahedronGeometry(0.075, 1), plate, sh, { pos: [0, -0.02, 0.07], scale: [1, 1.1, 0.6] }, { crack: 0.5, relief: 0.012 });
    rock(new THREE.CapsuleGeometry(0.07, 0.16, 4, 12), skin, sh, { rot: [Math.PI / 2, 0, 0], pos: [0, -0.47, 0.06], scale: [1.3, 0.72, 1] }, { crack: 0.4, relief: 0.006 });
    for (const dx of [-0.055, 0, 0.055]) spike(0.02, 0.1, horn, sh, [dx, -0.49, 0.18], Math.PI / 2 + 0.3);
    spike(0.02, 0.07, horn, sh, [0, -0.47, -0.06], -Math.PI / 2 - 0.2); // ergot
  }
  const g = mergeGeometries(parts, false);
  g.computeBoundingSphere();
  return g;
}

function buildBodyGeometry(style) {
  if (style === 'monster') return buildMonsterGeometry();
  const hero = style === 'hero';
  BULK = hero ? 1.24 : 1.12; // carrure : le héros est massif, le mannequin plus sec
  const suit = hero ? 0x1b2847 : 0xd8b55a;      // costume / plastique mannequin
  const suit2 = hero ? 0x26375e : 0xc9a44c;
  const accent = hero ? 0xff5a4e : 0x2a2a2e;     // gants, bottes, ceinture / articulations
  const skin = hero ? 0x1b2847 : 0xd8b55a;
  const glow = hero ? 0x5ff0ff : 0xffd23a;
  const parts = [];
  const add = (g, color, seg, opt, emit = 0) => parts.push(part(paint(g, color, emit), seg, opt));

  // Bassin
  add(lathe([[0.1, 0.12], [0.135, 0.06], [0.15, -0.02], [0.13, -0.1], [0.06, -0.13]], 16), suit2, PELVIS, { scale: [1, 1, 0.72], axisDown: false });
  // Ceinture
  add(new THREE.TorusGeometry(0.142, 0.022, 6, 22), accent, PELVIS, { rot: [Math.PI / 2, 0, 0], pos: [0, 0.075, 0], scale: [1, 0.72, 1], axisDown: false });
  // Torse en V
  add(lathe([[0.125, 0], [0.135, 0.12], [0.17, 0.25], [0.19, 0.34], [0.16, 0.42], [0.07, 0.47]].map(([r, y]) => [r, y]), 18),
    suit, CHEST, { scale: [hero ? 1.08 : 1, 1, 0.62], blendTop: 0, axisDown: false });
  // Épaules arrondies
  for (const sx of [1, -1]) add(new THREE.SphereGeometry(hero ? 0.1 : 0.085, 14, 10), suit2, CHEST, { pos: [(hero ? 0.205 : 0.19) * sx, 0.355, 0], scale: [1.05, 0.88, 0.92], axisDown: false });
  // Emblème (losange lumineux) ou cible du mannequin
  if (hero) {
    // aEmit négatif : l'Éclat a sa propre intensité (uCore), pilotée par le jeu
    add(new THREE.OctahedronGeometry(0.06, 0), glow, CHEST, { pos: [0, 0.3, 0.142], scale: [1, 1.25, 0.32], axisDown: false }, -2.2);
  } else {
    add(new THREE.CylinderGeometry(0.075, 0.075, 0.01, 20), 0x1a1a1a, CHEST, { rot: [Math.PI / 2, 0, 0], pos: [0, 0.29, 0.122], axisDown: false });
    add(new THREE.CylinderGeometry(0.045, 0.045, 0.012, 20), 0xffd23a, CHEST, { rot: [Math.PI / 2, 0, 0], pos: [0, 0.29, 0.126], axisDown: false });
  }
  // Cou + tête
  add(new THREE.CylinderGeometry(0.05, 0.06, 0.1, 10), skin, HEAD, { pos: [0, 0.03, 0], axisDown: false });
  add(new THREE.SphereGeometry(0.118, 20, 16), hero ? 0x16203a : 0xdcbc62, HEAD, { pos: [0, 0.15, 0.005], scale: [0.92, 1.08, 1], axisDown: false });
  if (hero) {
    // Visière lumineuse
    add(new THREE.SphereGeometry(0.121, 18, 6, -0.95 + Math.PI / 2, 1.9, 1.25, 0.42), glow, HEAD, { pos: [0, 0.15, 0.007], scale: [0.93, 1.08, 1.02], axisDown: false }, 2.5);
    // Crête du casque
    add(new THREE.BoxGeometry(0.025, 0.05, 0.2), accent, HEAD, { pos: [0, 0.26, -0.01], axisDown: false });
  } else {
    // Mannequin : marqueurs de crash-test sur les tempes
    for (const sx of [1, -1]) add(new THREE.CylinderGeometry(0.035, 0.035, 0.01, 16), 0x1a1a1a, HEAD, { rot: [0, 0, Math.PI / 2], pos: [0.107 * sx, 0.16, 0], axisDown: false });
  }
  // Bras
  for (const [ua, la, sx] of [[UAL, LAL, 1], [UAR, LAR, -1]]) {
    add(lathe([[0.062, 0.02], [0.066, -0.06], [0.058, -0.2], [0.048, -0.3]], 12), suit, ua, { blendTop: 0.05 });
    add(lathe([[0.05, 0.02], [0.053, -0.07], [0.042, -0.2]], 12), suit2, la, { blendTop: 0.05 });
    // Gant + poing
    add(lathe([[0.046, -0.15], [0.05, -0.2], [0.045, -0.25]], 12), accent, la);
    add(new THREE.SphereGeometry(0.052, 12, 10), accent, la, { pos: [0, -0.29, 0.005], scale: [0.85, 1.05, 1.05] });
    if (!hero) add(new THREE.TorusGeometry(0.05, 0.012, 6, 16), 0x2a2a2e, la, { rot: [Math.PI / 2, 0, 0], pos: [0, 0.0, 0] });
    void sx;
  }
  // Jambes
  for (const [th, sh] of [[THL, SHL], [THR, SHR]]) {
    add(lathe([[0.08, 0.03], [0.092, -0.08], [0.078, -0.3], [0.062, -0.45]], 14), suit, th, { blendTop: 0.08 });
    add(lathe([[0.064, 0.02], [0.07, -0.1], [0.055, -0.3], [0.05, -0.36]], 12), suit2, sh, { blendTop: 0.06 });
    // Botte
    add(lathe([[0.062, -0.24], [0.066, -0.36], [0.06, -0.44]], 12), accent, sh);
    add(new THREE.CapsuleGeometry(0.052, 0.13, 4, 10), accent, sh, { rot: [Math.PI / 2, 0, 0], pos: [0, -0.465, 0.045], scale: [1.05, 0.75, 1] });
    if (!hero) add(new THREE.TorusGeometry(0.064, 0.014, 6, 16), 0x2a2a2e, sh, { rot: [Math.PI / 2, 0, 0], pos: [0, 0.0, 0] });
  }
  const g = mergeGeometries(parts, false);
  BULK = 1;
  g.computeBoundingSphere();
  return g;
}

function makeBodyMaterial(style) {
  const hero = style === 'hero';
  const m = new THREE.MeshStandardMaterial({
    vertexColors: true,
    roughness: hero ? 0.42 : style === 'monster' ? 0.86 : 0.55,
    metalness: hero ? 0.25 : style === 'monster' ? 0.06 : 0.05,
  });
  m.userData.uGlow = { value: 1 };
  m.userData.uCore = { value: 1 };
  m.onBeforeCompile = (sh) => {
    sh.uniforms.uGlow = m.userData.uGlow;
    sh.uniforms.uCore = m.userData.uCore;
    sh.vertexShader = sh.vertexShader
      .replace('#include <common>', '#include <common>\nattribute float aEmit;\nvarying float vEmit;')
      .replace('#include <begin_vertex>', '#include <begin_vertex>\nvEmit = aEmit;');
    sh.fragmentShader = sh.fragmentShader
      .replace('#include <common>', '#include <common>\nvarying float vEmit;\nuniform float uGlow, uCore;')
      .replace('#include <emissivemap_fragment>', '#include <emissivemap_fragment>\ntotalEmissiveRadiance += vColor.rgb * (vEmit < 0.0 ? -vEmit * uCore : vEmit * uGlow);');
  };
  return m;
}

// Os de pied (visuels, hors ragdoll) : indices N et N+1, cheville à 8 cm du sol
export const FOOTL = N, FOOTR = N + 1, ANKLE_Y = 0.085;
// Transfère la peau sous la cheville vers l'os de pied, avec fondu de 5 cm
function reskinFeet(geo) {
  const p = geo.attributes.position, si = geo.attributes.skinIndex, sw = geo.attributes.skinWeight;
  for (let i = 0; i < p.count; i++) {
    const s0 = si.getX(i);
    if (s0 !== SHL && s0 !== SHR) continue;
    const y = p.getY(i), wf = clamp((ANKLE_Y + 0.05 - y) / 0.05, 0, 1);
    if (wf <= 0) continue;
    const foot = s0 === SHL ? FOOTL : FOOTR, w0 = sw.getX(i);
    si.setXY(i, foot, s0); sw.setXY(i, w0 * wf, w0 * (1 - wf) + sw.getY(i));
  }
  si.needsUpdate = sw.needsUpdate = true;
  return geo;
}

const GEO = {}, MAT = {};
function shared(style) {
  if (!GEO[style]) { GEO[style] = reskinFeet(buildBodyGeometry(style)); MAT[style] = makeBodyMaterial(style); }
  return { geo: GEO[style], mat: MAT[style] };
}

// ---------------------------------------------------------------------------
// Poses : tableau d'angles d'Euler (x,y,z) par os, relatifs au parent.
// ---------------------------------------------------------------------------
const _e = new THREE.Euler();
function S(T, i, x, y = 0, z = 0) { T[i * 3] = x; T[i * 3 + 1] = y; T[i * 3 + 2] = z; }

// Pose de protection pendant la chute (ragdoll actif)
function braceTargets(T, t, airborne) {
  if (airborne) {
    // Moulinets de bras et pédalage : le cascadeur se débat en l'air.
    const w = t * 11;
    S(T, PELVIS, 0, 0, 0);
    S(T, CHEST, 0.15, 0, 0);
    S(T, HEAD, -0.25, 0, 0);
    S(T, UAL, -1.3 + Math.sin(w) * 1.4, 0, 0.9); S(T, LAL, -0.5, 0, 0);
    S(T, UAR, -1.3 + Math.sin(w + Math.PI) * 1.4, 0, -0.9); S(T, LAR, -0.5, 0, 0);
    S(T, THL, -0.5 + Math.sin(w * 0.8) * 0.6, 0, 0.15); S(T, SHL, 0.9 + Math.sin(w * 0.8 + 1) * 0.5, 0, 0);
    S(T, THR, -0.5 - Math.sin(w * 0.8) * 0.6, 0, -0.15); S(T, SHR, 0.9 - Math.sin(w * 0.8 + 1) * 0.5, 0, 0);
  } else {
    // Bras devant la tête, jambes semi-fléchies, dos rond.
    S(T, PELVIS, 0, 0, 0);
    S(T, CHEST, 0.35, 0, 0);
    S(T, HEAD, 0.35, 0, 0);
    S(T, UAL, -1.6, 0, 0.45); S(T, LAL, -1.7, 0, 0);
    S(T, UAR, -1.6, 0, -0.45); S(T, LAR, -1.7, 0, 0);
    S(T, THL, -0.7, 0, 0.12); S(T, SHL, 1.1, 0, 0);
    S(T, THR, -0.5, 0, -0.12); S(T, SHR, 1.3, 0, 0);
  }
}

// Images-clés du relevé, exprimées dans le repère du personnage debout final.
// pitch : bascule du corps autour de X (+ = vers l'avant), h : hauteur du pivot du bassin au-dessus du sol.
const GETUP_PRONE = [
  { t: 0.45, pitch: 1.35, h: 0.32, pose: { [CHEST]: [-0.25, 0, 0], [HEAD]: [-0.5, 0, 0], [UAL]: [-1.35, 0, 0.35], [LAL]: [-0.35, 0, 0], [UAR]: [-1.35, 0, -0.35], [LAR]: [-0.35, 0, 0], [THL]: [-0.15, 0, 0.1], [SHL]: [0.5, 0, 0], [THR]: [-0.15, 0, -0.1], [SHR]: [0.5, 0, 0] } },
  { t: 0.95, pitch: 0.75, h: 0.6, pose: { [CHEST]: [0.1, 0, 0], [HEAD]: [-0.5, 0, 0], [UAL]: [-0.75, 0, 0.25], [LAL]: [-0.3, 0, 0], [UAR]: [-0.75, 0, -0.25], [LAR]: [-0.3, 0, 0], [THL]: [-0.75, 0, 0.12], [SHL]: [1.75, 0, 0], [THR]: [-0.55, 0, -0.12], [SHR]: [1.95, 0, 0] } },
  { t: 1.35, pitch: 0.42, h: 0.72, pose: { [CHEST]: [0.25, 0, 0], [HEAD]: [-0.35, 0, 0], [UAL]: [-0.6, 0, 0.3], [LAL]: [-0.6, 0, 0], [UAR]: [-0.3, 0, -0.3], [LAR]: [-0.5, 0, 0], [THL]: [-1.55, 0, 0.1], [SHL]: [1.6, 0, 0], [THR]: [-0.3, 0, -0.1], [SHR]: [1.9, 0, 0] } },
  { t: 1.75, pitch: 0.12, h: 0.92, pose: { [CHEST]: [0.12, 0, 0], [HEAD]: [-0.1, 0, 0], [UAL]: [-0.15, 0, 0.22], [LAL]: [-0.4, 0, 0], [UAR]: [-0.1, 0, -0.22], [LAR]: [-0.4, 0, 0], [THL]: [-0.5, 0, 0.05], [SHL]: [0.6, 0, 0], [THR]: [-0.25, 0, -0.05], [SHR]: [0.45, 0, 0] } },
  { t: 2.05, pitch: 0, h: 1.0, pose: null },
];
const GETUP_SUPINE = [
  { t: 0.5, pitch: -0.55, h: 0.28, pose: { [CHEST]: [0.45, 0, 0], [HEAD]: [0.3, 0, 0], [UAL]: [0.35, 0, 0.25], [LAL]: [-0.2, 0, 0], [UAR]: [0.35, 0, -0.25], [LAR]: [-0.2, 0, 0], [THL]: [-0.95, 0, 0.1], [SHL]: [0.25, 0, 0], [THR]: [-1.2, 0, -0.1], [SHR]: [1.4, 0, 0] } },
  { t: 1.0, pitch: 0.2, h: 0.45, pose: { [CHEST]: [0.55, 0, 0], [HEAD]: [-0.1, 0, 0], [UAL]: [-0.6, 0, 0.3], [LAL]: [-0.4, 0, 0], [UAR]: [0.2, 0, -0.35], [LAR]: [-0.1, 0, 0], [THL]: [-1.9, 0, 0.12], [SHL]: [2.3, 0, 0], [THR]: [-1.5, 0, -0.12], [SHR]: [2.4, 0, 0] } },
  { t: 1.45, pitch: 0.45, h: 0.62, pose: { [CHEST]: [0.35, 0, 0], [HEAD]: [-0.35, 0, 0], [UAL]: [-0.9, 0, 0.3], [LAL]: [-0.5, 0, 0], [UAR]: [-0.9, 0, -0.3], [LAR]: [-0.5, 0, 0], [THL]: [-1.75, 0, 0.12], [SHL]: [2.1, 0, 0], [THR]: [-1.6, 0, -0.12], [SHR]: [2.2, 0, 0] } },
  { t: 1.85, pitch: 0.12, h: 0.92, pose: { [CHEST]: [0.12, 0, 0], [HEAD]: [-0.1, 0, 0], [UAL]: [-0.2, 0, 0.22], [LAL]: [-0.4, 0, 0], [UAR]: [-0.2, 0, -0.22], [LAR]: [-0.4, 0, 0], [THL]: [-0.45, 0, 0.05], [SHL]: [0.55, 0, 0], [THR]: [-0.45, 0, -0.05], [SHR]: [0.55, 0, 0] } },
  { t: 2.15, pitch: 0, h: 1.0, pose: null },
];

// ---------------------------------------------------------------------------
// Cape : tissu verlet accroché aux épaules
// ---------------------------------------------------------------------------
class Cape {
  constructor(scene) {
    this.W = 7; this.H = 12;
    const W = this.W, H = this.H, n = W * H;
    this.p = new Float32Array(n * 3); this.o = new Float32Array(n * 3);
    this.local = []; // positions de repos dans le repère du torse
    for (let r = 0; r < H; r++) for (let c = 0; c < W; c++) {
      const u = c / (W - 1) - 0.5, v = r / (H - 1);
      this.local.push(new THREE.Vector3(u * (0.36 + v * 0.46), 0.4 - v * 1.08, -0.14 - v * 0.03 - (1 - Math.abs(u) * 2) * 0.02));
    }
    this.cons = [];
    const idx = (r, c) => r * W + c;
    const link = (a, b) => this.cons.push(a, b, this.local[a].distanceTo(this.local[b]));
    for (let r = 0; r < H; r++) for (let c = 0; c < W; c++) {
      if (c < W - 1) link(idx(r, c), idx(r, c + 1));
      if (r < H - 1) link(idx(r, c), idx(r + 1, c));
      if (r < H - 1 && c < W - 1) { link(idx(r, c), idx(r + 1, c + 1)); link(idx(r, c + 1), idx(r + 1, c)); }
      if (r < H - 2) link(idx(r, c), idx(r + 2, c)); // raideur en flexion
    }
    const geo = new THREE.BufferGeometry();
    this.posAttr = new THREE.BufferAttribute(new Float32Array(n * 3), 3);
    this.posAttr.setUsage(THREE.DynamicDrawUsage);
    geo.setAttribute('position', this.posAttr);
    const uv = new Float32Array(n * 2), ind = [];
    for (let r = 0; r < H; r++) for (let c = 0; c < W; c++) { uv[idx(r, c) * 2] = c / (W - 1); uv[idx(r, c) * 2 + 1] = r / (H - 1); }
    for (let r = 0; r < H - 1; r++) for (let c = 0; c < W - 1; c++) {
      const a = idx(r, c), b = idx(r, c + 1), d = idx(r + 1, c), e = idx(r + 1, c + 1);
      ind.push(a, d, b, b, d, e);
    }
    geo.setAttribute('uv', new THREE.BufferAttribute(uv, 2));
    geo.setIndex(ind);
    this.geo = geo;
    const mat = new THREE.MeshStandardMaterial({ color: 0xe8443a, roughness: 0.72, metalness: 0.0, side: THREE.DoubleSide });
    mat.onBeforeCompile = (sh) => {
      sh.vertexShader = sh.vertexShader.replace('#include <common>', '#include <common>\nvarying vec2 vCapeUv;')
        .replace('#include <begin_vertex>', '#include <begin_vertex>\nvCapeUv = uv;');
      sh.fragmentShader = sh.fragmentShader.replace('#include <common>', '#include <common>\nvarying vec2 vCapeUv;')
        .replace('#include <color_fragment>', `#include <color_fragment>
          float edge = smoothstep(0.9, 1.0, vCapeUv.y);
          diffuseColor.rgb *= mix(1.0, 0.55, edge) * (0.82 + 0.18 * (1.0 - vCapeUv.y));
          diffuseColor.rgb = mix(diffuseColor.rgb, diffuseColor.rgb * 0.62, float(!gl_FrontFacing));`);
    };
    this.mesh = new THREE.Mesh(geo, mat);
    this.mesh.castShadow = true;
    this.mesh.frustumCulled = false;
    scene.add(this.mesh);
    this.inited = false;
    this.prevChest = new THREE.Vector3();
    this._v = new THREE.Vector3(); this._w = new THREE.Vector3();
  }

  reset(chestMatrix) {
    const v = this._v;
    for (let i = 0; i < this.local.length; i++) {
      v.copy(this.local[i]).applyMatrix4(chestMatrix);
      this.p[i * 3] = this.o[i * 3] = v.x; this.p[i * 3 + 1] = this.o[i * 3 + 1] = v.y; this.p[i * 3 + 2] = this.o[i * 3 + 2] = v.z;
    }
    this.prevChest.setFromMatrixPosition(chestMatrix);
    this.inited = true;
  }

  // dt : temps simulé ; wind : vitesse de l'air relative (m/s) ; colliders : [x,y,z,r]* ; ground(x,z)
  step(dt, chestMatrix, bodyVel, colliders, groundAt, t) {
    if (!this.inited) this.reset(chestMatrix);
    if (dt <= 0) return;
    const p = this.p, o = this.o, W = this.W, n = this.local.length;
    const v = this._v;
    // Translation rigide avec le torse : la cape suit sans s'étirer, le vent relatif fait le reste.
    v.setFromMatrixPosition(chestMatrix).sub(this.prevChest);
    this.prevChest.setFromMatrixPosition(chestMatrix);
    if (v.lengthSq() > 25) { this.reset(chestMatrix); return; }
    for (let i = 0; i < n; i++) {
      p[i * 3] += v.x; p[i * 3 + 1] += v.y; p[i * 3 + 2] += v.z;
      o[i * 3] += v.x; o[i * 3 + 1] += v.y; o[i * 3 + 2] += v.z;
    }
    const sub = 2, h = Math.min(dt, 1 / 30) / sub;
    const spd = bodyVel.length();
    const flutter = Math.min(spd / 30, 1);
    for (let s = 0; s < sub; s++) {
      for (let i = W; i < n; i++) {
        const ix = i * 3;
        const row = Math.floor(i / W) / (this.H - 1);
        // vent relatif (opposé à la vitesse) + rafales + battement
        const gust = Math.sin(t * 9 + row * 6 + (i % W)) * (0.6 + flutter * 5);
        const ax = -bodyVel.x * 1.6 + gust * 0.6;
        const ay = -GRAVITY * 0.55 - bodyVel.y * 1.6 + gust * flutter * 1.2;
        const az = -bodyVel.z * 1.6 + gust * 0.6;
        const x = p[ix], y = p[ix + 1], z = p[ix + 2];
        const damp = 0.985;
        p[ix] = x + (x - o[ix]) * damp + ax * h * h;
        p[ix + 1] = y + (y - o[ix + 1]) * damp + ay * h * h;
        p[ix + 2] = z + (z - o[ix + 2]) * damp + az * h * h;
        o[ix] = x; o[ix + 1] = y; o[ix + 2] = z;
      }
      for (let it = 0; it < 4; it++) {
        // rangée du haut épinglée au torse
        for (let c = 0; c < W; c++) {
          v.copy(this.local[c]).applyMatrix4(chestMatrix);
          p[c * 3] = v.x; p[c * 3 + 1] = v.y; p[c * 3 + 2] = v.z;
        }
        const cons = this.cons;
        for (let k = 0; k < cons.length; k += 3) {
          const a = cons[k] * 3, b = cons[k + 1] * 3, rest = cons[k + 2];
          const dx = p[b] - p[a], dy = p[b + 1] - p[a + 1], dz = p[b + 2] - p[a + 2];
          const d = Math.sqrt(dx * dx + dy * dy + dz * dz) || 1e-6;
          const diff = (d - rest) / d * 0.5;
          const wa = cons[k] < W ? 0 : 1, wb = cons[k + 1] < W ? 0 : 1;
          const tw = wa + wb; if (tw === 0) continue;
          const f = diff * 2 / tw;
          if (wa) { p[a] += dx * f * wa; p[a + 1] += dy * f * wa; p[a + 2] += dz * f * wa; }
          if (wb) { p[b] -= dx * f * wb; p[b + 1] -= dy * f * wb; p[b + 2] -= dz * f * wb; }
        }
        // collisions corps + sol
        for (let i = W; i < n; i++) {
          const ix = i * 3;
          for (let c = 0; c < colliders.length; c += 4) {
            const dx = p[ix] - colliders[c], dy = p[ix + 1] - colliders[c + 1], dz = p[ix + 2] - colliders[c + 2];
            const r = colliders[c + 3], d2 = dx * dx + dy * dy + dz * dz;
            if (d2 < r * r && d2 > 1e-8) {
              const d = Math.sqrt(d2), k2 = (r - d) / d;
              p[ix] += dx * k2; p[ix + 1] += dy * k2; p[ix + 2] += dz * k2;
            }
          }
          const gy = groundAt(p[ix], p[ix + 2]) + 0.03;
          if (p[ix + 1] < gy) { p[ix + 1] = gy; o[ix + 1] = gy; o[ix] = lerp(o[ix], p[ix], 0.5); o[ix + 2] = lerp(o[ix + 2], p[ix + 2], 0.5); }
        }
      }
    }
    this.posAttr.array.set(p);
    this.posAttr.needsUpdate = true;
    this.geo.computeVertexNormals();
  }

  dispose(scene) { scene.remove(this.mesh); this.geo.dispose(); this.mesh.material.dispose(); }
}

// ---------------------------------------------------------------------------
// Personnage
// ---------------------------------------------------------------------------
const _q = new THREE.Quaternion(), _q2 = new THREE.Quaternion(), _q3 = new THREE.Quaternion();
const _v = new THREE.Vector3(), _v2 = new THREE.Vector3(), _v3 = new THREE.Vector3();
const _m = new THREE.Matrix4();
const UP = new THREE.Vector3(0, 1, 0);
const Q_IDENT = new THREE.Quaternion();
const RQ = (q) => ({ x: q.x, y: q.y, z: q.z, w: q.w });
const RV = (v) => ({ x: v.x, y: v.y, z: v.z });

export class Character {
  constructor({ scene, physics, RAPIER, world, style = 'hero', slot = 0, position }) {
    this.scene = scene; this.physics = physics; this.RAPIER = RAPIER; this.world = world;
    this.style = style; this.slot = slot; this.isHero = style === 'hero';
    const { geo, mat } = shared(style);
    this.mesh = new THREE.SkinnedMesh(geo, mat);
    this.mesh.castShadow = true;
    this.mesh.frustumCulled = false;
    this.bones = SEG.map((s) => { const b = new THREE.Bone(); b.name = s.n; return b; });
    SEG.forEach((s, i) => {
      const b = this.bones[i];
      if (s.p < 0) b.position.fromArray(s.piv);
      else { b.position.set(s.piv[0] - SEG[s.p].piv[0], s.piv[1] - SEG[s.p].piv[1], s.piv[2] - SEG[s.p].piv[2]); this.bones[s.p].add(b); }
    });
    // os de pied : enfants des tibias, pivot à la cheville
    this.footBones = [SHL, SHR].map((sh, k) => {
      const b = new THREE.Bone(); b.name = k ? 'footR' : 'footL';
      b.position.set(0, ANKLE_Y - SEG[sh].piv[1], 0); this.bones[sh].add(b); this.bones.push(b); return b;
    });
    this.footQ = [new THREE.Quaternion(), new THREE.Quaternion()];
    this.footPlant = [0, 0];
    this.restLocal = this.bones.map((b) => b.position.clone());
    this.mesh.add(this.bones[0]);
    this.bones[0].updateMatrixWorld(true);
    this.mesh.bind(new THREE.Skeleton(this.bones));
    scene.add(this.mesh);

    // état cinématique
    this.pos = position ? position.clone() : new THREE.Vector3(0, 5, 0); // centre de la capsule
    this.vel = new THREE.Vector3();
    this.yaw = 0; this.bodyPitch = 0; this.bodyRoll = 0;
    this.grounded = false; this.loco = 'air'; // 'ground' | 'air' | 'fly'
    this.mode = 'anim'; // 'anim' | 'ragdoll' | 'getup'
    this.phase = 0; this.t = Math.random() * 10;
    this.lookYaw = 0; this.lookPitch = 0;
    this.flyBlend = 0; this.turbo = 0;
    this.action = null; this.actionT = 0; // { name, dur }
    this.landT = 0; this.landHeavy = 0;
    this.flinchT = 9; this.flinchAmp = 0; this.flinchX = 0; this.flinchZ = 0; // réaction aux coups moyens
    this.pelvisY = 0; this.pelvisYT = 0;
    this.cur = new Float32Array(N * 3); this.tgt = new Float32Array(N * 3);
    this.rate = new Float32Array(N).fill(12);
    this.surface = 'grass';
    this.lastImpact = null;

    // corps cinématique (capsule au sol, boule en vol)
    const R = RAPIER;
    this.kBody = physics.createRigidBody(R.RigidBodyDesc.kinematicPositionBased().setTranslation(this.pos.x, this.pos.y, this.pos.z));
    this.capsule = physics.createCollider(R.ColliderDesc.capsule(0.58, 0.32).setCollisionGroups(GR_CHAR).setFriction(0.0), this.kBody);
    this.ball = physics.createCollider(R.ColliderDesc.ball(0.55).setCollisionGroups(GR_CHAR), this.kBody);
    this.ball.setEnabled(false);
    this.activeCol = this.capsule;
    this.ctrl = physics.createCharacterController(0.03);
    this.ctrl.setUp({ x: 0, y: 1, z: 0 });
    this.ctrl.setMaxSlopeClimbAngle(52 * Math.PI / 180);
    this.ctrl.setMinSlopeSlideAngle(60 * Math.PI / 180);
    this.ctrl.enableAutostep(0.45, 0.25, false);
    this.ctrl.enableSnapToGround(0.35);
    this.ctrl.setApplyImpulsesToDynamicBodies(true);
    this.ctrl.setCharacterMass(85);

    // groupes du ragdoll : chaque personnage a son bit pour ignorer ses propres membres
    const bit = 1 << (4 + (slot % 12));
    this.ragGroups = (((G_RAGDOLL | bit) << 16) | (G_WORLD | G_PROP | (0xfff0 & ~bit))) >>> 0;
    this.bodies = null; this.joints = null;
    this.ragT = 0; this.ragStill = 0; this.ragStrength = 0.3; this.ragMaxSpeed = 0;
    this.ragGroundHits = 0; this.ragAir = false; this.bounces = 0;
    this.prevPiv = SEG.map(() => new THREE.Vector3());
    this.pivW = SEG.map(() => new THREE.Vector3());
    this.qW = SEG.map(() => new THREE.Quaternion());
    this.ragTargets = new Float32Array(N * 3);
    this.ragTargetQ = SEG.map(() => new THREE.Quaternion());
    this.colliderToSeg = new Map();
    this.held = false; // tenu par la télékinésie

    // relevé
    this.getup = null;

    this.cape = this.isHero ? new Cape(scene) : null;
    this._capeCols = new Float32Array(4 * 5);
    this.capeEnabled = true;
    this.updatePose(0);
    this.syncSkeleton(0);
  }

  // ---- outils ----
  feetY() { return this.pos.y - 0.9; }
  get headPos() { return _v3.setFromMatrixPosition(this.bones[HEAD].matrixWorld); }
  pelvisWorld(out) { return out.setFromMatrixPosition(this.bones[PELVIS].matrixWorld); }
  chestWorld(out) { return out.setFromMatrixPosition(this.bones[CHEST].matrixWorld).addScaledVector(UP, 0); }

  setFlightCollider(fly) {
    const want = fly ? this.ball : this.capsule;
    if (this.activeCol === want) return;
    this.activeCol.setEnabled(false); want.setEnabled(true); this.activeCol = want;
  }

  // Déplacement cinématique avec collisions. Renvoie l'impact le plus violent { speed, normal, collider } ou null.
  move(dt) {
    if (this.mode !== 'anim' || dt <= 0) return null;
    const d = _v.copy(this.vel).multiplyScalar(dt);
    this.ctrl.computeColliderMovement(this.activeCol, RV(d), this.RAPIER.QueryFilterFlags.EXCLUDE_SENSORS, GR_CHAR, this.movePredicate || undefined);
    const mv = this.ctrl.computedMovement();
    let worst = null;
    const nc = this.ctrl.numComputedCollisions();
    let hitCeil = false;
    for (let i = 0; i < nc; i++) {
      const c = this.ctrl.computedCollision(i);
      if (!c || !c.normal1) continue;
      const n = c.normal1;
      // normal1 pointe hors de l'obstacle vers le personnage
      const into = -(this.vel.x * n.x + this.vel.y * n.y + this.vel.z * n.z);
      if (into > 0 && (!worst || into > worst.speed)) worst = { speed: into, normal: new THREE.Vector3(n.x, n.y, n.z), collider: c.collider };
      // mur : on retire la composante qui rentre dans l'obstacle (glissement le long de la paroi)
      if (n.y < 0.55 && n.y > -0.55 && into > 0) {
        const vn = this.vel.x * n.x + this.vel.z * n.z;
        const hl = Math.hypot(n.x, n.z) || 1;
        if (vn < 0) { this.vel.x -= n.x / hl * vn / hl; this.vel.z -= n.z / hl * vn / hl; }
      }
      if (n.y <= -0.55) hitCeil = true;
    }
    this.pos.x += mv.x; this.pos.y += mv.y; this.pos.z += mv.z;
    this.kBody.setNextKinematicTranslation(RV(this.pos));
    const wasGrounded = this.grounded;
    this.grounded = this.ctrl.computedGrounded();
    if (this.grounded && this.vel.y < 0) this.vel.y = 0;
    if (hitCeil && this.vel.y > 0) this.vel.y = 0;
    this.justLanded = !wasGrounded && this.grounded;
    return worst;
  }

  teleport(p) {
    this.pos.copy(p); this.vel.set(0, 0, 0);
    this.kBody.setTranslation(RV(p), true);
    this.kBody.setNextKinematicTranslation(RV(p));
    if (this.cape) this.cape.inited = false;
  }

  // ---------------------------------------------------------------------
  // Animation procédurale (mode animé)
  // ---------------------------------------------------------------------
  startAction(name, dur) { this.action = { name, dur }; this.actionT = 0; }

  updatePose(dt) {
    const T = this.tgt, t = (this.t += dt);
    const hv = Math.hypot(this.vel.x, this.vel.z);
    const spd = this.vel.length();
    this.rate.fill(12);
    let pelvisY = 0;
    const fly = this.loco === 'fly';
    this.flyBlend = lerp(this.flyBlend, fly ? clamp((spd - 4) / 18, 0, 1) : 0, smooth(4, dt));

    if (this.loco === 'ground') {
      // marche / course / sprint, mélange avec la respiration au repos
      const run = clamp((hv - 1.5) / 5.5, 0, 1), sprint = clamp((hv - 8) / 8, 0, 1);
      const stride = lerp(1.35, 2.7, run) + sprint * 2.2;
      this.phase += dt * hv / stride * Math.PI * 2;
      const moving = clamp(hv / 1.2, 0, 1);
      const s = Math.sin(this.phase), c = Math.cos(this.phase);
      const br = Math.sin(t * 1.7) * 0.025;
      const aLeg = lerp(0.42, 0.95, run) + sprint * 0.25, aArm = lerp(0.3, 0.85, run) + sprint * 0.4;
      // pente dans l'axe de la marche : on se penche en montée, on retient en descente
      let slope = 0;
      if (this.world && this.world.normalAt && hv > 0.5) {
        this.world.normalAt(this.pos.x, this.pos.z, _v3).normalize();
        slope = -clamp((_v3.x * this.vel.x + _v3.z * this.vel.z) / hv, -0.6, 0.6);
      }
      this.slopeLean = lerp(this.slopeLean || 0, slope, smooth(4, dt));
      const lean = 0.03 + 0.16 * run + 0.22 * sprint + this.slopeLean * 0.45 * moving;
      // valeurs biomécaniques : bassin ±4-5° en lacet et en bascule, buste en contre-rotation,
      // tête stabilisée, mains en retard de phase (overlap), légère asymétrie gauche/droite
      const chestYaw = -s * (0.18 + 0.12 * run) * moving;
      S(T, PELVIS, 0.04 * run * moving, s * 0.075 * moving, -c * (0.075 - 0.03 * run) * moving);
      S(T, CHEST, lerp(0.02 + br, lean, moving), chestYaw, c * 0.03 * moving);
      S(T, HEAD, lerp(-0.02 - br * 0.5, -lean * 0.7, moving), clamp(this.lookYaw, -0.9, 0.9) * 0.6 - chestYaw * 0.8 - s * 0.075 * moving * 0.6, -c * 0.02 * moving);
      const sl = Math.sin(this.phase - 0.35);
      S(T, UAL, lerp(0.05, s * aArm * 1.04, moving), 0, lerp(0.12 + br * 0.5, 0.12 + 0.08 * run, moving));
      S(T, UAR, lerp(0.05, -s * aArm * 0.97, moving), 0, lerp(-0.12 - br * 0.5, -0.12 - 0.08 * run, moving));
      S(T, LAL, -lerp(0.25, 0.35 + 1.25 * run + sprint * 0.3 + 0.3 * Math.max(0, -sl) * (1 - run * 0.5), moving));
      S(T, LAR, -lerp(0.25, 0.35 + 1.25 * run + sprint * 0.3 + 0.3 * Math.max(0, sl) * (1 - run * 0.5), moving));
      const kA = lerp(0.65, 1.65, run) + sprint * 0.35;
      S(T, THL, lerp(-0.04, -s * aLeg - 0.08 * run, moving), 0, 0.04);
      S(T, THR, lerp(-0.04, s * aLeg - 0.08 * run, moving), 0, -0.04);
      S(T, SHL, lerp(0.08, 0.12 + kA * Math.max(0, c) + 0.2 * run * Math.max(0, -c), moving));
      S(T, SHR, lerp(0.08, 0.12 + kA * Math.max(0, -c) + 0.2 * run * Math.max(0, c), moving));
      pelvisY = -(0.012 + 0.05 * run) * moving - (0.02 + 0.05 * run) * moving * (1 - Math.abs(c)) * 0.6;
      this.rate.fill(lerp(12, 22, run));
    } else if (this.loco === 'air') {
      const up = this.vel.y;
      if (up > -9) {
        // saut : une jambe repliée, bras ouverts
        const k = clamp(up / 10, -1, 1);
        S(T, PELVIS, 0, 0, 0);
        S(T, CHEST, 0.12 - k * 0.1, 0, 0);
        S(T, HEAD, -0.15, this.lookYaw * 0.5, 0);
        S(T, UAL, -0.6 - k * 0.3, 0, 0.75); S(T, LAL, -0.6);
        S(T, UAR, -0.6 - k * 0.3, 0, -0.75); S(T, LAR, -0.6);
        S(T, THL, -0.85, 0, 0.08); S(T, SHL, 1.25);
        S(T, THR, -0.15, 0, -0.08); S(T, SHR, 0.55);
      } else {
        // longue chute : on mouline des bras
        const w = t * 10;
        S(T, PELVIS, 0, 0, 0);
        S(T, CHEST, 0.05, 0, Math.sin(w * 0.5) * 0.1);
        S(T, HEAD, -0.3, 0, 0);
        S(T, UAL, -1.6 + Math.sin(w) * 1.3, 0, 0.9); S(T, LAL, -0.4);
        S(T, UAR, -1.6 + Math.sin(w + Math.PI) * 1.3, 0, -0.9); S(T, LAR, -0.4);
        S(T, THL, -0.4 + Math.sin(w * 0.9) * 0.55, 0, 0.15); S(T, SHL, 0.9 + Math.cos(w * 0.9) * 0.4);
        S(T, THR, -0.4 - Math.sin(w * 0.9) * 0.55, 0, -0.15); S(T, SHR, 0.9 - Math.cos(w * 0.9) * 0.4);
        this.rate.fill(18);
      }
    } else if (fly) {
      const f = this.flyBlend, fl = Math.sin(t * 13) * 0.04 * f;
      const hs = Math.sin(t * 1.4);
      // vol stationnaire -> vol plané poing en avant
      S(T, PELVIS, lerp(0.06, 0, f), 0, 0);
      S(T, CHEST, lerp(0.05, -0.12, f), 0, 0);
      S(T, HEAD, lerp(-0.05 + this.lookPitch * 0.4, -1.05, f), this.lookYaw * (1 - f) * 0.6, 0);
      S(T, UAL, lerp(-0.3, 0.18, f), 0, lerp(0.5 + hs * 0.05, 0.12, f)); S(T, LAL, lerp(-0.45, -0.15, f));
      const turboArms = this.turbo;
      S(T, UAR, lerp(-0.3, -2.95, f), 0, lerp(-0.5 - hs * 0.05, -0.12, f)); S(T, LAR, lerp(-0.45, -0.02, f));
      if (turboArms > 0.5) { S(T, UAL, lerp(-0.3, -2.95, f), 0, lerp(0.5, 0.12, f)); S(T, LAL, lerp(-0.45, -0.02, f)); }
      S(T, THL, lerp(-0.18 + hs * 0.08, 0.02 + fl, f), 0, lerp(0.06, 0.03, f)); S(T, SHL, lerp(0.42 + hs * 0.1, 0.06 - fl, f));
      S(T, THR, lerp(-0.06 - hs * 0.08, 0.02 - fl, f), 0, lerp(-0.06, -0.03, f)); S(T, SHR, lerp(0.22 - hs * 0.1, 0.12 + fl, f));
      this.rate.fill(9);
    }

    // atterrissage : réception (lourde = pose de super-héros, genou à terre)
    if (this.landT > 0) {
      this.landT -= dt;
      const k = clamp(this.landT / 0.55, 0, 1), heavy = this.landHeavy;
      if (heavy > 0.5) {
        S(T, PELVIS, 0.15 * k, 0, 0);
        S(T, CHEST, 0.55 * k, 0, 0); S(T, HEAD, -0.45 * k, 0, 0);
        S(T, UAR, -0.55 * k, 0, -0.15); S(T, LAR, -0.05);
        S(T, UAL, 0.55 * k, 0, 0.55 * k); S(T, LAL, -0.4);
        S(T, THL, -1.55 * k, 0, 0.12); S(T, SHL, 1.75 * k);
        S(T, THR, 0.15 * k, 0, -0.08); S(T, SHR, 2.2 * k);
        pelvisY = -0.52 * k;
      } else {
        S(T, CHEST, 0.3 * k, 0, 0);
        S(T, THL, -0.7 * k, 0, 0.05); S(T, SHL, 1.1 * k);
        S(T, THR, -0.7 * k, 0, -0.05); S(T, SHR, 1.1 * k);
        pelvisY = -0.25 * k;
      }
      this.rate.fill(26);
    }

    // actions superposées (coups, lancer, rayon, télékinésie, onde)
    if (this.action) {
      this.actionT += dt;
      const a = this.action, u = this.actionT / a.dur;
      if (u >= 1 && !a.hold) this.action = null;
      else {
        const aim = this.lookPitch;
        switch (a.name) {
          case 'punchR': case 'punchL': {
            const R = a.name === 'punchR';
            const strike = u > 0.22 ? 1 : 0;
            const ua = R ? UAR : UAL, la = R ? LAR : LAL, sx = R ? -1 : 1;
            if (!strike) { S(T, ua, -0.4, 0, 0.3 * sx); S(T, la, -2.1); S(T, CHEST, 0.15, 0.35 * sx, 0); }
            else { S(T, ua, -1.55 - aim * 0.8, 0, -0.18 * sx); S(T, la, -0.06); S(T, CHEST, 0.18, -0.5 * sx, 0); S(T, HEAD, -0.15, 0.4 * sx, 0); }
            this.rate[ua] = this.rate[la] = this.rate[CHEST] = 34;
            break;
          }
          case 'throw': {
            const back = u < 0.35;
            S(T, UAR, back ? 0.9 : -2.0, 0, back ? -0.3 : -0.1); S(T, LAR, back ? -1.6 : -0.1);
            S(T, CHEST, back ? -0.15 : 0.35, back ? 0.4 : -0.45, 0);
            this.rate[UAR] = this.rate[LAR] = this.rate[CHEST] = 30;
            break;
          }
          case 'beam': {
            S(T, UAR, -1.57 - aim, 0.15, -0.05); S(T, LAR, -0.05);
            S(T, UAL, -1.5 - aim, -0.15, 0.05); S(T, LAL, -0.1);
            S(T, CHEST, 0.05 - aim * 0.2, 0, 0); S(T, HEAD, -aim * 0.5, 0, 0);
            this.rate[UAR] = this.rate[LAR] = this.rate[UAL] = this.rate[LAL] = 22;
            break;
          }
          case 'grab': {
            S(T, UAL, -1.9 - aim * 0.6, 0, 0.35); S(T, LAL, -0.3);
            S(T, UAR, -0.6, 0, -0.5); S(T, LAR, -0.9);
            this.rate[UAL] = this.rate[LAL] = 16;
            break;
          }
          case 'slam': {
            const k = u < 0.4 ? u / 0.4 : 1;
            S(T, UAL, -2.9 * k, 0, 0.2); S(T, LAL, -0.4 * k);
            S(T, UAR, -2.9 * k, 0, -0.2); S(T, LAR, -0.4 * k);
            S(T, CHEST, -0.2 * k, 0, 0);
            this.rate.fill(18);
            break;
          }
        }
      }
    }

    // réaction à un coup moyen (le personnage encaisse sans tomber) : additive sur la pose
    if (this.flinchT < 0.9) {
      this.flinchT += dt;
      const a = this.flinchT, k = this.flinchAmp * (a < 0.07 ? a / 0.07 : Math.exp(-(a - 0.07) * 4.2));
      const fx = this.flinchX * k, fz = this.flinchZ * k;
      T[PELVIS * 3] += fz * 0.25; T[PELVIS * 3 + 2] -= fx * 0.2;
      T[CHEST * 3] += fz * 0.75; T[CHEST * 3 + 2] -= fx * 0.55; T[CHEST * 3 + 1] += fx * 0.25;
      T[HEAD * 3] += fz * 0.45 - k * 0.1; T[HEAD * 3 + 2] -= fx * 0.35;
      // bras qui moulinent pour garder l'équilibre
      const w = Math.sin(a * 19) * k;
      T[UAR * 3] -= 0.7 * k + w * 0.5; T[UAR * 3 + 2] -= 0.9 * k; T[LAR * 3] -= 0.6 * k;
      T[UAL * 3] -= 0.7 * k - w * 0.5; T[UAL * 3 + 2] += 0.9 * k; T[LAL * 3] -= 0.6 * k;
      // genoux qui fléchissent sous le choc
      T[THL * 3] -= 0.3 * k; T[SHL * 3] += 0.5 * k; T[THR * 3] -= 0.3 * k; T[SHR * 3] += 0.5 * k;
      pelvisY -= 0.12 * k;
      if (a < 0.25) for (const i of [PELVIS, CHEST, HEAD, UAL, LAL, UAR, LAR]) this.rate[i] = Math.max(this.rate[i], 30);
    }

    // intégration lissée vers la cible
    for (let i = 0; i < N; i++) {
      const k = smooth(this.rate[i], dt);
      for (let j = 0; j < 3; j++) this.cur[i * 3 + j] += (T[i * 3 + j] - this.cur[i * 3 + j]) * k;
    }
    this.pelvisY = lerp(this.pelvisY, pelvisY, smooth(this.landT > 0 ? 25 : 12, dt));
  }

  // Coup encaissé debout : dir = sens de la poussée (monde), amp 0..1
  flinch(dir, amp) {
    const sy = Math.sin(this.yaw), cy = Math.cos(this.yaw), l = Math.hypot(dir.x, dir.z) || 1;
    const nx = dir.x / l, nz = dir.z / l;
    // repère local : +Z devant, +X à gauche
    const lz = nx * sy + nz * cy, lx = nx * cy - nz * sy;
    const a = clamp(amp, 0, 1);
    if (this.flinchT < 0.25 && a < this.flinchAmp) return;
    this.flinchX = lx; this.flinchZ = lz; this.flinchAmp = a; this.flinchT = 0;
  }

  // Applique la pose courante au squelette (mode animé)
  syncSkeleton(dt) {
    const b = this.bones;
    // orientation du corps : lacet * tangage * roulis
    _q.setFromAxisAngle(UP, this.yaw);
    _q2.setFromAxisAngle(_v.set(1, 0, 0), this.bodyPitch);
    _q.multiply(_q2);
    _q2.setFromAxisAngle(_v.set(0, 0, 1), this.bodyRoll);
    _q.multiply(_q2);
    _e.set(this.cur[0], this.cur[1], this.cur[2], 'YXZ');
    _q2.setFromEuler(_e);
    b[0].quaternion.copy(_q).multiply(_q2);
    // pivot du bassin : 10 cm au-dessus du centre de capsule debout, centré en vol
    const standUp = 1 - this.flyBlend;
    b[0].position.set(this.pos.x, this.pos.y + 0.1 * standUp + this.pelvisY, this.pos.z);
    for (let i = 1; i < N; i++) {
      _e.set(this.cur[i * 3], this.cur[i * 3 + 1], this.cur[i * 3 + 2], 'YXZ');
      b[i].quaternion.setFromEuler(_e);
      b[i].position.copy(this.restLocal[i]);
    }
    this.mesh.updateMatrixWorld(true);
    this.footIK(dt);
    this.recordPivots(dt);
  }

  // Sol sous un point : rayon physique (terrain, rochers, caisses, structures), repli sur la hauteur du terrain
  probeGround(x, y, z, outN) {
    const R = this.RAPIER;
    if (this.physics && R) {
      const ray = new R.Ray({ x, y: y + 0.7, z }, { x: 0, y: -1, z: 0 });
      const hit = this.physics.castRayAndGetNormal(ray, 1.6, true, R.QueryFilterFlags.EXCLUDE_SENSORS, (G_WORLD | G_PROP) << 16 | (G_WORLD | G_PROP));
      if (hit) { outN.set(hit.normal.x, hit.normal.y, hit.normal.z); if (outN.y < 0.35) outN.set(0, 1, 0); return y + 0.7 - hit.timeOfImpact; }
    }
    this.world.normalAt ? this.world.normalAt(x, z, outN).normalize() : outN.set(0, 1, 0);
    return this.world.heightAt(x, z);
  }

  // Pieds adaptés au sol (rig « reverse foot » simplifié) :
  // 1. sonde physique sous chaque cheville ; 2. le bassin descend pour le pied le plus bas ;
  // 3. IK analytique cuisse/tibia (0,45/0,46 m) pour poser l'autre pied sur la marche ou le rocher ;
  // 4. la semelle s'aligne sur la normale du support quand le pied porte, suit l'animation en l'air.
  footIK(dt) {
    dt = dt || 1 / 60;
    const b = this.bones, feet = [SHL, SHR], off = [0, 0], nrm = [_fn0, _fn1];
    const want = this.loco === 'ground' && this.grounded && this.world && this.landT <= 0 ? 1 : 0;
    this.ikW = lerp(this.ikW || 0, want, smooth(10, dt));
    const hv = Math.hypot(this.vel.x, this.vel.z);
    for (let k = 0; k < 2; k++) {
      const ank = _v.setFromMatrixPosition(this.footBones[k].matrixWorld);
      const gy = this.world ? this.probeGround(ank.x, ank.y, ank.z, nrm[k]) : ank.y - ANKLE_Y;
      off[k] = clamp(gy - (ank.y - ANKLE_Y), -0.45, 0.45);
      // pied porteur : proche du sol et pas en phase de lever
      const gap = -off[k];
      this.footPlant[k] = lerp(this.footPlant[k], this.ikW * clamp(1 - (gap - 0.02) / 0.09, 0, 1), smooth(hv > 3 ? 22 : 12, dt));
    }
    if (this.ikW >= 0.02) {
      const low = Math.min(off[0], off[1]);
      const pelvisTarget = clamp(low, -0.32, 0.05) * this.ikW;
      this.ikPelvis = lerp(this.ikPelvis || 0, pelvisTarget, smooth(14, dt));
      b[0].position.y += this.ikPelvis;
      const L1 = 0.45, L2 = 0.46;
      for (let k = 0; k < 2; k++) {
        const lift = clamp((off[k] - this.ikPelvis) * this.ikW, 0, 0.4);
        if (lift < 0.003) continue;
        const th = k ? THR : THL, sh = feet[k];
        _e.setFromQuaternion(b[sh].quaternion, 'YXZ');
        const kneeA = Math.max(0, _e.x);
        const len = Math.sqrt(L1 * L1 + L2 * L2 + 2 * L1 * L2 * Math.cos(kneeA));
        const target = Math.max(0.35, len - lift);
        const kneeB = Math.acos(clamp((target * target - L1 * L1 - L2 * L2) / (2 * L1 * L2), -1, 1));
        const dk = Math.max(0, kneeB - kneeA);
        _q.setFromAxisAngle(_ax.set(1, 0, 0), dk); b[sh].quaternion.premultiply(_q);
        _q.setFromAxisAngle(_ax.set(1, 0, 0), -dk * 0.5); b[th].quaternion.multiply(_q);
      }
    } else this.ikPelvis = 0;
    this.mesh.updateMatrixWorld(true);
    // chevilles : semelle sur la normale du support quand le pied porte ; en l'air, le pied
    // compense 60 % de l'angle du tibia (pas de pointe qui pique) et se tend un peu (toe-off)
    _qY.setFromAxisAngle(UP, this.yaw);
    for (let k = 0; k < 2; k++) {
      const fb = this.footBones[k], sh = b[feet[k]];
      sh.getWorldQuaternion(_qS); _qSi.copy(_qS).invert();
      // orientation monde voulue en appui : lacet du corps incliné sur la normale
      _qN.setFromUnitVectors(UP, nrm[k]);
      _qW.copy(_qN).multiply(_qY);
      _qPlant.copy(_qSi).multiply(_qW); // locale (dans le repère du tibia)
      // en l'air : compenser une partie de l'inclinaison du tibia + légère extension
      _qFree.copy(_qSi).multiply(_qY).slerp(_qId, 0.4);
      _qT2.setFromAxisAngle(_ax.set(1, 0, 0), 0.25 * clamp(hv / 6, 0, 1) * (1 - this.footPlant[k]));
      _qFree.multiply(_qT2);
      const w = this.mode === 'anim' ? this.footPlant[k] : 0;
      _qT2.copy(_qFree).slerp(_qPlant, w);
      if (this.mode !== 'anim') _qT2.identity();
      this.footQ[k].slerp(_qT2, smooth(this.mode === 'anim' ? 26 : 8, dt));
      fb.quaternion.copy(this.footQ[k]);
    }
    this.mesh.updateMatrixWorld(true);
  }

  recordPivots(dt) {
    for (let i = 0; i < N; i++) {
      this.prevPiv[i].copy(this.pivW[i]);
      this.bones[i].matrixWorld.decompose(this.pivW[i], this.qW[i], _v2);
    }
    this.pivDt = dt;
  }

  // ---------------------------------------------------------------------
  // Ragdoll
  // ---------------------------------------------------------------------
  // vel : vitesse héritée ; opts : { strength, impulse (Vector3), at (index segment), spin }
  goRagdoll(vel, opts = {}) {
    // pieds : retour à l'axe du tibia (la cheville du ragdoll est rigide)
    if (this.footBones) for (let k = 0; k < 2; k++) { this.footQ[k].identity(); this.footBones[k].quaternion.identity(); this.footPlant[k] = 0; }
    if (this.mode === 'ragdoll') {
      if (opts.impulse) this.applyRagImpulse(opts.impulse, opts.at ?? CHEST);
      return;
    }
    const R = this.RAPIER, P = this.physics;
    this.mesh.updateMatrixWorld(true);
    this.recordPivots(this.pivDt || 1 / 60);
    this.bodies = []; this.joints = []; this.colliderToSeg.clear();
    const center = _v, invDt = this.pivDt > 0 ? 1 / Math.max(this.pivDt, 1 / 120) : 60;
    for (let i = 0; i < N; i++) {
      const s = SEG[i];
      center.fromArray(s.c).applyQuaternion(this.qW[i]).add(this.pivW[i]);
      const desc = R.RigidBodyDesc.dynamic().setTranslation(center.x, center.y, center.z).setRotation(RQ(this.qW[i]))
        .setLinearDamping(0.08).setAngularDamping(0.9).setCcdEnabled(true).setCanSleep(false);
      // vitesse par membre : vitesse du corps + mouvement de l'animation
      const lv = _v2.copy(this.pivW[i]).sub(this.prevPiv[i]).multiplyScalar(invDt);
      if (lv.lengthSq() > 900 || !isFinite(lv.x)) lv.set(0, 0, 0);
      lv.add(vel || this.vel);
      desc.setLinvel(lv.x, lv.y, lv.z);
      const body = P.createRigidBody(desc);
      let cd;
      const c = s.col;
      if (c.t === 'cap') cd = R.ColliderDesc.capsule(c.hh, c.r);
      else if (c.t === 'capX') cd = R.ColliderDesc.capsule(c.hh, c.r).setRotation(RQ(_q.setFromAxisAngle(_v3.set(0, 0, 1), Math.PI / 2)));
      else if (c.t === 'box') cd = R.ColliderDesc.roundCuboid(c.hx, c.hy, c.hz, c.br);
      else cd = R.ColliderDesc.ball(c.r);
      cd.setMass(s.m).setFriction(0.8).setRestitution(0.12).setCollisionGroups(this.ragGroups)
        .setActiveEvents(R.ActiveEvents.CONTACT_FORCE_EVENTS).setContactForceEventThreshold(s.m * 60);
      const col = P.createCollider(cd, body);
      this.colliderToSeg.set(col.handle, i);
      if (s.foot) {
        const fd = R.ColliderDesc.cuboid(0.05, 0.035, 0.1).setTranslation(0, -0.47 - s.c[1], 0.045).setMass(0.8)
          .setFriction(0.9).setCollisionGroups(this.ragGroups);
        const fc = P.createCollider(fd, body);
        this.colliderToSeg.set(fc.handle, i);
      }
      this.bodies.push(body);
    }
    for (let i = 1; i < N; i++) {
      const s = SEG[i], pi = s.p, jd = JOINT[i];
      const parentBody = this.bodies[pi];
      // ancre : pivot de l'enfant exprimé dans le repère du parent
      const pc = _v.fromArray(SEG[pi].c).applyQuaternion(this.qW[pi]).add(this.pivW[pi]);
      const a1 = _v2.copy(this.pivW[i]).sub(pc).applyQuaternion(_q.copy(this.qW[pi]).invert());
      const a2 = _v3.fromArray(s.c).negate();
      let data;
      if (jd.type === 'hinge') {
        data = R.JointData.revolute(RV(a1), RV(a2), { x: 1, y: 0, z: 0 });
      } else {
        data = R.JointData.spherical(RV(a1), RV(a2));
      }
      const j = P.createImpulseJoint(data, parentBody, this.bodies[i], true);
      if (jd.type === 'hinge') j.setLimits(jd.min, jd.max);
      j.setContactsEnabled(false);
      this.joints.push(j);
    }
    this.mode = 'ragdoll';
    this.ragT = 0; this.ragStill = 0; this.ragMaxSpeed = (vel || this.vel).length(); this.bounces = 0;
    this.ragStrength = opts.strength ?? 0.35;
    this.ragAir = true;
    this.activeCol.setEnabled(false);
    if (opts.impulse) this.applyRagImpulse(opts.impulse, opts.at ?? CHEST);
    if (opts.spin) for (const b of this.bodies) b.applyTorqueImpulse(RV(opts.spin), true);
    this.loco = 'air';
  }

  applyRagImpulse(imp, at) {
    if (!this.bodies) return;
    // impulsion répartie : la majeure partie sur le segment touché, le reste sur le corps
    const main = this.bodies[at];
    main.applyImpulse({ x: imp.x * 0.45, y: imp.y * 0.45, z: imp.z * 0.45 }, true);
    for (let i = 0; i < N; i++) {
      const k = 0.55 * SEG[i].m / 74;
      this.bodies[i].applyImpulse({ x: imp.x * k, y: imp.y * k, z: imp.z * k }, true);
    }
  }

  ragdollVelocity(out) {
    if (!this.bodies) return out.set(0, 0, 0);
    const v = this.bodies[PELVIS].linvel();
    return out.set(v.x, v.y, v.z);
  }

  // Appelé avant chaque pas physique : muscles actifs + limites + flottaison
  prePhysics(dt) {
    if (this.mode !== 'ragdoll' || !this.bodies) return;
    const t = this.ragT;
    const pel = this.bodies[PELVIS].translation();
    const ground = this.world ? this.world.heightAt(pel.x, pel.z) : 0;
    const h = pel.y - ground;
    this.ragAir = h > 1.4;
    braceTargets(this.ragTargets, t * 1.0, this.ragAir && !this.held);
    const strength = this.held ? 0.18 : this.ragStrength;
    for (let i = 0; i < N; i++) {
      _e.set(this.ragTargets[i * 3], this.ragTargets[i * 3 + 1], this.ragTargets[i * 3 + 2], 'YXZ');
      this.ragTargetQ[i].setFromEuler(_e);
    }
    const qp = _q, qc = _q2, qe = _q3;
    for (let i = 1; i < N; i++) {
      const s = SEG[i], pb = this.bodies[s.p], cb = this.bodies[i];
      const rp = pb.rotation(), rc = cb.rotation();
      qp.set(rp.x, rp.y, rp.z, rp.w); qc.set(rc.x, rc.y, rc.z, rc.w);
      // erreur = cible_monde * courant^-1
      qe.copy(qp).multiply(this.ragTargetQ[i]).multiply(_qInv.copy(qc).invert());
      if (qe.w < 0) { qe.x = -qe.x; qe.y = -qe.y; qe.z = -qe.z; qe.w = -qe.w; }
      const sinHalf = Math.sqrt(qe.x * qe.x + qe.y * qe.y + qe.z * qe.z);
      const ang = 2 * Math.atan2(sinHalf, qe.w);
      const wp = pb.angvel(), wc = cb.angvel();
      const I = INERTIA[i];
      const kp = strength * 420 * I, kd = Math.min(strength * 26 + 4, 28) * I;
      let tx = 0, ty = 0, tz = 0;
      if (sinHalf > 1e-5) { const k = kp * ang / sinHalf; tx = qe.x * k; ty = qe.y * k; tz = qe.z * k; }
      tx -= (wc.x - wp.x) * kd; ty -= (wc.y - wp.y) * kd; tz -= (wc.z - wp.z) * kd;
      // limites douces des rotules (swing/twist) pour éviter les poses impossibles
      const jd = JOINT[i];
      if (jd.type === 'ball') {
        _qRel.copy(qp).invert().multiply(qc);
        const axis = AXIS_UP.has(i) ? _ax.set(0, 1, 0) : _ax.set(0, -1, 0);
        _v.copy(axis).applyQuaternion(_qRel); // axe de l'enfant dans le repère parent
        const swing = Math.acos(clamp(_v.dot(axis), -1, 1));
        if (swing > jd.swing) {
          _v2.crossVectors(_v, axis); // axe de retour, repère parent
          const l = _v2.length();
          if (l > 1e-5) {
            _v2.multiplyScalar(1 / l).applyQuaternion(qp);
            const k = (swing - jd.swing) * 900 * I;
            tx += _v2.x * k; ty += _v2.y * k; tz += _v2.z * k;
          }
        }
        // torsion autour de l'axe du segment
        const tw = 2 * Math.atan2(_qRel.y, _qRel.w);
        const twist = Math.atan2(Math.sin(tw), Math.cos(tw));
        if (Math.abs(twist) > jd.twist) {
          _v2.set(0, 1, 0).applyQuaternion(qc);
          const k = -(twist - Math.sign(twist) * jd.twist) * 500 * I;
          tx += _v2.x * k; ty += _v2.y * k; tz += _v2.z * k;
        }
      }
      // limite le couple pour rester stable
      const tm = Math.hypot(tx, ty, tz), tMax = 2600 * I + 30;
      if (tm > tMax) { const k = tMax / tm; tx *= k; ty *= k; tz *= k; }
      cb.applyTorqueImpulse({ x: tx * dt, y: ty * dt, z: tz * dt }, true);
      pb.applyTorqueImpulse({ x: -tx * dt, y: -ty * dt, z: -tz * dt }, true);
    }
    // flottaison dans le lac
    if (this.world && this.world.waterLevel !== undefined) {
      for (let i = 0; i < N; i++) {
        const b = this.bodies[i], p = b.translation();
        if (p.y < this.world.waterLevel && this.world.waterAt(p.x, p.z)) {
          const sub = clamp((this.world.waterLevel - p.y) / 0.3, 0, 1);
          const lv = b.linvel();
          const m = SEG[i].m;
          b.applyImpulse({ x: -lv.x * 2.5 * m * dt * sub, y: (GRAVITY * 1.15 * sub - lv.y * 3) * m * dt, z: -lv.z * 2.5 * m * dt * sub }, true);
          this.inWater = true;
        }
      }
    }
  }

  // Après le pas physique (temps simulé) : suivi de l'état du ragdoll
  postPhysics(dt) {
    if (this.mode !== 'ragdoll') return;
    this.ragT += dt;
    const v = this.bodies[PELVIS].linvel(), vc = this.bodies[CHEST].linvel();
    const sp = Math.max(Math.hypot(v.x, v.y, v.z), Math.hypot(vc.x, vc.y, vc.z));
    this.ragSpeed = sp;
    if (this.held) { this.ragStill = 0; return; }
    // la tenue musculaire diminue quand le corps se pose : il « s'écroule » puis reste inerte
    const target = this.ragAir ? 0.55 : sp > 3 ? 0.4 : 0.12;
    this.ragStrength = lerp(this.ragStrength, target, smooth(2.5, dt));
    if (sp < 0.55 && !this.ragAir) this.ragStill += dt; else this.ragStill = Math.max(0, this.ragStill - dt * 0.5);
    // sécurité : sous le terrain -> on replace
    const p = this.bodies[PELVIS].translation();
    if (this.world) {
      const g = this.world.heightAt(p.x, p.z);
      if (!isFinite(p.y) || p.y < g - 3) this.forceRecover(true);
    }
  }

  readyToRecover() {
    return this.mode === 'ragdoll' && !this.held && (this.ragStill > 0.55 || (this.ragT > 7 && this.ragSpeed < 2.5));
  }

  // Lit les corps physiques et place le squelette (mode ragdoll)
  syncFromRagdoll() {
    const b = this.bones;
    for (let i = 0; i < N; i++) {
      const body = this.bodies[i], t = body.translation(), r = body.rotation();
      this.qW[i].set(r.x, r.y, r.z, r.w);
      this.pivW[i].fromArray(SEG[i].c).applyQuaternion(this.qW[i]).negate().add(_v.set(t.x, t.y, t.z));
    }
    b[0].position.copy(this.pivW[0]); b[0].quaternion.copy(this.qW[0]);
    for (let i = 1; i < N; i++) {
      const p = SEG[i].p;
      _q.copy(this.qW[p]).invert();
      b[i].quaternion.copy(_q).multiply(this.qW[i]);
      b[i].position.copy(this.pivW[i]).sub(this.pivW[p]).applyQuaternion(_q);
    }
    this.mesh.updateMatrixWorld(true);
    // la capsule suit le bassin (pour la caméra et l'IA)
    this.pos.copy(this.pivW[0]);
  }

  destroyRagdoll() {
    if (!this.bodies) return;
    for (const j of this.joints) this.physics.removeImpulseJoint(j, true);
    for (const b of this.bodies) this.physics.removeRigidBody(b);
    this.bodies = null; this.joints = null; this.colliderToSeg.clear();
  }

  // Passe au relevé depuis la pose exacte au sol
  forceRecover(emergency = false) {
    if (this.mode !== 'ragdoll') return;
    this.syncFromRagdoll();
    const pel = this.pivW[PELVIS];
    // orientation : ventre vers le sol ?
    const chestFwd = _v.set(0, 0, 1).applyQuaternion(this.qW[CHEST]);
    const prone = chestFwd.y < 0;
    const headDir = _v2.copy(this.pivW[HEAD]).sub(pel); headDir.y = 0;
    if (headDir.lengthSq() < 1e-4) headDir.set(0, 0, 1);
    headDir.normalize();
    const yaw = prone ? Math.atan2(headDir.x, headDir.z) : Math.atan2(-headDir.x, -headDir.z);
    let gy = this.world ? this.world.heightAt(pel.x, pel.z) : 0;
    // sol réel sous le bassin (structure, caisse...)
    const hit = this.physics.castRay(new this.RAPIER.Ray({ x: pel.x, y: pel.y + 1.5, z: pel.z }, { x: 0, y: -1, z: 0 }), 6, true,
      this.RAPIER.QueryFilterFlags.EXCLUDE_DYNAMIC, (G_WORLD << 16) | G_WORLD);
    if (hit) gy = Math.max(gy, pel.y + 1.5 - hit.timeOfImpact);
    if (emergency) gy = this.world ? this.world.heightAt(pel.x, pel.z) : 0;
    const startLocal = this.bones.map((b) => b.quaternion.clone());
    const startRoot = this.qW[PELVIS].clone();
    const startPos = pel.clone();
    this.destroyRagdoll();
    this.mode = 'getup';
    this.getup = {
      t: 0, keys: prone ? GETUP_PRONE : GETUP_SUPINE, yaw, gy, x: pel.x, z: pel.z,
      startLocal, startRoot, startPos,
    };
    this.yaw = yaw;
    this.vel.set(0, 0, 0);
    this.inWater = false;
  }

  updateGetup(dt) {
    const g = this.getup;
    g.t += dt;
    const keys = g.keys;
    const end = keys[keys.length - 1].t;
    const b = this.bones;
    // trouve l'intervalle courant
    let k1 = 0;
    while (k1 < keys.length && keys[k1].t < g.t) k1++;
    const qYaw = _q3.setFromAxisAngle(UP, g.yaw);
    const poseQ = (key, i, out) => {
      if (i === PELVIS) return out.identity();
      const p = key.pose && key.pose[i];
      if (!p) { _e.set(this.idleE(i, 0), this.idleE(i, 1), this.idleE(i, 2), 'YXZ'); return out.setFromEuler(_e); }
      _e.set(p[0], p[1], p[2], 'YXZ'); return out.setFromEuler(_e);
    };
    const rootQ = (key, out) => out.copy(qYaw).multiply(_qT.setFromAxisAngle(_ax.set(1, 0, 0), key.pitch));
    let u, A = null, B;
    if (k1 >= keys.length) { B = keys[keys.length - 1]; u = 1; A = B; }
    else { B = keys[k1]; A = k1 > 0 ? keys[k1 - 1] : null; const t0 = A ? A.t : 0; u = smoothstep(0, 1, (g.t - t0) / (B.t - t0)); }
    // racine
    if (!A) { rootQ(B, _qA); b[0].quaternion.copy(g.startRoot).slerp(_qA, u); }
    else { rootQ(A, _qA); rootQ(B, _qB); b[0].quaternion.copy(_qA).slerp(_qB, u); }
    const hA = A ? A.h : null, hB = B.h;
    const y = A ? lerp(hA, hB, u) + g.gy : lerp(g.startPos.y, g.gy + hB, u);
    b[0].position.set(g.x, y, g.z);
    for (let i = 1; i < N; i++) {
      if (!A) { poseQ(B, i, _qB); b[i].quaternion.copy(g.startLocal[i]).slerp(_qB, u); }
      else { poseQ(A, i, _qA); poseQ(B, i, _qB); b[i].quaternion.copy(_qA).slerp(_qB, u); }
      b[i].position.copy(this.restLocal[i]);
    }
    this.mesh.updateMatrixWorld(true);
    this.recordPivots(dt);
    if (g.t >= end) this.finishGetup();
  }

  idleE(i, j) { return IDLE[i * 3 + j]; }

  // Reprise de contrôle en plein vol (sans relevé au sol)
  recoverToFlight() {
    if (this.mode !== 'ragdoll') return false;
    this.syncFromRagdoll();
    const v = this.ragdollVelocity(new THREE.Vector3());
    const pel = this.pivW[PELVIS].clone();
    // conserve la pose actuelle comme point de départ du mélange
    for (let i = 1; i < N; i++) {
      _e.setFromQuaternion(this.bones[i].quaternion, 'YXZ');
      this.cur[i * 3] = _e.x; this.cur[i * 3 + 1] = _e.y; this.cur[i * 3 + 2] = _e.z;
    }
    this.cur[0] = this.cur[1] = this.cur[2] = 0;
    this.destroyRagdoll();
    this.mode = 'anim'; this.loco = 'fly';
    _e.setFromQuaternion(this.qW[PELVIS], 'YXZ');
    this.yaw = _e.y; this.bodyPitch = clamp(_e.x, -1.5, 1.5); this.bodyRoll = 0;
    this.setFlightCollider(true);
    this.activeCol.setEnabled(true);
    this.teleport(pel);
    this.vel.copy(v).multiplyScalar(0.4);
    return true;
  }

  finishGetup() {
    const g = this.getup;
    this.mode = 'anim';
    this.getup = null;
    this.bodyPitch = 0; this.bodyRoll = 0;
    this.loco = 'ground';
    this.cur.set(IDLE); this.pelvisY = 0;
    const p = _v.set(g.x, g.gy + 0.9 + 0.02, g.z);
    this.teleport(p);
    this.setFlightCollider(false);
    this.activeCol.setEnabled(true);
    if (this.cape) this.cape.inited = this.cape.inited; // la cape reste continue
  }

  // ---------------------------------------------------------------------
  // Mise à jour par image (après la physique)
  // ---------------------------------------------------------------------
  updateVisual(dt, simT) {
    if (this.mode === 'anim') { this.updatePose(dt); this.syncSkeleton(dt); }
    else if (this.mode === 'ragdoll') this.syncFromRagdoll();
    else if (this.mode === 'getup') this.updateGetup(dt);
    if (this.cape && this.capeEnabled) {
      const chest = this.bones[CHEST].matrixWorld;
      const c = this._capeCols;
      const pel = this.pivW[PELVIS], ch = this.pivW[CHEST];
      _v.set(0, 0.22, 0).applyQuaternion(this.qW[CHEST]).add(ch);
      c[0] = _v.x; c[1] = _v.y; c[2] = _v.z; c[3] = 0.2;
      _v.set(0, 0.05, 0).applyQuaternion(this.qW[PELVIS]).add(pel);
      c[4] = _v.x; c[5] = _v.y; c[6] = _v.z; c[7] = 0.17;
      for (let k = 0; k < 2; k++) {
        const th = k ? THR : THL;
        _v.set(0, -0.22, 0).applyQuaternion(this.qW[th]).add(this.pivW[th]);
        c[8 + k * 4] = _v.x; c[9 + k * 4] = _v.y; c[10 + k * 4] = _v.z; c[11 + k * 4] = 0.11;
      }
      _v.set(0, 0.14, 0).applyQuaternion(this.qW[HEAD]).add(this.pivW[HEAD]);
      c[16] = _v.x; c[17] = _v.y; c[18] = _v.z; c[19] = 0.14;
      const vel = this.mode === 'ragdoll' ? this.ragdollVelocity(_v2) : this.mode === 'getup' ? _v2.set(0, 0, 0) : _v2.copy(this.vel);
      this.cape.step(dt, chest, vel, c, (x, z) => (this.world ? this.world.heightAt(x, z) : 0), simT);
    }
  }

  dispose() {
    this.destroyRagdoll();
    this.physics.removeRigidBody(this.kBody);
    this.physics.removeCharacterController(this.ctrl);
    this.scene.remove(this.mesh);
    if (this.cape) this.cape.dispose(this.scene);
  }
}

const _qInv = new THREE.Quaternion(), _qRel = new THREE.Quaternion(), _qT = new THREE.Quaternion();
const _qA = new THREE.Quaternion(), _qB = new THREE.Quaternion();
const _ax = new THREE.Vector3();
const _fn0 = new THREE.Vector3(0, 1, 0), _fn1 = new THREE.Vector3(0, 1, 0);
const _qY = new THREE.Quaternion(), _qS = new THREE.Quaternion(), _qSi = new THREE.Quaternion(), _qN = new THREE.Quaternion();
const _qW = new THREE.Quaternion(), _qPlant = new THREE.Quaternion(), _qFree = new THREE.Quaternion(), _qT2 = new THREE.Quaternion(), _qId = new THREE.Quaternion();
// Pose de repos debout (fin du relevé)
const IDLE = new Float32Array(N * 3);
S(IDLE, UAL, 0.05, 0, 0.12); S(IDLE, LAL, -0.25); S(IDLE, UAR, 0.05, 0, -0.12); S(IDLE, LAR, -0.25);
S(IDLE, THL, -0.04, 0, 0.04); S(IDLE, SHL, 0.08); S(IDLE, THR, -0.04, 0, -0.04); S(IDLE, SHR, 0.08); S(IDLE, CHEST, 0.02);
void Q_IDENT; void _m;
