"""Animation : pistes de poses (additives à une garde), IK des jambes et des bras, cycles de course par allure.
Repère : personnage vers -Y. Rotations en degrés autour des axes du monde au repos : rx>0 = pencher vers l'avant,
ry>0 = pencher vers sa gauche... rz>0 = tourner vers sa gauche."""
import numpy as np
from formes import A, rot, ss
PI2 = 2 * np.pi

def cles(*k):
    """Courbe passant par (t, valeur...) à tangentes automatiques bridées : pas de dépassement non voulu."""
    T = np.array([x[0] for x in k], float); V = np.array([np.atleast_1d(np.array(x[1], float)) for x in k]); m = np.zeros_like(V)
    for i in range(1, len(T) - 1):
        a = (V[i] - V[i - 1]) / (T[i] - T[i - 1]); b = (V[i + 1] - V[i]) / (T[i + 1] - T[i]); s = np.where(a * b > 0, 2 * a * b / np.where(np.abs(a + b) < 1e-9, 1, a + b), 0); m[i] = s
    def f(t):
        if t <= T[0]: return V[0].copy()
        if t >= T[-1]: return V[-1].copy()
        i = np.searchsorted(T, t, side="right") - 1; h = T[i + 1] - T[i]; u = (t - T[i]) / h; u2, u3 = u * u, u * u * u
        return (2 * u3 - 3 * u2 + 1) * V[i] + (u3 - 2 * u2 + u) * h * m[i] + (-2 * u3 + 3 * u2) * V[i + 1] + (u3 - u2) * h * m[i + 1]
    return f
def ressort(t0, amp, freq=4.5, amorti=7.0, montee=.05):
    """Coup à t0 puis oscillation amortie (recul, inertie)."""
    amp = np.atleast_1d(np.array(amp, float))
    def f(t):
        if t <= t0: return amp * 0
        u = t - t0; return amp * min(1, u / montee) * np.exp(-amorti * max(0, u - montee)) * np.cos(PI2 * freq * max(0, u - montee) * .5)
    return f
def onde(amp, periode, dec=0.0, harm=0.0):
    amp = np.atleast_1d(np.array(amp, float)); return lambda t: amp * (np.sin(PI2 * (t / periode - dec)) + harm * np.sin(2 * PI2 * (t / periode - dec)))
def som(*f): return lambda t: sum((g(t) if callable(g) else A(*np.atleast_1d(g))) for g in f)
def cligne(*ts, d=.16): return lambda t: np.array([max([0] + [1 - abs((t - x) / (d / 2)) ** 2 for x in ts if abs(t - x) < d / 2])])

def norm(v): return v / max(np.linalg.norm(v), 1e-9)
def base(d, n):
    d = norm(d); n = norm(n - d * (n @ d)); return np.stack([d, n, np.cross(d, n)], 1)
def ik(h, l1, l2, but, pole):
    d = but - h; L = np.linalg.norm(d); L2 = np.clip(L, abs(l1 - l2) + .01, (l1 + l2) * .9985); u = d / max(L, 1e-9)
    a = (l1 * l1 - l2 * l2 + L2 * L2) / (2 * L2); r = np.sqrt(max(l1 * l1 - a * a, 1e-8)); p = norm(pole - u * (pole @ u)); return h + u * a + p * r, h + u * L2

VIDE = dict(bassin=A(0, 0, 0, 0, 0, 0), torse=A(0, 0, 0), tete=A(0, 0, 0), machoire=A(0), paupiere=A(0, 0), sourcil=A(0, 0, 0), oreille=A(0, 0, 0), oreille_d=A(0, 0, 0), queue=A(0, 0, 0), queue_bout=A(0, 0, 0),
    pied_g=A(0, 0, 0, 0, 0), pied_d=A(0, 0, 0, 0, 0), main_g=A(0, 0, 0), main_d=A(0, 0, 0), poing_g=A(0, 0, 0), poing_d=A(0, 0, 0), arme=A(0, 0, 0), prise=A(0), etire=A(1), extra_1=A(0, 0, 0), extra_2=A(0, 0, 0), coude=A(0, 0, 0), racine=A(0, 0, 0, 0, 0, 0))

class Anim:
    def __init__(s, P, garde, fermeture=78, prise_g=None, coude=(.55, .55, -.75), genou=(.12, -1, 0), appui="arme"):
        """garde : valeurs de repos des pistes (absolues pour main_*, en coordonnées de repos). prise_g : point de l'arme (repos) tenu par la main gauche."""
        s.P, s.os = P, P.os; s.g = {k: v.copy() for k, v in VIDE.items()}
        for k, v in garde.items(): s.g[k] = A(*np.atleast_1d(v))
        s.ferme, s.prise, s.coude, s.genou = fermeture, None if prise_g is None else A(*prise_g), A(*coude), A(*genou); s.clips = {}
        s.noms = list(s.os)
    def t(s, n): return s.os[n][0]

    def resoudre(s, v):
        """v : pistes -> valeurs. Renvoie os -> (rotation 3x3 relative au parent, déplacement, échelle)."""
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
            cib = par @ (piv + q[:3] + Rf @ (C - piv)) + p["racine"]; pol = W["bassin"] @ rot(0, 0, q[4] * m * .6) @ (s.genou * A(m, 1, 1))
            k, e = ik(p[h], np.linalg.norm(G - H), np.linalg.norm(C - G), cib, pol); n0 = s.genou * A(m, 1, 1)
            Wc = base(k - p[h], pol) @ base(G - H, n0).T; o[h] = (W["bassin"].T @ Wc, A(0, 0, 0)); W[h] = Wc
            Wj = base(e - k, pol) @ base(C - G, n0).T; o["jambe_" + c] = (Wc.T @ Wj, A(0, 0, 0)); W["jambe_" + c] = Wj; p["jambe_" + c] = k; p["pied_" + c] = e; Wp = par @ Rf; o["pied_" + c] = (Wj.T @ Wp, A(0, 0, 0)); W["pied_" + c] = Wp
        for n in ("queue_1", "queue_2", "queue_3"):
            if n in os: q = v["queue"] / 3 + (v["queue_bout"] if n != "queue_1" else 0); pose(n, rot(*q))
        mains = {}
        for c in "dg":
            m = 1 if c == "g" else -1; h = "bras_" + c; pose(h, np.eye(3)); E, K, M = (s.t(x + "_" + c) for x in ("bras", "avant_bras", "main")); To = W["torse"]; base_t = s.t("torse")
            cib = p["torse"] + To @ (v["main_" + c] * A(1, 1, 1) - base_t)
            if c == "g" and s.prise is not None and v["prise"][0] > 0:
                Wa = To @ rot(*v["arme"]); g = mains["d"] + Wa @ (s.prise - s.t("arme")); k_ = np.clip(v["prise"][0], 0, 1); cib = cib + (g - cib) * k_
            pol = To @ ((s.coude + v["coude"]) * A(m, 1, 1)); k, e = ik(p[h], np.linalg.norm(K - E), np.linalg.norm(M - K), cib, pol); n0 = s.coude * A(m, 1, 1)
            Wb = base(k - p[h], pol) @ base(K - E, n0).T; o[h] = (To.T @ Wb, A(0, 0, 0)); Wv = base(e - k, pol) @ base(M - K, n0).T; o["avant_bras_" + c] = (Wb.T @ Wv, A(0, 0, 0))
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

    def droit(s, o):
        """Oriente cuisse, jambe, bras et avant-bras par l'axe du genou ou du coude. Viser le pôle, comme le fait resoudre, vrille l'os d'un demi-tour quand il passe par cette direction."""
        W = {}; t = lambda n: s.os[n][0]
        def monde(n):
            if n not in W: par = s.P.parents[n]; W[n] = o[n][0] if par is None else monde(par) @ o[n][0]
            return W[n]
        for a, b, c, pole in (("cuisse", "jambe", "pied", s.genou), ("bras", "avant_bras", "main", s.coude)):
            for x, m in (("g", 1), ("d", -1)):
                X, Y, Z = (n + "_" + x for n in (a, b, c)); par = monde(s.P.parents[X]); Wa, Wb, Wc = monde(X), monde(Y), monde(Z); bout = {n: (monde(n), o[n][1]) for n in s.P.parents if s.P.parents[n] == Z}
                d1, d2 = t(Y) - t(X), t(Z) - t(Y); e1, e2 = Wa @ d1, Wb @ d2; h0 = np.cross(d1 + d2, pole * A(m, 1, 1)); h = np.cross(e1 + e2, e1)
                Na = base(e1, h) @ base(d1, h0).T; Nb = base(e2, h) @ base(d2, h0).T; o[X] = (par.T @ Na, o[X][1]); o[Y] = (Na.T @ Nb, o[Y][1])
                if c == "pied": o[Z] = (Nb.T @ Wc, o[Z][1])
                else:
                    Nc = Nb @ o[Z][0]
                    for n, (w, l) in bout.items(): o[n] = (Nc.T @ w, l) if n == "arme" else o[n]
        return o

    def clip(s, nom, duree, pistes, boucle=False, ips=30):
        """pistes : nom -> f(t), ajoutée à la garde ; '=nom' remplace la garde ; '*etire' multiplie."""
        n = max(2, int(round(duree * ips)) + 1); poses, ech = [], []
        for i in range(n):
            t = duree * i / (n - 1); v = {k: x.copy() for k, x in s.g.items()}
            for k, f in pistes.items():
                x = np.atleast_1d(f(t) if callable(f) else A(*np.atleast_1d(f)))
                if k[0] == "=": v[k[1:]] = x
                elif k[0] == "*": v[k[1:]] = v[k[1:]] * x
                else: v[k] = v[k] + x
            o = s.resoudre(v); poses.append(s.droit(o) if type(s) is Anim else o); ech.append(v["etire"][0])
        s.clips[nom] = (duree, poses, ech)

    def course(s, T=.44, foulee=.55, appui=.36, haut=.16, rebond=.05, penche=14, roulis=5, lacet=12, bras=0.0, bassin=-.05, buste=10, tangue=0, plus=None, bond=False, ecart=0.0):
        """Cycle de course. bond=True : les deux jambes ensemble (grenouille)."""
        S = foulee; s.vitesse = S / (appui * T)
        def pied(dec):
            def f(t):
                u = (t / T + dec) % 1.0
                if u < appui: a = u / appui; pit = 48 * max(0, (a - .55) / .45) ** 1.6; return A(0, -S / 2 + S * a, 0, pit, 0)
                a = (u - appui) / (1 - appui); e = a * a * (3 - 2 * a) * .6 + a * .4; pit = 48 + (22 - 0) * np.sin(np.pi * min(1, a * 1.6)) * .8 if a < .62 else 0
                pit = np.interp(a, [0, .25, .6, .85, 1], [48, 64, 20, -12, 0]); return A(0, S / 2 - S * e, haut * np.sin(np.pi * a) ** .8 * (1 + .35 * np.sin(np.pi * a * 2)), pit, 0)
            return f
        ph = PI2 / T; ap = appui / 2
        d2 = 0 if bond else .5; fr = 1 if bond else 2
        def bas(t): u = t / T; c = np.cos(PI2 * fr * (u - ap)); return A((0 if bond else roulis / 180) * np.cos(PI2 * (u - ap)), 0, bassin - rebond * c, penche * .35 + tangue * np.sin(PI2 * fr * (u - ap)), (0 if bond else roulis * .6) * np.cos(PI2 * (u - ap)), (0 if bond else lacet) * np.sin(PI2 * (u - ap) + np.pi / 2))
        p = {"pied_g": som(pied(0), lambda t: A(ecart, 0, 0, 0, 0)), "pied_d": som(pied(d2), lambda t: A(-ecart, 0, 0, 0, 0)), "bassin": bas,
             "torse": lambda t: A(penche * .65 + buste * .3 * np.sin(PI2 * fr * (t / T - ap) + .6), (0 if bond else -roulis * .9) * np.cos(PI2 * (t / T - ap)), (0 if bond else -lacet * 1.7) * np.sin(PI2 * (t / T - ap) + np.pi / 2)),
             "tete": lambda t: A(-penche * 1.15 - buste * .35 * np.sin(PI2 * fr * (t / T - ap) + .2), (0 if bond else roulis * .5) * np.cos(PI2 * (t / T - ap)), (0 if bond else lacet * .75) * np.sin(PI2 * (t / T - ap) + np.pi / 2)),
             "oreille": lambda t: A(-10 + 9 * np.sin(PI2 * fr * (t / T - ap) + 2.2), 0, 0), "queue": lambda t: A(-12 + 14 * np.sin(PI2 * fr * (t / T - ap) + 2.4), 0, (0 if bond else 22) * np.sin(PI2 * (t / T - ap) + .8)), "queue_bout": lambda t: A(8 * np.sin(PI2 * fr * (t / T - ap) + 1.2), 0, (0 if bond else 12) * np.sin(PI2 * (t / T - ap) - .2))}
        if bras:
            for c, m in (("g", 1), ("d", -1)):
                p["main_" + c] = (lambda m: lambda t: A(-.03 * m * abs(np.sin(PI2 * (t / T - ap) + np.pi / 2)), m * bras * np.sin(PI2 * (t / T - ap) + np.pi / 2), abs(bras) * .35 * (1 - m * np.sin(PI2 * (t / T - ap) + np.pi / 2)) - .02))(m)
        else: p["main_d"] = lambda t: A(0, .012 * np.sin(PI2 * (t / T - ap)), .022 * np.sin(PI2 * fr * (t / T - ap) + 1.6)); p["main_g"] = p["main_d"]
        for k, f in (plus or {}).items(): p[k] = som(p[k], f) if k in p else f
        s.clip("course", T, p, True, ips=60)

