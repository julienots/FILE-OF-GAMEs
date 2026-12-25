"""Ajouts de la 2.0 : boucles périodiques, objets lancés ou jonglés, os escamotés, livraison avec échelles."""
from commun import *

def cycle(T, *k):
    """Comme cles, mais périodique : la première clé revient à T sans à-coup de vitesse."""
    f = cles(*[(t + d * T, v) for d in (-1, 0, 1) for t, v in k]); return lambda t: f(t % T)
def mondes(P, pose):
    """Pose (os -> rotation, déplacement) -> rotation et position de chaque os dans le monde."""
    W, p = {}, {}
    def va(o):
        if o in W: return
        par = P.parents[o]; D, l = pose[o]
        if par is None: W[o], p[o] = D, P.os[o][0] + l
        else: va(par); W[o] = W[par] @ D; p[o] = p[par] + W[par] @ (P.os[o][0] - P.os[par][0] + l)
    for o in P.os: va(o)
    return W, p
def deplace(an, clip, os_, f):
    """Ajoute un déplacement f(t) (repère de l'os parent) à un os déjà posé."""
    d, poses, _ = an.clips[clip]
    for i, po in enumerate(poses): D, l = po[os_]; po[os_] = (D, l + A(*f(d * i / (len(poses) - 1))))
def lache(an, clip, os_, f, suivi=lambda t: 1.0):
    """f(t, W, p) -> (position monde, rotation monde) : l'os quitte la main et suit une trajectoire ; suivi(t) dose (0 : main, 1 : trajectoire)."""
    d, poses, _ = an.clips[clip]; P = an.P
    for i, po in enumerate(poses):
        t = d * i / (len(poses) - 1); k = float(np.atleast_1d(suivi(t))[0])
        if k <= 0: continue
        W, p = mondes(P, po); par = P.parents[os_]; q, R = f(t, W, p); q = p[os_] + (q - p[os_]) * k
        po[os_] = (W[par].T @ R if k > .5 else po[os_][0], W[par].T @ (q - p[par]) - (P.os[os_][0] - P.os[par][0]))
def escamote(an, clip, os_, f):
    """Échelle f(t) d'un os (objet lancé, sorti du sac)."""
    if not hasattr(an, "echelles"): an.echelles = {}
    an.echelles.setdefault(clip, {})[os_] = f
def _pose_echelles(P, an):
    import bpy
    for clip, d in getattr(an, "echelles", {}).items():
        duree = an.clips[clip][0]; n = max(2, int(round(duree * 60)) + 1); ac = bpy.data.actions[clip]; cb = ac.layers[0].strips[0].channelbag(ac.slots[0]); fr = np.arange(n) * duree * 30 / (n - 1)
        for o, f in d.items():
            v = np.array([float(np.atleast_1d(f(duree * i / (n - 1)))[0]) for i in range(n)])
            for i in range(3):
                fc = cb.fcurves.new(f'pose.bones["{o}"].scale', index=i); fc.keyframe_points.add(n); fc.keyframe_points.foreach_set("co", np.stack([fr, v], 1).ravel()); fc.keyframe_points.foreach_set("interpolation", np.ones(n, np.int32)); fc.update()
def livrer_plus(P, an, **fiche):
    """livrer, avec les échelles d'os en plus."""
    P.construire(); P.peindre(); P.armature(); P.clips(an.clips); _pose_echelles(P, an)
    P.exporter(dict(vitesse_course=round(an.vitesse, 2), durees={n: round(c[0], 3) for n, c in an.clips.items()}, **fiche))

# --- peinture
def poils(p, n, e=34, graine=5):
    """Mèches peintes : bruit étiré vers le bas, entre -1 et 1."""
    return bruit(p * A(1, 1, .28), e, graine) * .6 + bruit(p * A(1, 1, .35), e * 2.1, graine + 1) * .4
def etoiles(u, v, n=5, r=.5):
    """Masque d'étoiles à n branches, une par case unité de (u, v)."""
    iu, iv = np.floor(u), np.floor(v); h = np.sin(iu * 127.1 + iv * 311.7) * 43758.5; h = h - np.floor(h); x, y = u - iu - .5 - (h - .5) * .3, v - iv - .5 - (h * 7 % 1 - .5) * .3
    a = np.arctan2(y, x) + h * 6.28; d = np.hypot(x, y); return ss(.03, -.03, d - r * (.28 + .14 * np.cos(a * n)) * (.7 + .6 * h)) * (h > .25)

# --- modelé
def mailler(f, bas, haut, cible, pas=None, doux=6e-3):
    """Comme formes.mailler, mais l'allègement atteint vraiment la cible demandée."""
    import formes as fo
    class Vif:
        simplify = staticmethod(lambda p, t, target_count, agg: fo_simplify(p, t, target_count=target_count, agg=5))
    garde, fo.fs = fo.fs, Vif
    try: return fo.mailler(f, bas, haut, cible, pas, doux)
    finally: fo.fs = garde
import fast_simplification as _fs
fo_simplify = _fs.simplify
def rentre(f, region, e=.022, k=.04):
    """Peau amincie sous un vêtement (region négative dedans), pour qu'elle ne perce pas quand on plie."""
    return lambda p: f(p) + e * ss(-.004, -k, region(p))
def flocons(c, R, r, n, axe=(0, 0, 1), a0=0.0, a1=360.0, k=.018, irr=.12, dec=0.0):
    """Collier de boules (laine, fourrure, écume) sur un cercle."""
    B = base(A(*axe), A(0, -1, 0)); s = []
    for i in range(n):
        a = np.radians(a0 + (a1 - a0) * (i + dec) / n); s.append(ell(A(*c) + (B[:, 1] * np.cos(a) + B[:, 2] * np.sin(a)) * R, r * (1 + irr * np.sin(i * 2.4 + 1))))
    return U(k, *s)
def nappe(f, nu, nv, ep=.012, ferme=False):
    """Étoffe : f(u, v) -> point, u et v dans [0, 1] ; deux faces écartées de ep, bords cousus. Renvoie (V, F, N)."""
    u = np.linspace(0, 1, nu, endpoint=not ferme); v = np.linspace(0, 1, nv); P = np.array([[f(a, b) for b in v] for a in u], float)
    du = np.gradient(P, axis=0) if not ferme else np.roll(P, -1, 0) - np.roll(P, 1, 0); dv = np.gradient(P, axis=1); n = np.cross(du, dv); n /= np.maximum(np.linalg.norm(n, axis=-1, keepdims=True), 1e-9)
    k = nu * nv; V = np.vstack([(P + n * ep / 2).reshape(-1, 3), (P - n * ep / 2).reshape(-1, 3)]); N = np.vstack([n.reshape(-1, 3), -n.reshape(-1, 3)]); F = []; m = nu if ferme else nu - 1
    for i in range(m):
        j = (i + 1) % nu
        for q in range(nv - 1): a, b, c, d = i * nv + q, j * nv + q, j * nv + q + 1, i * nv + q + 1; F += [(a, b, c), (a, c, d), (k + a, k + c, k + b), (k + a, k + d, k + c)]
        for q, s in ((0, 1), (nv - 1, -1)): a, b = i * nv + q, j * nv + q; F += [(a, k + b, b), (a, k + a, k + b)] if s > 0 else [(a, b, k + b), (a, k + b, k + a)]
    if not ferme:
        for i, s in ((0, -1), (nu - 1, 1)):
            for q in range(nv - 1): a, b = i * nv + q, i * nv + q + 1; F += [(a, k + b, b), (a, k + a, k + b)] if s < 0 else [(a, b, k + b), (a, k + b, k + a)]
    return V, np.array(F), N
def dent(x): return 2 * abs(x - np.floor(x + .5))   # scie triangulaire entre 0 et 1

class AnimPlus(Anim):
    def resoudre(s, v):
        """Comme Anim.resoudre, mais l'orientation des membres suit la normale du pli : jamais de vrille quand le bras pointe vers le coude visé. v : pistes -> valeurs. Renvoie os -> (rotation 3x3 relative au parent, déplacement, échelle)."""
        o = {}; W, p = {}, {}; os = s.os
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
            if "oreille_" + c in os: q = v["oreille"] + (v["oreille_d"] if i else 0); pose("oreille_" + c, rot(q[0], q[1] * m, q[2] * m))
            # jambe : contact par la pointe, IK deux os
            q = v["pied_" + c]; h = "cuisse_" + c; pose(h, np.eye(3)); H, G, C = (s.t(x + "_" + c) for x in ("cuisse", "jambe", "pied")); bout = os["pied_" + c][1] * A(1, 1, 0); par = W["racine"]
            Rf = rot(0, 0, q[4] * m) @ rot(q[3]); piv = bout if q[3] > 0 else A(C[0], C[1] + .06, 0)
            Ry = rot(0, 0, q[4] * m); tal = A(C[0], C[1] + .06, 0); cib = par @ (tal + q[:3] + Ry @ (piv - tal) + Rf @ (C - piv)) + p["racine"]   # lacet autour du talon, tangage autour de la pointe
            hmin = .50 * (np.linalg.norm(G - H) + np.linalg.norm(C - G)); e_ = p[h][2] - hmin - cib[2]; cib[2] += -.5 * (np.sqrt(e_ * e_ + .0004) - e_) if q[2] > 0 else 0   # une jambe courte ne remonte pas le pied jusque dans la hanche
            if q[2] > 0 and q[3] > 0:   # la pointe ne s'enfonce pas : le tangage se limite à la hauteur de la cheville
                lg = C[1] - bout[1]; Rp = np.hypot(C[2], lg); mx = np.degrees(np.arctan2(lg, C[2]) - np.arccos(np.clip((cib[2] - .012) / Rp, 0, 1))) if cib[2] - .012 < Rp else 90; Rf = Ry @ rot(min(q[3], max(mx, 0)))
            lat = W["bassin"] @ rot(0, 0, q[4] * m * .6) @ A(1, 0, 0); pol = np.cross(cib - p[h], lat); pol = norm(pol) + lat * m * .15
            k, e = ik(p[h], np.linalg.norm(G - H), np.linalg.norm(C - G), cib, pol); N = np.cross(e - p[h], pol); N0 = np.cross(C - H, norm(np.cross(C - H, A(1, 0, 0))) + A(m * .15, 0, 0))
            Wc = base(k - p[h], N) @ base(G - H, N0).T; o[h] = (W["bassin"].T @ Wc, A(0, 0, 0)); W[h] = Wc
            Wj = base(e - k, N) @ base(C - G, N0).T; o["jambe_" + c] = (Wc.T @ Wj, A(0, 0, 0)); W["jambe_" + c] = Wj; p["jambe_" + c] = k; p["pied_" + c] = e; Wp = par @ Rf; o["pied_" + c] = (Wj.T @ Wp, A(0, 0, 0)); W["pied_" + c] = Wp
        for n in ("queue_1", "queue_2", "queue_3"):
            if n in os: q = v["queue"] / 3 + (v["queue_bout"] if n != "queue_1" else 0); pose(n, rot(*q))
        mains = {}
        for c in "dg":
            m = 1 if c == "g" else -1; h = "bras_" + c; pose(h, np.eye(3)); E, K, M = (s.t(x + "_" + c) for x in ("bras", "avant_bras", "main")); To = W["torse"]; base_t = s.t("torse")
            cib = p["torse"] + To @ (v["main_" + c] * A(1, 1, 1) - base_t)
            if c == "g" and s.prise is not None and v["prise"][0] > 0:
                Wa = To @ rot(*v["arme"]); g = mains["d"] + Wa @ (s.prise - s.t("arme")); k_ = np.clip(v["prise"][0], 0, 1); cib = cib + (g - cib) * k_
            pol = To @ ((s.coude + v["coude"]) * A(m, 1, 1)); k, e = ik(p[h], np.linalg.norm(K - E), np.linalg.norm(M - K), cib, pol); N = np.cross(e - p[h], pol); N0 = np.cross(M - E, s.coude * A(m, 1, 1))
            Wb = base(k - p[h], N) @ base(K - E, N0).T; o[h] = (To.T @ Wb, A(0, 0, 0)); Wv = base(e - k, N) @ base(M - K, N0).T; o["avant_bras_" + c] = (Wb.T @ Wv, A(0, 0, 0))
            D = rot(*(v["poing_" + c] * A(1, m, m))); o["main_" + c] = (D, A(0, 0, 0)); W["main_" + c] = Wv @ D; p["main_" + c] = e; mains[c] = e
            if c == "d" and "arme" in os:
                a = s.P.parents["arme"]
                if a == "main_d":
                    Wa = To @ rot(*v["arme"]); o["arme"] = (W["main_d"].T @ Wa, A(0, 0, 0)); W["arme"] = Wa; p["arme"] = e + W["main_d"] @ (s.t("arme") - M)
        for n in ("extra_1", "extra_2"):
            if n in os: pose(n, rot(*v[n]))
        for n in s.noms:
            if n not in o: o[n] = (np.eye(3), A(0, 0, 0))
        return o

def emote(an, duree, pistes):
    """Ajoute le clip bouclé « emote » en orientant les membres comme AnimPlus, sans changer les autres clips."""
    cl = an.__class__; an.__class__ = AnimPlus
    try: an.clip("emote", duree, pistes, True)
    finally: an.__class__ = cl
