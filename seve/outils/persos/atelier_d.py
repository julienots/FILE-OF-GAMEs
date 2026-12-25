"""Outils de Vesper, Nuance, Rocaille, Argus et Kabuto : os libres (rotation, déplacement ou matrice), armes orientées par quaternions,
étoffes, livraison avec lumière et échelles, contrôle des pieds et des mains."""
from legende import *
from gestes_plus import cycle, mondes, deplace, lache, escamote, _pose_echelles, poils, etoiles, rentre, flocons, nappe, dent, AnimPlus
from scipy.spatial.transform import Rotation as _R, Slerp as _S

def Rm(v):
    """Rotation donnée en degrés (3 valeurs) ou déjà en matrice."""
    v = np.asarray(v, float); return v if v.ndim == 2 else rot(*v)
def vers(a, b, ha=(0, 0, 1), hb=(0, 0, 1)):
    """Matrice qui amène la direction a (et le côté ha) sur b (et hb)."""
    return base(A(*b), A(*hb)) @ base(A(*a), A(*ha)).T
def clesR(*k):
    """Clés (t, matrice ou degrés) reliées par quaternions, vitesse adoucie par une courbe de temps monotone."""
    T = [x[0] for x in k]; s = _S(T, _R.from_matrix(np.stack([Rm(x[1]) for x in k]))); return lambda t: s(float(np.clip(t, T[0], T[-1]))).as_matrix()
def tourne(f, g): return lambda t: Rm(f(t) if callable(f) else f) @ Rm(g(t) if callable(g) else g)

class AnimD(AnimPlus):
    """AnimPlus avec des os libres. Piste du nom de l'os : 3 degrés, 6 valeurs (déplacement puis degrés) ou matrice 3x3.
    Pour une paire x_g / x_d, la piste x vaut pour les deux (miroir) et s'ajoute aux pistes x_g et x_d."""
    FIXES = {"racine", "bassin", "torse", "tete", "machoire", "arme", "canon", "extra_1", "extra_2"} | {f"{a}_{c}" for a in ("paupiere", "sourcil", "oreille", "cuisse", "jambe", "pied", "bras", "avant_bras", "main") for c in "gd"} | {f"queue_{i}" for i in (1, 2, 3)}
    def __init__(s, P, garde, **k):
        s.libres = [n for n in P.os if n not in s.FIXES]; s.paires = sorted({n[:-2] for n in s.libres if n[-2:] in ("_g", "_d")})
        ex = {n: A(*np.atleast_1d(garde[n])) if np.ndim(garde[n]) < 2 else np.array(garde[n]) for n in list(garde) if n in s.libres or n in s.paires}
        super().__init__(P, {a: b for a, b in garde.items() if a not in ex and np.ndim(b) < 2}, **k)
        for n, v in garde.items():
            if np.ndim(v) == 2: s.g[n] = np.array(v, float)
        for n in s.libres + s.paires: s.g[n] = ex.get(n, A(0, 0, 0))
    def resoudre(s, v):
        o = {}; W, p = {}, {}; os = s.os; P = s.P
        def pose(n, D, loc=None):
            par = P.parents[n]; l = A(0, 0, 0) if loc is None else loc; o[n] = (D, l)
            if par is None: W[n] = D; p[n] = os[n][0] + l
            elif par in W: W[n] = W[par] @ D; p[n] = p[par] + W[par] @ (os[n][0] - os[par][0] + l)
        r = v["racine"]; pose("racine", rot(*r[3:]), r[:3]); b = v["bassin"]; pose("bassin", rot(*b[3:]), b[:3]); pose("torse", Rm(v["torse"])); pose("tete", Rm(v["tete"]))
        def libre(n, x):
            x = np.asarray(x, float); return (x, A(0, 0, 0)) if x.ndim == 2 else (rot(*x), A(0, 0, 0)) if len(x) == 3 else (rot(*x[3:]), x[:3])
        for n in s.libres:
            c = n[-2:]
            if n[:-2] in s.paires and c in ("_g", "_d"):
                D, l = libre(n, v[n[:-2]])
                if c == "_d": M = np.diag([-1., 1, 1]); D = M @ D @ M; l = l * A(-1, 1, 1)
                D2, l2 = libre(n, v[n]); pose(n, D @ D2, l + l2)
            else: pose(n, *libre(n, v[n]))
        if "machoire" in os: pose("machoire", rot(v["machoire"][0]))
        for i, c in enumerate("gd"):
            m = 1 - 2 * i
            if "paupiere_" + c in os: pose("paupiere_" + c, rot(v["paupiere"][i] * s.ferme))
            if "sourcil_" + c in os: q = v["sourcil"]; pose("sourcil_" + c, rot(0, -m * (q[1] + m * q[2]), 0), A(0, 0, q[0]))
            if "oreille_" + c in os: q = v["oreille"] + (v["oreille_d"] if i else 0); pose("oreille_" + c, rot(q[0], q[1] * m, q[2] * m))
            q = v["pied_" + c]; h = "cuisse_" + c; pose(h, np.eye(3)); H, G, C = (s.t(x + "_" + c) for x in ("cuisse", "jambe", "pied")); bout = os["pied_" + c][1] * A(1, 1, 0); par = W["racine"]
            Rf = rot(0, 0, q[4] * m) @ rot(q[3]); piv = bout if q[3] > 0 else A(C[0], C[1] + .06, 0)
            Ry = rot(0, 0, q[4] * m); tal = A(C[0], C[1] + .06, 0); cib = par @ (tal + q[:3] + Ry @ (piv - tal) + Rf @ (C - piv)) + p["racine"]
            if abs(r[3]) + abs(r[4]) < 1:   # debout : jambe courte ou pointe au sol (sans objet quand tout le corps est couché)
                hmin = .50 * (np.linalg.norm(G - H) + np.linalg.norm(C - G)); e_ = p[h][2] - hmin - cib[2]; cib[2] += -.5 * (np.sqrt(e_ * e_ + .0004) - e_) if q[2] > 0 else 0
                if q[2] > 0 and q[3] > 0:
                    lg = C[1] - bout[1]; Rp = np.hypot(C[2], lg); hz = cib[2] - p["racine"][2] - .012; mx = np.degrees(np.arctan2(lg, C[2]) - np.arccos(np.clip(hz / Rp, 0, 1))) if hz < Rp else 90; Rf = Ry @ rot(min(q[3], max(mx, 0)))
            lat = W["bassin"] @ rot(0, 0, q[4] * m * .6) @ A(1, 0, 0); pol = np.cross(cib - p[h], lat); pol = norm(pol) + lat * m * .15
            k, e = ik(p[h], np.linalg.norm(G - H), np.linalg.norm(C - G), cib, pol); N = np.cross(e - p[h], pol); N0 = np.cross(C - H, norm(np.cross(C - H, A(1, 0, 0))) + A(m * .15, 0, 0))
            Wc = base(k - p[h], N) @ base(G - H, N0).T; o[h] = (W["bassin"].T @ Wc, A(0, 0, 0)); W[h] = Wc
            Wj = base(e - k, N) @ base(C - G, N0).T; o["jambe_" + c] = (Wc.T @ Wj, A(0, 0, 0)); W["jambe_" + c] = Wj; p["jambe_" + c] = k; p["pied_" + c] = e; Wp = par @ Rf; o["pied_" + c] = (Wj.T @ Wp, A(0, 0, 0)); W["pied_" + c] = Wp
        for n in ("queue_1", "queue_2", "queue_3"):
            if n in os: q = v["queue"] / 3 + (v["queue_bout"] if n != "queue_1" else 0); pose(n, rot(*q))
        mains = {}; corde = getattr(s, "corde", None); sab = getattr(s, "sabre", None)   # sabre : dict(pouce, saya=(point, direction du pouce), bas) ; main_d désigne alors le centre de la poignée
        for c in "dg":
            m = 1 if c == "g" else -1; h = "bras_" + c; pose(h, np.eye(3)); E, K, M = (s.t(x + "_" + c) for x in ("bras", "avant_bras", "main")); To = W["torse"]; base_t = s.t("torse")
            cib = p["torse"] + To @ (v["main_" + c] - base_t)
            if c == "g" and s.prise is not None and v["prise"][0] > 0 and "arme" in os:
                Wa = To @ Rm(v["arme"]); g = mains["d"] + Wa @ (s.prise - s.t("arme")); k_ = np.clip(v["prise"][0], 0, 1); cib = cib + (g - cib) * k_
            if c == "g" and corde is not None and v["prise"][0] > 0:   # la main gauche tient la corde de l'arc (extra_1), où qu'elle soit tirée
                lo = libre("extra_1", v["extra_1"])[1]; g = p["arme"] + W["arme"] @ (s.t("extra_1") - s.t("arme") + lo + corde); cib = cib + (g - cib) * np.clip(v["prise"][0], 0, 1)
            pol = To @ ((s.coude + v["coude"]) * A(m, 1, 1)); k, e = ik(p[h], np.linalg.norm(K - E), np.linalg.norm(M - K), cib, pol); N = np.cross(e - p[h], pol); N0 = np.cross(M - E, s.coude * A(m, 1, 1))
            Wb = base(k - p[h], N) @ base(K - E, N0).T; o[h] = (To.T @ Wb, A(0, 0, 0)); Wv = base(e - k, N) @ base(M - K, N0).T; o["avant_bras_" + c] = (Wb.T @ Wv, A(0, 0, 0))
            D = rot(*(v["poing_" + c] * A(1, m, m)))
            if sab is not None:   # la main se referme vraiment autour de la poignée ou du fourreau, et le bras suit
                pou = sab["pouce"] * A(m, 1, 1); L1, L2 = np.linalg.norm(K - E), np.linalg.norm(M - K)
                if c == "d": but, axe, k_, off = cib, To @ Rm(v["arme"]) @ A(0, -1, 0), 1.0, s.t("arme") - M
                else:
                    ks, kp = np.clip(np.broadcast_to(v["prise"], 2), 0, 1); x1 = libre("extra_1", v["extra_1"]); ps, as_ = sab["saya"]; Ws = To @ x1[0]; ps = p["torse"] + To @ (s.t("extra_1") - base_t + x1[1]) + Ws @ (ps - s.t("extra_1")); pp = p["arme"] + W["arme"] @ A(0, sab["bas"], 0)
                    k_ = max(ks, kp); off = (s.t("arme") - s.t("main_d")) * A(-1, 1, 1); q_ = kp / max(ks + kp, 1e-6); but = ps + (pp - ps) * q_; axe = norm(Ws @ as_ * (1 - q_) + W["arme"] @ A(0, -1, 0) * q_ + 1e-6)
                if k_ > 0:
                    e0, D0 = cib, D; e = cib
                    for _ in range(7):
                        x = norm(Wv.T @ axe); w_ = np.cross(pou, x); an_ = np.arctan2(np.linalg.norm(w_), pou @ x) * k_; D = _R.from_rotvec(norm(w_) * an_).as_matrix() @ D0
                        if c == "d":   # bras tendu : la main tourne autour de la poignée pour se placer du côté de l'épaule
                            of = Wv @ D @ off; of = of - axe * (of @ axe); di = but - p[h]; lo_ = np.linalg.norm(di); di = di - axe * (di @ axe); ro = np.arctan2(np.cross(of, di) @ axe, of @ di) * ss(.40, .53, lo_) * ss(.03, .12, np.linalg.norm(di)); D = Wv.T @ _R.from_rotvec(axe * ro).as_matrix() @ Wv @ D
                        g = but - Wv @ D @ off; cib = e0 + (g - e0) * k_; k, e = ik(p[h], L1, L2, cib, pol); N = np.cross(e - p[h], pol); Wb = base(k - p[h], N) @ base(K - E, N0).T; Wv = base(e - k, N) @ base(M - K, N0).T
                    o[h] = (To.T @ Wb, A(0, 0, 0)); o["avant_bras_" + c] = (Wb.T @ Wv, A(0, 0, 0)); s.ecart = max(getattr(s, "ecart", 0), np.linalg.norm(cib - e)) if c == "d" else getattr(s, "ecart", 0)
            o["main_" + c] = (D, A(0, 0, 0)); W["main_" + c] = Wv @ D; p["main_" + c] = e; mains[c] = e
            if c == "d" and "arme" in os and P.parents["arme"] == "main_d":
                Wa = To @ Rm(v["arme"]); o["arme"] = (W["main_d"].T @ Wa, A(0, 0, 0)); W["arme"] = Wa; p["arme"] = e + W["main_d"] @ (s.t("arme") - M)
        for n in ("extra_1", "extra_2"):
            if n in os: pose(n, *libre(n, v[n]))
        for n in s.noms:
            if n not in o: o[n] = (np.eye(3), A(0, 0, 0))
        return o

def glisse(an):
    """Écart le plus grand (mm par image) entre la semelle posée et un sol qui défile à la vitesse annoncée."""
    d, poses, _ = an.clips["course"]; n = len(poses) - 1; dt = d / n; pire = 0
    for c in "gd":
        q = [mondes(an.P, po) for po in poses]; b = [p["pied_" + c] + W["pied_" + c] @ (an.P.os["pied_" + c][1] * A(1, 1, 0) - an.P.os["pied_" + c][0]) for W, p in q]
        for i in range(n):
            if b[i][2] < .008 and b[i + 1][2] < .008: pire = max(pire, abs(b[i + 1][1] - b[i][1] - an.vitesse * dt))
    return round(pire * 1000, 1)
def profondeur(an, f, os_="torse", bouts=("main_g", "main_d"), r=.09):
    """Pour chaque clip, la pire entrée (cm) d'une main dans la forme f portée par os_. Rien si tout reste dehors."""
    P = an.P; res = {}
    for nom, (d, poses, _) in an.clips.items():
        for i, po in enumerate(poses):
            W, p = mondes(P, po)
            for b in bouts:
                x = p[b] + W[b] @ (P.os[b][1] - P.os[b][0]) * .55; q = W[os_].T @ (x - p[os_]) + P.os[os_][0]; e = float(f(q[None])[0]) - r
                if e < -.02 and e * 100 < res.get(nom, (0,))[0]: res[nom] = (round(e * 100, 1), b, round(d * i / (len(poses) - 1), 2))
    return res

def livrer_d(P, an, halos=(), force=1.2, rythme=2.0, couleurs=None, sonde=None, **fiche):
    """Livraison : peinture (ANIM=1 pour s'en passer), os, gestes, échelles ; lumière seulement si couleurs est donné."""
    print(P.nom, "glisse", glisse(an), "mm par image à", round(an.vitesse, 2), "m/s ;", "mains dans le corps", profondeur(an, sonde) if sonde else "-")
    if couleurs: fiche["lumiere"] = dict(force=force, rythme=rythme, halos=[[o, round(float(p[0]), 3), round(float(p[2]), 3), round(-float(p[1]), 3), r, i] for o, p, r, i in halos], couleurs=couleurs)
    P.construire()
    if not os.environ.get("ANIM"): P.peindre(int(os.environ.get("AO", 48)))
    P.armature(); P.clips(an.clips); _pose_echelles(P, an)
    P.exporter(dict(vitesse_course=round(an.vitesse, 2), durees={n: round(c[0], 3) for n, c in an.clips.items()}, **fiche))

# ---------------------------------------------------------------- étoffes et matières
def damas(u, v):
    """Brocart : palmettes en quinconce, 1 sur le motif."""
    iv = np.floor(v); u = u + .5 * (iv % 2); x = np.abs((u % 1) - .5) * 2; y = (v % 1) * 2 - 1
    r = np.hypot(x * 1.25, y * .9 + .25); a = np.arctan2(y + .25, x + 1e-6); pal = ss(.05, -.02, r - .50 - .16 * np.cos(a * 6)); coeur = ss(.03, -.02, r - .20); tige = ss(.05, .02, np.abs(x - .10 * np.sin(y * 5))) * (y > .3); return np.clip(pal - coeur * .8 + tige, 0, 1)
def anneaux(p, c, r, l=.004):
    d = np.linalg.norm(p - A(*c), axis=1); return ss(l * 1.5, l * .6, np.abs(d - r))
def ligne(d, l): return ss(l * 1.35, l * .65, np.abs(d))
def semis_plan(q, pas, graine=0, bouge=.38):
    """Cases d'une grille bousculée : renvoie (décalage u, décalage v, hasard 0..1) au centre le plus proche."""
    r = np.random.default_rng(graine); lo = q.min(0) - 2 * pas; n = np.ceil((q.max(0) - lo) / pas).astype(int) + 2; G = np.stack(np.meshgrid(*[np.arange(k) for k in n], indexing="ij"), -1).reshape(-1, 2) * pas + lo; G = G + r.uniform(-bouge, bouge, G.shape) * pas
    _, i = cKDTree(G).query(q); d = q - G[i]; return d[:, 0], d[:, 1], r.random(len(G))[i]
def eclabousses(q, pas, graine=0, part=.6, g=.34):
    """Taches de peinture à lobes. Renvoie (masque, numéro 0..1 de la tache)."""
    x, y, h = semis_plan(q, pas, graine); a = np.arctan2(y, x) + h * 6.28; r = np.hypot(x, y) / pas; R = g * (.55 + .75 * ((h * 7.3) % 1)) * (1 + .22 * np.sin(a * 5 + h * 9) + .14 * np.sin(a * 9 + h * 31)); return ss(.02, -.02, r - R) * (h < part), (h * 13.7) % 1

def _vol(p, t): a = p[t]; return abs((a[:, 0] * np.cross(a[:, 1], a[:, 2])).sum() / 6)
def mailler(f, bas, haut, cible, pas=None, doux=6e-3):
    """Contrat de formes.mailler, mais on essaie plusieurs vigueurs d'allègement et on garde celle qui respecte le mieux le volume."""
    bas, haut = A(*bas), A(*haut); cible = max(48, int(cible * FIN[0]))
    if pas is None: pas = max((np.prod(haut - bas) / 420000) ** (1 / 3), .005)
    ax = [np.arange(bas[i], haut[i] + pas, pas) for i in range(3)]; g = np.stack(np.meshgrid(*ax, indexing="ij"), -1).astype(np.float32); v = np.concatenate([f(t) for t in np.array_split(g, max(1, len(g) // 16))])
    p, t, _, _ = marching_cubes(v, 0.0, spacing=(pas,) * 3, gradient_direction="ascent"); p = p + bas; p, t = garde_gros(p, t)
    def recolle(p, n=1):
        for _ in range(n): p = p - np.clip(f(p), -.01, .01)[:, None] * grad(f, p) * .9
        return p
    if len(t) > cible * 1.05:
        p0, t0, v0, ess = p, t, _vol(recolle(p), t), []
        for ag in (2, 3, 4, 5, 6, 7, 8, 9):
            p2, t2 = fs.simplify(p0.astype(np.float32), t0.astype(np.int32), target_count=cible, agg=ag); p2, t2 = garde_gros(p2.astype(float), t2)
            if len(t2) >= 12: q = recolle(p2); ess.append((abs(_vol(q, t2) / v0 - 1), len(t2), q, t2))
        bons = [e for e in ess if e[1] <= cible * 1.35 + 20] or [min(ess, key=lambda e: e[1])]; _, _, p, t = min(bons, key=lambda e: e[0] + .1 * e[1] / cible)
    p, t = garde_gros(p, t); p = recolle(p, 3); n = grad(f, p, doux); a = p[t]; fn = np.cross(a[:, 1] - a[:, 0], a[:, 2] - a[:, 0])
    if (fn * n[t].mean(1)).sum() < 0: t = t[:, ::-1]
    nv = normales(p, t); k = ss(.55, .1, (nv * n).sum(1)); n = n + (nv - n) * k[:, None]; n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)   # arêtes vives : la normale suit le maillage plutôt que le creux voisin
    return p, t.astype(int), n

def grossit(P, c, k, os_, aussi=()):
    """Agrandit d'un facteur k autour de c tout ce que portent les os cités (pièces rigides, os, canon), et les pièces nommées dans aussi ; la peinture garde ses repères."""
    c = A(*c); g = lambda p: c + (p - c) * k; r = lambda p: c + (p - c) / k
    for q in P.pieces:
        if (isinstance(q["poids"], str) and q["poids"] in os_) or q["nom"] in aussi:
            V, F, N = q["m"]; q["m"] = (g(V), F, N)
            for x in ("peint", "lumi", "poids"):
                if callable(q.get(x)): q[x] = (lambda f: lambda p, *a: f(r(p), *a))(q[x])
    for n in os_:
        if n in P.os: a, b = P.os[n]; P.os[n] = (a if n == "tete" else g(a), g(b))
def pont(t0, v0, m0, t1, v1, m1):
    """Raccord de t0 à t1 avec vitesses imposées aux deux bouts (tourbillons qui s'enchaînent sans à-coup)."""
    def f(t):
        h = t1 - t0; u = np.clip((t - t0) / h, 0, 1); return (2 * u**3 - 3 * u**2 + 1) * v0 + (u**3 - 2 * u**2 + u) * h * m0 + (-2 * u**3 + 3 * u**2) * v1 + (u**3 - u**2) * h * m1
    return f

def dessus(f, x, y, e=0.0, haut=2.4):
    """Point du dessus de f à la verticale de (x, y), enfoncé de e s'il est négatif."""
    z = haut
    for _ in range(140):
        d = float(f(A([x, y, z]))[0])
        if d < 1e-3 or z < 0: break
        z -= max(d * .7, 1e-3)
    return A(x, y, z + e)
def rayon(f, c, D, loin=1.2, n=26):
    """Distance de c à la surface de f dans chaque direction D (c est dedans)."""
    a, b = np.zeros(len(D)), np.full(len(D), loin)
    for _ in range(n): m = (a + b) / 2; d = f(c + D * m[:, None]) < 0; a = np.where(d, m, a); b = np.where(d, b, m)
    return a
def trait(u, v, *segs):
    """Distance à un dessin fait de segments (x0, y0, x1, y1)."""
    q = np.stack([u, v], 1); d = np.full(len(u), 9.0)
    for a, b, c, e in segs: p, w = A(a, b), A(c - a, e - b); t = np.clip((q - p) @ w / max(w @ w, 1e-9), 0, 1); d = np.minimum(d, np.linalg.norm(q - p - t[:, None] * w, axis=1))
    return d
RUNES = [[(0, -.8, 0, .8), (0, .8, .45, .35), (0, .25, .45, -.2)], [(-.35, -.7, -.35, .7), (.35, -.7, .35, .7), (-.35, .3, .35, -.3)], [(0, -.8, 0, .7), (0, .7, -.42, .25), (0, .7, .42, .25)], [(-.3, -.7, .3, 0), (.3, 0, -.3, .7)], [(0, -.75, 0, .75), (-.4, .4, .4, -.1)]]
def plumage(u, v, l=.62):
    """Petites plumes en tuiles, pointe vers le bas : renvoie (distance au coeur 0..1, hasard par plume, écart à l'axe)."""
    R, H, X = np.ones(len(u)), np.zeros(len(u)), np.zeros(len(u)); vu = np.zeros(len(u), bool)
    for k in (2, 1, 0, -1):
        iv = np.floor(v) + k; du = u + .5 * (iv % 2); iu = np.floor(du); x = du - iu - .5; y = v - iv; r = np.hypot(x, np.minimum(y, 0) * .72) / l; m = (r < 1) & (y < .4) & ~vu; R = np.where(m, r, R); h = np.sin(iu * 12.99 + iv * 78.23) * 43758.5; H = np.where(m, h - np.floor(h), H); X = np.where(m, x, X); vu |= m
    return R, H, X
