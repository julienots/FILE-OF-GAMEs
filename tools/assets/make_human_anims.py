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
    f = (c.G[:, 0] @ np.array([0, 0, -1.])).mean(0) + (c.G[:, BI["spine_03"]] @ np.array([0, 0, -1.])).mean(0); t_ = c.turn(math.degrees(math.atan2(f[0], -f[2]))); c.G, c.root = t_.G, t_.root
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

def rev(c, sec, ease=1.6):
    """Se relever, à l'envers et accéléré : le corps s'effondre. sec = durée obtenue ; départ lent, chute vive."""
    n = int(sec * FPS) + 1; t = np.linspace(0, 1, n) ** ease * (c.n - 1); ix = (c.n - 1) - t; return resample(c, ix)
def resample(c, ix):
    ix = np.clip(ix, 0, c.n - 1); a = np.floor(ix).astype(int); b = np.minimum(a + 1, c.n - 1); f = ix - a; return Clip(qmix(c.G[a], c.G[b], f), c.root[a] * (1 - f)[:, None] + c.root[b] * f[:, None])
RAD = {"pelvis": .115, "spine_01": .12, "spine_03": .13, "neck_01": .07, "head": .085, "upperarm": .055, "lowerarm": .05, "hand": .035, "thigh": .09, "calf": .06, "foot": .05, "ball": .03, "fingers_b": .015}
def on_floor(c, k=5):
    """Corps couché : chaque articulation, avec son épaisseur, reste au-dessus du sol."""
    P = c.pos(); r = np.array([RAD.get(b[:-2] if b[-2:] in ("_l", "_r") else b, .03) for b in BONES]); y = np.minimum((P[..., 1] - r).min(1), soles(c)[..., 1].min(1)); y = np.minimum(y, (c.pos(True)[:, BI["head"], 1] - .06)); c.root[:, 1] -= np.convolve(np.pad(y, k, "edge"), np.ones(2 * k + 1) / (2 * k + 1), "valid"); return c
def head_to(c, deg):
    """Oriente le corps couché : tête vers -Z (deg = 0) à la dernière image, et recentre le départ."""
    P = c.pos()[-1]; d = P[BI["head"]] - P[0]; return c.turn(math.degrees(math.atan2(d[0], -d[2])) + deg)

def damp(c, k):
    """Garde k de l'amplitude autour de la pose moyenne."""
    m = np.stack([Ro.from_matrix(c.G[:, i]).mean().as_matrix() for i in range(len(BONES))]); r = c.root.mean(0); return Clip(qmix(np.broadcast_to(m, c.G.shape), c.G, k), r + (c.root - r) * k)

def seated(sec=6., read=0.):
    """Assis, dos vivant, pieds à plat ; base de toutes les occupations assises (siège à 0,45 m)."""
    c = held("114_05", 0., sec / 2); n = c.n
    f = lambda s, k: BI[k + "_" + s]
    for s, sg in (("l", -1), ("r", 1)):
        yaw = ry(-sg * 7.); c.G[:, f(s, "thigh")] = yaw @ align(np.array([0, -1., 0]), np.array([0, -.10, -1.])) @ ry(0); c.G[:, f(s, "calf")] = yaw @ rx(4.); c.G[:, f(s, "foot")] = yaw; c.G[:, f(s, "ball")] = yaw
    # Le buste se redresse, tiré vers la verticale.
    fix = {"pelvis": -4., "spine_01": 2., "spine_02": 5., "spine_03": 7., "neck_01": 4., "head": 0.}
    for b, a in fix.items():
        i = BI[b]; m = Ro.from_matrix(c.G[:, i]).mean().as_matrix(); c.G[:, i] = c.G[:, i] @ m.T @ rx(-a)
    for s in "lr": c.G[:, f(s, "clavicle")] = c.G[:, BI["spine_03"]]
    c.root[:] = [0, 0, 0]; y = soles(c)[..., 1].min(1); c.root[:, 1] = -y; c.root[:, 0] = 0; c.root[:, 2] = .02; return c
def tt(n): return np.arange(n) / (n - 1) * 2 * math.pi
def wob(n, k, a, ph=0.): return a * np.sin(tt(n) * k + ph)
V3 = lambda x, y, z: np.stack(np.broadcast_arrays(np.asarray(x, float), np.asarray(y, float), np.asarray(z, float)), -1)
def look(c, down, yaw=0.):
    """Incline la tête (degrés, vers le bas) en gardant les épaules."""
    n = c.n; d = np.broadcast_to(down, n); y = np.broadcast_to(yaw, n); L = c.local()
    for b, k in (("neck_01", .45), ("head", .55)): L[:, BI[b]] = np.stack([ry(-yy * k) @ rx(-dd * k) for dd, yy in zip(d, y)]) @ L[:, BI[b]]
    return Clip.of(L, c.root)

R_ = {}     # attaches des accessoires : rotation et position dans le repère de la main
def attach(name, c, s, X, i=0):
    """X : (rotation 3x3, position) voulue de l'accessoire dans le monde à l'image i -> repère de la main."""
    h = BI["hand_" + s]; G = c.G[i, h]; p = c.pos()[i, h]; R_[name] = dict(hand=s, basis=(G.T @ X[0]).round(5).tolist(), origin=(G.T @ (np.asarray(X[1]) - p)).round(5).tolist())

def rifle_at(c, grip, dirv, reach=.36, roll=0.):
    """Deux mains sur le fusil : grip = poignée, dirv = axe du canon."""
    n = c.n; g = np.broadcast_to(np.asarray(grip, float), (n, 3)); d = np.broadcast_to(np.asarray(dirv, float), (n, 3)); d = d / np.linalg.norm(d, axis=1, keepdims=True)
    up = np.array([0, 1., 0]); X = np.cross(d, up); X /= np.linalg.norm(X, axis=1, keepdims=True); U = np.cross(X, d); B = np.stack([X, U, -d], 2)      # colonnes : droite, haut, arrière
    hr = B @ palm("r", (-.18, -.45, -1.), (-1., -.1, .1)); hl = B @ palm("l", (.55, .35, -1.), (.35, 1., 0.)); wr = g + np.einsum("nij,j->ni", B, np.array([.035, -.035, .085])); wl = g + np.einsum("nij,j->ni", B, np.array([-.055, -.065, -reach + .06]))
    before = c.local(); P = c.pos(); ik(c, "upperarm_r", "lowerarm_r", "hand_r", wr, P[:, BI["upperarm_r"]] + np.array([.35, -.45, .15])); c.G[:, BI["hand_r"]] = hr; ik(c, "upperarm_l", "lowerarm_l", "hand_l", wl, P[:, BI["upperarm_l"]] + np.array([-.12, -.6, -.1])); c.G[:, BI["hand_l"]] = hl; fix_children(c, before); curl(c, "r", 45, 60, 25); curl(c, "l", 40, 40, 5); return B, g

def build():
    A = {}
    def put(name, c, loop_=True, speed=0., **k): A[name] = dict(clip=c, loop=loop_, speed=speed, **k); print("%-14s %3d images %.2f s %s" % (name, c.n, (c.n - 1) / FPS, "%.2f m/s" % speed if speed else ""), flush=True)
    def walkclip(name, src, a, b, lo, hi, k=1):
        c = straighten(cycle(smooth(load(src, a, b), k), lo, hi)); c = gait(loop(c, travel=True)); put(name, c, True, c.speed)
    walkclip("walk", "35_01", 0., None, .9, 1.4); w_ = A["walk"]["clip"]; put("walk_old", look(lean(w_.copy(), ["spine_01", "spine_02", "spine_03"], [rx(-8), rx(-8), rx(-5)]), -14.), True, A["walk"]["speed"]); walkclip("walk_worry", "142_17", 8., 12.6, .9, 1.7)
    walkclip("run", "35_17", 0., None, .55, .95); walkclip("panic", "104_37", .2, None, .5, .95)
    # --- Debout ---
    a = stay(damp(held("40_10", .5, 3.5), .3)); put("idle", ground(center(a), "clip")); a = stay(damp(held("137_28", 14., 17.), .4)); put("idle_b", ground(center(a), "clip")); a = stay(held("79_73", 1., 3.4)); put("worry", ground(center(a), "clip"))
    base = A["idle"]["clip"]; n = base.n
    put("look", look(lean(base.copy(), ["spine_02"], [rx(-4)]), 2 + 4 * np.sin(tt(n) * 2), 52 * np.sin(tt(n)) * np.minimum(1., 1.4 * np.abs(np.sin(tt(n))))))
    # Prière debout : mains jointes, tête basse.
    c = look(base.copy(), 26.); h = c.pos()[:, BI["spine_03"]]
    for s, sg in (("l", -1), ("r", 1)): c = hand_to(c, s, h + V3(sg * .030, .06 + wob(n, 2, .004), -.26), h + V3(sg * .5, -.45, 0), palm(s, (-sg * .05, .85, -.5), (-sg, 0, 0)))
    curl(c, "l", 6, 6, 4); curl(c, "r", 6, 6, 4); put("pray", c)
    # Travail debout : remuer, laver, étagère.
    c = lean(look(base.copy(), 24.), ["spine_01", "spine_02"], [rx(-6), rx(-6)]); a_ = tt(n) * 4
    c = hand_to(c, "r", V3(.13 + .07 * np.cos(a_), 1.12 + .012 * np.sin(a_), -.42 + .07 * np.sin(a_)), V3(.55, .85, 0), palm("r", (-.25, -.55, -.8), (-1, 0, -.1))); c = hand_to(c, "l", V3(-.22, 1.0 + wob(n, 1, .006), -.36), V3(-.6, .8, .1), palm("l", (.3, -.2, -1), (0, -1, 0))); curl(c, "r", 55, 60, 30); put("stir", c)
    c = lean(look(base.copy(), 30.), ["spine_01", "spine_02", "spine_03"], [rx(-8), rx(-8), rx(-6)]); q = np.sin(tt(n) * 7) * (.6 + .4 * np.sin(tt(n) * 2))
    c = hand_to(c, "r", V3(.07 + .06 * q, .98, -.42 + .05 * np.cos(tt(n) * 7)), V3(.6, .8, .1), palm("r", (-.6, -.3, -.8), (-.2, -1, 0))); c = hand_to(c, "l", V3(-.12 - .01 * q, .96, -.42), V3(-.6, .8, .1), palm("l", (.5, -.3, -.8), (.2, -1, 0))); put("wash", c)
    c = look(base.copy(), -8., wob(n, 1, 14.)); k = .5 + .5 * np.sin(tt(n) * 2); c = hand_to(c, "r", V3(.16 + .12 * np.sin(tt(n)), 1.42 + .10 * k, -.44), V3(.6, 1., .05), palm("r", (-.1, .35, -1), (-.3, -1, 0))); c = hand_to(c, "l", V3(-.2, 1.28 - .06 * k, -.36), V3(-.6, .9, .05), palm("l", (.2, .1, -1), (.6, -.8, 0))); put("shelf", c)
    # Mains tendues vers le feu.
    c = lean(look(base.copy(), 16.), ["spine_02"], [rx(-6)])
    for s, sg in (("l", -1), ("r", 1)): c = hand_to(c, s, V3(sg * .17 + wob(n, 3, .008, sg), 1.10 + wob(n, 2, .010, sg), -.40), V3(sg * .55, .75, .1), palm(s, (-sg * .1, .25, -1), (0, -.8, -.6)))
    curl(c, "l", 8, 8, 0); curl(c, "r", 8, 8, 0); put("warm", c)
    # Balayer.
    c = load("79_55", 2., 9.); c = smooth(c, 2); c = cycle(c, 1.6, 4.) ; c = loop(c); put("sweep", ground(center(stay(c)), "clip"))
    # --- Assis ---
    s0 = seated(); n = s0.n; lap = lambda sg: V3(sg * .13, .64, -.34)
    c = s0.copy()
    for s, sg in (("l", -1), ("r", 1)): c = hand_to(c, s, V3(sg * .13, .625 + wob(n, 1, .003), -.32), V3(sg * .5, .7, .2), palm(s, (-sg * .25, -.12, -1), (0, -1, 0)))
    put("sit", look(c, 6., wob(n, 1, 10.)))
    c = lean(s0.copy(), ["spine_02"], [rx(-5)])
    for s, sg in (("l", -1), ("r", 1)): c = hand_to(c, s, V3(sg * .125, .86 + wob(n, 1, .006), -.36), V3(sg * .45, .6, .1), palm(s, (-sg * .10, .35, -1.), (-sg * 1., .25, .1)))
    c = look(c, 34., wob(n, 2, 5.)); curl(c, "l", 25, 30, -8); curl(c, "r", 25, 30, -8); put("read", c); attach("book", c, "l", (rx(38), (0., .93, -.44)))
    up = np.clip(np.sin(tt(n) * 2) * 1.6 + .2, 0, 1); up = up * up * (3 - 2 * up); c = lean(s0.copy(), ["spine_01", "spine_02"], [rx(-6), rx(-6)])
    hd = c.pos()[:, BI["head"]]; bowl = V3(.10, .84, -.42); mouth = hd + V3(.075, -.045, -.20); c = hand_to(c, "r", bowl * (1 - up)[:, None] + mouth * up[:, None], V3(.55, .7, .0), qmix(np.broadcast_to(palm("r", (-.5, -.45, -.8), (-.6, -.6, .1)), (n, 3, 3)), np.broadcast_to(palm("r", (-.75, .25, .1), (-.2, -.7, .7)), (n, 3, 3)), up)); c = hand_to(c, "l", V3(-.19, .82, -.38), V3(-.55, .6, .1), palm("l", (.45, -.1, -1), (.2, -1, 0))); c = look(c, 26. - 12. * up); curl(c, "r", 50, 60, 30); put("eat", c); attach("spoon", c, "r", (ry(65) , c.pos()[0, BI["hand_r"]] + np.array([-.07, .0, -.06])), 0)
    q = np.sin(tt(n) * 9); c = s0.copy(); c = hand_to(c, "r", V3(.055 + .02 * q, .83 + .012 * np.cos(tt(n) * 9), -.33), V3(.5, .6, .15), palm("r", (-.75, .1, -.7), (-.4, -1, 0))); c = hand_to(c, "l", V3(-.055 - .006 * q, .825, -.33), V3(-.5, .6, .15), palm("l", (.75, .1, -.7), (.4, -1, 0))); curl(c, "l", 40, 55, 25); curl(c, "r", 40, 55, 25); put("knit", look(c, 34.))
    c = lean(s0.copy(), ["spine_01", "spine_02"], [rx(-3 + 0), rx(-4)]); e = lambda k, p: np.sin(tt(n) * k + p)
    for s, sg in (("l", -1), ("r", 1)): c = hand_to(c, s, V3(sg * (.20 + .07 * e(1, sg) + .05 * e(3, sg * 2)), .80 + .018 * np.abs(e(11, sg)) , -.46), V3(sg * .55, .62, .1), palm(s, (-sg * .08, -.12, -1), (0, -1, 0)))
    for s, sg in (("l", -1), ("r", 1)):
        L = c.local(); h = BI["fingers_a_" + s]; L[:, h] = L[:, h] @ np.stack([rx(x) for x in -10 * e(11, sg)]); c = Clip.of(L, c.root)
    put("piano", look(c, 22. + 6 * e(1, 0), 8 * e(1, 1)))
    c = lean(s0.copy(), ["spine_01", "spine_02"], [rx(-9), rx(-9)]); c = hand_to(c, "r", V3(.10 + .05 * np.abs(((tt(n) / math.pi) % 1) * 2 - 1) + .006 * e(17, 0), .815 + .004 * e(13, 0), -.42), V3(.55, .7, .0), palm("r", (-.55, -.3, -.8), (-.5, -.8, 0))); c = hand_to(c, "l", V3(-.16, .81, -.36), V3(-.5, .7, .1), palm("l", (.6, -.1, -.8), (0, -1, 0))); curl(c, "r", 45, 55, 30); put("write", look(c, 32.))
    c = look(lean(s0.copy(), ["spine_01", "spine_02"], [rx(4), rx(3)]), 30., 8.)      # somnole
    for s, sg in (("l", -1), ("r", 1)): c = hand_to(c, s, V3(sg * .05, .67 + wob(n, 1, .004), -.17), V3(sg * .5, .7, .2), palm(s, (-sg * .9, -.1, -.4), (0, -.5, .8)))
    put("doze", c)
    # --- Peur ---
    c = smooth(load("77_09", 2.2, 2.75), 2); c = pingpong(c); n = c.n; c = Clip(np.repeat(c.G, 2, 0), np.repeat(c.root, 2, 0)); c = smooth(loop(c), 2); n = c.n; c = ground(center(stay(c)), "clip"); hd = c.pos()[:, BI["head"]]; F = c.G[:, BI["head"]]
    for s, sg in (("l", -1), ("r", 1)): c = hand_to(c, s, hd + np.einsum("nij,j->ni", F, np.array([sg * .12, .03, -.06])), hd + np.einsum("nij,j->ni", F, np.array([sg * .4, -.35, -.25])), F @ palm(s, (-sg * .45, .8, .35), (-sg, -.2, .3)))
    put("cower", look(c, 24.))
    c = stay(held("80_45", 2., 4.)); put("cry", ground(center(c), "clip"))
    c = resample(base, np.linspace(0, 20, 30)); n = c.n; x = np.arange(n) / FPS; e_ = np.minimum(1, x / .13) * np.exp(-np.maximum(0, x - .25) * 2.2); c = lean(c, ["spine_01", "spine_02", "spine_03"], [np.stack([rx(a * q) for q in e_]) for a in (6, 7, 6)]); h = c.pos()[:, BI["spine_03"]]
    for s, sg in (("l", -1), ("r", 1)): c = hand_to(c, s, h + V3(sg * .20, .10, -.30), h + V3(sg * .55, -.35, -.05), palm(s, (-sg * .1, 1, -.35), (0, -.3, -1)), e_)
    put("startle", look(c, -8. * e_), False)
    b0 = A["worry"]["clip"]; c = lean(resample(b0, np.linspace(0, b0.n / 2, 40)), ["spine_01", "spine_02", "spine_03"], [rx(5), rx(4), rx(3)]); n = c.n; e_ = np.clip(np.linspace(0, 6, n), 0, 1); hd = c.pos()[:, BI["head"]]
    for s, sg in (("l", -1), ("r", 1)): c = hand_to(c, s, hd + V3(sg * .17, .0 + .012 * np.sin(np.arange(n) * 1.3), -.13), hd + V3(sg * .5, -.4, -.1), palm(s, (-sg * .2, 1, .1), (-sg, 0, .3)), e_)
    put("scream", look(c, -10.), False)
    # --- Fusil et lanterne ---
    st = ground(center(stay(held("79_96", 2., 2.6))), "clip"); st = resample(st, np.linspace(0, st.n - 1, 60)); n = st.n; c = st.copy(); turn = 0.
    p = c.pos(); sh = p[:, BI["upperarm_r"]].mean(0); hd = p[:, BI["head"]].mean(0)
    # Tête droite dans l'axe de tir, joue contre la crosse.
    for b, m in (("neck_01", rz(4)), ("head", rz(9) @ rx(-7))): c.G[:, BI[b]] = m
    eye = c.pos()[:, BI["head"]].mean(0) + np.array([.030, .055, -.10]); grip = np.array([min(sh[0] - .035, .13), eye[1] - .085, eye[2] - .10]); B, g = rifle_at(c, grip + V3(wob(n, 1, .003), wob(n, 2, .003), 0), (-.012, 0., -1.)); attach("rifle", c, "r", (B[0], g[0])); put("aim", c); print("   visée : épaule", sh.round(2), "oeil", eye.round(2), "poignée", grip.round(2))
    m = 14; k = np.exp(-np.arange(m) / 3.) * np.minimum(1, np.arange(m) / 1.); c = resample(st, np.zeros(m)); 
    for b, x in (("neck_01", rz(4)), ("head", rz(9) @ rx(-7))): c.G[:, BI[b]] = x
    c = lean(c, ["spine_01", "spine_02"], [np.stack([rx(5 * q) for q in k])] * 2); d = V3(0 * k, .14 * k, -1. + 0 * k); rifle_at(c, grip + V3(0 * k, .02 * k, .06 * k), d); put("fire", c, False)
    c = base.copy(); n = c.n; B, g = rifle_at(c, V3(.13, 1.04 + wob(n, 1, .004), -.24), (-.62, .55, -.42), .34); put("carry_rifle", c)
    w = A["walk"]["clip"]; c = w.copy(); q = c.pos()[:, BI["spine_03"]]; B, g = rifle_at(c, V3(.13, q[:, 1] - .20, q[:, 2] - .26), (-.62, .55, -.42), .34); put("walk_rifle", c, True, A["walk"]["speed"])
    r = A["run"]["clip"]; c = r.copy(); q = c.pos()[:, BI["spine_03"]]; B, g = rifle_at(c, V3(.12, q[:, 1] - .20, q[:, 2] - .27), (-.72, .5, -.36), .34); put("run_rifle", c, True, A["run"]["speed"])
    c = base.copy(); n = c.n; q = c.pos()[0, BI["spine_03"]]; c = hand_to(c, "r", V3(.33, q[1] - .24, -.36), V3(.62, .8, .1), palm("r", (-.15, .12, -1), (-.25, -1, 0))); curl(c, "r", 62, 70, 35); put("hold_lantern", c.cut(0, 2)); attach("lantern", c, "r", (np.eye(3), c.pos()[0, BI["hand_r"]] + np.array([-.01, -.02, -.085])))
    # --- Couché : tête vers -Z, pieds à l'origine ---
    def lying(name, c, face=0.):
        c = on_floor(head_to(c, face)); P = c.pos(); f = (P[:, BI["foot_l"]] + P[:, BI["foot_r"]]).mean((0)) / 2; hz = P[:, BI["head"], 2].min(); c.root[:, 0] -= P[:, BI["spine_02"], 0].mean(); c.root[:, 2] += -1.52 - hz; put(name, c)
    def bed(side):
        c = base.copy(); n = c.n; br = wob(n, 2, 1.)
        for b in BONES: c.G[:, BI[b]] = np.eye(3)
        for b, a in (("spine_01", 2.), ("spine_02", 3.), ("spine_03", 4.)): c.G[:, BI[b]] = np.stack([rx((-a * 3 if side else 0) + q * .5) for q in br])
        for s, sg in (("l", -1), ("r", 1)):
            th = (62. if s == "l" else 40.) if side else 3.; kn = (84. if s == "l" else 62.) if side else 5.; yw = 0. if side else -sg * 14.; al = lambda q: align(TAIL[BI[q + "_" + s]] - HEAD[BI[q + "_" + s]], np.array([sg * (.02 if side else .06), -1., 0]))
            c.G[:, BI["thigh_" + s]] = ry(yw) @ rx(th) @ al("thigh"); c.G[:, BI["calf_" + s]] = ry(yw) @ rx(th - kn) @ al("calf"); c.G[:, BI["foot_" + s]] = ry(yw * 1.6) @ rx((th - kn) - 38.); c.G[:, BI["ball_" + s]] = c.G[:, BI["foot_" + s]]; c.G[:, BI["clavicle_" + s]] = c.G[:, BI["spine_03"]]
        c.G[:, BI["neck_01"]] = rx(-14.); c.G[:, BI["head"]] = rx(-16. if side else -8.) @ ry(0 if side else 16.); h = c.pos()[:, BI["head"]]; q = c.pos()[:, BI["pelvis"]]
        if side:
            c = hand_to(c, "r", h + V3(.10, -.02, -.19), h + V3(.25, -.5, -.3), palm("r", (-.2, 1, -.1), (-1, 0, .2))); c = hand_to(c, "l", h + V3(-.02, -.30, -.30), h + V3(-.35, -.55, -.1), palm("l", (.5, -.1, -.9), (.8, -.3, .3)))
            R = np.array([[0, 0, 1.], [-1, 0, 0], [0, -1, 0]])
        else:
            c = hand_to(c, "r", q + V3(.06, .22 , -.15 - .004 * br), q + V3(.6, .25, .1), palm("r", (-1, .15, 0), (0, 0, 1))); c = hand_to(c, "l", q + V3(-.36, -.02, .02), q + V3(-.7, .3, .1), palm("l", (-.1, -1, 0), (0, 0, 1))); R = np.array([[-1., 0, 0], [0, 0, -1], [0, -1, 0]])
        relax(c); c.G = R @ c.G; c.root = c.root @ R.T; return c
    lying("sleep_back", bed(False)); lying("sleep_side", bed(True))
    for name, src, a, b, sec in (("death_side", "140_03", .3, 6.3, 1.5), ("death_back", "140_08", .3, 5.9, 1.4), ("death_front", "77_16", .1, 3.7, 1.25)):
        c = rev(smooth(load(src, a, b), 3), sec); c = on_floor(head_to(c, 0.), 3); P = c.pos(); f = P[0, [BI["foot_l"], BI["foot_r"]]].mean(0); e = np.linspace(0, 1, c.n)[:, None]; e = e * e * (3 - 2 * e); d0 = -f * [1, 0, 1]; d1 = np.array([-P[-1, BI["spine_02"], 0], 0, -.62 - P[-1, 0, 2]]); c.root += d0 * (1 - e) + d1 * e; put(name, c, False); print("   départ-arrivée du bassin", (P[0, 0] + d0).round(2), (P[-1, 0] + d1).round(2), "glissement", np.linalg.norm(d1 - d0).round(2))
    # Corps dans la gueule : pris à la taille, en travers (tête vers +X), membres pendants.
    c = resample(base, np.zeros(3))
    for b, g in (("pelvis", 6), ("spine_01", -4), ("spine_02", -12), ("spine_03", -22), ("neck_01", -48), ("head", -70)): c.G[:, BI[b]] = rx(-g)
    for s, sg in (("l", -1), ("r", 1)):
        al = lambda q, v: align(TAIL[BI[q + "_" + s]] - HEAD[BI[q + "_" + s]], np.array(v, float)); k = 8 * sg
        c.G[:, BI["clavicle_" + s]] = c.G[:, BI["spine_03"]]; c.G[:, BI["thigh_" + s]] = al("thigh", (sg * .12, -.80 + .06 * sg, .6)); c.G[:, BI["calf_" + s]] = al("calf", (sg * .05, -.25 - .05 * sg, 1.)); c.G[:, BI["foot_" + s]] = rx(-62 + k); c.G[:, BI["ball_" + s]] = rx(-66 + k)
        c.G[:, BI["upperarm_" + s]] = al("upperarm", (sg * .5, .35, 1.)); c.G[:, BI["lowerarm_" + s]] = al("lowerarm", (sg * .12, .15 * sg, 1.)); c.G[:, BI["hand_" + s]] = al("hand", (sg * .05, 0, 1.))
    # Repère : visage vers le haut (-Z -> +Y), tête (+Y) vers +X.
    relax(c); R = np.array([[0, 1., 0], [0, 0, -1.], [-1., 0, 0]]); c.root[:] = [0, 0, 0]; q = c.pos()[:, BI["spine_02"]]; c.root -= q; c.G = R @ c.G; c.root = c.root @ R.T; put("carried", c)
    return A

def export(A, path):
    out = dict(fps=FPS, bones=BONES, hip=[round(float(x), 5) for x in HEAD[0]], grips=R_, clips={})
    for k, a in A.items():
        c = a["clip"]; fps = FPS
        if not a["speed"] and a["loop"] and c.n > 60 and k not in ("wash", "piano", "knit", "sweep"): m = round((c.n - 1) / 3); fps = m / ((c.n - 1) / FPS); c = resample(c, np.linspace(0, c.n - 1, m + 1))      # gestes lents : 10 images/s suffisent
        q = Ro.from_matrix(c.local().reshape(-1, 3, 3)).as_quat().reshape(c.n, -1, 4)
        for i in range(1, c.n): q[i] *= np.where((q[i] * q[i - 1]).sum(-1, keepdims=True) < 0, -1, 1)
        out["clips"][k] = dict(fps=fps, loop=a["loop"], speed=round(float(a["speed"]), 4), root=c.root.round(5).ravel().tolist(), rot=q.round(5).reshape(c.n, -1).tolist())
    json.dump(out, open(path, "w"), separators=(",", ":"))

def sheet(A, path, N=12):
    from PIL import Image, ImageDraw
    im = Image.new("RGB", (N * 128, len(A) * 120), "white"); d = ImageDraw.Draw(im)
    for r, (k, a) in enumerate(A.items()):
        c = a["clip"]; H_, T_ = c.pos(), c.pos(True); M = ry(35)
        for j in range(N):
            i = min(c.n - 1, int(j * c.n / N)); o = np.array([0, 0, 0]) if True else c.root[i]; f = lambda p: ((p - o) @ M.T)
            for b in range(len(BONES)):
                h, t = f(H_[i, b]), f(T_[i, b]); col = "red" if BONES[b].endswith("_l") else "blue" if BONES[b].endswith("_r") else "black"; X = lambda p: (j * 128 + 64 + p[0] * 56, r * 120 + 112 - p[1] * 56 + p[2] * 12); d.line([X(h), X(t)], fill=col, width=2)
            d.line([j * 128, r * 120 + 112, j * 128 + 127, r * 120 + 112], fill="#ccc")
        d.text((2, r * 120 + 1), k, fill="green")
    im.save(path)

if __name__ == "__main__":
    CMU = sys.argv[1]; A = build(); export(A, sys.argv[2])
    if len(sys.argv) > 3: sheet(A, sys.argv[3])
