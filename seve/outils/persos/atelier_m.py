"""Atelier des mythiques : pièces vivantes (chemin et vie donnés au nuanceur), pièces propres à un habillage,
chaînes souples simulées hors ligne (inertie, vent, chocs contre le corps et le sol), tentacules porteurs, vagues d'images à 60 i/s."""
from legende import *
from gestes_plus import AnimPlus, cycle, mondes, etoiles, dent
IPS = 60

class Mythe(Legende):
    """Comme Legende, plus : vie (nombre ou f(V, Q) -> 0..1 ; 1 = pointe de flamme qui se déchire), flux (f(V, Q) -> (chemin en m, tour 0..1)),
    var (indice d'habillage : la pièce n'existe que sur celui-là, portée par l'os var_<i>)."""
    def __init__(s, nom, hauteur): super().__init__(nom, hauteur); s.chaines = {}; s.variantes = {}
    def piece(s, nom, maille, poids, peint, vie=0.0, flux=None, var=None, **k):
        super().piece(nom, maille, poids, peint, **k); s.pieces[-1].update(vie=vie, flux=flux, var=var)
    def variante(s, i, parent, a=None, nom=None):
        """Os d'une pièce propre à l'habillage i ; renvoie son nom."""
        n = nom or f"var_{i}_{parent}"; p = A(*(a if a is not None else s.os[parent][0])); s.ose(n, tuple(p), tuple(p + A(0, 0, .1)), parent); s.variantes[n] = i; return n
    def chaine(s, nom, pts, parent, paire=False):
        """Suite d'os nom_1..nom_k (nom_1_g / nom_1_d si paire) le long des points donnés (côté gauche)."""
        k = len(pts) - 1
        for c, m in ((("_g", 1), ("_d", -1)) if paire else (("", 1),)):
            q = [(x * m, y, z) for x, y, z in pts]; par = parent + c if parent + c in s.os else parent
            for i in range(k): s.ose(f"{nom}_{i + 1}{c}", q[i], q[i + 1], par if i == 0 else f"{nom}_{i}{c}")
            s.chaines[nom + c] = [f"{nom}_{i + 1}{c}" for i in range(k)]
    def poids_chaine(s, nom, racine=None, doux=.35, paire=False, court=.0):
        """Poids le long d'une chaîne : fondu entre os voisins autour de chaque joint. racine : os qui tient le pied de la pièce."""
        os_ = s.chaines[nom + "_g"] if paire else s.chaines[nom]; pts = np.array([s.os[o][0] for o in os_] + [s.os[os_[-1]][1]]); L = np.r_[0, np.cumsum(np.linalg.norm(np.diff(pts, axis=0), axis=1))]
        noms = [o[:-2] + "_{c}" if paire else o for o in os_]
        def f(V):
            D, T = [], []
            for a, b, l0 in zip(pts[:-1], pts[1:], L): u = b - a; t = np.clip((V - a) @ u / (u @ u), 0, 1); D.append(np.linalg.norm(V - a - t[:, None] * u, axis=1)); T.append(l0 + t * np.linalg.norm(u))
            D, T = np.array(D), np.array(T); w = np.exp(-(D - D.min(0)) / .02); t = (w * T).sum(0) / w.sum(0); out = []; k = len(noms)
            fr = [ss(L[i] - doux * (L[i] - L[i - 1]), L[i] + doux * (L[i + 1] - L[i]), t) for i in range(1, k)] + [np.zeros(len(V))]; av = np.ones(len(V))
            if racine is not None: r = ss(-court, max(doux * L[1], .02), t); out.append((racine, 1 - r)); av = r
            for i in range(k): out.append((noms[i], av * (1 - fr[i]))); av = av * fr[i]
            return out
        return f

    def grossir(s, k, centre, os_="tete"):
        """Agrandit une partie déjà sculptée (l'os et tous ses enfants) sans toucher à ses peintures."""
        c = A(*centre); dans = {os_}
        for o in s.os:
            if s.parents[o] in dans: dans.add(o)
        for o in dans: a, b = s.os[o]; s.os[o] = (c + (a - c) * (k if o != os_ else 1), c + (b - c) * k)
        inv = lambda f, n: (lambda p, *r: f(c + (p - c) / k, *r)) if callable(f) else f
        for q in s.pieces:
            w = q["poids"]
            if isinstance(w, str): ok = w in dans
            elif callable(w): ok = {o for o, x in w(q["m"][0]) if np.max(x) > .01} <= dans
            else: ok = set(w[0] if isinstance(w, tuple) else w) <= dans
            if not ok: continue
            q["m"] = (c + (q["m"][0] - c) * k, *q["m"][1:])
            for x in ("peint", "lumi", "flux", "vie"): q[x] = inv(q[x], x)
            if callable(w): q["poids"] = inv(w, 0)
    def construire(s):
        super().construire(); import bpy
        n = [len(q["m"][0]) for q in s.pieces]; Fl = []; Vi = []; s.decal = np.zeros((len(s.V), 3))
        for i, q in enumerate(s.pieces):
            V = s.V[sum(n[:i]):sum(n[:i]) + n[i]]; Q = q.get("attr"); Q = np.zeros((len(V), 4)) if Q is None else Q
            fl = q["flux"](V, Q) if callable(q["flux"]) else (V[:, 2], np.arctan2(V[:, 0], -V[:, 1]) / PI2 + .5); Fl.append(np.stack([np.broadcast_to(fl[0], len(V)), np.broadcast_to(fl[1], len(V))], 1))
            Vi.append(np.clip(np.broadcast_to(q["vie"](V, Q) if callable(q["vie"]) else float(q["vie"]), len(V)), 0, 1))
            if q["var"] is not None: s.decal[sum(n[:i]):sum(n[:i]) + n[i], 0] = 8 + 4 * q["var"]
        Fl, Vi = np.vstack(Fl), np.concatenate(Vi); me = s.obj.data; c = me.color_attributes["Col"]; b = np.empty(len(s.V) * 4, np.float32); c.data.foreach_get("color", b); b = b.reshape(-1, 4); b[:, 3] = 1 - Vi; c.data.foreach_set("color", b.ravel())
        l = me.uv_layers.new(name="Flux"); vi = np.empty(len(me.loops), np.int32); me.loops.foreach_get("vertex_index", vi); l.data.foreach_set("uv", Fl[vi].astype(np.float32).ravel()); me.uv_layers.active_index = 0; me.uv_layers[0].active_render = True
        t = {}
        for i, q in enumerate(s.pieces): k = q["nom"].rsplit("_", 1)[0] if q["nom"][-2:] in ("_g", "_d") else q["nom"]; t[k] = t.get(k, 0) + int((s.pid == i).sum())
        print("  ".join(f"{a}:{b}" for a, b in sorted(t.items(), key=lambda x: -x[1])), "| os", len(s.os), flush=True)
    def occlusion(s, **k):
        """Les pièces propres à un habillage cuisent à l'écart : elles n'ombrent pas les autres."""
        me = s.obj.data; me.vertices.foreach_set("co", (s.V + s.decal).astype(np.float32).ravel()); me.update()
        try: return super().occlusion(**k)
        finally: me.vertices.foreach_set("co", s.V.astype(np.float32).ravel()); me.update()
    def clips(s, dic): super().clips({n: (d * IPS / 30, p, e) for n, (d, p, e) in dic.items()})
    def exporter(s, fiche):
        import bpy
        vrai = bpy.ops.export_scene.gltf
        class Ops:   # mêmes réglages que l'atelier, mais échantillonnage à 60 i/s : un coup part en 0,07 s
            pass
        for o in bpy.data.objects: o.select_set(True)
        m = bpy.data.materials.new("peau"); s.obj.data.materials.append(m); bpy.context.scene.render.fps = IPS
        S_ = atelier.SORTIE
        vrai(filepath=f"{S_}/{s.nom}.glb", export_format="GLB", use_selection=True, export_yup=True, export_animations=True, export_animation_mode="NLA_TRACKS", export_force_sampling=True, export_frame_step=1,
            export_optimize_animation_size=True, export_optimize_animation_keep_anim_armature=True, export_def_bones=False, export_skins=True, export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_tangents=False, export_morph=False, export_image_format="NONE", export_rest_position_armature=True, export_influence_nb=4)
        if fiche is not None:
            import fcntl; ch = f"{S_}/fiches.json"
            with open(ch + ".verrou", "w") as v:
                fcntl.flock(v, fcntl.LOCK_EX); d = json.load(open(ch)) if os.path.exists(ch) else {}; d[s.nom] = dict(hauteur=s.hauteur, tris=s.tris, ressorts=s.ressorts, **fiche); json.dump(d, open(ch, "w"), indent=1, ensure_ascii=False, sort_keys=True)
        print(s.nom, "exporté", round(os.path.getsize(f"{S_}/{s.nom}.glb") / 1024), "Ko", flush=True)

# ---------------------------------------------------------------- modelé
def cadre(P, haut):
    """Repères (tangente, côté, dessus) le long d'une ligne, sans torsion brusque."""
    T = np.gradient(P, axis=0); T = norm_l(T); h = A(*haut); W, U_ = [], []; prec = None
    for t in T:
        w = np.cross(t, h) if prec is None else prec - t * (prec @ t)
        if np.linalg.norm(w) < 1e-3: w = np.cross(t, A(1, 0, 0))
        w = norm(w); prec = w; W.append(w); U_.append(np.cross(w, t))
    return T, np.array(W), np.array(U_)
def langue(pts, rs, n=7, seg=4, plat=.55, haut=(0, 0, 1), tors=0.0):
    """Langue de feu ou tentacule : tube effilé, section aplatie. attr = (part 0..1, tour 0..1, chemin en m, 0)."""
    P, R = lisse_courbe(pts, rs, seg); T, W, H = cadre(P, haut); k = len(P); l = np.r_[0, np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]; a = np.linspace(0, 1, n + 1); V, Q = [], []
    for i in range(k):
        th = PI2 * a + tors * l[i]; V.append(P[i] + R[i] * (np.cos(th)[:, None] * W[i] + plat * np.sin(th)[:, None] * H[i])); Q.append(np.stack([np.full(n + 1, l[i] / l[-1]), a, np.full(n + 1, l[i]), np.zeros(n + 1)], 1))
    V, Q = np.vstack(V), np.vstack(Q); m = n + 1; F = []
    for i in range(k - 1):
        for j in range(n): F += [(i * m + j, i * m + j + 1, (i + 1) * m + j), (i * m + j + 1, (i + 1) * m + j + 1, (i + 1) * m + j)]
    b = len(V); V = np.vstack([V, P[:1] - T[:1] * R[0] * .4, P[-1:] + T[-1:] * R[-1] * .4]); Q = np.vstack([Q, [[0, .5, 0, 0], [1, .5, l[-1], 0]]])
    for j in range(n): F += [(b, j + 1, j), (b + 1, (k - 1) * m + j, (k - 1) * m + j + 1)]
    F = oriente_dehors(V, np.array(F)); N = normales(V, F)
    for i in range(k): s_ = N[i * m] + N[i * m + n]; N[i * m] = N[i * m + n] = s_ / max(np.linalg.norm(s_), 1e-9)
    return V, F, N, Q
def lame(pts, larg, haut, nu=4, nv=8, ep=.012, creux=0.0, dents=0.0, nd=5):
    """Plume, rémige, pan : lame lenticulaire le long d'une ligne. larg : (part, demi-largeur) ou fonction ; haut : normale de la face.
    attr = (u -1..1, part 0..1, chemin en m, 1 dessus / 0 dessous)."""
    P, _ = lisse_courbe(pts, [1] * len(pts), 8); l = np.r_[0, np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]; t = np.linspace(0, 1, nv + 1); P = np.stack([np.interp(t * l[-1], l, P[:, i]) for i in range(3)], 1); T, W, H = cadre(P, haut)
    lf = larg if callable(larg) else (lambda x: np.interp(x, [a for a, _ in larg], [b for _, b in larg])); u = np.linspace(-1, 1, nu + 1); V1, V2, Q = [], [], []
    for i in range(nv + 1):
        w = max(float(lf(t[i])), .0008) * (1 + (dents * (1 if i % 2 else -1) if 0 < i < nv else 0)); c = P[i] + W[i] * (u * w)[:, None] + H[i] * (creux * w * (np.abs(u) ** 1.5))[:, None] + (T[i] * (-abs(dents) * w * .9 * u ** 2)[:, None] if dents else 0); e = ep * (1 - u ** 2) * min(1, w / .02) + .0004
        V1.append(c + H[i] * e[:, None]); V2.append(c - H[i] * e[:, None]); Q.append(np.stack([u, np.full(nu + 1, t[i]), np.full(nu + 1, t[i] * l[-1]), np.ones(nu + 1)], 1))
    m = nu + 1; k = (nv + 1) * m; F = []
    for i in range(nv):
        for j in range(nu): a, b, c, d = i * m + j, i * m + j + 1, (i + 1) * m + j + 1, (i + 1) * m + j; F += [(a, b, c), (a, c, d)]
    F = np.array(F); V1, V2, Q = np.vstack(V1), np.vstack(V2), np.vstack(Q)
    a = V1[F]; s_ = (np.cross(a[:, 1] - a[:, 0], a[:, 2] - a[:, 0]) * np.repeat(H[:-1], nu * 2, 0)).sum()
    if s_ < 0: F = F[:, ::-1]
    N1, N2 = normales(V1, F), normales(V2, F[:, ::-1]); Q2 = Q.copy(); Q2[:, 3] = 0
    return np.vstack([V1, V2]), np.vstack([F, F[:, ::-1] + k]), np.vstack([N1, N2]), np.vstack([Q, Q2])
def drap(f, nu, nv, ep=.012):
    """Étoffe f(u, v) -> point ; attr = (u, v, 1 dehors / 0 doublure, 0). Dehors = loin de l'axe vertical."""
    u, v = np.linspace(0, 1, nu + 1), np.linspace(0, 1, nv + 1); G = np.array([[f(a, b) for b in v] for a in u], float); n = np.cross(np.gradient(G, axis=0), np.gradient(G, axis=1)); n = norm_l(n.reshape(-1, 3)); V0 = G.reshape(-1, 3)
    if (n * (V0 - V0.mean(0)) * A(1, 1, .1)).sum() < 0: n = -n
    m = nv + 1; F = np.array([t for i in range(nu) for j in range(nv) for t in ((i * m + j, (i + 1) * m + j, (i + 1) * m + j + 1), (i * m + j, (i + 1) * m + j + 1, i * m + j + 1))]); F = oriente_n(V0, F, n); k = len(V0); Q = np.array([(a, b, 1, 0) for a in u for b in v], float); Q2 = Q * A(1, 1, 0, 1)
    b = [i * m for i in range(nu + 1)] + [nu * m + j for j in range(1, m)] + [i * m + nv for i in range(nu - 1, -1, -1)] + [j for j in range(nv - 1, 0, -1)]; V = np.vstack([V0 + n * ep / 2, V0 - n * ep / 2]); E = []
    for x, y in zip(b, b[1:] + b[:1]): E += [(x, y, y + k), (x, y + k, x + k)]
    E = np.array(E); c = V[E].mean(1); a = V[E]; fn = np.cross(a[:, 1] - a[:, 0], a[:, 2] - a[:, 0]); mil = V0.reshape(nu + 1, nv + 1, 3)[nu // 2, nv // 2]
    return V, np.vstack([F, F[:, ::-1] + k, E]), np.vstack([n, -n]), np.vstack([Q, Q2])
def ventouses(pts, rs, n, cote=-1, haut=(0, 0, 1), t0=.1, t1=.95, rang=.42, plat=.8, taille=.36, seg=6):
    """Deux rangs de ventouses en coupelle sous un tentacule (mêmes points que langue). attr = (0 bord .. 1 creux, part, chemin, 0)."""
    P, R = lisse_courbe(pts, rs, 6); T, W, H = cadre(P, haut); l = np.r_[0, np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]; out = []; t = np.linspace(t0, t1, n) ** .92
    for i, x in enumerate(t):
        s_ = x * l[-1]; q = lambda M: np.array([np.interp(s_, l, M[:, k]) for k in range(3)]); p, w, h, r = q(P), norm(q(W)), norm(q(H)), float(np.interp(s_, l, R))
        for m in (1, -1):
            d = norm(h * cote * plat + w * m * rang * 1.7); o = p + (w * (d @ w) + h * (d @ h) * plat) * r * .94; ta = max(r * taille, .008); B = base(d, T[min(int(np.searchsorted(l, s_)), len(T) - 1)]); a = np.linspace(0, PI2, seg, endpoint=False); C = lambda z, k: o + d * z + (B[:, 1] * np.cos(a)[:, None] + B[:, 2] * np.sin(a)[:, None]) * k
            V = np.vstack([C(-ta * .3, ta), C(ta * .45, ta * .92), (o + d * ta * .12)[None]]); F = []
            for j in range(seg): k = (j + 1) % seg; F += [(j, k, seg + k), (j, seg + k, seg + j), (seg + j, seg + k, 2 * seg)]
            N = np.vstack([norm_l(C(0, 1) - o), norm_l((C(0, 1) - o) * .4 + d), d[None]]); out.append((V, oriente_n(V, np.array(F), N), N, np.vstack([np.tile([[.2, x, s_, 0]], (seg, 1)), np.tile([[.0, x, s_, 0]], (seg, 1)), [[1, x, s_, 0]]])))
    return colle(*out)
def chemin(V, Q): return Q[:, 2], Q[:, 1]          # flux d'une langue
def chemin_l(V, Q): return Q[:, 2], Q[:, 0] * .25 + .5   # flux d'une lame
def deplier(m, q=(0, 0, 0, 0)):
    """Ajoute des attributs constants à un maillage qui n'en a pas."""
    return (*m[:3], np.tile(np.array(q, float), (len(m[0]), 1)))
def oeil_m(P, c, r, lumi=0.0, iris="iris", ouvert=30, penche=16, regard=(-.10, .0), gros=.70, pup=.30, blanc="blanc", paup="poil", tris=130, sx=.92, fente=.5, couche=False, ep=1.085, cil="cil", sous=None):
    """Œil de mythique : iris de braise ou de givre qui éclaire, anneau clair, pupille en fente (couche : barre de poulpe)."""
    c = A(*c); R3 = A(r * sx, r, r)
    def loc(p): d = (p - c * np.where(p[:, :1] < 0, A(-1, 1, 1), 1)) / R3; k = np.where(p[:, 0] < 0, -1, 1); return d, d[:, 0] - regard[0] * k, d[:, 2] - regard[1], d[:, 1] < 0
    def peint(p, n, L):
        d, x, z, dev = loc(p); q = np.hypot(x, z); C = mel(L[blanc], L[blanc] * A(.62, .66, .86), ss(-.1, .9, d[:, 2])); C = mel(C, L[blanc] * A(.5, .5, .7), ss(.72, 1.0, np.hypot(d[:, 0], d[:, 2])))
        I_ = L[iris]; clair = np.clip(I_ * 1.25 + .22, 0, 1); th = np.arctan2(z, x); st = .5 + .5 * np.sin(th * 17 + 3 * np.sin(th * 5)); ci = mel(I_, clair, ss(.62, .30, q) * .8 + .25 * st); ci = mel(ci, I_ * .38, ss(gros - .16, gros - .02, q)); C = mel(C, ci, (1 - ss(gros - .03, gros + .03, q)) * dev)
        qp = np.hypot(x / 1.55, z / .62) if couche else np.hypot(x / fente, z * .80); C = mel(C, A(.03, .015, .05), (1 - ss(pup - .04, pup + .03, qp)) * dev); C = mel(C, A(1, 1, 1), (1 - ss(.12, .17, np.hypot(x + .26, z - .32))) * dev); return mel(C, A(1, 1, 1), (1 - ss(.05, .09, np.hypot(x - .24, z + .26))) * dev * .8)
    def lu(p, n, L): d, x, z, dev = loc(p); q = np.hypot(x, z); qp = np.hypot(x / 1.55, z / .62) if couche else np.hypot(x / fente, z * .80); return ss(gros + .02, gros - .06, q) * ss(pup, pup + .10, qp) * dev * lumi
    P.piece2("oeil", bille(c, R3, 16, 11, front=((.3, -1, .15), .02)), "tete", peint, mat=.85, dens=1.9, occ=.5, lum=.05, lumi=lu)
    def paupiere(el, tilt, e=ep): d = rot(0, tilt, 0) @ A(0, -np.cos(np.radians(el)), np.sin(np.radians(el))); return I(.006, S(.004, ell(c, R3 * e), ell(c, R3 * .985)), plan(c, -d))
    b = r * 1.25
    def peau(p, n, L): q = np.linalg.norm((p - c * np.where(p[:, :1] < 0, A(-1, 1, 1), 1)) / R3, axis=1); return mel(L[cil], L[paup] if isinstance(paup, str) else paup(p, n, L), ss(.97, 1.02, q))
    P.piece2("paupiere", mailler(paupiere(90 + ouvert, penche), c - b, c + b, tris * 1.7), "paupiere_{c}", peau, mat=.15, occ=.5)
    if sous is not None: P.piece2("sous_oeil", mailler(paupiere(-90 - sous, -penche * .3, ep * .985), c - b, c + b, tris), "tete", peau, mat=.1, occ=.5)

# ---------------------------------------------------------------- animation
VIDE_M = dict(machoire=A(0), etire=A(1))
def tourne_vers(a, b):
    """Rotation minimale qui amène la direction a sur b."""
    a, b = norm(a), norm(b); v = np.cross(a, b); c = a @ b
    if c < -.9999: w = norm(np.cross(a, A(.3, .5, .8))); return 2 * np.outer(w, w) - np.eye(3)
    K = np.array([[0, -v[2], v[1]], [v[2], 0, -v[0]], [-v[1], v[0], 0]]); return np.eye(3) + K + K @ K / (1 + c)

class AnimM(AnimPlus):
    """Squelette libre : jambes facultatives, os en plus par piste du même nom, chaînes (piste = nom de la chaîne : un angle par segment, ou un tableau k x 3),
    paires en miroir (piste sans _g/_d), tentacules porteurs (s.porteurs), inertie simulée des chaînes (s.souples)."""
    def __init__(s, P, garde, **k):
        s.libres, s.ch, s.poigne = {}, {}, None
        g0 = {a: b for a, b in garde.items() if a in VIDE}; super().__init__(P, g0, **k)
        base_ = set("racine bassin torse tete machoire bras avant_bras main cuisse jambe pied paupiere sourcil oreille queue_1 queue_2 queue_3 extra_1 extra_2 canon arme".split())
        for c in P.chaines: s.ch[c] = P.chaines[c]; s.g[c] = np.zeros((len(P.chaines[c]), 3)); s.g.setdefault(c[:-2] if c[-2:] in ("_g", "_d") else c, np.zeros((len(P.chaines[c]), 3)))
        dans = {o for l in P.chaines.values() for o in l}
        for o in P.os:
            n = o[:-2] if o[-2:] in ("_g", "_d") else o
            if o in dans or n in base_: continue
            s.libres[o] = n; s.g[o] = A(0, 0, 0); s.g.setdefault(n, A(0, 0, 0))
        for a, b in garde.items():
            if a not in VIDE: s.g[a] = s.g[a] + np.array(b, float)
        s.ch2 = dict(s.ch)
        if "queue_1" in P.os and "queue" not in s.ch2: s.ch2["queue"] = [f"queue_{i}" for i in (1, 2, 3)]
        s.souples, s.vent, s.capsules, s.porteurs, s.sol = {}, {}, {}, {}, .03
        s.tir_ips = IPS
    def resoudre(s, v):
        o = super().resoudre(v) if "cuisse_g" in s.os else s.sans_jambes(v)
        for n, b in s.libres.items():
            x = v[n].copy()
            if b != n: x = x + v[b]
            o[n] = (rot(x[0], x[1], x[2]) if not n.endswith("_d") else rot(x[0], -x[1], -x[2]), A(0, 0, 0))
        for c, l in s.ch.items():
            x = v[c]
            if c[-2:] in ("_g", "_d"): x = x + v[c[:-2]]
            x = np.broadcast_to(x, (len(l), 3)); m = -1 if c.endswith("_d") else 1
            for n, a in zip(l, x): o[n] = (rot(a[0], a[1] * m, a[2] * m), A(0, 0, 0))
        if s.poigne is not None:   # la main tourne autour de son poignet pour que la paume suive le manche
            W, _ = mondes(s.P, o); h, g = W["avant_bras_d"] @ s.poigne, W["arme"] @ s.poigne; D = tourne_vers(h, g) @ W["avant_bras_d"]; o["main_d"] = (W["avant_bras_d"].T @ D, o["main_d"][1]); o["arme"] = (D.T @ W["arme"], o["arme"][1])
        return o
    def sans_jambes(s, v):
        """Tronc, tête et bras d'AnimPlus, sans jambes."""
        o, W, p, os = {}, {}, {}, s.os
        def pose(n, D, loc=None):
            par = s.P.parents[n]; o[n] = (D, A(0, 0, 0) if loc is None else loc)
            if par is None: W[n] = D; p[n] = os[n][0] + (0 if loc is None else loc)
            else: W[n] = W[par] @ D; p[n] = p[par] + W[par] @ (os[n][0] - os[par][0] + (0 if loc is None else loc))
        r = v["racine"]; pose("racine", rot(*r[3:]), r[:3]); b = v["bassin"]; pose("bassin", rot(*b[3:]), b[:3]); pose("torse", rot(*v["torse"])); pose("tete", rot(*v["tete"]))
        if "machoire" in os: pose("machoire", rot(v["machoire"][0]))
        for i, c in enumerate("gd"):
            m = 1 - 2 * i
            if "paupiere_" + c in os: pose("paupiere_" + c, rot(v["paupiere"][i] * s.ferme))
            if "sourcil_" + c in os: q = v["sourcil"]; pose("sourcil_" + c, rot(0, -m * (q[1] + m * q[2]), 0), A(0, 0, q[0]))
        mains = {}
        for c in "dg":
            m = 1 if c == "g" else -1; h = "bras_" + c; pose(h, np.eye(3)); E, K, M = (s.t(x + "_" + c) for x in ("bras", "avant_bras", "main")); To = W["torse"]; cib = p["torse"] + To @ (v["main_" + c] - s.t("torse"))
            pol = To @ ((s.coude + v["coude"]) * A(m, 1, 1)); k, e = ik(p[h], np.linalg.norm(K - E), np.linalg.norm(M - K), cib, pol); N = np.cross(e - p[h], pol); N0 = np.cross(M - E, s.coude * A(m, 1, 1))
            Wb = base(k - p[h], N) @ base(K - E, N0).T; o[h] = (To.T @ Wb, A(0, 0, 0)); Wv = base(e - k, N) @ base(M - K, N0).T; o["avant_bras_" + c] = (Wb.T @ Wv, A(0, 0, 0))
            D = rot(*(v["poing_" + c] * A(1, m, m))); o["main_" + c] = (D, A(0, 0, 0)); W["main_" + c] = Wv @ D; p["main_" + c] = e; mains[c] = e
            if c == "d" and "arme" in os and s.P.parents["arme"] == "main_d": Wa = To @ rot(*v["arme"]); o["arme"] = (W["main_d"].T @ Wa, A(0, 0, 0))
        for n in s.noms:
            if n not in o: o[n] = (np.eye(3), A(0, 0, 0))
        return o

    # --- tentacules qui portent le corps
    def porte(s, po, t):
        """s.porteurs : chaîne -> f(t) = dict(pose=(x, y, z) du point d'appui (monde), creux=hauteur de l'arche, cap=azimut de la pointe en degrés, enroule=degrés par os de pointe, leve=degrés, appui=indice du joint d'appui, onde=(amp, phase))."""
        if not s.porteurs: return
        W, p = mondes(s.P, po); os = s.os
        for c, f in s.porteurs.items():
            q = f(t); l = s.ch[c]; k = q.get("appui", 3); par = s.P.parents[l[0]]; p0 = p[l[0]]; C = A(*q["pose"]); R0 = np.array([os[n][0] for n in l] + [os[l[-1]][1]]); L = np.linalg.norm(np.diff(R0, axis=0), axis=1)
            hz = C - p0; hz[2] = 0; az = np.radians(q["cap"]); dh = A(np.sin(az), -np.cos(az), 0); out = norm(hz + dh * .05) if np.linalg.norm(hz) > 1e-6 else dh
            # arche : part vers le dehors et le haut, retombe à la verticale du point d'appui
            tot = L[:k].sum(); al = np.r_[0, np.cumsum(L[:k])] / tot
            def arche(h): return p0 + (C - p0) * al[:, None] + (out * .45 * np.sin(np.pi * al)[:, None] + A(0, 0, 1) * (np.sin(np.pi * al)[:, None] ** .8)) * h
            h0, h1 = 0.0, 1.2   # la hauteur de l'arche se déduit de la longueur : solution unique, donc continue
            for _ in range(18): hm = (h0 + h1) / 2; h0, h1 = (hm, h1) if np.linalg.norm(np.diff(arche(hm), axis=0), axis=1).sum() < tot else (h0, hm)
            X = arche(h0 * (1 + .6 * (q["creux"] - .2)))
            if np.linalg.norm(C - p0) > tot * .995: C = p0 + norm(C - p0) * tot * .995
            for _ in range(14):
                X[k] = C
                for i in range(k - 1, -1, -1): X[i] = X[i + 1] + norm(X[i] - X[i + 1]) * L[i]
                X[0] = p0
                for i in range(k): X[i + 1] = X[i] + norm(X[i + 1] - X[i]) * L[i]
            D = [norm(X[i + 1] - X[i]) for i in range(k)]; el = np.radians(q.get("leve", 0.0)); amp, ph = q.get("onde", (0, 0))
            for j in range(len(l) - k):   # la pointe : posée au sol, elle ondule de côté et s'enroule vers le haut
                a2 = az + np.radians(amp * np.sin(ph - 1.15 * j) + q.get("vire", 0.0) * j); d = A(np.sin(a2) * np.cos(el), -np.cos(a2) * np.cos(el), np.sin(el)); D.append(d); el += np.radians(q.get("enroule", 0.0))
            Wp = W[par]
            for i, n in enumerate(l):
                Wn = tourne_vers(Wp @ norm(R0[i + 1] - R0[i]), D[i]) @ Wp; po[n] = (Wp.T @ Wn, A(0, 0, 0)); Wp = Wn
    # --- inertie
    def simuler(s, poses, dt, boucle, clip):
        """Chaque chaîne souple est rejouée avec sa masse : la pose voulue tire, l'inertie retarde, le vent couche, le corps et le sol arrêtent."""
        P, os = s.P, s.os; so = {c: r for c, r in s.souples.items() if c in s.ch2}
        if not so: return poses
        ordre = [o for o in P.os]; n = len(poses); M = []
        for po in poses: M.append(mondes(P, po))
        out = [dict(po) for po in poses]; vent = s.vent.get(clip)
        dans = {o: c for c in so for o in s.ch2[c]}
        def par_sim(c):
            q = P.parents[s.ch2[c][0]]; return dans.get(q)
        cs = sorted(so, key=lambda c: 0 if par_sim(c) is None else 1); tours = 3 if boucle else 1; pre = 0 if boucle else int(.5 / dt); etat = {}
        suite = [0] * pre + [i for _ in range(tours) for i in range(n - 1 if boucle else n)]; garde_ = len(suite) - (n - 1 if boucle else n); T0 = {}
        for q_, i in enumerate(suite):
            W, p = M[i]; WS, PS = {}, {}
            for c in cs:
                k, f, lim = so[c][0], so[c][1], (so[c][2] if len(so[c]) > 2 else 60)
                pes = so[c][3] if len(so[c]) > 3 else 0.0
                for j, b in enumerate(s.ch2[c]):
                    par = P.parents[b]; Wp = WS.get(par, W[par]); pp = PS.get(par, p[par]); p0 = pp + Wp @ (os[b][0] - os[par][0] + poses[i][b][1]); Wt = Wp @ poses[i][b][0]; r = os[b][1] - os[b][0]; l = np.linalg.norm(r); but = p0 + Wt @ r
                    kk = k * (1 - .10 * j); ff = f * (1 - .06 * j)
                    x, v = etat.get(b, (but, np.zeros(3)))
                    ve = 0 if vent is None else np.asarray(vent(i * dt, c, j), float); v = v + ((but - x) * kk + ve - A(0, 0, pes)) * dt; v = v * np.exp(-ff * dt); x2 = x + v * dt
                    for co in s.capsules.get(c, ()):
                        o_, ra = co[0], co[1]; a, e = os[o_]; Wo = WS.get(o_, W[o_]); a2 = PS.get(o_, p[o_]); u = Wo @ (e - a) * (co[2] if len(co) > 2 else 1.0); h = np.clip((x2 - a2) @ u / (u @ u), 0, 1); d = x2 - a2 - u * h; m = np.linalg.norm(d)
                        if m < ra: x2 = x2 + d / max(m, 1e-6) * (ra - m)
                    if x2[2] < s.sol and but[2] > -1: x2[2] = s.sol
                    d = x2 - p0; d = d / max(np.linalg.norm(d), 1e-6); t_ = norm(Wt @ r); an_ = np.degrees(np.arccos(np.clip(d @ t_, -1, 1)))
                    if an_ > lim: ax = norm(np.cross(t_, d)); a_ = np.radians(lim); d = t_ * np.cos(a_) + np.cross(ax, t_) * np.sin(a_)
                    xn = p0 + d * l; v = (xn - x) / dt; vm = 20 * l; nv_ = np.linalg.norm(v); v = v * (vm / nv_) if nv_ > vm else v; etat[b] = (xn, v); Wn = tourne_vers(t_, d) @ Wt; WS[b], PS[b] = Wn, p0
                    if q_ >= garde_: out[i][b] = (Wp.T @ Wn, poses[i][b][1])
            # les enfants des chaînes suivent d'eux-mêmes : seules les rotations locales sont écrites
        if boucle: out[-1] = dict(out[0])
        return out
    def clip(s, nom, duree, pistes, boucle=False, ips=None, porteurs=None):
        """Pistes à 120 i/s, inertie simulée, puis 60 i/s à l'export."""
        n = int(round(duree * IPS)); pas = 2; N = n * pas; poses, ech = [], []; av = s.porteurs
        if porteurs is not None: s.porteurs = porteurs
        for i in range(N + 1):
            t = duree * i / N; v = {k: x.copy() for k, x in s.g.items()}
            for k, f in pistes.items():
                x = np.asarray(f(t) if callable(f) else f, float); x = np.atleast_1d(x)
                if k[0] == "=": v[k[1:]] = x
                elif k[0] == "*": v[k[1:]] = v[k[1:]] * x
                else: v[k] = v[k] + x
            po = s.resoudre(v); s.porte(po, t); poses.append(po); ech.append(v["etire"][0])
        s.porteurs = av; poses = s.simuler(poses, duree / N, boucle, nom); s.clips[nom] = (duree, poses[::pas], ech[::pas])

def controle(P, an, seuil=60):
    """Vrilles et défauts : saut d'orientation d'un os entre deux images, pointe des pieds sous le sol."""
    r = []
    for nom, (d, poses, _) in an.clips.items():
        pire = {}
        for a, b in zip(poses[:-1], poses[1:]):
            for o in a: g = np.degrees(np.arccos(np.clip((np.trace(a[o][0].T @ b[o][0]) - 1) / 2, -1, 1))); pire[o] = max(pire.get(o, 0), g)
        l = sorted(((v, k) for k, v in pire.items() if v > seuil), reverse=True)
        if l: r.append(f"{nom}: " + " ".join(f"{k}={v:.0f}" for v, k in l[:5]))
    print("sauts >", seuil, "° par image :", r or "aucun", flush=True)

def livrer_m(P, an, halos=(), force=1.2, rythme=2.0, couleurs=None, mythique=None, **fiche):
    lum = dict(force=force, rythme=rythme, halos=[[o, round(float(p[0]), 3), round(float(p[2]), 3), round(-float(p[1]), 3), r, i] for o, p, r, i in halos], couleurs=couleurs)
    my = dict(mythique or {}); nh = len(P.palettes)
    if P.variantes: my["variantes"] = [[o for o, i in P.variantes.items() if i != h] for h in range(nh)]
    P.construire(); m = os.environ.get("ANIM")
    if not m: P.peindre(int(os.environ.get("AO", 48)))
    P.armature(); P.clips(an.clips); controle(P, an); P.exporter(dict(vitesse_course=round(an.vitesse, 2), durees={n: round(c[0], 3) for n, c in an.clips.items()}, lumiere=lum, mythique=my, **fiche))

# ---------------------------------------------------------------- objets animés autonomes (oeuf, tentacule) : la matière voyage dans le GLB
def livrer_decor(P, clips, force=1.0, rugueux=.45, boucles=()):
    """clips : nom -> (durée, f(t) -> {os: (rotation 3x3, déplacement, échelle)}). Une seule palette ; couleur et lueur en textures embarquées de 512."""
    import bpy
    from mathutils import Matrix
    from PIL import Image
    S_ = atelier.SORTIE; P.taille_tex = 512; P.construire(); P.peindre(int(os.environ.get("AO", 48))); P.armature(); s = P; os.replace(f"{S_}/{s.nom}_0.webp", f"{S_}/{s.nom}.webp")
    X = np.asarray(Image.open(f"{S_}/{s.nom}.webp").convert("RGBA")).astype(float) / 255; lu = np.clip((1 - X[..., 3:]) / .75, 0, 1); col = X[..., :3]; ima = {}
    for n, C in (("couleur", col), ("lueur", np.clip(col * ss(.25, 1.0, lu) * .95, 0, 1))):
        f = f"{S_}/_{s.nom}_{n}.png"; Image.fromarray((C * 255 + .5).astype(np.uint8)).save(f); ima[n] = bpy.data.images.load(f); ima[n].pack(); os.remove(f)
    m = bpy.data.materials.new(s.nom); m.use_nodes = True; nt = m.node_tree; bs = next(x for x in nt.nodes if x.type == "BSDF_PRINCIPLED")
    for n, e in (("couleur", "Base Color"), ("lueur", "Emission Color")): t = nt.nodes.new("ShaderNodeTexImage"); t.image = ima[n]; nt.links.new(t.outputs["Color"], bs.inputs[e])
    bs.inputs["Emission Strength"].default_value = force; bs.inputs["Roughness"].default_value = rugueux; bs.inputs["Metallic"].default_value = 0; s.obj.data.materials.clear(); s.obj.data.materials.append(m)
    for c in list(s.obj.data.color_attributes): s.obj.data.color_attributes.remove(c)
    for u in list(s.obj.data.uv_layers)[1:]: s.obj.data.uv_layers.remove(u)
    ob = s.arm; ob.animation_data_create(); bpy.context.scene.render.fps = IPS
    for nom, (D, f) in clips.items():
        ac = bpy.data.actions.new(nom); sl = ac.slots.new(id_type="OBJECT", name=nom); cb = ac.layers.new("l").strips.new(type="KEYFRAME").channelbag(sl, ensure=True); n = int(round(D * IPS)); poses = [f(D * i / n) for i in range(n + 1)]; fr = np.arange(n + 1.)
        for o in s.os:
            R = s.repos[o]; v = [po.get(o, (np.eye(3), A(0, 0, 0), 1.0)) for po in poses]; q = np.array([Matrix((R.T @ x[0] @ R).tolist()).to_quaternion()[:] for x in v]); L = np.array([R.T @ x[1] for x in v]); E = np.array([np.repeat(x[2], 3) if np.ndim(x[2]) == 0 else x[2] for x in v], float)
            for i in range(1, len(q)):
                if q[i] @ q[i - 1] < 0: q[i] *= -1
            ob.pose.bones[o].rotation_mode = "QUATERNION"
            for ch, Z in (("rotation_quaternion", q), ("location", L), ("scale", E)):
                for i in range(Z.shape[1]): fc = cb.fcurves.new(f'pose.bones["{o}"].{ch}', index=i); fc.keyframe_points.add(n + 1); fc.keyframe_points.foreach_set("co", np.stack([fr, Z[:, i]], 1).ravel()); fc.keyframe_points.foreach_set("interpolation", np.ones(n + 1, np.int32)); fc.update()
        ob.animation_data.action = None; tr = ob.animation_data.nla_tracks.new(); tr.name = nom; st = tr.strips.new(nom, 0, ac); st.action_slot = sl; tr.mute = False
    for x in bpy.data.objects: x.select_set(True)
    bpy.ops.export_scene.gltf(filepath=f"{S_}/{s.nom}.glb", export_format="GLB", use_selection=True, export_yup=True, export_animations=True, export_animation_mode="NLA_TRACKS", export_force_sampling=True, export_frame_step=1, export_optimize_animation_size=True, export_def_bones=False, export_skins=True, export_tangents=False, export_morph=False, export_image_format="AUTO", export_rest_position_armature=True, export_influence_nb=4)
    print(s.nom, s.tris, "tris", len(s.os), "os exporté", round(os.path.getsize(f"{S_}/{s.nom}.glb") / 1024), "Ko", flush=True)
