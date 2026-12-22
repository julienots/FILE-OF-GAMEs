"""Animations des habitants : captures CMU recalées sur le squelette allégé, bouclées, pieds verrouillés au sol.
Usage : python make_human_anims.py DEPOT_CMU SORTIE.json   (DEPOT_CMU : dépôt git cgspeed 2010, lu par « git show »)
Repère du jeu : y en haut, le personnage regarde vers -Z, sa droite est +X. Tous les os ont un repos sans rotation."""
import sys, os, json, subprocess, tempfile, math
import numpy as np
from scipy.spatial.transform import Rotation as Ro, Slerp
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from bvh import Bvh
SK = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "humans", "skeleton.json")))
BONES = [b for b in SK["bones"] if b not in ("jaw", "lids")]; BI = {b: i for i, b in enumerate(BONES)}
PAR = [BI.get(SK["parent"][b], -1) for b in BONES]; HEAD = np.array([SK["head"][b] for b in BONES]); TAIL = np.array([SK["tail"][b] for b in BONES])
OFF = np.array([HEAD[i] - (HEAD[p] if p >= 0 else 0) for i, p in enumerate(PAR)]); HIP = HEAD[0][1]
SRC = {"pelvis": "Hips", "spine_01": "LowerBack", "spine_02": "Spine", "spine_03": "Spine1", "neck_01": "Neck1", "head": "Head"}
for s, L in (("l", "Left"), ("r", "Right")):
    for a, b in (("clavicle", "Shoulder"), ("upperarm", "Arm"), ("lowerarm", "ForeArm"), ("hand", "Hand"), ("thigh", "UpLeg"), ("calf", "Leg"), ("foot", "Foot"), ("ball", "ToeBase")): SRC[a + "_" + s] = L + b
S = np.diag([-1., 1., -1.]); FPS = 30
unit = lambda v: v / max(1e-9, np.linalg.norm(v))
def align(a, b):
    a, b = unit(a), unit(b); v = np.cross(a, b); c = a @ b
    if c < -.9999: return Ro.from_euler("y", 180, degrees=True).as_matrix()
    K = np.array([[0, -v[2], v[1]], [v[2], 0, -v[0]], [-v[1], v[0], 0]]); return np.eye(3) + K + K @ K / (1 + c)
def rx(a): return Ro.from_euler("x", a, degrees=True).as_matrix()
def ry(a): return Ro.from_euler("y", a, degrees=True).as_matrix()
def rz(a): return Ro.from_euler("z", a, degrees=True).as_matrix()
def qmix(A, B, w):
    """Interpole deux rotations (matrices ...x3x3), w scalaire ou par image."""
    sh = A.shape; a = Ro.from_matrix(A.reshape(-1, 3, 3)); b = Ro.from_matrix(B.reshape(-1, 3, 3)); w = np.broadcast_to(np.asarray(w, float).reshape((-1,) + (1,) * (len(sh) - 3)) if np.ndim(w) else w, sh[:-2]).reshape(-1)
    return (a * Ro.from_rotvec((a.inv() * b).as_rotvec() * w[:, None])).as_matrix().reshape(sh)

class Clip:
    """G : rotations monde par image et par os ; root : position du bassin (m, squelette de référence)."""
    def __init__(s, G, root): s.G, s.root = G, root
    n = property(lambda s: len(s.G))
    def local(s):
        L = s.G.copy()
        for i, p in enumerate(PAR):
            if p >= 0: L[:, i] = np.einsum("nji,njk->nik", s.G[:, p], s.G[:, i])
        return L
    @staticmethod
    def of(L, root):
        G = L.copy()
        for i, p in enumerate(PAR):
            if p >= 0: G[:, i] = G[:, p] @ L[:, i]
        return Clip(G, root.copy())
    def pos(s, tail=False):
        P = np.zeros((s.n, len(BONES), 3)); P[:, 0] = s.root
        for i, p in enumerate(PAR):
            if p >= 0: P[:, i] = P[:, p] + s.G[:, p] @ OFF[i]
        return P if not tail else P + np.einsum("nbij,bj->nbi", s.G, TAIL - HEAD)
    def cut(s, a, b): return Clip(s.G[a:b].copy(), s.root[a:b].copy())
    def turn(s, deg):
        R = ry(deg); return Clip(R @ s.G, s.root @ R.T)
    def copy(s): return Clip(s.G.copy(), s.root.copy())

CMU = None; _cache = {}
def load(name, a=0., b=None, face=True, grav=True):
    """Extrait [a, b] secondes d'une capture, recalé, ramené à 30 images/s, orienté vers -Z au départ."""
    if name not in _cache:
        s_ = int(name.split("_")[0]); raw = subprocess.run(["git", "-C", CMU, "show", "HEAD:data/%03d/%s.bvh" % (s_, name)], capture_output=True, check=True).stdout
        with tempfile.NamedTemporaryFile("wb", suffix=".bvh", delete=False) as f: f.write(raw)
        _cache[name] = Bvh(f.name); os.unlink(f.name)
    m = _cache[name]; st = max(1, round(1 / FPS / m.dt)); i0 = max(1, int(a / m.dt)); i1 = min(m.n, int(b / m.dt)) if b else m.n; ix = np.arange(i0, i1, st)
    G = np.zeros((len(ix), len(BONES), 3, 3)); T0 = m.R[0]; tp = {k: m.P[0, j] for k, j in m.index.items()}
    for i, bn in enumerate(BONES):
        if bn not in SRC: continue
        j = m.index[SRC[bn]]; D = S @ m.R[ix, j] @ T0[j].T @ S.T; A = np.eye(3); k = bn[:-2]
        ch = {"upperarm": "ForeArm", "lowerarm": "Hand", "thigh": "Leg", "calf": "Foot"}.get(k)
        if ch:
            L = "Left" if bn.endswith("_l") else "Right"; A = align(TAIL[i] - HEAD[i], S @ (tp[L + ch] - tp[SRC[bn]]))
        elif k == "hand": A = G_A[bn[-1]]
        elif k == "foot":
            L = "Left" if bn.endswith("_l") else "Right"; d = S @ (tp[L + "ToeBase"] - tp[L + "Foot"]); e = TAIL[i] - HEAD[i]; A = align(np.array([e[0], 0, e[2]]), np.array([d[0], 0, d[2]]))
        elif k == "ball": A = G_F[bn[-1]]
        if k == "lowerarm": G_A[bn[-1]] = A
        if k == "foot": G_F[bn[-1]] = A
        G[:, i] = D @ A
    for s_ in "lr":
        for f in ("fingers_a_", "fingers_b_", "thumb_"): G[:, BI[f + s_]] = G[:, BI[SK["parent"][f + s_]]]
    hs = tp["Hips"][1] - min(tp["LeftToeBase"][1], tp["RightToeBase"][1]); legs = np.linalg.norm(tp["LeftLeg"] - tp["LeftUpLeg"]) + np.linalg.norm(tp["LeftFoot"] - tp["LeftLeg"])
    mine = np.linalg.norm(TAIL[BI["thigh_l"]] - HEAD[BI["thigh_l"]]) + np.linalg.norm(TAIL[BI["calf_l"]] - HEAD[BI["calf_l"]])
    c = Clip(G, m.P[ix, 0] @ S.T * (mine / legs))
    if face:
        f = c.G[: max(1, min(8, c.n)), 0] @ np.array([0, 0, -1.]); f = f.mean(0); c = c.turn(math.degrees(math.atan2(f[0], -f[2])))
    c.root[:, [0, 2]] -= c.root[0, [0, 2]]; relax(c); return c
G_A, G_F = {}, {}

def relax(c, a=22., b=30., t=10.):
    """Main au repos : doigts à demi fermés."""
    curl(c, "l", a, b, t); curl(c, "r", a, b, t); return c
def curl(c, s, a, b, t):
    # Axe de flexion : travers de la paume (pouce -> auriculaire) dans le repère de repos.
    h = BI["hand_" + s]; fa, fb, th = BI["fingers_a_" + s], BI["fingers_b_" + s], BI["thumb_" + s]; d = unit(TAIL[h] - HEAD[h]); u = unit(TAIL[th] - HEAD[h]); pn = unit(np.cross(d, u)) * (1 if s == "l" else -1)
    # pn = normale de la paume, côté intérieur ; axe = d x pn
    ax = unit(np.cross(d, pn)); R = lambda q: Ro.from_rotvec(ax * math.radians(q)).as_matrix()
    c.G[:, fa] = c.G[:, h] @ R(a); c.G[:, fb] = c.G[:, h] @ R(a + b); c.G[:, th] = c.G[:, h] @ Ro.from_rotvec(ax * math.radians(t)).as_matrix(); return c

def smooth(c, k=3):
    L = c.local(); q = Ro.from_matrix(L.reshape(-1, 3, 3)).as_quat().reshape(c.n, -1, 4)
    for i in range(1, c.n): q[i] *= np.sign((q[i] * q[i - 1]).sum(-1, keepdims=True) + 1e-12)
    w = np.hanning(2 * k + 3)[1:-1]; w /= w.sum(); pad = lambda x: np.concatenate([x[:1]] * k + [x] + [x[-1:]] * k)
    q2 = np.apply_along_axis(lambda x: np.convolve(x, w, "valid"), 0, pad(q)); r = np.apply_along_axis(lambda x: np.convolve(x, w, "valid"), 0, pad(c.root))
    return Clip.of(Ro.from_quat(q2.reshape(-1, 4)).as_matrix().reshape(L.shape), r)

def loop(c, fade=None, travel=False):
    """Referme la boucle : l'écart entre la fin et le début est réparti sur les dernières images. travel : garde l'avance."""
    n = c.n - 1; L = c.local(); fade = fade or n; w = np.clip((np.arange(n + 1) - (n - fade)) / fade, 0, 1); w = w * w * (3 - 2 * w); err = Ro.from_matrix(L[-1]).inv() * Ro.from_matrix(L[0]); rv = err.as_rotvec()
    for i in range(n + 1): L[i] = (Ro.from_matrix(L[i]) * Ro.from_rotvec(rv * w[i])).as_matrix()
    r = c.root.copy(); d = r[0] - r[-1]
    if travel: d = d * [1, 1, 0]
    r += d * w[:, None]; return Clip.of(L[:n + 1], r)

def pingpong(c):
    """Aller-retour adouci : pour les attitudes presque immobiles."""
    n = c.n; m = np.concatenate([np.arange(n), np.arange(n - 2, -1, -1)]); return Clip(c.G[m], c.root[m])

def mixclip(lo, up, bones=None):
    """Bas du corps de lo, haut du corps de up (rotations locales), sur la durée de up."""
    n = up.n; ix = np.arange(n) % lo.n; L = lo.local()[ix]; U = up.local(); bones = bones or [b for b in BONES if not any(k in b for k in ("pelvis", "thigh", "calf", "foot", "ball"))]
    for b in bones: L[:, BI[b]] = U[:, BI[b]]
    return Clip.of(L, lo.root[ix])

def ik(c, up, lo, end, target, pole=None, w=1.):
    """Deux os : place l'extrémité « end » (poignet ou cheville) sur target, en gardant le plan du coude ou du genou."""
    P = c.pos(); a, b, e = BI[up], BI[lo], BI[end]; W = np.broadcast_to(w, c.n)
    for i in range(c.n):
        if W[i] < 1e-3: continue
        t = P[i, e] * (1 - W[i]) + target[i] * W[i]; A, B, E = P[i, a], P[i, b], P[i, e]; l1, l2 = np.linalg.norm(B - A), np.linalg.norm(E - B); d = t - A; D = np.clip(np.linalg.norm(d), abs(l1 - l2) + 1e-3, l1 + l2 - 1e-3); d = unit(d)
        k = (B - A) if pole is None else pole[i] - A; k = k - d * (k @ d); k = unit(k) if np.linalg.norm(k) > 1e-5 else unit(np.cross(d, [1, 0, 0])); x = (l1 * l1 - l2 * l2 + D * D) / (2 * D); h = math.sqrt(max(0, l1 * l1 - x * x)); NB = A + d * x + k * h; NE = A + d * D
        Ra = align(B - A, NB - A); H = c.G[i, e].copy(); c.G[i, a] = Ra @ c.G[i, a]; Bv = c.G[i, a] @ OFF[b]; r = Ra @ c.G[i, b]; cur = r @ OFF[e]; c.G[i, b] = align(cur, NE - (A + Bv)) @ r; c.G[i, e] = H
    return c

def fix_children(c, before):
    """Après ik : doigts et orteils suivent leur parent (rotations locales d'avant)."""
    G = c.G
    for s in "lr":
        for b in ("fingers_a_", "fingers_b_", "thumb_", "ball_"):
            i = BI[b + s]; G[:, i] = G[:, PAR[i]] @ before[:, i]
    return c

SOLE = {s: [("foot_" + s, np.array([HEAD[BI["foot_" + s]][0], .0, HEAD[BI["foot_" + s]][2] + .045])), ("ball_" + s, np.array([HEAD[BI["ball_" + s]][0], .0, HEAD[BI["ball_" + s]][2]])), ("ball_" + s, np.array([TAIL[BI["ball_" + s]][0], .0, TAIL[BI["ball_" + s]][2]]))] for s in "lr"}
def soles(c):
    """Talon, plante et pointe de chaque pied : (n, 6, 3)."""
    P = c.pos(); return np.stack([P[:, BI[b]] + c.G[:, BI[b]] @ (p - HEAD[BI[b]]) for s in "lr" for b, p in SOLE[s]], 1)

def ground(c, mode="min"):
    """Pose le point le plus bas des semelles à y = 0 (par image, lissé, ou globalement)."""
    y = soles(c)[..., 1].min(1)
    c.root[:, 1] -= np.percentile(y, 10) if mode == "clip" else np.convolve(np.pad(y, 4, "edge"), np.ones(9) / 9, "valid"); return c

def stay(c):
    """Clip sur place : les pieds sont cloués à leur position moyenne, à plat."""
    before = c.local(); X = soles(c)
    for k, s in enumerate("lr"):
        f = BI["foot_" + s]; P = c.pos(); an = P[:, f]; m = np.median(an, 0); m[1] = HEAD[f][1]
        # Pied à plat, cap moyen.
        d = (c.G[:, f] @ (TAIL[f] - HEAD[f])).mean(0); e = TAIL[f] - HEAD[f]; yaw = align(np.array([e[0], 0, e[2]]), np.array([d[0], 0, d[2]])); c.G[:, f] = yaw; ik(c, "thigh_" + s, "calf_" + s, "foot_" + s, np.tile(m, (c.n, 1))); c.G[:, f] = yaw; c.G[:, BI["ball_" + s]] = yaw; before[:, BI["ball_" + s]] = np.eye(3)
    return fix_children(c, before)

def gait(c, speed=None):
    """Marche ou course : boucle d'un cycle exact, pieds d'appui en translation constante, clip sur place."""
    X = soles(c); v = (c.root[-1, 2] - c.root[0, 2]) / (c.n - 1); y = X[..., 1]; vz = np.gradient(X[..., 2], axis=0); before = c.local(); n = c.n
    adv = -v
    for k, s in enumerate("lr"):
        f = BI["foot_" + s]; con = np.zeros(n, bool); low = y[:, 3 * k:3 * k + 3].min(1); sp = np.abs(vz[:, 3 * k:3 * k + 3]).min(1); con = (low < low.min() + .035) & (sp < adv * .45)
        for _ in range(2): con = con & (np.roll(con, 1) | np.roll(con, -1))
        s_ = [i for i in range(n) if con[i]]; runs = []
        for i in s_:
            if runs and i == runs[-1][-1] + 1: runs[-1].append(i)
            else: runs.append([i])
        P = c.pos(); an = P[:, f].copy(); W = np.zeros(n); T = an.copy()
        for r in runs:
            if len(r) < 3: continue
            # Le point fixe est la plante ; la cheville tourne autour.
            b = BI["ball_" + s]; B = P[:, b]; ref = B[r].mean(0); 
            for q in range(r[0] - 5, r[-1] + 6):
                g = q % n; sh = 0 if 0 <= q < n else (c.root[-1] - c.root[0]) * (1 if q < 0 else -1); w = 1. if r[0] <= q <= r[-1] else .5 + .5 * math.cos(math.pi * min(abs(q - r[0]), abs(q - r[-1])) / 6)
                if w > W[g]: W[g] = w; T[g] = an[g] + np.array([ref[0] - B[g][0], 0, ref[2] - B[g][2]]) + sh
        ik(c, "thigh_" + s, "calf_" + s, "foot_" + s, T, w=W)
    fix_children(c, before); t = np.arange(n)[:, None]; c.root = c.root - t * np.array([0, 0, v]); 
    ys = soles(c)[..., 1]; c.root[:, 1] -= np.percentile(ys.min(1), 25)
    # Aucun pied sous le sol : relevé en douceur.
    before = c.local()
    for k, s in enumerate("lr"):
        lo = np.minimum(soles(c)[:, 3 * k:3 * k + 3, 1].min(1), 0); P = c.pos()[:, BI["foot_" + s]]; ik(c, "thigh_" + s, "calf_" + s, "foot_" + s, P - lo[:, None] * [0, 1, 0])
    fix_children(c, before); c.speed = adv * FPS; return c

def cycle(c, lo, hi):
    """Meilleur cycle [i, i + période] : période entre lo et hi secondes, pose la plus proche."""
    L = c.local(); keep = [i for i in range(len(BONES)) if "finger" not in BONES[i] and "thumb" not in BONES[i] and i]; best = (9e9, 0, 0)
    for p in range(int(lo * FPS), int(hi * FPS) + 1):
        for i in range(0, c.n - p - 1):
            d = np.linalg.norm(L[i][keep] - L[i + p][keep], axis=(1, 2)); d2 = np.linalg.norm((L[i + 1][keep] - L[i][keep]) - (L[i + p + 1][keep] - L[i + p][keep]), axis=(1, 2)); e = (d ** 2).mean() + 4 * (d2 ** 2).mean() + 4 * (c.root[i, 1] - c.root[i + p, 1]) ** 2
            if e < best[0]: best = (e, i, p)
    e, i, p = best; print("   cycle %.2f s à %.2f s, écart %.3f" % (p / FPS, i / FPS, e)); return c.cut(i, i + p + 1)

def straighten(c):
    """Supprime la dérive de cap et le déport latéral d'une marche."""
    d = c.root[-1] - c.root[0]; c = c.turn(math.degrees(math.atan2(d[0], -d[2]))); t = np.linspace(0, 1, c.n); c.root[:, 0] -= c.root[0, 0] + t * (c.root[-1, 0] - c.root[0, 0]); return c

def lean(c, bones, m):
    """Ajoute une rotation (repère du corps) à des os ; les enfants suivent."""
    L = c.local()
    for b, r in zip(bones, m): L[:, BI[b]] = L[:, BI[b]] @ r
    return Clip.of(L, c.root)

def hand_to(c, s, wrist, pole, rot=None, w=1.):
    before = c.local(); W = np.broadcast_to(np.asarray(wrist, float), (c.n, 3)); PO = np.broadcast_to(np.asarray(pole, float), (c.n, 3)); ik(c, "upperarm_" + s, "lowerarm_" + s, "hand_" + s, W, PO, w); h = BI["hand_" + s]
    if rot is not None: c.G[:, h] = qmix(c.G[:, h], np.broadcast_to(rot, (c.n, 3, 3)), w)
    else: c.G[:, h] = c.G[:, BI["lowerarm_" + s]] @ before[:, h]
    return fix_children(c, before)
def palm(s, fwd, down):
    """Orientation de la main : doigts vers fwd, paume vers down."""
    h = BI["hand_" + s]; d = unit(TAIL[h] - HEAD[h]); u = unit(TAIL[BI["thumb_" + s]] - HEAD[h]); pn = unit(np.cross(d, u)) * (1 if s == "l" else -1); A = np.stack([d, pn, np.cross(d, pn)], 1); f = unit(np.asarray(fwd, float)); dn = np.asarray(down, float); dn = unit(dn - f * (f @ dn)); B = np.stack([f, dn, np.cross(f, dn)], 1); return B @ A.T

def held(name, a, b, sec=4.):
    return pingpong(smooth(load(name, a, b), 4))
def center(c, at="pelvis"):
    P = c.pos(); q = {"pelvis": P[:, 0]}.get(at, P[:, BI[at] if at in BI else 0]).mean(0); c.root[:, [0, 2]] -= q[[0, 2]]; return c
