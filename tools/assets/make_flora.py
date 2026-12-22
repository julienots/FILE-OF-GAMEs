"""Fabrique kit/flora/ à partir des scans Poly Haven (CC0). Rejouable, étape par étape :

    PY=bl/bin/python                                   # Blender en module (bpy 5.1), numpy, scipy, pillow
    $PY tools/assets/make_flora.py alphas SRC TMP      # découpes manquantes du glTF (API Poly Haven)
    $PY tools/assets/make_flora.py cards  SRC TMP      # images de branches, fougères, herbes (rendus orthographiques)
    ensuite, dans l'ordre : herbs, atlas, trees, far (imposteurs), solid (rochers, souches, troncs), under (sous-bois), sources
Puis tools/assets/imports.py et `godot --headless --path . --import`.
Repère Godot partout (y haut, mètres).
"""
import json, math, os, pickle, sys, time, urllib.request
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
import flora_scan as F
from flora_scan import add, axis, clusters, components, material, prims, reset, shoot, Density

OUT = os.path.join(HERE, "..", "..", "kit", "flora")
SRC = TMP = ""
A = lambda n: f"{TMP}/src/{n}"                          # images 2k et découpes
tex = lambda n, t: f"{SRC}/{n}/textures/{t}_1k.jpg"
FIR_WOOD, PINE_WOOD = (.62, .60, .60), (.8, .78, .76)

# Arbres scannés : (modèle, maillage, bois, aiguilles, tronc, branches mortes)
TREES = {
    "sapin_a": ("fir_tree_01", 0, "fir_tree_01_bark", "fir_tree_01_twig", "fir_tree_01_trunk_a", "fir_tree_01_dead_branches"),
    "sapin_b": ("fir_tree_01", 1, "fir_tree_01_bark", "fir_tree_01_twig", "fir_tree_01_trunk_b", "fir_tree_01_dead_branches"),
    "sapin_c": ("fir_sapling_medium", 0, "fir_sapling_medium_branches", "fir_sapling_medium_twigs", None, "fir_sapling_medium_branches_dead"),
    "sapin_d": ("fir_sapling_medium", 1, "fir_sapling_medium_branches", "fir_sapling_medium_twigs", None, "fir_sapling_medium_branches_dead"),
    "pin": ("pine_tree_01", 1, "pine_tree_01_bark", "pine_tree_01_twig", "pine_tree_01_trunk_b", "pine_tree_01_dead_branches"),
}


SCANS = (("fir_tree_01", "twig_"), ("fir_sapling_medium", "twigs_"), ("pine_tree_01", "twig_"), ("fern_02", ""), ("nettle_plant", ""), ("shrub_02", ""), ("grass_medium_01", ""), ("grass_medium_02", ""))
SKINS = ("jolcham_oak_bark_01", "sakura_bark", "bark_brown_02")


def st_alphas():
    """Images 2k et découpes que le glTF de Poly Haven ne fournit pas, écorces."""
    os.makedirs(f"{TMP}/src", exist_ok=True); get = lambda u: urllib.request.urlopen(urllib.request.Request(u, headers={"User-Agent": "game-asset-build/1.0"}), timeout=90).read()
    def one(a, k, res, fmt, name):
        p = f"{TMP}/src/{name}.{fmt}"
        if os.path.exists(p): return
        f = json.loads(get("https://api.polyhaven.com/files/" + a)); open(p, "wb").write(get(f[k][res][fmt]["url"])); print("reçu", name, flush=True)
    for a, pre in SCANS:
        one(a, pre + "alpha" if pre else "Alpha", "2k", "png", a + "_alpha"); one(a, pre + "diff" if pre else "Diffuse", "2k", "jpg", a + "_diff"); one(a, pre + "nor_gl", "2k", "jpg", a + "_nor")
    for a in SKINS: one(a, "Diffuse", "1k", "jpg", a + "_diff"); one(a, "nor_gl", "1k", "jpg", a + "_nor")


def sources():
    names = sorted({t[0] for t in TREES.values()} | {a for a, _ in SCANS} | set(SKINS) | {"pine_bark"} | {v[0] for v in SOLIDS.values()})
    with open(f"{OUT}/SOURCES.md", "w") as f:
        f.write("# Sources\n\nModèles et textures Poly Haven, licence CC0 1.0 (https://polyhaven.com/license), découpés, allégés et recuits par `tools/assets/make_flora.py`.\n"
                "Les arbres nus (chêne, bouleau, arbres morts), les ronces et les champignons sont construits par le script, avec des écorces et des feuilles scannées.\n\n")
        for n in names: f.write(f"- {n} : https://polyhaven.com/a/{n}\n")


def scan(key):
    """Arbre scanné découpé en branches maîtresses, avec occlusion par sommet. Mis en cache."""
    f = f"{TMP}/scan_{key}.pkl"
    if os.path.exists(f): return pickle.load(open(f, "rb"))
    n, mi, wn, tn, trk, dn = TREES[key]; T = prims(n, mi); W, L = T[wn], T[tn]
    if trk: ax = axis(T[trk][0]); tr = None; trunk = T[trk]
    else:
        k, l = components(W[0], W[1]); hi = np.full(k, -1e9); lo = np.full(k, 1e9); np.maximum.at(hi, l, W[0][:, 1]); np.minimum.at(lo, l, W[0][:, 1])
        tr = int((hi - lo).argmax()); ax = axis(W[0][l == tr]); T3 = W[1].reshape(-1, 3); trunk = (W[0], T3[l[T3[:, 0]] == tr].ravel(), W[2])
    C = clusters(W, L, tr, ax)
    tri = L[1].reshape(-1, 3); D = Density(L[0][tri[::7]].mean(1), cell=.16)
    out = {"src": n, "wood": W, "twig": L, "trunk": trunk, "dead": T.get(dn), "cl": C, "ax": ax(np.linspace(0, 20, 81)), "ao_w": D.ao(W[0]), "ao_t": D.ao(L[0]), "dens": D,
           "h": float(L[0][:, 1].max())}
    pickle.dump(out, open(f, "wb"), protocol=4); print("scan", key, len(C), "branches, hauteur", round(out["h"], 2), flush=True)
    return out


def frame(P, a):
    """Repère d'une branche : s (droite), d (longueur), n (dessus)."""
    c = P - a; w = np.linalg.norm(c, axis=1); d = (c * w[:, None]).mean(0); d /= np.linalg.norm(d)
    s = np.cross(d, [0, 1, 0]); s /= np.linalg.norm(s); return s, d, np.cross(s, d)


def twig_mats(key):
    n, _, wn, tn, _, _ = TREES[key]; base = "fir_sapling_medium" if "sapling" in n else n
    bark = {"fir_tree_01": "fir_tree_01_bark_diff", "fir_sapling_medium": "fir_sapling_medium_branches_diff", "pine_tree_01": "pine_tree_01_bark_diff"}[n]
    return material("w_" + key, tex(n, bark)), material("t_" + key, A(base + "_diff.jpg"), A(base + "_alpha.png"))


def st_cards():
    """Bibliothèque d'images : chaque branche vue de dessus et de profil, en mètres."""
    lib = {}; os.makedirs(f"{TMP}/cards", exist_ok=True)
    def save(name, col, al, nor, **kw):
        np.savez_compressed(f"{TMP}/cards/{name}.npz", col=col.astype(np.float16), al=al.astype(np.float16), nor=nor.astype(np.float16)); lib[name] = kw
        print("carte", name, {k: (np.round(v, 2).tolist() if not isinstance(v, str) else v) for k, v in kw.items()}, flush=True)
    picks = {"sapin_b": 4, "sapin_c": 2, "pin": 3}
    for key, k in picks.items():
        T = scan(key); L, W = T["twig"], T["wood"]; info = []
        for iw, it, a in T["cl"]:
            if len(it) < 3000: continue
            q = L[0][it[::3]]; s, d, n = frame(q, a); c = q - a
            info.append((np.percentile(c @ d, 98), np.ptp(np.percentile(c @ s, [2, 98])), np.ptp(np.percentile(c @ n, [2, 98])), len(it) // 3, iw, it, a, s, d, n))
        info.sort(key=lambda t: -t[3] * t[1] / t[2])
        best = [t for t in info if t[0] > 1.9][:k]
        for j, (ln, wd, th, cnt, iw, it, a, s, d, n) in enumerate(best):
            sc = reset(48); mw, mt = twig_mats(key)
            Dl = Density(L[0][it[::3]], cell=.07); wv, tv = np.unique(iw), np.unique(it)
            aw = np.ones(len(W[0])); aw[wv] = Dl.ao(W[0][wv]); at = np.ones(len(L[0])); at[tv] = Dl.ao(L[0][tv])
            add(W[0], iw, W[2], mw, aw); add(L[0], it, L[2], mt, at)
            q = np.vstack([L[0][it], W[0][iw]]) - a; x, y, z = q @ s, q @ d, q @ n
            x0, x1 = np.percentile(x, [.1, 99.9]); z0, z1 = np.percentile(z, [.1, 99.9]); y0, y1 = max(-.05, y.min()), np.percentile(y, 99.95)
            # profil moyen (hauteur de la branche le long de sa longueur) pour courber la carte
            ty = np.linspace(0, y1, 9); prof = [float(np.median(z[np.abs(y - t) < y1 / 9])) if (np.abs(y - t) < y1 / 9).sum() > 20 else 0. for t in ty]; prof[0] = 0.
            nm = f"{key}{j}"; o = a + d * (y0 + y1) / 2
            r = shoot(o + s * (x0 + x1) / 2 + n * (z0 + z1) / 2, s, d, x1 - x0, y1 - y0, 320 if key != "pin" else 448, 640, TMP, clean=.05); save(nm + "h", *r, x=(x0, x1), y=(y0, y1), prof=prof, z=(z0, z1), kind=key)
            r = shoot(o + s * (x0 + x1) / 2 + n * (z0 + z1) / 2, n, d, z1 - z0, y1 - y0, 192, 640, TMP, clean=.05); save(nm + "v", *r, x=(z0, z1), y=(y0, y1), prof=prof, kind=key)
    pickle.dump(lib, open(f"{TMP}/cards/lib_arbres.pkl", "wb"))


def st_herbs():
    """Images du sous-bois et rameaux nus."""
    import flora_grow as G
    lib = {}
    def save(name, r, **kw):
        col, al, nor = r; np.savez_compressed(f"{TMP}/cards/{name}.npz", col=col.astype(np.float16), al=al.astype(np.float16), nor=nor.astype(np.float16)); lib[name] = kw; print("carte", name, kw, flush=True)
    X, Y, Z = np.eye(3)
    def side(name, parts, m, px, py, w=None, h=None, ao=1.0, clean=0.0):
        """parts : [(P, I, U)] déjà placées ; vue de face, pied en y = 0."""
        q = np.vstack([p[0][np.unique(p[1])] for p in parts]); w = w or 2.02 * np.abs(q[:, 0]).max(); h = h or q[:, 1].max() * 1.02
        D = Density(q, cell=max(w, h) / 24, k=ao)
        for (P, I, U), mm in zip(parts, m if isinstance(m, list) else [m] * len(parts)):
            a = D.ao(P, [(0, 1, 0), (.7, .7, 0), (-.7, .7, 0), (0, .7, .7)]) if ao else np.ones(len(P)); add(P, I, U, mm, .25 + .75 * a if ao else a)
        save(name, shoot(np.array([0, h / 2, 0]), X, Y, w, h, px, py, TMP, clean=clean), w=w, h=h)
    def put(p, s=1.0, a=0.0, x=0.0, z=0.0, tilt=0.0):
        P, I, U = p; c, k = math.cos(a), math.sin(a); Q = np.stack([P[:, 0] * c + P[:, 2] * k, P[:, 1], P[:, 2] * c - P[:, 0] * k], 1) * s
        Q[:, 0] += Q[:, 1] * tilt; return Q + np.array([x, 0, z], np.float32), I, U
    one = lambda n, node: next(iter(prims(n, node).values()))
    # rameaux nus
    for kind, bark in (("mort", ("bark_brown_02", (.55, .53, .52))), ("chene", ("jolcham_oak_bark_01", (.5, .47, .45))), ("bouleau", ("bark_brown_02", (.42, .3, .28)))):
        for j in range(2):
            reset(64); sk = G.spray(11 + j * 7, kind); P, I, U = G.tubes(sk, (6, 5, 4, 3, 3, 3)); m = material("b", A(bark[0] + "_diff.jpg"), tint=bark[1])
            lv = np.ones(len(P)); add(P, I, U, m, lv); x = np.abs(P[:, 0]).max() * 1.02; y1 = P[:, 1].max() * 1.01
            save(f"{kind}{j}", shoot(np.array([0, y1 / 2, 0]), X, Y, 2 * x, y1, 256, 384, TMP), x=(-x, x), y=(0, y1))
    # herbes : touffes composées des brins scannés
    g = np.random.default_rng(3); GR = [one("grass_medium_01", f"_{k}_LOD0") for k in ("large_a", "large_b", "large_c", "mid_a", "mid_b", "mid_c", "tall_a", "tall_b", "tall_c")]
    G2 = [one("grass_medium_02", f"_{k}") for k in "abcde"]
    def tuft(src, n, w, s0, s1, tilt=.25):
        out = []
        for i in range(n):
            x = (i + .5) / n * 2 - 1 + g.uniform(-.1, .1); out.append(put(src[g.integers(len(src))], g.uniform(s0, s1) * (1.05 - .35 * x * x), g.uniform(0, 6.28), x * w / 2 * .8, g.uniform(-.06, .06), x * tilt))
        return out
    for nm, src, n, w, s0, s1, tint, px, py in (("herbe_rase", GR[:6], 9, .5, .75, 1.1, (.8, .86, .7), 384, 192), ("herbe_haute", GR[3:] + G2[2:], 13, .55, 1.3, 2.1, (.78, .84, .68), 384, 384), ("herbe_seche", G2[1:] + GR[6:], 12, .5, 1.5, 2.3, (1.15, .92, .6), 384, 384)):
        reset(64); m1 = material("g1", A("grass_medium_01_diff.jpg"), A("grass_medium_01_alpha.png"), tint); m2 = material("g2", A("grass_medium_02_diff.jpg"), A("grass_medium_02_alpha.png"), tint)
        ids = {id(p[0]): m1 for p in GR}; parts = []; ms = []
        for i in range(n):
            j = g.integers(len(src)); p = src[j]; x = (i + .5) / n * 2 - 1 + g.uniform(-.1, .1)
            parts.append(put(p, g.uniform(s0, s1) * (1.05 - .35 * x * x), g.uniform(0, 6.28), x * w * .38, g.uniform(-.06, .06), x * .25)); ms.append(m1 if id(p[0]) in ids else m2)
        side(nm, parts, ms, px, py, ao=.9)
    # orties
    for nm, ks in (("ortie0", ("tall_a", "medium_a")), ("ortie1", ("tall_b", "medium_b"))):
        reset(64); m = material("n", A("nettle_plant_diff.jpg"), A("nettle_plant_alpha.png"), (.8, .85, .75)); q = [one("nettle_plant", f"_{k}_LOD0") for k in ks]
        side(nm, [put(q[0], 4.2, .3, .0), put(q[1], 4.0, 1.3, -.2, .05, -.12), put(q[1], 3.6, 2.6, .2, -.05, .15), put(q[0], 3.1, 3.4, .12, .08, .1)], m, 256, 384, ao=.8)
    # buissons
    for nm, k in (("buisson0", "_a"), ("buisson1", "_c")):
        reset(64); m = material("s", A("shrub_02_diff.jpg"), A("shrub_02_alpha.png"), (.75, .8, .7)); P, I, U = one("shrub_02", k); u = np.unique(I); P = P - [P[u][:, 0].mean(), P[u][:, 1].min(), P[u][:, 2].mean()]
        side(nm, [(P.astype(np.float32), I, U)], m, 384, 320, ao=.8)
    # ronces : tiges arquées, feuilles dentées de l'ortie par trois
    for j in range(2):
        g = np.random.default_rng(40 + j); reset(64); ml = material("r", A("nettle_plant_diff.jpg"), A("nettle_plant_alpha.png"), (.62, .66, .5)); mt = material("rt", (.07, .03, .025)); W = []; LP, LI, LU = [], [], []
        for k in range(6):
            x0 = g.uniform(-.25, .25); sgn = 1 if k % 2 else -1; Q, S = G.limb(g, [x0, 0, g.uniform(-.1, .1)], [sgn * g.uniform(.3, .8), 1, 0], g.uniform(.65, 1.1), .005, .002, 10, .08, 0); t = np.linspace(0, 1, 11)
            Q[:, 0] += sgn * t ** 2 * .2; Q[:, 1] -= t ** 2.2 * g.uniform(.3, .6); Q[:, 1] = np.maximum(Q[:, 1], .02); W.append((0, Q, S, 1, k))
            for i in range(1, 11):
                for b in (-1, 0, 1):
                    if g.random() < .12: continue
                    sz = g.uniform(.10, .155) * (1.15 if b == 0 else .9); d = np.array([sgn * .3 + b * .8 + g.normal(0, .25), g.uniform(.1, .7), g.normal(0, .5)]); d /= np.linalg.norm(d); r = np.cross(d, [0, .35, 1]); r /= np.linalg.norm(r); o = Q[i] + d * .02; c = len(LP) * 4
                    LP.append([o - r * sz / 2, o + r * sz / 2, o + r * sz / 2 + d * sz, o - r * sz / 2 + d * sz]); LU.append([(.37, .845), (.59, .845), (.59, .622), (.37, .622)]); LI += [c, c + 1, c + 2, c, c + 2, c + 3]
        P, I, U = G.tubes(W, (4,) * 6); side(f"ronce{j}", [(P, I, U), (np.array(LP, np.float32).reshape(-1, 3), np.array(LI), np.array(LU, np.float32).reshape(-1, 2))], [mt, ml], 384, 256, ao=.7)
    pickle.dump(lib, open(f"{TMP}/cards/lib_herbes.pkl", "wb"))


# ---------------------------------------------------------------- atlas des feuilles et rameaux
# Écorces : (couleur, normale, teinte) répétables, 1 m par image.
BARKS = {
    "sapin": (lambda: tex("fir_tree_01", "fir_tree_01_bark_diff"), lambda: tex("fir_tree_01", "fir_tree_01_bark_nor_gl"), (.95, .92, .92)),
    "pin": (lambda: f"{SRC}/../tex/pine_bark/diff.jpg", lambda: f"{SRC}/../tex/pine_bark/nor.jpg", (.72, .66, .64)),
    "chene": (lambda: A("jolcham_oak_bark_01_diff.jpg"), lambda: A("jolcham_oak_bark_01_nor.jpg"), (.82, .82, .8)),
    "mort": (lambda: A("bark_brown_02_diff.jpg"), lambda: A("bark_brown_02_nor.jpg"), None),
    "bouleau": (lambda: A("sakura_bark_diff.jpg"), lambda: A("sakura_bark_nor.jpg"), None),
}
FERN = [(.085, .105, .24, .80), (.31, .02, .46, .765), (.54, .02, .665, .47), (.715, .10, .84, .83)]   # frondes dans l'image de fern_02
FIR = (.50, .60, .50); PINE = (.62, .72, .60)
GRADE = {"sapin": FIR, "pin": PINE, "mort": (.9, .88, .86), "chene": (.8, .8, .8), "bouleau": (.8, .8, .8), "herbe": (.62, .66, .5), "ortie": (.6, .7, .55), "buisson": (.55, .62, .5), "ronce": (.75, .8, .7), "fougere": (.62, .68, .5)}
SIZE = {"sapin_h": (272, 480), "sapin_v": (136, 480), "pin_h": (384, 480), "pin_v": (160, 480)}


def lin(a): return np.where(a <= .04045, a / 12.92, ((a + .055) / 1.055) ** 2.4)
def srgb(a): a = np.clip(a, 0, 1); return np.where(a <= .0031308, a * 12.92, 1.055 * np.maximum(a, 1e-9) ** (1 / 2.4) - .055)


def resize(a, w, h):
    from PIL import Image
    if a.ndim == 2: a = a[..., None]
    return np.stack([np.asarray(Image.fromarray(a[..., k].astype(np.float32), "F").resize((w, h), Image.LANCZOS)) for k in range(a.shape[2])], 2)


def bark_images(name, px=512):
    """Couleur (linéaire) et normale d'une écorce répétable ; bouleau et bois mort sont retouchés."""
    from PIL import Image
    c, n, t = BARKS[name]; load = lambda f: np.asarray(Image.open(f).convert("RGB")).astype(np.float32) / 255
    C, N = lin(load(c())), load(n())
    if C.shape[0] > C.shape[1]: C, N = C[:C.shape[1] * 2], N[:C.shape[1] * 2]; hpx = px * 2
    else: hpx = px
    C = np.clip(resize(C, px, hpx), 0, 1); N = np.clip(resize(N, px, hpx), 0, 1); L = C @ [.3, .59, .11]
    if name == "mort":      # bois gris, blanchi par les hivers
        C = np.stack([L * 1.05, L * .97, L * .88], 2) * .85 + C * .12
    elif name == "bouleau":     # écorce blanche, traits noirs horizontaux et cicatrices
        from scipy import ndimage
        g = np.random.default_rng(5); per = lambda sy, sx: ndimage.gaussian_filter(g.normal(size=(hpx, px)), (sy, sx), mode="wrap"); nz = lambda a: (a - a.mean()) / a.std()
        det = nz(L - ndimage.gaussian_filter(L, 40, mode="wrap")); streak = nz(per(1.6, 22)); blot = nz(per(9, 26)); big = nz(per(60, 40))
        mark = np.clip((streak - 1.15) * 2.2, 0, 1) * np.clip(.6 + .5 * big, 0, 1); scar = np.clip((blot - 1.9) * 2.5, 0, 1); d = np.clip(np.maximum(mark, scar), 0, 1)[..., None]
        base = np.array([.50, .475, .43]) * (1 + .10 * det + .07 * big)[..., None]; C = base * (1 - d) + np.array([.022, .018, .016]) * d
        gy, gx = np.gradient(ndimage.gaussian_filter(d[..., 0], 1.2, mode="wrap")); N = N * .6 + .4 * np.array([.5, .5, 1]) + np.stack([gx * .8, -gy * .8, gx * 0], 2)
    else: C = C * np.array(t)
    return np.clip(C, 0, 1), np.clip(N, 0, 1)


def crisp(c, a, carve):
    """Relief d'une image de rameau : contraste local renforcé ; les aiguilles du fond, sombres, laissent passer le jour."""
    from scipy import ndimage
    lum = c @ np.array([.3, .6, .1], np.float32); g = lambda q: ndimage.gaussian_filter(q, 7); r = lum / np.maximum(g(lum * a) / np.maximum(g(a), 1e-3), 1e-4); c = c * np.clip(r, .45, 2.0)[..., None] ** (1.5 if carve else .8)
    if carve: a = a * (.25 + .75 * np.clip((r - .62) / .25, 0, 1))
    return c, a


def st_atlas():
    """Un seul atlas : branches, rameaux, herbes, fougères, bandes d'écorce pour les arbres à mi-distance."""
    from PIL import Image
    from scipy import ndimage
    lib = {}
    for f in ("lib_arbres", "lib_herbes"): lib.update(pickle.load(open(f"{TMP}/cards/{f}.pkl", "rb")))
    tiles = {}
    for n, kw in lib.items():
        d = np.load(f"{TMP}/cards/{n}.npz"); c, a, m = (d[k].astype(np.float32) for k in ("col", "al", "nor")); fam = next(k for k in GRADE if n.startswith(k)); h, w = a.shape
        k = f"{fam}_{n[-1]}"
        if k in SIZE: w, h = SIZE[k]
        hole = a < .25; idx = ndimage.distance_transform_edt(hole, return_distances=False, return_indices=True) if hole.any() and not hole.all() else None
        if idx is not None: c, m = c[tuple(idx)], m[tuple(idx)]
        c, a = resize(c, w, h), np.clip(resize(a, w, h)[..., 0], 0, 1); c, a = crisp(c, a, fam in ("sapin", "pin")); tiles[n] = [c * GRADE[fam], a, resize(m, w, h), kw]
    load = lambda f, m="RGB": np.asarray(Image.open(f).convert(m)).astype(np.float32) / 255
    C, a, N = lin(load(A("fern_02_diff.jpg"))), load(A("fern_02_alpha.png"), "L"), load(A("fern_02_nor.jpg")); H, W = a.shape
    for i, (x0, y0, x1, y1) in enumerate(FERN):
        q = np.s_[int(y0 * H):int(y1 * H), int(x0 * W):int(x1 * W)]; ca, aa, na = C[q], a[q], N[q]; lb, nb = ndimage.label(aa > .3); aa = aa * (ndimage.binary_dilation(lb == np.bincount(lb.ravel())[1:].argmax() + 1, iterations=2)); idx = ndimage.distance_transform_edt(aa < .3, return_distances=False, return_indices=True)
        tiles[f"fougere{i}"] = [resize(ca[tuple(idx)], 128, 448) * GRADE["fougere"], np.clip(resize(aa, 128, 448)[..., 0], 0, 1), resize(na, 128, 448), {}]
    for n in BARKS:
        c, m = bark_images(n); r = c.shape[0] // c.shape[1]; c = np.tile(c, (3 - r + 1, 1, 1)); m = np.tile(m, (3 - r + 1, 1, 1)); tiles["ecorce_" + n] = [resize(c, 64, 480), np.ones((480, 64), np.float32), resize(m, 64, 480) * .5 + .5 * np.array([.5, .5, 1]), {}]
    # rangement par étagères
    S, pad = 2048, 6; order = sorted(tiles, key=lambda n: (-tiles[n][1].shape[0], -tiles[n][1].shape[1])); shelves = []; pos = {}
    for n in order:
        h, w = tiles[n][1].shape; w += 2 * pad; h += 2 * pad
        for sh in shelves:
            if h <= sh[1] and sh[2] + w <= S: break
        else: y = sum(q[1] for q in shelves); sh = [y, h, 0]; shelves.append(sh)
        pos[n] = (sh[2] + pad, sh[0] + pad); sh[2] += w
    Hh = int(math.ceil(sum(q[1] for q in shelves) / 256) * 256); print("atlas", S, "x", Hh, len(tiles), "tuiles")
    col = np.zeros((Hh, S, 3), np.float32); al = np.zeros((Hh, S), np.float32); nor = np.zeros((Hh, S, 3), np.float32) + (.5, .5, 1); rect = {}
    for n, (c, a, m, kw) in tiles.items():
        x, y = pos[n]; h, w = a.shape; e = lambda q: np.pad(q, ((pad, pad), (pad, pad)) + ((0, 0),) * (q.ndim - 2), "edge"); q = np.s_[y - pad:y + h + pad, x - pad:x + w + pad]
        col[q] = e(c); al[y:y + h, x:x + w] = a; nor[q] = e(m); rect[n] = {"r": (x / S, y / Hh, (x + w) / S, (y + h) / Hh), **kw}
        if n.startswith("ecorce"): al[q] = 1
    nor = nor * 2 - 1; nor /= np.maximum(np.linalg.norm(nor, axis=2, keepdims=True), 1e-3); nor = nor * .5 + .5
    im = lambda a: (np.clip(a, 0, 1) * 255 + .5).astype(np.uint8)
    Image.fromarray(np.dstack([im(srgb(col)), im(al)]), "RGBA").save(f"{OUT}/leaf_col.png", optimize=True)
    Image.fromarray(im(nor)).save(f"{OUT}/leaf_nor.jpg", quality=92, subsampling=0)
    for n in BARKS:
        c, m = bark_images(n); Image.fromarray(im(srgb(c))).save(f"{OUT}/bark_{n}_col.jpg", quality=90, subsampling=0); Image.fromarray(im(m)).save(f"{OUT}/bark_{n}_nor.jpg", quality=92, subsampling=0)
    pickle.dump(rect, open(f"{TMP}/rect.pkl", "wb"))


# ---------------------------------------------------------------- maillages
class Build:
    """Accumule des triangles : position, normale, uv, couleur (R occlusion, G balancement, B phase, A feuille)."""
    def __init__(self): self.V, self.N, self.U, self.C, self.I, self.n = [], [], [], [], [], 0
    def add(self, V, N, U, C, I): V = np.asarray(V, np.float32); self.V.append(V); self.N.append(np.asarray(N, np.float32)); self.U.append(np.asarray(U, np.float32)); self.C.append(np.asarray(C, np.float32)); self.I.append(np.asarray(I, np.int64).reshape(-1, 3) + self.n); self.n += len(V)
    def tris(self): return sum(len(i) for i in self.I)
    def out(self, mat, scale=1.0): return (mat, np.vstack(self.V) * scale, np.vstack(self.N), np.vstack(self.U), np.vstack(self.C), np.vstack(self.I))


def uvr(r, u, v): return np.stack([r[0] + (r[2] - r[0]) * u, r[1] + (r[3] - r[1]) * v], -1)


def outward(P, n, ax):
    c = np.stack([np.interp(P[:, 1], np.linspace(0, 20, 81), ax[:, k]) for k in (0, 1)], -1); r = P.copy(); r[:, 1] = 0; r[:, 0] -= c[:, 0]; r[:, 2] -= c[:, 1]; r /= np.maximum(np.linalg.norm(r, axis=1, keepdims=True), .15)
    q = r * .6 + np.array([0, .6, 0]) + n * .3; return q / np.linalg.norm(q, axis=1, keepdims=True)


def strip(B, a, s, d, n, xs, ys, off, r, ao, ax, phase, sway=1.0, drop=0.0):
    """Bande de carte : xs = bords (gauche..droite), ys = stations, off(y) = décalage selon n, drop = bords retombants."""
    nx, ny = len(xs), len(ys); P = []; uv = []; w = xs[-1] - xs[0]
    for y in ys:
        for x in xs:
            e = abs(x - (xs[0] + xs[-1]) / 2) / (w / 2); P.append(a + s * x + d * y + n * (off(y) - drop * e * w)); uv.append(((x - xs[0]) / w, 1 - (y - ys[0]) / (ys[-1] - ys[0])))
    P = np.array(P); uv = np.array(uv); t = np.repeat((np.array(ys) - ys[0]) / (ys[-1] - ys[0]), nx)
    C = np.stack([ao(P) if callable(ao) else np.full(len(P), ao), t ** 1.3 * sway, np.full(len(P), phase), np.ones(len(P))], 1)
    I = [q for j in range(ny - 1) for i in range(nx - 1) for q in ((j * nx + i, j * nx + i + 1, (j + 1) * nx + i), (j * nx + i + 1, (j + 1) * nx + i + 1, (j + 1) * nx + i))]
    B.add(P, outward(P, n, ax) if ax is not None else np.tile(n, (len(P), 1)), uvr(r, uv[:, 0], uv[:, 1]), C, I)


def scan_trunk(T, h0, sides, hs, mul=1.0):
    """Anneaux du tronc relevés sur le scan : rayon par direction et par hauteur, racines comprises."""
    P, I, _ = T["trunk"]; P = P[np.unique(I)]; ys = np.linspace(0, 20, 81); c = np.stack([np.interp(P[:, 1], ys, T["ax"][:, k]) for k in (0, 1)], -1); q = P[:, [0, 2]] - c; r = np.linalg.norm(q, axis=1); th = np.arctan2(q[:, 1], q[:, 0]) % (2 * math.pi)
    V, N, U, R0 = [], [], [], 0
    for h in hs:
        dh = .05 if h < .6 else .25; m = np.abs(P[:, 1] - h) < dh; ctr = np.array([np.interp(h, ys, T["ax"][:, k]) for k in (0, 1)]); med = np.median(r[m]) if m.any() else .02
        for j in range(sides + 1):
            a = 2 * math.pi * (j % sides) / sides; w = m & (np.abs((th - a + math.pi) % (2 * math.pi) - math.pi) < math.pi / sides); rr = np.percentile(r[w], 70) if w.sum() > 4 else med
            if h > .6: rr = rr * .4 + med * .6
            rr = max(rr * mul, .012); R0 = max(R0, med if h > 1 else 0); V.append((ctr[0] + math.cos(a) * rr, h, ctr[1] + math.sin(a) * rr)); N.append((math.cos(a), .15 if h < .4 else 0, math.sin(a)))
    return np.array(V), np.array(N), R0 * mul


def grid(rows, k, flip=True):
    F = [t for i in range(rows - 1) for j in range(k) for t in ((i * (k + 1) + j, (i + 1) * (k + 1) + j, i * (k + 1) + j + 1), (i * (k + 1) + j + 1, (i + 1) * (k + 1) + j, (i + 1) * (k + 1) + j + 1))]; return np.array(F)


def conifer(key, rect):
    """Sapin ou pin scanné -> (près, mi-distance), hauteur ramenée à 1."""
    T = scan(key); h0 = T["h"]; ax = T["ax"]; ao = lambda P: T["dens"].ao(P); near, mid, wood = Build(), Build(), Build(); g = np.random.default_rng(len(key) * 7 + ord(key[-1])); young = "sapling" in T["src"]
    fam = "pin" if key == "pin" else "sapin"; lib = sorted({n[:-1] for n in rect if n.startswith(fam) and n[-1] in "hv"}); bark = fam
    if fam == "sapin": lib = [n for n in lib if n.startswith("sapin_c" if young else "sapin_b")]
    # tronc
    top = h0 * .94; hs = [-.06, .06, .18, .4, .9, 2, 3.6, 5.5, 7.5, 9.5, 11.5, top] if not young else [-.05, .15, .6, 1.5, 3, 4.5, 6, top]; hs = [h for h in hs if h <= top]; k = 10 if not young else 7
    V, N, r0 = scan_trunk(T, h0, k, hs, 1.0 if not young else 1.35); wrap = max(1, round(2 * math.pi * r0)) if not young else 1; hh = V[:, 1]; u = np.tile(np.arange(k + 1) / k * wrap, len(hs)); shade = np.clip(ao(V + N * .15) * 1.1, .25, 1)
    wood.add(V, N, np.stack([u, -hh / (1.0 if not young else .7)], -1), np.stack([shade, hh * 0, hh * 0, hh * 0], 1), grid(len(hs), k))
    km = 5; hm = [hs[0], .5, top * .45, top]; Vm, Nm, _ = scan_trunk(T, h0, km, hm, 1.0 if not young else 1.35); r = rect["ecorce_" + bark]["r"]; mid.add(Vm, Nm, uvr(r, np.tile(np.arange(km + 1) / km, 4), 1 - np.clip(Vm[:, 1] / h0, 0, 1)), np.stack([np.clip(ao(Vm + Nm * .15) * 1.1, .25, 1), Vm[:, 1] * 0, Vm[:, 1] * 0, Vm[:, 1] * 0], 1), grid(4, km))
    # branches
    info = []
    for iw, it, a in T["cl"]:
        if len(it) < 600: continue
        q = T["twig"][0][it[::3]]; s, d, n = frame(q, a); c = q - a; x, y, z = c @ s, c @ d, c @ n; L = np.percentile(y, 98); info.append((len(it), a, s, d, n, L, np.percentile(x, [2, 98]), np.percentile(z, [2, 98]), [0.] + [float(np.median(z[np.abs(y - L * t) < L / 8])) if (np.abs(y - L * t) < L / 8).sum() > 8 else 0. for t in (1 / 3, 2 / 3, 1)]))
    info.sort(key=lambda t: -t[0]); lim = 62; keep = info[:lim]; boost = 1.0 + .25 * min(1, max(0, len(info) - lim) / lim)
    for j, (cnt, a, s, d, n, L, (x0, x1), (z0, z1), pf) in enumerate(keep):
        want = (x1 - x0) / L; nm = min(lib, key=lambda m: abs(np.ptp(rect[m + "h"]["x"]) / rect[m + "h"]["y"][1] - want) + g.uniform(0, .35)); H, Vv = rect[nm + "h"], rect[nm + "v"]; k = L * 1.06 / H["y"][1]; kw = k * np.clip(want / (np.ptp(H["x"]) / H["y"][1]), .8, 1.25) * boost
        a = a - d * .05; ph = g.uniform(); flip = -1 if g.random() < .5 else 1; hx = [H["x"][0] * kw, 0 if H["x"][0] < 0 < H["x"][1] else np.mean(H["x"]) * kw, H["x"][1] * kw]; ys = np.linspace(0, L * 1.04, 4); prof = lambda y: float(np.interp(y / L, (0, 1 / 3, 2 / 3, 1), pf))
        # carte vue de dessus, courbée, bords retombants
        ss = s * flip; nn = n * flip if False else n
        def card(B, xs, ys):
            uvx = (np.array(xs) - hx[0]) / (hx[2] - hx[0]); P = np.array([a + ss * x + d * y + n * (prof(y) - .10 * abs(x)) for y in ys for x in xs]); tv = np.repeat(np.array(ys) / ys[-1], len(xs)); uv = uvr(H["r"], np.tile(uvx, len(ys)), 1 - tv)
            C = np.stack([ao(P), tv ** 1.3, np.full(len(P), ph), np.ones(len(P))], 1); nx = len(xs); B.add(P, outward(P, n, ax), uv, C, [q for jj in range(len(ys) - 1) for i in range(nx - 1) for q in ((jj * nx + i, jj * nx + i + 1, (jj + 1) * nx + i), (jj * nx + i + 1, (jj + 1) * nx + i + 1, (jj + 1) * nx + i))])
        def vcard(B, ys):
            zs = np.array(Vv["x"]) * k; P = np.array([a + n * z + d * y for y in ys for z in zs]); tv = np.repeat(np.array(ys) / ys[-1], 2); C = np.stack([ao(P), tv ** 1.3, np.full(len(P), ph), np.ones(len(P))], 1)
            B.add(P, outward(P, n * .5, ax), uvr(Vv["r"], np.tile([0., 1.], len(ys)), 1 - tv), C, [q for jj in range(len(ys) - 1) for q in ((jj * 2, jj * 2 + 1, jj * 2 + 2), (jj * 2 + 1, jj * 2 + 3, jj * 2 + 2))])
        card(near, hx, ys); vcard(near, ys[[0, 2, 3]] if len(keep) < 50 else ys[[0, 3]])
        if j < 50: card(mid, [hx[0], hx[2]], ys[[0, 2, 3]] if len(keep) < 45 else ys[[0, 3]]); vcard(mid, ys[[0, 3]])
    # cime : trois rameaux dressés autour de la flèche
    c = np.array([np.interp(top, np.linspace(0, 20, 81), ax[:, 0]), 0, np.interp(top, np.linspace(0, 20, 81), ax[:, 1])]); ln = h0 * (.17 if not young else .15)
    for i in range(3):
        t = rect[lib[i % len(lib)] + "h"]; a = i * math.pi / 3 + .3; s = np.array([math.cos(a), 0, math.sin(a)]); n = np.array([-s[2], 0, s[0]]); d = np.array([0, 1., 0]); w = ln * (.24 if fam == "sapin" else .4)
        for B in (near, mid)[:2 if i < 2 else 1]: strip(B, c + d * (h0 * 1.0 - ln), s, d, n, [-w, w], [0, ln], lambda y: 0., t["r"], .95, ax, g.uniform(), .6)
    # rameaux morts sous la couronne
    if T["dead"] is not None:
        P, I, _ = T["dead"]; nn, l = components(P, I); q = 0
        for c in sorted(range(nn), key=lambda c: -np.linalg.norm(np.ptp(P[l == c], axis=0)))[:14 if not young else 8]:
            v = P[l == c]
            if len(v) < 12: continue
            rad = np.linalg.norm(v[:, [0, 2]], axis=1); a = v[rad.argmin()]; s, d, n = frame(v, a); L = np.percentile((v - a) @ d, 99); r = rect[f"mort{q % 2}"]; q += 1; L *= 1.25; w = np.ptp(r["x"]) / r["y"][1] * L; rr = r["r"]; s2 = s * .8 + n * .6
            strip(near, a - d * .04, s2, d, n, [-w / 2, w / 2], [0, L * 1.05], lambda y: 0., rr, .7, ax, g.uniform(), .5)
    return near, wood, mid, h0, bark


def bare(sk, H, kind, rect, seed, budget=1400):
    """Arbre nu : tronc et maîtresses en tubes, rameaux en cartes."""
    import flora_grow as G
    g = np.random.default_rng(seed); near, wood, mid = Build(), Build(), Build(); r = rect["ecorce_" + kind]["r"]; big = [q for q in sk if q[0] <= 1]; two = sorted([q for q in sk if q[0] == 2], key=lambda q: -q[3])
    ao = lambda P: np.clip(.62 + .5 * P[:, 1] / H, 0, 1); flare = lambda i, a: 1.0 + (.55 + .3 * math.sin(a * 3 + seed)) * (i == 0) + (.16 + .08 * math.sin(a * 3 + seed)) * (i == 1)
    def tube(B, q, k, step, atlas):
        l, P, R, ln, _ = q; ix = sorted(set(list(range(0, len(P), step)) + [len(P) - 1])); P, R = P[ix], R[ix]; wrap = max(1, round(R[0] * 6.28)) if not atlas else 1
        V, N, U, I = G.tube(P, R, k, 1.0, wrap, flare if l == 0 and P[0][1] < .5 else None, cap=l == 0 and not atlas)
        if atlas: U = uvr(r, U[:, 0], np.clip(1 + U[:, 1] / H, 0, 1))
        B.add(V, N, U, np.stack([ao(V), V[:, 0] * 0, V[:, 0] * 0, V[:, 0] * 0], 1), I)
    for q in big:
        th = q[2][0]; tube(wood, q, 9 if q[0] == 0 else (6 if th > .12 else (4 if th > .05 else 3)), 1 if q[0] == 0 or th > .15 else 2, False); tube(mid, q, 5 if q[0] == 0 else 3, 3 if q[0] == 0 else 4, True)
    room = budget - wood.tris(); n3 = int(room * (.45 if kind != "bouleau" else .0) / 14)
    for q in two[:n3]: tube(wood, q, 3, 2, False)
    names = [n for n in rect if n.startswith(kind) and "x" in rect[n]]; cards = [q for q in sk if q[0] == (2 if kind == "bouleau" else 2)]; third = [q for q in sk if q[0] == 3]; g.shuffle(third)
    def card(B, q, grow, two_seg):
        l, P, R, ln, _ = q; t = rect[names[g.integers(len(names))]]; a = P[0]; d = P[-1] - a; L = np.linalg.norm(d); d = d / L; s = np.cross(d, G.rot(np.array([.3, 1., .2]), d, g.uniform(-.9, .9))); s /= np.linalg.norm(s); n = np.cross(s, d); w = np.ptp(t["x"]) * L * grow / t["y"][1] / 2
        P2 = P; off = lambda y: float((np.array([np.interp(y / (L * grow), np.linspace(0, 1, len(P2)), P2[:, k]) for k in range(3)]) - a) @ n); strip(B, a, s, d, n, [-w, w], [0, L * grow * .5, L * grow] if two_seg else [0, L * grow], off, t["r"], ao, None, g.uniform(), .7)
    for q in [q for q in big if q[0] == 1]: card(near, (q[0], q[1][len(q[1]) // 2:], q[2], q[3], 0), 1.25, True)
    seq = (two if kind != "bouleau" else two) + third
    for q in seq:
        if near.tris() + wood.tris() >= budget - 4: break
        card(near, q, 1.3 if kind != "bouleau" else 1.45, len(seq) < 150)
    for q in [q for q in big if q[0] == 1] + two:
        if mid.tris() >= 346: break
        card(mid, q, 1.55, False)
    return near, wood, mid


TREE_KINDS = ["sapin_a", "sapin_b", "sapin_c", "sapin_d", "pin", "mort_a", "mort_b", "mort_c", "chene", "bouleau"]


def bare_spec(k):
    import flora_grow as G
    if k.startswith("mort"): i = "abc".index(k[-1]); return *G.dead_tree(31 + i * 5, i), "mort"
    return (*G.oak(8), "chene") if k == "chene" else (*G.birch(4), "bouleau")


def tree(k, rect):
    if k in TREES: return conifer(k, rect)
    sk, h, bark = bare_spec(k); near, wood, mid = bare(sk, h, bark, rect, 3); return near, wood, mid, h, bark


FAR = (8, 128, 256)     # vues par arbre, largeur et hauteur d'une vue


def st_far():
    """Imposteurs : chaque arbre vu de 8 côtés, à plat (couleur × occlusion, découpe, normale en repère caméra). Une ligne par espèce."""
    from PIL import Image
    from scipy import ndimage
    rect = pickle.load(open(f"{TMP}/rect.pkl", "rb")); nv, w, h = FAR; n = len(TREE_KINDS); col = np.zeros((n * h, nv * w, 3), np.float32); al = np.zeros((n * h, nv * w), np.float32); nor = np.zeros_like(col) + (.5, .5, 1); spans = {}
    Image.open(f"{OUT}/leaf_col.png").getchannel("A").save(f"{TMP}/leaf_a.png"); Image.open(f"{OUT}/leaf_col.png").convert("RGB").save(f"{TMP}/leaf_c.png")
    for j, k in enumerate(TREE_KINDS):
        near, wood, mid, h0, bark = tree(k, rect); reset(48); W = 0
        for B, m in ((near, material("f", f"{TMP}/leaf_c.png", f"{TMP}/leaf_a.png")), (wood, material("b", f"{OUT}/bark_{bark}_col.jpg"))):
            nt = m.node_tree; md = nt.nodes["mode"]; at = nt.nodes.new("ShaderNodeAttribute"); at.attribute_name = "nrm"; nt.links.remove(md.inputs[5].links[0]); nt.links.new(at.outputs[0], md.inputs[5])
            _, P, N, U, C, I = B.out("x", 1 / h0); I = I.ravel(); o = add(P, I, U, m, C[:, :1].repeat(3, 1)); u = np.unique(I); N = N / np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-6)
            c = np.ones((len(u), 4), np.float32); c[:, :3] = N[u] * .5 + .5; o.data.color_attributes.new("nrm", "FLOAT_COLOR", "POINT").data.foreach_set("color", c.ravel()); W = max(W, np.percentile(np.linalg.norm(P[:, [0, 2]], axis=1), 99.7))
        W = float(W * 1.02); spans[k] = round(W, 4)
        for v in range(nv):
            a = v * 2 * math.pi / nv; z = np.array([math.sin(a), 0, math.cos(a)]); r = np.array([math.cos(a), 0, -math.sin(a)]); up = np.array([0, 1., 0])
            c, A_, m = shoot(np.array([0, .53, 0]), r, up, 2 * W, 1.06, w, h, TMP, depth=6.0); m = m * 2 - 1; m = np.stack([m @ r, m @ up, m @ z], -1)
            i = ndimage.distance_transform_edt(A_ < .2, return_distances=False, return_indices=True); q = np.s_[j * h:(j + 1) * h, v * w:(v + 1) * w]; col[q] = c[tuple(i)]; nor[q] = m[tuple(i)] * .5 + .5; al[q] = A_
        print("lointain", k, spans[k], flush=True)
    im = lambda a: (np.clip(a, 0, 1) * 255 + .5).astype(np.uint8)
    Image.fromarray(np.dstack([im(srgb(col)), im(al)]), "RGBA").save(f"{OUT}/far_col.png", optimize=True); Image.fromarray(im(nor)).save(f"{OUT}/far_nor.jpg", quality=90, subsampling=0)
    meta = json.load(open(f"{TMP}/arbres.json"))
    for j, k in enumerate(TREE_KINDS): meta[k]["span"] = spans[k]; meta[k]["row"] = j
    json.dump(meta, open(f"{OUT}/arbres.json", "w"), indent=0)


def st_trees():
    from glb import write
    rect = pickle.load(open(f"{TMP}/rect.pkl", "rb")); M = {}; meta = {}
    for k in TREE_KINDS:
        near, wood, mid, h, bark = tree(k, rect)
        M[k + "_near"] = [near.out("leaf", 1 / h), wood.out("bark", 1 / h)]; M[k + "_mid"] = [mid.out("leaf", 1 / h)]; P = np.vstack(near.V + wood.V); w = float(np.percentile(np.linalg.norm(P[:, [0, 2]], axis=1), 99.5)) / h
        meta[k] = {"h": round(h, 2), "w": round(w, 3), "bark": bark, "near": near.tris() + wood.tris(), "mid": mid.tris()}; print(k, meta[k], flush=True)
    write(f"{OUT}/arbres.glb", M); json.dump(meta, open(f"{TMP}/arbres.json", "w"))


# ---------------------------------------------------------------- rochers, souches, troncs couchés, branches mortes
SOLIDS = {
    "roche_a": ("rock_moss_set_01", "rock01", 260, 512, {}), "roche_b": ("rock_moss_set_01", "rock04", 260, 512, {}), "roche_c": ("rock_moss_set_01", "rock05", 260, 512, {}),
    "roche_d": ("rock_moss_set_02", "rock09", 120, 512, {}), "roche_e": ("rock_moss_set_02", "rock11", 130, 512, {}), "roche_f": ("rock_moss_set_02", "rock12", 120, 512, {}),
    "souche_a": ("tree_stump_01", "", 320, 512, {}), "souche_b": ("tree_stump_02", "", 320, 512, {}), "racines": ("root_cluster_01", "", 900, 512, {"deux": 1}),
    "tronc_a": ("dead_tree_trunk_02", "", 320, 512, {}), "tronc_b": ("dead_tree_trunk", "", 180, 512, {}),
    "racine_a": ("root_cluster_02", "_02_a", 230, 512, {"deux": 1}),
    "branche_a": ("dry_branches_medium_01", "_c", 90, 256, {}), "branche_b": ("dry_branches_medium_01", "_b", 90, 256, {}), "branche_c": ("dry_branches_medium_01", "_01_a", 130, 256, {}),
}


def st_solid():
    """Même cuisson que les objets (make_props.py) : réduction, dépliage, couleur, normales, occlusion."""
    import make_props as M
    M.P = SOLIDS; t = f"{TMP}/solid"; os.makedirs(t, exist_ok=True)
    for n in SOLIDS:
        if not os.path.exists(f"{t}/{n}.npz"):
            try: M.bake(SRC, t, [n])
            except Exception as e: print("ECHEC", n, repr(e), flush=True)


CLUMPS = {  # nom: (images, largeur m, hauteur m, plans, inclinaison, écart au centre)
    "ronce": (("buisson1", "mort1", "buisson0"), 1.9, .85, 5, .4, .25), "ortie": (("ortie0", "ortie1"), .8, .95, 4, .12, .18), "buisson": (("buisson0", "buisson1"), 1.7, 1.45, 4, .15, .12),
    "herbe_haute": (("herbe_haute",), .95, .55, 3, .2, .1), "herbe_seche": (("herbe_seche",), 1.05, .85, 3, .15, .1),
}


def st_under():
    """Sous-bois : touffes en cartes (atlas des feuilles) et volumes scannés (planche solide), en mètres ; rochers ramenés à une boîte de 1."""
    from PIL import Image
    from glb import write
    from make_props import fill
    rect = pickle.load(open(f"{TMP}/rect.pkl", "rb")); g = np.random.default_rng(5); M = {}; meta = {}
    for n, (tl, w, h, k, tilt, off) in CLUMPS.items():
        B = Build()
        for i in range(k):
            a = i * math.pi / k + g.uniform(-.2, .2); s = np.array([math.cos(a), 0, math.sin(a)]); n0 = np.array([-s[2], 0, s[0]]); d = np.array([0, 1., 0]) + n0 * g.uniform(-tilt, tilt); d /= np.linalg.norm(d); f = g.uniform(.8, 1.1); q = h * f; ph = g.uniform()
            P = []; U = []; C = []; N = []
            for t in (0, .5, 1):
                for u in (0, 1):
                    P.append(n0 * g.uniform(-off, off) * (t == 0) + n0 * off * (i % 2 - .5) + s * (u - .5) * w * f + d * q * t + n0 * .12 * q * t * t * (1 if i % 2 else -1)); U.append((u, 1 - t)); C.append((.38 + .62 * t, t ** 1.4 * .8, ph, 1)); N.append(s * (u - .5) * .9 + n0 * .25 + np.array([0, 1.0, 0]))
            B.add(np.array(P), np.array(N), uvr(rect[tl[i % len(tl)]]["r"], *np.array(U).T), C, [0, 1, 2, 1, 3, 2, 2, 3, 4, 3, 5, 4])
        M[n] = [B.out("leaf")]
    B = Build(); k = 9
    for i in range(k):
        a = i * 2.4 + g.uniform(-.2, .2); r = rect[f"fougere{i % 4}"]["r"]; L = g.uniform(.65, 1.0); rise = g.uniform(1.0, 1.4) if i < 6 else g.uniform(.6, .9); dr = np.array([math.cos(a), 0, math.sin(a)]); s = np.array([-dr[2], 0, dr[0]]); P = []; U = []; C = []; N = []; p = np.array([0, .02, 0]) + dr * .04; ang = rise; ph = g.uniform()
        for t in range(4):
            for u in (-.5, .5): P.append(p + s * u * L * .3 * (1 if t else .8)); U.append((u + .5, 1 - t / 3)); C.append((.4 + .2 * t, (t / 3) ** 1.3 * .7, ph, 1)); N.append(np.array([0, 1., 0]) + dr * .35 * t / 3)
            p = p + (dr * math.cos(ang) + np.array([0, math.sin(ang), 0])) * L / 3; ang -= .5
        B.add(np.array(P), np.array(N), uvr(r, *np.array(U).T), C, [q for j in range(3) for q in (2 * j, 2 * j + 1, 2 * j + 2, 2 * j + 1, 2 * j + 3, 2 * j + 2)])
    M["fougere"] = [B.out("leaf")]
    # planche solide
    S = 2048; order = sorted((n for n in SOLIDS if os.path.exists(f"{TMP}/solid/{n}.npz")), key=lambda n: -SOLIDS[n][3]); col = np.zeros((S, S, 3), np.float32) + .1; nor = np.zeros((S, S, 3), np.float32) + (.5, .5, 1); free = [(0, 0, S)]
    def alloc(px):
        f = min((f for f in free if f[2] >= px), key=lambda f: (f[2], f[1], f[0])); free.remove(f); x, y, w = f
        while w > px: w //= 2; free.extend([(x + w, y, w), (x, y + w, w), (x + w, y + w, w)])
        return x, y
    for n in order:
        px = SOLIDS[n][3]; x, y = alloc(px); d = np.load(f"{TMP}/solid/{n}.npz"); hole = np.abs(d["nor"].astype(np.float32)).sum(2) < 1e-4; G = lambda k: fill(d[k].astype(np.float32), hole); q = np.s_[y:y + px, x:x + px]
        m = G("nor") * 2 - 1; m /= np.maximum(np.linalg.norm(m, axis=2, keepdims=True), 1e-4); ao = np.clip(G("ao")[..., :1], 0, 1); c = G("col"); lum = (c @ np.array([.3, .6, .1], np.float32))[..., None]; c = (c * .35 + lum * np.array([.62, .64, .62], np.float32) * .9) * .8 if n.startswith("roche") else (c * .8 if not n.startswith("racine") else (c * .3 + lum * np.array([.6, .5, .4], np.float32)) * .7); col[q] = srgb(c) * (.5 + .5 * ao); nor[q] = m * .5 + .5
        v = d["v"][:, [0, 2, 1]] * [1, 1, -1]; nn = d["n"][:, [0, 2, 1]] * [1, 1, -1]; L = d["tri"].ravel(); uv = d["uv"][L].copy(); uv = np.stack([(x + uv[:, 0] * px) / S, (y + (1 - uv[:, 1]) * px) / S], 1); size = np.ptp(v, axis=0)
        if n.startswith("roche"): v = (v - (v.min(0) + v.max(0)) / 2) / size
        V = v[d["li"][L]]; h = V[:, 1] - V[:, 1].min(); a = np.clip(.45 + 1.4 * h / max(np.ptp(V[:, 1]), 1e-3), 0, 1)
        k, inv = np.unique(np.round(np.hstack([V, nn[L], uv]), 4), axis=0, return_inverse=True); f = np.zeros(len(k), int); f[inv.ravel()] = np.arange(len(L)); C = np.stack([a, a * 0, a * 0, a * 0], 1)
        M[n] = [("solid", V[f], nn[L][f], uv[f], C[f], inv.ravel())]; meta[n] = {"t": [round(float(c), 3) for c in size]}
    # champignons : pieds et chapeaux, teintes dans deux petites tuiles
    x, y = alloc(256); t = np.linspace(0, 1, 256)[:, None]; w = g.normal(size=(256, 256)); from scipy import ndimage; w = ndimage.gaussian_filter(w, (6, 1.2)); w = (w / w.std() * .05)[..., None]
    col[y:y + 256, x:x + 128] = np.clip((np.array([.42, .24, .12]) * (1 - t[:, None]) + np.array([.62, .45, .28]) * t[:, None])[:, 0][:, None] + w[:, :128], 0, 1); col[y:y + 256, x + 128:x + 256] = np.clip(np.array([.72, .66, .54]) * (1 - .35 * t[:, None]) + w[:, 128:], 0, 1)
    B = Build(); cap = lambda u, v: np.stack([(x + 6 + u * 116) / S, (y + 6 + v * 244) / S], -1); leg = lambda u, v: np.stack([(x + 134 + u * 116) / S, (y + 6 + v * 244) / S], -1)
    for i in range(5):
        a = i * 2.4; r0 = .03 + .05 * math.sqrt(i); c = np.array([math.cos(a) * r0, 0, math.sin(a) * r0]); h = g.uniform(.05, .12); r = h * g.uniform(.38, .55); lean = np.array([math.cos(a), 0, math.sin(a)]) * h * .2; ring = lambda k, rr: np.stack([np.cos(np.arange(k + 1) * 2 * math.pi / k) * rr, np.zeros(k + 1), np.sin(np.arange(k + 1) * 2 * math.pi / k) * rr], -1)
        V = np.vstack([c + ring(3, r * .24), c + lean + [0, h, 0] + ring(3, r * .18)]); B.add(V, np.vstack([ring(3, 1), ring(3, 1)]), leg(np.tile(np.arange(4) / 3, 2), np.repeat([1., 0.], 4)), np.tile([.7, 0, 0, 0], (8, 1)), grid(2, 3))
        rows = [(0.02, h + r * .55), (.7, h + r * .38), (1.0, h)]; V = np.vstack([c + lean + [0, y_, 0] + ring(5, r * q) for q, y_ in rows]); N = np.vstack([ring(5, q) + [0, up, 0] for q, up in ((.1, 1), (.6, .8), (1, .1))]); B.add(V, N, cap(np.tile(np.arange(6) / 5, 3), np.repeat([0, .5, 1.], 6)), np.repeat([[1, 0, 0, 0], [1, 0, 0, 0], [.9, 0, 0, 0]], 6, axis=0), grid(3, 5)[:, ::-1])
    M["champignons"] = [B.out("solid")]
    im = lambda a: (np.clip(a, 0, 1) * 255 + .5).astype(np.uint8); Image.fromarray(im(col)).save(f"{OUT}/solid_col.jpg", quality=91, subsampling=0); Image.fromarray(im(nor)).save(f"{OUT}/solid_nor.jpg", quality=92, subsampling=0)
    for n in M: meta.setdefault(n, {})["tri"] = int(sum(len(p[5].reshape(-1, 3)) for p in M[n])); meta[n]["leaf"] = M[n][0][0] == "leaf"
    meta["tuiles"] = {n: [round(float(c), 5) for c in rect[n]["r"]] for n in ("herbe_rase", "herbe_haute", "herbe_seche")}
    write(f"{OUT}/sousbois.glb", M); json.dump(meta, open(f"{OUT}/sousbois.json", "w"), indent=0); print({k: v.get("tri") for k, v in meta.items()})


STAGES = {"alphas": st_alphas, "sources": sources, "solid": st_solid, "under": st_under, "cards": st_cards, "herbs": st_herbs, "atlas": st_atlas, "trees": st_trees, "far": st_far}

if __name__ == "__main__":
    st, SRC, TMP = sys.argv[1:4]; F.SRC = SRC; F.THREADS = int(os.environ.get("FILS", "2")); os.makedirs(OUT, exist_ok=True); os.makedirs(TMP, exist_ok=True)
    t = time.time(); STAGES[st](); print("étape", st, round(time.time() - t), "s")
