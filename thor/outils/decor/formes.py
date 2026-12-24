"""Formes communes : tresses et runes en relief, appareils de pierre, têtes de dragon, crânes, corps du guerrier (ange.glb du développeur sans ailes)."""
from noyau import *
from noyau import _volume
from scipy.ndimage import distance_transform_edt

# ---------------------------------------------------------------- relief sur grille
def valeur(ch, P):
    q = (np.asarray(P, float) - ch.o) / ch.pas; return map_coordinates(ch.v, q.T, order=1, mode="nearest")
def gradient(ch, P, e=None):
    e = e or ch.pas * 1.5; return nor(np.stack([valeur(ch, P + d) - valeur(ch, P - d) for d in np.eye(3) * e], -1))
def touche(ch, P, D, portee=4.0):
    """Avance de P le long de D jusqu'à la surface ; renvoie points, normales, touchés."""
    P = np.asarray(P, float).copy(); D = np.broadcast_to(nor(D), P.shape); t = np.zeros(len(P)); ok = np.zeros(len(P), bool)
    for _ in range(int(portee / ch.pas * 2)):
        v = valeur(ch, P + D * t[:, None]); ok |= v < 0; t = np.where(ok, t, t + ch.pas * .5)
        if ok.all(): break
    P = P + D * t[:, None]; return P, gradient(ch, P, ch.pas * 3), ok

RUNES = {  # futhark ancien : traits dans une case 1 x 1
 "f": [((.2, 0), (.2, 1)), ((.2, .5), (.8, .8)), ((.2, .25), (.8, .55))], "u": [((.15, 0), (.15, 1)), ((.15, 1), (.8, .65)), ((.8, .65), (.8, 0))],
 "th": [((.3, 0), (.3, 1)), ((.3, .75), (.75, .5)), ((.75, .5), (.3, .25))], "a": [((.25, 0), (.25, 1)), ((.25, 1), (.8, .72)), ((.25, .7), (.8, .42))],
 "r": [((.2, 0), (.2, 1)), ((.2, 1), (.7, .75)), ((.7, .75), (.2, .5)), ((.2, .5), (.8, 0))], "k": [((.75, .9), (.25, .5)), ((.25, .5), (.75, .1))],
 "g": [((.1, 0), (.9, 1)), ((.1, 1), (.9, 0))], "h": [((.2, 0), (.2, 1)), ((.8, 0), (.8, 1)), ((.2, .65), (.8, .35))], "n": [((.5, 0), (.5, 1)), ((.2, .65), (.8, .35))],
 "i": [((.5, 0), (.5, 1))], "t": [((.5, 0), (.5, 1)), ((.5, 1), (.1, .7)), ((.5, 1), (.9, .7))], "z": [((.5, 0), (.5, 1)), ((.5, .5), (.1, .95)), ((.5, .5), (.9, .95))],
 "s": [((.75, 1), (.25, .68)), ((.25, .68), (.75, .36)), ((.75, .36), (.25, 0))], "o": [((.1, 0), (.5, .4)), ((.9, 0), (.5, .4)), ((.5, .4), (.15, .7)), ((.5, .4), (.85, .7)), ((.15, .7), (.5, 1)), ((.85, .7), (.5, 1))],
 "m": [((.1, 0), (.1, 1)), ((.9, 0), (.9, 1)), ((.1, 1), (.9, .55)), ((.9, 1), (.1, .55))], "l": [((.35, 0), (.35, 1)), ((.35, 1), (.8, .65))], "e": [((.1, 0), (.1, 1)), ((.9, 0), (.9, 1)), ((.1, 1), (.5, .7)), ((.5, .7), (.9, 1))]}
def rune(c, surf, couche=LISSE, ep=.13, haut=.05, us=.4, enf=.02):
    """surf(u, v) -> point, normale pour u, v dans la case."""
    L = []
    for (a, b), (d, e) in RUNES[c]:
        g = nor(A(d - a, e - b)) * ep * .3; Q = [surf(a - g[0], b - g[1]), surf(d + g[0], e + g[1])]; h = np.linalg.norm(surf(0, 0)[0] - surf(0, 1)[0]); p = ruban([q[0] for q in Q], [q[1] for q in Q], ep * h, haut, couche, enf, us)
        p.F = np.concatenate([p.F, [[0, 2, 4], [1, 5, 3]]]); p.c = np.full(len(p.F), couche); p.F[-2:] = [[0, 4, 2], [1, 3, 5]]; L.append(p)
    return L
def runes(mot, surf, **k):
    """surf(s, v) : s en cases le long de la ligne."""
    L = []
    for i, c in enumerate(mot): L += rune(c, lambda u, v, i=i: surf((i + .12 + u * .76), v), **k)
    return L

def tresse(surf, s0, s1, tours, n, larg, haut, couche=LISSE, brins=2, amp=1.0, us=.4, manque=0.0, seed=0, ferme=False, enf=.03):
    """Entrelacs : surf(s, t) avec t dans -1..1 ; les brins passent dessus dessous."""
    r = np.random.default_rng(int(seed) & 0xffffffff); L = []; x = np.linspace(0, 1, n + (0 if ferme else 1), endpoint=not ferme)
    for b in range(brins):
        ph = 2 * np.pi * b / brins; w = 2 * np.pi * tours * x + ph
        if brins == 2: t, h = np.sin(w), np.cos(w)
        else: t, h = np.sin(w), np.sin(2 * w)
        t = np.sign(t) * np.abs(t) ** .85; Q = [surf(s0 + (s1 - s0) * a, amp * c) for a, c in zip(x, t)]; p = ruban([q[0] for q in Q], [q[1] for q in Q], larg, haut * (.88 + .30 * h), couche, enf, us, ferme=ferme)
        if manque:
            m = np.zeros(len(x), bool); m = r.random(len(x)) < manque; p.F = p.F[~m[np.repeat(np.arange(len(p.F) // 4), 4)]]; p.c = p.c[:len(p.F)]
        L.append(p)
    return L
def surf_cyl(r, c=(0, 0, 0), dt=0.0, ouv=0.0):
    """s = tour (0..1), t = -1..1 autour de z0 sur demi-hauteur."""
    def f(z0, dz):
        def g(s, t): a = 2 * np.pi * s + dt; z = z0 + dz * t; q = r(z) if callable(r) else r; return A(c[0] + q * math.cos(a), c[1] + q * math.sin(a), c[2] + z), A(math.cos(a), math.sin(a), 0)
        return g
    return f
def surf_plan(o, u, v, n):
    o, u, v, n = map(lambda q: np.asarray(q, float), (o, u, v, n)); return lambda s, t: (o + u * s + v * t, n)

# ---------------------------------------------------------------- appareil de pierre
def appareil(L, H, ep, seed=0, trou=None, somm=None, hc=(.75, 1.15), lb=(1.0, 2.1), couches=(LISSE, LISSE, LISSE, ROCHE), ecl=4, plinthe=.18, noyau=True, y=0.0, saillie=.07):
    """Mur à blocs traversants irréguliers ; trou(z0, z1) -> (xa, xb) ou None ; somm(x) hauteur locale."""
    r = np.random.default_rng(int(seed) & 0xffffffff); P = []; z = 0.0; i = 0; somm = somm or (lambda x: H)
    while z < H - .3:
        h = r.uniform(*hc); h = min(h, H - z); h = h if H - z - h > .45 else H - z
        T = [(-L / 2, L / 2)]; t = trou(z, z + h) if trou else None
        if t: T = [(-L / 2, t[0]), (t[1], L / 2)]
        for a, b in T:
            if b - a < .15: continue
            x = a; premier = True
            while x < b - .05:
                w = r.uniform(*lb) * (1.0 if not (premier and i % 2) else .6); premier = False; w = w if b - x - w > .5 else b - x; xc = x + w / 2; s = somm(xc)
                if z + h * .55 < s:
                    e = ep + (plinthe * 2 if i == 0 else 0) + r.uniform(-.5, 1) * saillie; dh = h if z + h < s + .25 else max(.35, s - z)
                    P.append(bloc((xc, y + r.normal(0, saillie * .45), z + dh / 2), (w * r.uniform(.985, 1.02), e, dh * r.uniform(.99, 1.03)), euler(r.normal(0, .5), r.normal(0, .8), r.normal(0, .8)), seed * 100 + len(P), couches[r.integers(len(couches))], ecl, .13))
                x += w
        z += h; i += 1
    return P

def gravats(n, zone, taille, seed=0, couches=(LISSE, ROCHE), ecl=3, enfonce=.3, forme=None):
    """Blocs tombés, enfoncés et tournés ; zone(r) -> (x, y)."""
    r = np.random.default_rng(int(seed + 7) & 0xffffffff); P = []
    for i in range(n):
        x, y = zone(r); s = r.uniform(*taille); d = s * A(r.uniform(.8, 1.6), r.uniform(.7, 1.2), r.uniform(.55, 1.0)); c = couches[r.integers(len(couches))]; z = d[2] * (.5 - enfonce)
        P.append(bloc((x, y, z), d, euler(r.normal(0, 16), r.normal(0, 16), r.uniform(0, 360)), seed * 50 + i, c, ecl, .2) if r.random() < .7 else eclat((x, y, s * .2), s * .6, seed * 50 + i, c, 8))
    return P

# ---------------------------------------------------------------- tête de dragon nordique (cou à l'origine, regarde vers -y, hauteur ~1,7)
_mem = {}
def tete_dragon(cible, couche=BOIS, cou=1.0, gueule=1.0):
    k = (cible, cou, gueule)
    if k not in _mem:
        c = Champ((-.55, -1.35, -.1), (.55, .75, 1.95 + cou - 1), .016, couche); z = cou - 1
        N = [(0, .10, 0), (0, .16, .4 + z * .4), (0, .20, .8 + z * .8), (0, .10, 1.15 + z), (0, -.12, 1.36 + z)]; c.chaine(N, [.27, .24, .21, .21, .22], .06, plat=((1, 0, 0), .78))
        c.cap((0, -.12, 1.38 + z), (0, -.62, 1.33 + z), .22, .095, .08, plat=((1, 0, 0), .85)); c.ell((0, -.86, 1.345 + z), (.125, .17, .085), euler(-14), .06); c.chaine([(0, -.93, 1.40 + z), (0, -1.03, 1.52 + z), (0, -.98, 1.63 + z), (0, -.89, 1.62 + z)], [.07, .055, .04, .02], .04)
        for sx in (-1, 1): c.ell((sx * .085, -.90, 1.41 + z), (.05, .07, .05), None, .02); c.creuse((sx * .10, -1.0, 1.41 + z), (sx * .09, -.9, 1.42 + z), .022, None, .01)  # museau, volute du nez
        c.creuse((-.4, -1.2, 1.235 + z - .03 * gueule), (.4, -1.2, 1.235 + z - .03 * gueule), .02); c.moins(lambda X, Y, Z: np.maximum(np.abs(Z - (1.235 + z + (Y + .25) * .16)) - (.035 - (Y + .2) * .06) * gueule, Y + .22), (-.4, -1.35, .9 + z), (.4, -.1, 1.45 + z), .015)  # gueule
        c.cap((0, -.12, 1.17 + z), (0, -.80, 1.085 + z), .12, .06, .05, plat=((1, 0, 0), .8)); c.cap((0, -.78, 1.08 + z), (0, -.90, 1.17 + z), .055, .03, .04)
        c.cap((0, -.25, 1.2 + z), (0, -.72, 1.20 + z), .055, .03, .02)  # langue
        for sx in (-1, 1):
            c.ell((sx * .135, -.30, 1.47 + z), (.07, .12, .06), euler(0, sx * 20, 0), .03); c.creuse((sx * .17, -.38, 1.42 + z), (sx * .22, -.38, 1.42 + z), .045, .055, .015); c.ell((sx * .155, -.375, 1.425 + z), (.035, .04, .035)); c.chaine([(sx * .07, -.56, 1.45 + z), (sx * .15, -.40, 1.54 + z), (sx * .19, -.20, 1.58 + z)], [.03, .055, .06], .025)
            c.chaine([(sx * .15, -.05, 1.52 + z), (sx * .22, .16, 1.63 + z), (sx * .25, .36, 1.62 + z), (sx * .23, .46, 1.52 + z)], [.075, .06, .045, .02], .03); c.chaine([(sx * .17, -.02, 1.33 + z), (sx * .27, .16, 1.36 + z), (sx * .31, .33, 1.28 + z)], [.06, .055, .02], .03)
            for i in range(4): y = -.42 - i * .12; c.cap((sx * (.10 - i * .012), y, 1.25 + z + (y + .25) * .1), (sx * (.095 - i * .012), y - .01, 1.12 + z + (y + .25) * .1), .032, .010); c.cap((sx * (.085 - i * .01), y - .05, 1.13 + z), (sx * (.08 - i * .01), y - .05, 1.24 + z), .028, .010)
        for i in range(6):  # crête en volutes
            t = i / 5; q = .06 + 1.42 * (1 - t) + z * (1 - t); y = .33 + .10 * math.sin(t * 3) - .30 * (1 - t) ** 3; c.chaine([(0, y - .12, q - .06), (0, y + .02, q + .03), (0, y + .11, q + .12)], [.085, .065, .02], .03, plat=((1, 0, 0), .6))
        c.bosse(lambda X, Y, Z: .012 * fbm(X, Y, Z, 2.2, 4)); _mem[k] = c.maille(cible, angle=48)
    p = _mem[k].copie(); p.c[:] = couche; return p

def crane(cible, couche=OS, machoire=True, cornes=False, brise=0.0, seed=0):
    """Crâne humain stylisé, hauteur ~1, regarde vers -y, posé à z = 0."""
    k = ("cr", cible, machoire, cornes, brise, seed)
    if k not in _mem:
        c = Champ((-.75 if cornes else -.5, -.65, -.12), (.75 if cornes else .5, .62, 1.12), .0165, couche)
        c.ell((0, .10, .66), (.355, .44, .36)); c.ell((0, -.16, .62), (.30, .25, .27), None, .10); c.cap((-.17, -.37, .60), (.17, -.37, .60), .075, None, .06)  # voûte, front, arcades
        c.ell((0, -.27, .36), (.20, .17, .19), None, .08); c.cap((-.13, -.33, .22), (.13, -.33, .22), .07, None, .05); c.ell((0, .06, .34), (.24, .30, .16), None, .08)
        for s in (-1, 1): c.chaine([(s * .17, -.35, .41), (s * .255, -.24, .41), (s * .285, -.08, .43), (s * .29, .06, .45)], [.085, .07, .055, .05], .06); c.creuse((s * .155, -.40, .49), (s * .13, -.12, .50), .105, .05, .04); c.creuse((s * .37, -.10, .56), (s * .37, .02, .52), .07, None, .06); c.creuse((s * .30, -.20, .30), (s * .30, .0, .30), .06, None, .05)
        c.creuse((0, -.55, .345), (0, -.22, .36), .045, .05, .02); c.creuse((-.02, -.48, .41), (0, -.25, .42), .03, None, .02); c.creuse((-.035, -.5, .30), (-.035, -.25, .32), .035, None, .02); c.creuse((.035, -.5, .30), (.035, -.25, .32), .035, None, .02)
        r = np.random.default_rng(int(seed) & 0xffffffff)
        for i in range(8):
            x = (i - 3.5) * .043
            if r.random() > .2: c.cap((x, -.385 + abs(x) * .45, .20), (x, -.39 + abs(x) * .45, .125), .024, .017, .008)
        if machoire:
            c.cap((-.09, -.35, .02), (.09, -.35, .02), .085, None, .03)
            for s in (-1, 1): c.chaine([(s * .09, -.36, .0), (s * .19, -.16, .05), (s * .24, .02, .15), (s * .25, .04, .38)], [.085, .085, .085, .06], .04, plat=((1, 0, 0), .75))
            for i in range(7):
                x = (i - 3) * .043
                if r.random() > .25: c.cap((x, -.365 + abs(x) * .45, .04), (x, -.375 + abs(x) * .45, .105), .023, .016, .008)
        if cornes:
            for s in (-1, 1): c.chaine([(s * .27, .02, .82), (s * .48, .0, .92), (s * .62, -.08, 1.02), (s * .66, -.2, 1.08)], [.10, .075, .045, .012], .03)
        if brise: c.creuse((.28, .05, .98), (.05, .1, .7), .20 * brise, .1 * brise, .02)
        c.bosse(lambda X, Y, Z: .010 * fbm(X, Y, Z, 2.0, 2)); _mem[k] = c.maille(cible, angle=48)
    p = _mem[k].copie(); p.c[:] = couche; return p

def os_long(a, b, r, couche=OS, n=5, seed=0, casse=False):
    a, b = np.asarray(a, float), np.asarray(b, float); q = np.random.default_rng(int(seed) & 0xffffffff); T = [0, .06, .16, .5, .84, .94, 1]; R = A(1.0, 1.55, .95, .72, .95, 1.6, 1.05) * r; P = [a + (b - a) * t + q.normal(0, r * .25, 3) * (0 < t < 1) for t in T]
    if casse: P, R = P[:4], R[:4]
    return tube(P, R, n, couche, .10, "casse" if casse else "rond", "rond", seed, 60, plat=(1, .8))

# ---------------------------------------------------------------- guerrier de pierre
def mem_ange(): return _mem["ange"]
def corps_ange(bras_d=(0, 0, 0), avant_d=(0, 0, 0), bras_g=(0, 0, 0), avant_g=(0, 0, 0), cuisse_d=(0, 0, 0), tibia_d=(0, 0, 0), cuisse_g=(0, 0, 0), tibia_g=(0, 0, 0), tete=(0, 0, 0), torse=(0, 0, 0), halo=False, ailes=False):
    """Maillage du guerrier (hauteur 1 pour l'original), articulé par rotations (x, y, z en degrés) ; droite = -x."""
    if "ange" not in _mem:
        from scipy.sparse import coo_matrix; from scipy.sparse.csgraph import connected_components
        av = set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=os.environ.get("ANGE", "/opt/drive/ange.glb")); o = [q for q in bpy.data.objects if q not in av and q.type == "MESH"][0]; V = np.array([o.matrix_world @ v.co for v in o.data.vertices]); F = np.array([p.vertices[:] for p in o.data.polygons]); [bpy.data.objects.remove(q) for q in list(bpy.data.objects) if q not in av]
        V, i = np.unique(np.round(V, 5), axis=0, return_inverse=True); F = i.reshape(-1)[F]; n, l = connected_components(coo_matrix((np.ones(len(F) * 2), (np.r_[F[:, 0], F[:, 1]], np.r_[F[:, 1], F[:, 2]])), (len(V),) * 2), False)
        t = np.zeros(n, int)
        for j in range(n):
            a, b = V[l == j].min(0), V[l == j].max(0)
            if max(abs(a[0]), abs(b[0])) > .3: t[j] = 1
            elif b[2] > .99: t[j] = 2
        _mem["ange"] = V, F, t[l]
    V, F, t = _mem["ange"]; g = (t == 0) | (halo & (t == 2)) | (ailes & (t == 1)); F = F[g[F].all(1)]; x, y, z = V.T; lis = lambda a, w: np.clip(.5 + a / w, 0, 1)
    J = dict(hd=(-.058, -.0, .455), kd=(-.088, -.035, .275), sd=(-.118, .012, .745), ed=(-.158, .018, .605), hg=(.058, -.0, .455), kg=(.088, -.035, .275), sg=(.118, .012, .745), eg=(.158, .018, .605), cou=(0, .0, .775), taille=(0, 0, .5))
    W = V.copy(); R = lambda e: euler(*e)
    def tourne(P, j, r, w): c = A(*J[j]); return P + w[:, None] * ((P - c) @ R(r).T + c - P)
    fixe = t != 0; seuil = np.clip(.108 + (.76 - z) * .07, .10, .124)
    for s, sg in (("d", -1), ("g", 1)):  # du plus loin vers la racine
        px = x * sg; cj, tj = (cuisse_d, tibia_d) if s == "d" else (cuisse_g, tibia_g); bj, aj = (bras_d, avant_d) if s == "d" else (bras_g, avant_g)
        jambe = lis(px - .008, .02) * lis(.445 - z + (y + .06).clip(-.05, 0) * 1.2, .05) * ((px < .155) | (z < .33)) * ~((px < .062) & (y < -.082) & (z > .33)) * ~((px < .062) & (y > .012) & (z > .37))
        bras = lis(px - seuil, .022) * lis(z - .37, .01)
        bras[fixe] = 0; jambe[fixe] = 0
        W = tourne(W, "k" + s, tj, jambe * lis(.285 - z, .04)); W = tourne(W, "h" + s, cj, jambe); W = tourne(W, "e" + s, aj, bras * lis(.61 - z, .04)); W = tourne(W, "s" + s, bj, bras)
    haut = lis(z - .775, .03) * (np.abs(x) < .1); haut[fixe] = 0; W = tourne(W, "cou", tete, haut)
    # le torse entraîne bras et tête : on tourne tout ce qui est au-dessus de la taille dans la pose d'origine
    T = np.maximum(lis(z - .5, .09), np.maximum(lis(x * 1 - seuil, .022), lis(-x - seuil, .022)) * lis(z - .37, .01)); W = tourne(W, "taille", torse, T); return W, F

def remaille(V, F, pas):
    """Union étanche par voxels (modificateur Remesh)."""
    m = bpy.data.meshes.new("r"); m.from_pydata(V.tolist(), [], F.tolist()); o = bpy.data.objects.new("r", m); bpy.context.scene.collection.objects.link(o); d = o.modifiers.new("r", "REMESH"); d.mode = "VOXEL"; d.voxel_size = pas; ev = o.evaluated_get(bpy.context.evaluated_depsgraph_get()); e = ev.to_mesh(); e.calc_loop_triangles()
    q = np.empty(len(e.vertices) * 3); e.vertices.foreach_get("co", q); i = np.empty(len(e.loop_triangles) * 3, np.int32); e.loop_triangles.foreach_get("vertices", i); ev.to_mesh_clear(); bpy.data.objects.remove(o); bpy.data.meshes.remove(m); return q.reshape(-1, 3), i.reshape(-1, 3).astype(int)
def verse(ch, V, F, mat=None, k=0.0):
    """Ajoute un maillage fermé dans la grille de distances."""
    p, t = remaille(V, F, ch.pas * .9); n = np.cross(p[t[:, 1]] - p[t[:, 0]], p[t[:, 2]] - p[t[:, 0]]); N = np.zeros_like(p); np.add.at(N, t.reshape(-1), np.repeat(n, 3, 0)); N = nor(N); lo, hi = p.min(0) - ch.pas * 4, p.max(0) + ch.pas * 4; sl, X = ch.zone(lo, hi); G = np.stack(np.broadcast_arrays(*X), -1); D = np.full(G.shape[:3], 9.0, F32); d, i = cKDTree(p).query(G.reshape(-1, 3), distance_upper_bound=ch.pas * 3.2); g = np.isfinite(d); s = ((G.reshape(-1, 3)[g] - p[i[g]]) * N[i[g]]).sum(1); q = D.reshape(-1); q[g] = np.sign(s) * np.minimum(d[g], np.abs(s) + ch.pas * .2)
    l, m = label(D > 8); ext = np.unique(np.concatenate([l[0].ravel(), l[-1].ravel(), l[:, 0].ravel(), l[:, -1].ravel(), l[:, :, 0].ravel(), l[:, :, -1].ravel()])); dd = (l > 0) & ~np.isin(l, ext); D[dd] = -ch.pas * 3; D[(D > 8)] = ch.pas * 3.5; D = np.where(dd, -ch.pas * 3 - distance_transform_edt(dd).astype(F32) * ch.pas, D)
    l, m = label(D > 0); ext = np.unique(np.concatenate([l[0].ravel(), l[-1].ravel(), l[:, 0].ravel(), l[:, -1].ravel(), l[:, :, 0].ravel(), l[:, :, -1].ravel()])); D = np.where((l > 0) & ~np.isin(l, ext), -ch.pas, D)  # bouche les cavités
    w = ch.v[sl]
    if mat is not None: ch.m[sl] = np.where(D < w, mat, ch.m[sl])
    if k: h = np.clip(.5 + .5 * (w - D) / k, 0, 1); ch.v[sl] = np.where(w > 5, D, w + (D - w) * h - k * h * (1 - h))
    else: ch.v[sl] = np.minimum(w, D)
    return ch

def corps(V, F, cible, couche=LISSE, erosion=.03, f=.8, angle=50, seed=4, us=1.0):
    """Corps du guerrier allégé directement (arêtes de l'armure gardées), surface érodée."""
    n = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]]); N = np.zeros_like(V); np.add.at(N, F.reshape(-1), np.repeat(n, 3, 0)); N = nor(N); X, Y, Z = V.T; V = V + N * (erosion * fbm(X, Y, Z, f, seed) - np.clip(fbm(X, Y, Z, f * .5, seed + 20) - .45, 0, .4) * erosion * 4)[:, None]; p, t = allege(V, F, cible); return Piece(p, t, couche, angle=angle, us=us)

def crane_bete(cible, couche=OS, bois=True, seed=1):
    """Crâne de cerf, museau vers -y et vers le bas, hauteur du crâne ~0,6 ; bois ramifiés."""
    k = ("bete", cible, bois, seed)
    if k not in _mem:
        c = Champ((-.75, -.55, -.12), (.75, .35, 1.25), .0165, couche); c.ell((0, .05, .42), (.14, .20, .13)); c.chaine([(0, -.05, .40), (0, -.25, .27), (0, -.42, .08)], [.125, .085, .05], .06); c.cap((-.13, -.10, .43), (.13, -.10, .43), .055, None, .04)
        for s in (-1, 1):
            c.creuse((s * .17, -.13, .37), (s * .09, -.08, .37), .055, .035, .015); c.chaine([(s * .12, -.10, .31), (s * .13, .02, .30), (s * .10, .10, .32)], [.03, .03, .02], .03); c.creuse((s * .035, -.48, .14), (s * .03, -.33, .2), .022, None, .01)
            if bois: c.chaine([(s * .09, .08, .50), (s * .22, .14, .66), (s * .42, .12, .84), (s * .52, .02, 1.08)], [.040, .034, .028, .012], .03); c.cap((s * .20, .14, .64), (s * .24, -.06, .80), .026, .010, .02); c.cap((s * .36, .13, .79), (s * .30, .06, 1.02), .024, .010, .02); c.cap((s * .44, .10, .88), (s * .64, .08, .98), .022, .009, .02)
        c.creuse((0, -.55, .02), (0, -.2, .20), .018); _mem[k] = c.maille(cible, angle=50)
    p = _mem[k].copie(); p.c[:] = couche; return p

def pan(p00, p10, p11, p01, nu, nv, ep, seed=0, flech=.0, dechire=.0, couche=BARDEAUX, gondole=.05, manque=(), us=.8, bord=1.0):
    """Pan de toiture épais, affaissé, déchiré ; u le long du faîte, v dans la pente (vers le bas)."""
    r = np.random.default_rng(int(seed) & 0xffffffff); P = [np.asarray(p, float) for p in (p00, p10, p11, p01)]; N = nor(np.cross(P[1] - P[0], P[3] - P[0])); N = N if N[2] >= 0 else -N; lu, lv = np.linalg.norm(P[1] - P[0]), np.linalg.norm(P[3] - P[0]); per = PER[couche]; V, U = [], []; o = r.random(2) * 4
    for j in range(nv + 1):
        for i in range(nu + 1):
            u, v = i / nu, j / nv; du = r.normal(0, .10) * bord / nu * (1 if 0 < i < nu else .6); dv = (r.normal(0, .06) + (r.uniform(-.55, .15) * dechire if j == nv else 0) + (r.uniform(-.1, .4) * dechire if j == 0 else 0)) / nv * bord; a, b = u + du, v + dv; q = P[0] * (1 - a) * (1 - b) + P[1] * a * (1 - b) + P[2] * a * b + P[3] * (1 - a) * b; q = q + N * r.normal(0, gondole) - A(0, 0, 1) * flech * 4 * u * (1 - u) * (.4 + .6 * math.sin(math.pi * min(1, v + .2))); V.append(q); U.append((a * lu / per + o[0], -b * lv / per + o[1]))
    V, U = np.array(V), np.array(U); n = len(V); W = np.concatenate([V + N * ep / 2, V - N * ep / 2]); U2 = np.concatenate([U, U + .37]); F = []; I = lambda i, j: j * (nu + 1) + i; plein = {(i, j) for i in range(nu) for j in range(nv)} - set(manque); T = []
    for i, j in plein:
        a, b, c, d = I(i, j), I(i + 1, j), I(i + 1, j + 1), I(i, j + 1); q = [[a, b, c], [a, c, d]] if (i + j) % 2 else [[a, b, d], [b, c, d]]
        if np.cross(V[b] - V[a], V[d] - V[a]) @ N < 0: q = [t[::-1] for t in q]
        T += q; F += q + [[v + n for v in t[::-1]] for t in q]
    E = {}
    for t in T:
        for x, y in ((t[0], t[1]), (t[1], t[2]), (t[2], t[0])): E[(x, y)] = 1
    UV = [[U2[v] for v in f] for f in F]
    for x, y in E:
        if (y, x) not in E: e = np.linalg.norm(V[y] - V[x]) / per; F += [[y, x, x + n], [y, x + n, y + n]]; UV += [[(0, 0), (e, 0), (e, .04)], [(0, 0), (e, .04), (0, .04)]]
    return Piece(W, F, couche, np.array(UV), 35, us, per)
