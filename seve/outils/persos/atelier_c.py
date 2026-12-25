"""Atelier du troisième lot (clapet, zigzag, musette, melie, bricole) : os libres, prises des deux mains, yeux dépareillés,
matières peintes (bois, tartan, paille, coutures) et contrôles (pieds, sol, pièces qui se traversent)."""
from legende import *
from gestes_plus import *
from gestes_plus import _pose_echelles
import legende, atelier

def mailler(f, bas, haut, cible, pas=None, **k):
    """Celui de légende, avec vérification : si l'allègement a perdu un morceau de la forme, on recommence sur une grille moins fine."""
    b, h = A(*bas), A(*haut); n = 30; ax = [np.linspace(b[i], h[i], n) for i in range(3)]; g = np.stack(np.meshgrid(*ax, indexing="ij"), -1); d = g[f(g) < 0]; c = (h - b) / (n - 1)
    pas = pas or max((np.prod(h - b) / 420000) ** (1 / 3), .005)
    for i in range(4):
        r = legende.mailler(f, bas, haut, cible, pas, **k); p = r[0]
        if not len(d) or ((p.min(0) < d.min(0) + 1.2 * c + .006) & (p.max(0) > d.max(0) - 1.2 * c - .006)).all(): break
        if os.environ.get("TRIS"): print("  morceau perdu, reprise", np.round(b, 2), np.round(p.min(0) - d.min(0), 3), np.round(p.max(0) - d.max(0), 3))
        pas *= 1.45
    return r

class PersoC(Legende):
    """Perso avec poids en fonction et valeurs par sommet, sans masque de lumière dans la texture."""
    def peindre(s, ech_ao=48):
        super().peindre(int(os.environ.get("AO", ech_ao)))
        for h in range(len(s.palettes)):
            f = f"{atelier.SORTIE}/{s.nom}_{h}.webp"; Image.open(f).convert("RGB").save(f, quality=93, method=6)

    def occlusion(s, **k):
        """Les pièces nommées dans s.a_part (préfixe -> décalage) sont écartées pendant le calcul des ombres : au repos elles couvrent le corps."""
        d = np.zeros((len(s.obj.data.vertices), 3), np.float32); a = 0
        for q in s.pieces:
            n = len(q["m"][0])
            for x, v in getattr(s, "a_part", {}).items():
                if q["nom"].startswith(x): d[a:a + n] = v
            a += n
        v0 = np.empty(d.size, np.float32); s.obj.data.vertices.foreach_get("co", v0); s.obj.data.vertices.foreach_set("co", v0 + d.ravel()); s.obj.data.update(); r = super().occlusion(**k)
        s.obj.data.vertices.foreach_set("co", v0); s.obj.data.update(); return r

    def etirer(s, z0, z1, d):
        """Allonge les jambes : tout ce qui est entre z0 et z1 s'étire, le reste monte de d. La peinture garde ses repères."""
        zs, zd = [-9, z0, z1, 9], [-9, z0, z1 + d, 9 + d]; va = lambda z: np.interp(z, zs, zd); vient = lambda z: np.interp(z, zd, zs)
        def enrobe(f):
            if isinstance(f, str) or not callable(f): return f
            return lambda p, *r: f(np.column_stack([p[:, 0], p[:, 1], vient(p[:, 2])]), *r)
        for q in s.pieces:
            V, F, N = q["m"]; q["m"] = (np.column_stack([V[:, 0], V[:, 1], va(V[:, 2])]), F, N); q["peint"] = enrobe(q["peint"])
            if callable(q["poids"]): q["poids"] = enrobe(q["poids"])
        s.os = {n: (A(a[0], a[1], va(a[2])), A(b[0], b[1], va(b[2]))) for n, (a, b) in s.os.items()}
        s.J = {k: (float(va(v)) if np.ndim(v) == 0 and k not in ("pointe",) else ((v[0], v[1], float(va(v[2]))) if k != "u" and np.ndim(v) else v)) for k, v in s.J.items()}

def etoiles_sur(p, n, e, br=4, r=.34):
    """Étoiles projetées selon la face la plus proche, sans étirement."""
    k = np.abs(n).argmax(1); u = np.where(k == 0, p[:, 1], p[:, 0]) * e + 31.0 * k; v = np.where(k == 2, p[:, 1], p[:, 2]) * e; return etoiles(u, v, br, r) * ss(.60, .72, np.abs(n).max(1))

class AnimC(AnimPlus):
    """libres : os -> piste relative au parent. absolus : os -> piste donnée dans le repère du buste (l'objet garde son aplomb quoi que fasse le bras).
    suit : os -> {piste commune: facteur}, pour que les gestes communs (oreille, queue) animent les os du personnage."""
    def __init__(s, P, garde, libres=(), absolus=(), suit={}, paumes=None, **k):
        super().__init__(P, garde, **k); s.libres, s.absolus, s.suit = list(libres), list(absolus), dict(suit)
        for n in s.libres + s.absolus + list(s.suit): s.g.setdefault(n, A(0, 0, 0))
        for n in s.libres + s.absolus: s.g[n] = A(*garde.get(n, (0, 0, 0)))
        s.g["ruade"] = A(0); s.paumes = paumes or {}   # côté -> matrice : orientation de la main dans le repère du buste (prise d'un gros objet)
        for c in "gd": s.g["paume_" + c] = A(0, 0, 0)
    def course(s, T=.44, foulee=.55, appui=.36, **k): s.phase = (T, appui); super().course(T=T, foulee=foulee, appui=appui, **k)
    def jambes_libres(s, v, o):
        """Jambes sans la limite de hauteur d'AnimPlus : le pied va exactement où la piste le demande (coups de pied). Piste ruade : dosage 0..1."""
        W, p = mondes(s.P, o); par, w = W["racine"], float(v["ruade"][0])
        for c, m in (("g", 1), ("d", -1)):
            q = v["pied_" + c]; H, G, C = (s.t(x + "_" + c) for x in ("cuisse", "jambe", "pied")); h = p["cuisse_" + c]; Rf = rot(0, 0, q[4] * m) @ rot(q[3]); tal = A(C[0], C[1] + .06, 0)
            cib = par @ (tal + q[:3] + Rf @ (C - tal)) + p["racine"]; cib = p["pied_" + c] + (cib - p["pied_" + c]) * w; lat = W["bassin"] @ A(1, 0, 0); pol = norm(np.cross(cib - h, lat)) + lat * m * .15
            k, e = ik(h, np.linalg.norm(G - H), np.linalg.norm(C - G), cib, pol); N = np.cross(e - h, pol); N0 = np.cross(C - H, norm(np.cross(C - H, A(1, 0, 0))) + A(m * .15, 0, 0))
            Wc = base(k - h, N) @ base(G - H, N0).T; Wj = base(e - k, N) @ base(C - G, N0).T; o["cuisse_" + c] = (W["bassin"].T @ Wc, A(0, 0, 0)); o["jambe_" + c] = (Wc.T @ Wj, A(0, 0, 0)); o["pied_" + c] = (Wj.T @ par @ Rf, A(0, 0, 0))
    def resoudre(s, v):
        v = dict(v)
        for n, d in s.suit.items(): v[n] = v[n] + sum(v[t] * k for t, k in d.items())
        o = super().resoudre(v)
        if v.get("ruade", A(0))[0] > 0: s.jambes_libres(v, o)
        for n in s.libres: o[n] = (rot(*v[n]), A(0, 0, 0))
        for c, M in s.paumes.items(): W, _ = mondes(s.P, o); o["main_" + c] = (W["avant_bras_" + c].T @ W["torse"] @ rot(*v["paume_" + c]) @ M, A(0, 0, 0))
        if s.absolus:
            W, _ = mondes(s.P, o)
            for n in s.absolus: o[n] = (W[s.P.parents[n]].T @ W["torse"] @ rot(*v[n]), A(0, 0, 0))
        return o

def prise(P, c, u2, a2):
    """Matrice qui mène la main du repos à la prise voulue : doigts vers u2, paume tournée vers a2 (repère du buste)."""
    m = 1 if c == "g" else -1; u = P.J["u"] * A(m, 1, 1); a = A(0, -1, 0); a = norm(a - u * (a @ u)); u2 = norm(A(*u2)); a2 = A(*a2); a2 = norm(a2 - u2 * (a2 @ u2)); return np.stack([np.cross(u2, a2), a2, u2], 1) @ np.stack([np.cross(u, a), a, u], 1).T

def livrer_c(P, an, traverse=(), **fiche):
    if os.environ.get("TRIS"): print("\n".join(f"{q['nom']} {len(q['m'][1])}" for q in sorted(P.pieces, key=lambda q: -len(q["m"][1]))[:24]), sum(len(q["m"][1]) for q in P.pieces)); return
    if os.environ.get("CONTROLE"): P.V, P.W = np.vstack([q["m"][0] for q in P.pieces]), np.vstack([P._poids(q["m"][0], q["poids"]) for q in P.pieces]); return controle(P, an, traverse)
    P.construire()
    if not os.environ.get("ANIM"): P.peindre()
    P.armature(); P.clips(an.clips); _pose_echelles(P, an)
    P.exporter(dict(vitesse_course=round(an.vitesse, 2), durees={n: round(c[0], 3) for n, c in an.clips.items()}, **fiche)); controle(P, an, traverse)

# ---------------------------------------------------------------- contrôles
def peau(P, an, clip, i, masque=None):
    """Sommets déformés à l'image i d'un clip."""
    d, poses, ech = an.clips[clip]; W, p = mondes(P, poses[i]); V = P.V if masque is None else P.V[masque]; w = P.W if masque is None else P.W[masque]; R = np.zeros_like(V); t = d * i / (len(poses) - 1); e = getattr(an, "echelles", {}).get(clip, {})
    for j, o in enumerate(P.os):
        k = w[:, j] > 0
        if k.any(): s_ = float(np.atleast_1d(e[o](t))[0]) if o in e else 1.0; R[k] += w[k, j:j + 1] * ((V[k] - P.os[o][0]) * s_ @ W[o].T + p[o])
    z = ech[i]; r = p["racine"]; Rr = W["racine"]; q = (R - r) @ Rr; q = q * A(z ** -.5, z ** -.5, z); return q @ Rr.T + r
def controle(P, an, traverse=()):
    """Sol percé, glisse des appuis en course, pièces dans le corps. traverse : (nom, pièces, forme, os de la forme, tolérance)."""
    noms = [q["nom"] for q in P.pieces]; bornes = np.cumsum([0] + [len(q["m"][0]) for q in P.pieces]); l = []
    for c, (d, poses, _) in an.clips.items():
        m = [(X[:, 2].min(), d * i / (len(poses) - 1), int(X[:, 2].argmin())) for i in range(0, len(poses), 2) for X in (peau(P, an, c, i),)]; z, t, k = min(m)
        if z < -.03: l.append(f"{c} {z:.3f}@{t:.2f} {noms[np.searchsorted(bornes, k, side='right') - 1]}")
    print(P.nom, "sous le sol :", l or "rien")
    d, poses, _ = an.clips["course"]; v = an.vitesse; g = []; T, ap = an.phase; tt = np.arange(len(poses) - 1) / (len(poses) - 1)
    for c, dec in (("g", 0), ("d", getattr(an, "decalage", .5))):
        q = np.array([(lambda W, p: p["pied_" + c] + W["pied_" + c] @ (P.os["pied_" + c][1] - P.os["pied_" + c][0]))(*mondes(P, po)) for po in poses]); dt = d / (len(poses) - 1); dy = np.diff(q[:, 1]) / dt; u = (tt + dec) % 1; b = (u > .2 * ap) & (u < .85 * ap); g.append(np.abs(dy[b] - v).max() if b.any() else 9)
    print(P.nom, "glisse max des appuis en course (m/s) :", np.round(g, 2), "vitesse", round(v, 2))
    for nom, pi, f, os_, tol in traverse:
        m = np.zeros(len(P.V), bool)
        for i, n in enumerate(noms):
            if any(n.startswith(x) for x in pi): m[bornes[i]:bornes[i + 1]] = True
        r = []
        for c, (d, poses, _) in an.clips.items():
            pire = (0, 0)
            for i in range(0, len(poses), 2):
                W, p = mondes(P, poses[i]); X = (peau(P, an, c, i, m) - p[os_]) @ W[os_] + P.os[os_][0]; e = f(X).min(); pire = min(pire, (e, d * i / (len(poses) - 1)))
            if pire[0] < -tol: r.append(f"{c} {pire[0]:.3f}@{pire[1]:.2f}")
        print(P.nom, nom, "dans", os_, ":", r or "rien", flush=True)

# ---------------------------------------------------------------- yeux
def oeil1(P, c, r, m, iris="iris", ouvert=48, penche=6, regard=(-.10, .02), gros=.68, pup=.36, blanc="blanc", paup="poil", sx=.92, ep=1.085, tris=150, fente=1.0, teinte=None):
    """Œil d'un seul côté (m = 1 gauche, -1 droite), pour des yeux dépareillés. teinte : couleur d'un verre posé devant."""
    c = A(*c); R3 = A(r * sx, r, r); os_ = "paupiere_g" if m > 0 else "paupiere_d"
    def peint(p, n, L):
        d = (p - c) / R3; x = (d[:, 0]) * m - regard[0]; z = d[:, 2] - regard[1]; dev = d[:, 1] < 0; q = np.hypot(x, z * .94); e = .035
        C = mel(L[blanc], L[blanc] * A(.72, .78, .92), ss(.1, .95, d[:, 2])); C = mel(C, L[blanc] * A(.7, .74, .86), ss(.75, 1.0, np.hypot(d[:, 0], d[:, 2])))
        if teinte: C = mel(C, L[teinte] * (.75 + .35 * ss(.8, -.6, d[:, 2]))[:, None], .72)
        I_ = L[iris]; ci = mel(np.clip(I_ * 1.35 + .12, 0, 1), I_ * .55, ss(-.45, .4, z)); ci = mel(ci, I_ * .3, ss(gros - .16, gros - .03, q)); th = np.arctan2(z, x); ci = mel(ci, np.clip(I_ * 1.6 + .1, 0, 1), ss(.3, 1, np.sin(th * 17 + 3 * np.sin(th * 5))) * ss(pup, pup + .12, q) * ss(gros - .05, gros - .2, q) * .3)
        C = mel(C, ci, (1 - ss(gros - e, gros + e, q)) * dev); C = mel(C, A(.05, .03, .06), (1 - ss(pup - e, pup + e, np.hypot(x / fente, z * .94))) * dev)
        C = mel(C, A(1, 1, 1), (1 - ss(.15, .21, np.hypot(x * m + .22, z - .30))) * dev); return mel(C, A(1, 1, 1) * .92, (1 - ss(.06, .11, np.hypot(x * m - .24, z + .24))) * dev * .85)
    P.piece("oeil", bille(c, R3, 16, 12, front=((.12 * m, -1, .12), -.42)), "tete", peint, mat=.9, dens=2.0, occ=.5, lum=.06)
    d = rot(0, penche * m, 0) @ A(0, -np.cos(np.radians(90 + ouvert)), np.sin(np.radians(90 + ouvert))); f = I(.006, S(.004, ell(c, R3 * ep), ell(c, R3 * .985)), plan(c, -d)); b = r * 1.25
    P.piece("paupiere", mailler(f, c - b, c + b, tris * 1.7), os_, lambda p, n, L: mel(L["cil"], L[paup] if isinstance(paup, str) else paup(p, n, L), ss(1.0, 1.045, np.linalg.norm((p - c) / R3, axis=1))), mat=.15, occ=.5)

def yeux(P, c, r, **k):
    for m in (1, -1): oeil1(P, (c[0] * m, c[1], c[2]), r, m, **k)

def main_c(P, r=.1, doigts=3, tris=600, poids="main_{c}", peint=None, gros=1.0, long=1.0, mat=0.0, coul="fonce", clair="poil2", pouce=True):
    """Grosse main refermée aux doigts bien détachés ; les plis entre les doigts et les phalanges sont peints."""
    M = A(*P.J["poignet"]); u = P.J["u"]; a = A(0, -1, 0); a = norm(a - u * (a @ u)); l = np.cross(u, a); c = M + u * r * .75; f = [ell(c, (r * .92, r * .80, r * .92), np.stack([l, a, u], 1))]; pas = r * 1.86 / doigts; R = r * .335 * gros * 3 / doigts * (1 if doigts == 3 else 1.12)
    for i in range(doigts):
        x = (i - (doigts - 1) / 2) * pas; e_ = 1 - .10 * abs(i - (doigts - 1) / 2); k = c + l * x * .96 + u * r * (.74 * long) + a * r * .08; b = c + l * x * 1.03 + u * r * (1.0 * long) * e_ + a * r * .70; e = c + l * x * .95 + u * r * .36 + a * r * 1.13 * e_; f.append(U(.010, cone(k, b, R, R * 1.05), cone(b, e, R * 1.05, R * .90)))
    if pouce: f.append(U(.010, cone(c - l * r * .72 + u * r * .02 + a * r * .25, c - l * r * .80 + u * r * .34 + a * r * .92, r * .34 * gros, r * .34 * gros), cone(c - l * r * .80 + u * r * .34 + a * r * .92, c - l * r * .30 + u * r * .50 + a * r * 1.30, r * .34 * gros, r * .29 * gros)))
    def pl(p):
        q = cote(p, c) / r; x, y, z = q @ l, q @ a, q @ u; s = np.zeros(len(p))
        for i in range(doigts - 1): s = np.maximum(s, trait(x - (i - (doigts - 2) / 2) * pas / r, .055) * ss(.05, .35, np.maximum(y, z - .35)))
        return s
    base_ = peint or (lambda p, n, L: mel(L[coul], L[clair], ss(-.1, 1, n[:, 2]) * .55))
    P.piece2("main", mailler(U(.006, *f), M - .24, M + .26, tris), poids, lambda p, n, L: mel(base_(p, n, L), base_(p, n, L) * .45, pl(p) * .85), mat=mat)

# ---------------------------------------------------------------- matières
def trait(x, l, e=.35): return 1 - ss(l * (1 - e), l * (1 + e), np.abs(x))
def tirets(s, pas, plein=.6): return ss(-.12, .12, plein - np.abs(((s / pas) % 1) * 2 - 1))
def fil_bois(p, axe=(0, 0, 1), f=70., graine=0):
    """Veines du bois couchées le long de axe : 0..1 (sombre), avec quelques nœuds."""
    m = flot(p, axe, f, .07, graine); g = flot(p, axe, f * 2.3, .05, graine + 1); return np.clip(.5 + .42 * np.sin(m * 6 + bruit(p, 9, graine + 2) * 3) + .25 * g, 0, 1)
def tartan(a, b, pas=.085):
    """Deux nappes de bandes croisées : (large, fil) entre 0 et 1."""
    A_, B_ = (a / pas) % 1, (b / pas) % 1; l = .5 * (ss(.10, .14, A_) * ss(.52, .48, A_)) + .5 * (ss(.10, .14, B_) * ss(.52, .48, B_)); f = np.maximum(trait(A_ - .76, .035), trait(B_ - .76, .035)); return l, f
def paille(u, v, k=1.0):
    """Tresse de paille : bandes (v) et brins obliques (u). Renvoie clair 0..1 et creux 0..1."""
    r = v * k; i = np.floor(r); w = r - i; s = np.where(i % 2 > 0, 1, -1); b = np.abs((((u * k * 1.1 + s * w * .7) % 1) * 2 - 1)); return .5 + .5 * np.cos((w - .5) * PI2) * .5 + .3 * (b - .5), np.maximum(ss(.12, .02, np.minimum(w, 1 - w)), ss(.82, .98, b) * .7)
def cote(p, c): return p * np.where(p[:, :1] < 0, A(-1, 1, 1), 1) - A(*c)
def ang(p, c=(0, 0, 0)): return np.arctan2(p[..., 0] - c[0], -(p[..., 1] - c[1]))
def usure(p, K=26, g=7): return ss(.35, .9, bruit(p, K, g) * .6 + bruit(p, K * 2.7, g + 1) * .5)
def disque(c, R, r, ep, arr, dents=0, creux=.0, biais=.35):
    """Disque (axes R : x, y dans le plan, z normal), denté comme une lame."""
    c = A(*c)
    def f(p):
        q = (p - c) @ R; d = np.hypot(q[..., 0], q[..., 1]); rr = r
        if dents: t = (np.arctan2(q[..., 1], q[..., 0]) / PI2 * dents) % 1; rr = r - creux * np.where(t < 1 - biais, t / (1 - biais), (1 - t) / biais)
        x, y = d - rr + arr, np.abs(q[..., 2]) - ep + arr; return (np.minimum(np.maximum(x, y), 0) + np.hypot(np.maximum(x, 0), np.maximum(y, 0)) - arr) * .8
    return f
def pan(place, contour, ep, attr=False, **k): return voile(contour_lisse(contour, 6), place, ep=ep, **k)
def boulon(P, o, n, r, os_, coul, h=.012):
    P.piece("boulon", tour([(0, h), (r * .7, h), (r, h * .3), (r, -h), (0, -h)], 8, o, base(A(*n), A(.1, .2, 1))[:, [1, 2, 0]]), os_, coul, mat=.95, dens=.8)
