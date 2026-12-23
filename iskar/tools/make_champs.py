"""Campagne de l'île, à lancer après make_monde.py : tex/champs.png (R culture, G distance au bord, B sens des sillons), data/campagne.json (hameaux, haies, lignes, éoliennes, rochers, bateaux) et parcelles peintes sur tex/carte.png."""
import numpy as np, json, os, math
from PIL import Image
R = os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."); n = 513; rel = np.fromfile(R + "/data/relief.bin", "<f4").reshape(n, n); bio = np.asarray(Image.open(R + "/tex/biomes.png")).astype(float) / 255; rt = json.load(open(R + "/data/routes.json"))["routes"]; rng = np.random.default_rng(21)
def bil(A, x, z): u, v = np.clip((np.asarray(x) + 1024) / 4, 0, 511.99), np.clip((np.asarray(z) + 1024) / 4, 0, 511.99); i, j = u.astype(int), v.astype(int); a, b = u - i, v - j; e = (Ellipsis,) + (None,) * (A.ndim - 2); a, b = a[e], b[e]; return (A[j, i] * (1 - a) + A[j, i + 1] * a) * (1 - b) + (A[j + 1, i] * (1 - a) + A[j + 1, i + 1] * a) * b
h = lambda x, z: bil(rel, x, z)
RP = np.concatenate([np.array(r) for r in rt]); seg = [(np.array(a), np.array(b)) for r in rt for a, b in zip(r, r[1:])]
SA, SB = np.array([a for a, _ in seg]), np.array([b for _, b in seg]); SD = SB - SA; SL = np.maximum((SD ** 2).sum(1), 1e-6)
def route(p): p = np.asarray(p, float); t = np.clip(((p - SA) * SD).sum(1) / SL, 0, 1); d = np.linalg.norm(p - SA - t[:, None] * SD, axis=1); k = int(d.argmin()); return float(d[k]), tuple(SD[k] / math.sqrt(SL[k]))
REG = [(-520, -560, 135), (690, 90, 190), (-60, 660, 185), (-660, 380, 150), (0, 0, 392), (-250, -760, 90)]
libre = lambda x, z, m=0: all(math.hypot(x - a, z - b) > r + m for a, b, r in REG)
SH = json.load(open(R + "/data/eclats.json")) if os.path.exists(R + "/data/eclats.json") else []
def plat(x, z, r, sl, k=5):
    a = np.linspace(-r, r, k); X, Z = np.meshgrid(x + a, z + a); H = h(X, Z); gx = (h(X + 4, Z) - h(X - 4, Z)) / 8; gz = (h(X, Z + 4) - h(X, Z - 4)) / 8; b = bil(bio, X, Z); return H.min() > 4.6 and np.hypot(gx, gz).max() < sl and b[..., 0].max() < .06 and b[..., 1].max() < .12 and b[..., 2].max() < .02
# Hameaux
C = []
for x in range(-880, 881, 22):
    for z in range(-880, 881, 22):
        if not libre(x, z, 40): continue
        d, t = route((x, z))
        if not 24 < d < 330 or not plat(x, z, 42, .27): continue
        a = np.linspace(-150, 150, 9); X, Z = np.meshgrid(x + a, z + a); g = np.hypot(h(X + 4, Z) - h(X - 4, Z), h(X, Z + 4) - h(X, Z - 4)) / 8; b = bil(bio, X, Z); ok = (g < .2) & (h(X, Z) > 4.6) & (b[..., 0] < .1) & (b[..., 1] < .15); C.append((ok.mean() + rng.uniform(0, .08) - max(0, d - 90) * .0012, x, z, t))
C.sort(reverse=True); HA = []
for s, x, z, t in C:
    if all(math.hypot(x - q[0], z - q[1]) > 215 for q in HA) and len(HA) < 14: HA.append((x, z, math.atan2(t[1], t[0])))
O = {k: [] for k in ("ferme", "logis", "grange", "silo", "tracteur", "botte", "barriere", "muret", "haie", "arbre", "pylone", "poteau", "eolienne", "pompe", "voilier", "barque", "phare_mer", "chateau_eau", "panneau", "glissiere", "souche", "rondins")}; F = []
def rot_face(f): return math.atan2(f[1], -f[0])          # façade du modèle vers -x
def rot_long(d): return math.atan2(d[0], d[1])           # longueur du modèle selon z
def rot_large(d): return math.atan2(-d[1], d[0])         # longueur du modèle selon x
put = lambda k, p, r=0., e=1.: O[k].append([round(float(p[0]), 2), round(float(p[1]), 2), round(float(r), 3), round(float(e), 3)])
def dans(p, m=0.):
    for c, u, v, a, b, ty in F:
        q = np.asarray(p) - c
        if abs(q @ u) < a + m and abs(q @ v) < b + m: return ty
    return 0
def ligne(kind, p, q, pas):
    d = q - p; L = np.linalg.norm(d); d = d / L; m = int(L / pas)
    for i in range(m):
        s = p + d * (i + .5) * L / m
        if route(s)[0] < 8 or not libre(*s, -20): continue
        if kind == "haie": o = np.array([-d[1], d[0]]) * rng.uniform(-.35, .35); put("haie", s + o, rng.uniform(0, 6.28), rng.uniform(.75, 1.25)); rng.random() < .045 and put("arbre", s, rng.uniform(0, 6.28), rng.uniform(.6, .95))
        else: put(kind, s, rot_large(d))
for x, z, an in HA:
    c = np.array([x, z], float); u = np.array([math.cos(an), math.sin(an)]); v = np.array([-u[1], u[0]]); hs = 0
    # la rue du hameau
    slots = [(a, s) for a in (-37, -19, 0, 19, 37) for s in (-1, 1)]; rng.shuffle(slots); kinds = ["ferme", "grange", "logis", "logis", "ferme", "logis", "logis", "grange", "logis"][:rng.integers(6, 10)]
    for k, (a, s) in zip(kinds, slots):
        a, s = int(a), int(s); p = c + u * (a + rng.uniform(-1.5, 1.5)) + v * s * ({"ferme": 11.5, "logis": 10.5, "grange": 15.}[k] + rng.uniform(0, 2.))
        if route(p)[0] < 15: continue
        put(k, p, (rot_face(-v * s) if k != "grange" else rot_long(v)) + rng.uniform(-.05, .05)); hs += 1
        if k == "grange": put("silo", p + u * 9.5 + v * s * 2, 0.); rng.random() < .7 and put("tracteur", p - v * s * 13 + u * rng.uniform(-3, 3), rng.uniform(0, 6.28)); [put("botte", p - u * 7.6 + v * (i * 1.7 - 3), an) for i in range(4)]
        elif rng.random() < .75: w = p + v * s * 14; g = [w - u * 8, w + u * 8, p + u * 8 - v * s * 1, p - u * 8 - v * s * 1]; [ligne("muret", g[i], g[j], 3.0) for i, j in ((3, 0), (0, 1), (1, 2))]; put("arbre", w - v * s * 3 + u * rng.uniform(-5, 5), 0, rng.uniform(.5, .8))
    put("panneau", c - u * 52 + v * 6, rot_large(v)); put("panneau", c + u * 52 - v * 6, rot_large(-v))
    # parcelles
    A, B = 30., 23.; G = {}
    for i in range(-3, 4):
        for j in range(-4, 5):
            q = c + u * (i * (2 * A + 7)) + v * (j * (2 * B + 7))
            if abs(i) <= 1 and j == 0 or not libre(*q, 26): continue
            w = np.array([q + u * a + v * b for a in np.linspace(-A, A, 5) for b in np.linspace(-B, B, 5)]); g = np.hypot(h(w[:, 0] + 4, w[:, 1]) - h(w[:, 0] - 4, w[:, 1]), h(w[:, 0], w[:, 1] + 4) - h(w[:, 0], w[:, 1] - 4)) / 8; b = bil(bio, w[:, 0], w[:, 1])
            if g.max() > .26 or h(w[:, 0], w[:, 1]).min() < 4.6 or b[:, 0].max() > .15 or b[:, 1].max() > .2 or b[:, 2].max() > .02 or min(route(p)[0] for p in w[::2]) < 12: continue
            if dans(q, 40) or any(math.hypot(q[0] - a, q[1] - e) < 75 for a, e, _ in HA if (a, e) != (x, z)): continue
            ty = int(rng.choice([1, 2, 3, 4, 5, 6], p=[.26, .14, .18, .12, .16, .14])); G[i, j] = (q, ty)
    for (i, j), (q, ty) in G.items():
        F.append((q, u, v, A, B, ty)); K = [q + u * a * (A + 3.5) + v * b * (B + 3.5) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        for k, o in enumerate(((0, -1), (1, 0), (0, 1), (-1, 0))):
            vois = (i + o[0], j + o[1]) in G
            if vois and k in (2, 3): continue
            y = rng.random(); kd = "barriere" if ty == 5 and y < .8 else ("haie" if y < .55 else ("muret" if y < .68 else None))
            if kd: ligne(kd, K[k], K[(k + 1) % 4], {"haie": 1.7, "barriere": 3.0, "muret": 3.0}[kd])
        if ty == 6: [put("botte", q + u * a + v * b + rng.uniform(-1.5, 1.5, 2), rng.uniform(0, 6.28)) for a in np.arange(-22, 23, 14.5) for b in (-12, 0, 12) if rng.random() < .75]
        if ty == 2 and rng.random() < .45: put("tracteur", q + u * rng.uniform(-15, 15), rot_long(-u))
        if ty == 5: [put("arbre", q + u * rng.uniform(-22, 22) + v * rng.uniform(-16, 16), 0, rng.uniform(.7, 1.05)) for _ in range(rng.integers(0, 3))]
# Lignes à haute tension
LI = []
for P in ([(130, 600), (215, 470), (330, 330), (450, 235), (560, 175)], [(-400, 40), (-480, -90), (-515, -260), (-470, -430)], [(130, -400), (330, -430), (560, -350), (680, -170), (700, -50)]):
    P = np.array(P, float); cu = np.r_[0, np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]; m = round(cu[-1] / 78); t = np.linspace(0, cu[-1], m + 1); Q = np.stack([np.interp(t, cu, P[:, i]) for i in (0, 1)], 1); l = []
    for i, p in enumerate(Q):
        for _ in range(12):
            if route(p)[0] > 12 and not (dans(p, -3)): break
            p = p + rng.uniform(-6, 6, 2)
        d = Q[min(i + 1, m)] - Q[max(i - 1, 0)]; a = rot_long(d); l.append(len(O["pylone"])); put("pylone", p, a)
    LI.append(l)
# Poteaux et panneaux le long des routes, glissières au-dessus du vide
PO = []
for r in rt:
    r = np.array(r); cu = np.r_[0, np.cumsum(np.linalg.norm(np.diff(r, axis=0), axis=1))]; l = []
    for t in np.arange(12, cu[-1] - 8, 33.):
        p, q = [np.array([np.interp(y, cu, r[:, i]) for i in (0, 1)]) for y in (t, t + 2)]; d = (q - p) / np.linalg.norm(q - p); s = p + np.array([-d[1], d[0]]) * 9.5
        if math.hypot(*s) < 392 or route(s)[0] < 7.5 or not libre(*s, -60) or h(*s) < 3 or bil(bio, *s)[0] > .8: PO.append(l) if len(l) > 1 else None; l = []; continue
        l.append(len(O["poteau"])); put("poteau", s, rot_long(d))
    if len(l) > 1: PO.append(l)
    for t in np.arange(6, cu[-1] - 6, 4.):
        p, q = [np.array([np.interp(y, cu, r[:, i]) for i in (0, 1)]) for y in (t, t + 2)]; d = (q - p) / np.linalg.norm(q - p); w = np.array([-d[1], d[0]])
        for s in (-1, 1):
            e = p + w * s * 6.6
            if h(*p) - h(*(p + w * s * 24)) > 4.2 and math.hypot(*p) > 395 and route(e)[0] > 6.2: put("glissiere", e, rot_large(d) + (math.pi if s > 0 else 0))
# Éoliennes : crêtes dégagées de l'est et du sud
cand = [(h(x, z) + rng.uniform(0, 5), x, z) for x in range(-300, 900, 20) for z in range(-700, 860, 20) if libre(x, z, 25) and route((x, z))[0] > 38 and 8 < h(x, z) < 60 and bil(bio, x, z)[0] < .05 and bil(bio, x, z)[1] < .1 and not dans((x, z), 6)]
def grappe(cx, cz, ra, nb):
    l = []
    for y, x, z in sorted([q for q in cand if math.hypot(q[1] - cx, q[2] - cz) < ra], reverse=True):
        if all(math.hypot(x - a, z - b) > 88 for a, b in l) and all(math.hypot(x - q[0], z - q[1]) > 40 for q in O["pylone"] + O["ferme"] + O["logis"]) and len(l) < nb: l.append((x, z))
    [put("eolienne", p, rng.uniform(-.1, .1) + .6) for p in l]
grappe(690, -420, 230, 5); grappe(330, 650, 200, 4)
# Pompes du désert, château d'eau, phare, bateaux
while len(O["pompe"]) < 10:
    a, d = rng.uniform(0, 6.28), rng.uniform(125, 290); x, z = -660 + d * math.cos(a), 380 + d * math.sin(a)
    if h(x, z) > 5 and bil(bio, x, z)[1] > .7 and route((x, z))[0] > 16 and libre(x, z, -20) and all(math.hypot(x - q[0], z - q[1]) > 38 for q in O["pompe"]): put("pompe", (x, z), rng.uniform(0, 6.28))
put("chateau_eau", (105, 575)); q = HA[0]; put("chateau_eau", (q[0] + 64 * math.cos(q[2]) - 26 * math.sin(q[2]), q[1] + 64 * math.sin(q[2]) + 26 * math.cos(q[2])))
b = max(((math.hypot(x, z) - 6 * abs(h(x, z) - 8), x, z) for x in range(100, 900, 8) for z in range(500, 980, 8) if 5 < h(x, z) < 13 and libre(x, z, 40)), key=lambda q: q[0]); put("phare_mer", b[1:], 0)
while len(O["voilier"]) < 16:
    a = rng.uniform(0, 6.28); d = rng.uniform(930, 1220); x, z = d * math.cos(a), d * math.sin(a)
    if (abs(x) > 1010 or abs(z) > 1010 or h(x, z) < -9) and math.hypot(x - 800, z - 95) > 190 and math.hypot(x - 960, z + 210) > 150: put("voilier", (x, z), rng.uniform(-.6, .6) + 1.1, rng.uniform(1.1, 1.6))
essais = 0
while len(O["barque"]) < 14 and essais < 9000:
    essais += 1; a = rng.uniform(0, 6.28); d = rng.uniform(780, 1000); x, z = d * math.cos(a), d * math.sin(a)
    if -4 < h(x, z) < -1.2 and libre(x, z): put("barque", (x, z), rng.uniform(0, 6.28))
# Rochers : pentes, crêtes, rivages, quelques blocs dans les prés ; souches et tas de bois en forêt
RO = []; essais = 0
while len(RO) < 760 and essais < 60000:
    essais += 1; x, z = rng.uniform(-960, 960, 2); y = float(h(x, z)); g = math.hypot(h(x + 4, z) - h(x - 4, z), h(x, z + 4) - h(x, z - 4)) / 8; b = bil(bio, x, z)
    if y < -1.5 or b[2] > .02 or not libre(x, z, -45) or route((x, z))[0] < 11 or dans((x, z), 3): continue
    pr = .05 + .95 * min(1, max(0, g - .28) * 2.6) + (.8 if y < 2.6 else 0); 
    if b[1] > .5 and y > 3: pr *= .35
    if rng.random() > pr: continue
    for i in range(1 if pr < .1 else rng.integers(1, 5)):
        e = float(rng.lognormal(-.25, .55)) * (1.5 if g > .5 else 1.); e = min(e, 3.6) * (1. if i == 0 else .5); p = (x + rng.normal() * 2.2 * (i > 0), z + rng.normal() * 2.2 * (i > 0)); RO.append([round(p[0], 2), round(p[1], 2), round(rng.uniform(0, 6.28), 2), round(e, 2), int(rng.integers(0, 3)), round(float(b[0]), 2), round(float(min(1, b[1])), 2)])
essais = 0
while len(O["souche"]) < 90 and essais < 20000:
    essais += 1; x, z = rng.uniform(-900, 900, 2); b = bil(bio, x, z)
    if h(x, z) > 6 and b[0] < .3 and b[1] < .1 and b[2] < .01 and libre(x, z) and route((x, z))[0] > 12 and not dans((x, z), 4) and math.sin(x * .017) + math.sin(z * .021 + 1.3) + math.sin((x + z) * .011) > .4: put("rondins" if len(O["souche"]) % 4 == 3 and rng.random() < .8 else "souche", (x, z), rng.uniform(0, 6.28), rng.uniform(.8, 1.3))
# Chemins de terre : rue du hameau et accès à la route
CH = []
for x, z, an in HA:
    c = np.array([x, z], float); u = np.array([math.cos(an), math.sin(an)]); CH.append([c - u * 56, c + u * 56]); b = None
    for e in (c - u * 56, c + u * 56):
        t = np.clip(((e - SA) * SD).sum(1) / SL, 0, 1); q = SA + t[:, None] * SD; dd = np.linalg.norm(e - q, axis=1); k = int(dd.argmin()); b = min(b or (1e9,), (float(dd[k]), e, q[k]), key=lambda w: w[0])
    if b[0] < 260:
        e, q = b[1], b[2]; mi = (e + q) / 2 + np.array([-(q - e)[1], (q - e)[0]]) * rng.uniform(-.16, .16); L = [(1 - t) ** 2 * e + 2 * t * (1 - t) * mi + t * t * q for t in np.linspace(0, 1, 14)]; CH.append(L)
# Raster : 1024 px, 2 m
m = 1024; T = np.zeros((m, m, 3), np.uint8); xs = (np.arange(m) + .5) * 2.0039 - 1026 + 1.0; X, Z = np.meshgrid(xs, xs)
for c, u, v, a, b, ty in F:
    p = (X - c[0]) * u[0] + (Z - c[1]) * u[1]; q = (X - c[0]) * v[0] + (Z - c[1]) * v[1]; d = np.minimum(a - np.abs(p), b - np.abs(q)); k = d > -5; e = T[..., 1] / 255 * 12 - 4; k &= (d > e) | (T[..., 0] == 0); T[k, 0] = ty * 32; T[k, 1] = np.clip((d[k] + 4) / 12 * 255, 0, 255); T[k, 2] = int(((math.atan2(u[1], u[0]) / math.pi) % 1) * 255)
for L in CH:
    for a, b in zip(L, L[1:]):
        w = b - a; l2 = max(w @ w, 1e-6); i0, i1 = [int(np.clip((f(a[0], b[0]) + s + 1025) / 2.0039, 0, m)) for f, s in ((min, -14), (max, 14))]; j0, j1 = [int(np.clip((f(a[1], b[1]) + s + 1025) / 2.0039, 0, m)) for f, s in ((min, -14), (max, 14))]; XX, ZZ = X[j0:j1, i0:i1], Z[j0:j1, i0:i1]; t = np.clip(((XX - a[0]) * w[0] + (ZZ - a[1]) * w[1]) / l2, 0, 1); d = 2.5 - np.hypot(XX - a[0] - t * w[0], ZZ - a[1] - t * w[1]); s = T[j0:j1, i0:i1]; e = s[..., 1] / 255 * 12 - 4; k = (d > -4) & ((s[..., 0] == 0) | (d > -1.2) | ((s[..., 0] == 224) & (d > e))); s[k, 0] = 224; s[k, 1] = np.clip((d[k] + 4) / 12 * 255, 0, 255); s[k, 2] = int(((math.atan2(w[1], w[0]) / math.pi) % 1) * 255)
Image.fromarray(T).save(R + "/tex/champs.png", optimize=True)
c = np.asarray(Image.open(R + "/tex/carte.png")).astype(float); s = c.shape[0]; I = np.asarray(Image.fromarray(T).resize((s, s), 0)); COL = {1: (178, 150, 78), 2: (104, 80, 58), 3: (86, 122, 52), 4: (190, 172, 60), 5: (104, 138, 72), 6: (164, 146, 96), 7: (128, 108, 82)}
for t, k in COL.items(): w = (I[..., 0] == t * 32) & (I[..., 1] > (85 if t != 7 else 70)); c[w] = c[w] * .25 + np.array(k) * .75
for k in ("ferme", "logis", "grange"):
    for x, z, *_ in O[k]: i, j = int((x + 1024) / 2048 * s), int((z + 1024) / 2048 * s); c[max(j - 1, 0):j + 2, max(i - 1, 0):i + 2] = (150, 74, 52)
Image.fromarray(np.clip(c, 0, 255).astype(np.uint8)).save(R + "/tex/carte.png")
json.dump({"objets": O, "lignes": LI, "fils": PO, "rochers": RO, "hameaux": [[int(a), int(b), round(c, 3)] for a, b, c in HA], "parcelles": [[round(float(c[0]), 1), round(float(c[1]), 1), round(math.atan2(u[1], u[0]), 3), ty] for c, u, v, a, b, ty in F]}, open(R + "/data/campagne.json", "w"), separators=(",", ":")); print(len(HA), "hameaux", len(F), "champs", {k: len(l) for k, l in O.items()}, len(RO), "rochers")
