"""Cosses surprises : des valves qui s'ouvrent comme une fleur.  python coffres.py [0 1 2]"""
import sys
from base import *
az = lambda a: A(np.cos(a), np.sin(a), 0)
def profil(pts, n=80): P_, _ = lisse_courbe([(r, 0, z) for r, z in pts], [1] * len(pts), max(3, n // (len(pts) - 1))); P_[:, 0] = np.maximum(P_[:, 0], .004); return P_[:, 0], P_[:, 2]

class Fleur:
    """Couronne de n valves : chaque valve est une coque épaisse portée par trois os."""
    def __init__(s, C, nom, pts, n, dec=0.0, parent="corps", c=(0, 0, 0), ep=.035, bombe=.07, arete=.03, plein=.985, larg=1.0, coupe=(.36, .70), ourlet=.018):
        s.C, s.nom, s.n, s.dec, s.c, s.ep, s.bombe, s.arete, s.plein, s.larg, s.ourlet = C, nom, n, dec, A(*c), ep, bombe, arete, plein, larg, ourlet; s.R, s.Z = profil(pts); s.T = np.linspace(0, 1, len(s.R)); s.coupe = coupe; s.demi = np.pi / n
        for i in range(n):
            a = s.az(i); q = [s.pt(a, t) for t in (.03, coupe[0], coupe[1], .99)]
            for k in range(3): C.ose(f"{nom}{i}_{k}", tuple(q[k]), tuple(q[k + 1]), f"{nom}{i}_{k - 1}" if k else parent)
    def az(s, i): return PI2 * i / s.n + s.dec
    def pt(s, a, t): return s.c + az(a) * np.interp(t, s.T, s.R) + A(0, 0, np.interp(t, s.T, s.Z))
    def coord(s, p):
        """(t le long, u en travers -1..1, numéro) d'un point de la fleur fermée."""
        q = p - s.c; a = np.arctan2(q[:, 1], q[:, 0]) - s.dec; i = np.round(a / PI2 * s.n); u = (a - i * PI2 / s.n) / s.demi; return np.interp(q[:, 2], s.Z, s.T) if (np.diff(s.Z) > 0).all() else s.T[np.abs(q[:, 2:3] - s.Z[None]).argmin(1)], u, i.astype(int) % s.n
    def poids(s, i):
        def f(V):
            t = s.coord(V)[0]; a, b = s.coupe; w1 = ss(a - .16, a + .16, t); w2 = ss(b - .15, b + .15, t); return {f"{s.nom}{i}_0": 1 - w1, f"{s.nom}{i}_1": w1 * (1 - w2), f"{s.nom}{i}_2": w1 * w2}
        return f
    def valve(s, i, nt=20, nu=9, ni=7, forme=None):
        """forme(t) : largeur relative (pétales plus étroits)."""
        a0 = s.az(i); S = []; ts = 1 - (1 - np.linspace(0, 1, nt)) ** 1.30
        for t in ts:
            r_, z = np.interp(t, s.T, s.R), np.interp(t, s.T, s.Z); l = s.demi * s.plein * s.larg * (1 if forme is None else forme(t)); e = s.ep * (1 - .45 * t); m = min(1, r_ / .12)
            dt = 1e-2; tr, tz = np.interp(min(t + dt, 1), s.T, s.R) - np.interp(max(t - dt, 0), s.T, s.R), np.interp(min(t + dt, 1), s.T, s.Z) - np.interp(max(t - dt, 0), s.T, s.Z); L = np.hypot(tr, tz) + 1e-9; nr, nz = tz / L, -tr / L
            u = np.sin(np.linspace(-1, 1, nu) * np.pi / 2 * .93) / np.sin(np.pi / 2 * .93); h = s.bombe * (1 - np.abs(u) ** 2.4) * m + s.arete * np.exp(-(u / .16) ** 2) * m * np.sin(np.pi * min(1, t * 1.05)) ** .5 + s.ourlet * ss(.72, .95, np.abs(u)) * m
            ui = np.linspace(.94, -.94, ni); hi = s.bombe * .8 * (1 - np.abs(ui) ** 2.4) * m - e
            f = lambda u, h: s.c + np.stack([(r_ + h * nr) * np.cos(a0 + u * l), (r_ + h * nr) * np.sin(a0 + u * l), z + h * nz], 1)
            S.append(np.vstack([f(u, h), f(ui, hi)]))
        S = np.array(S); V, F, N = anneau_sections(S); k, n = S.shape[0], S.shape[1]; col = np.arange(len(V)) % n; inn = (col >= nu) & (np.arange(len(V)) < k * n); fi = inn[F].all(1)
        def garde(m): g = F[m]; ids = np.unique(g); r = -np.ones(len(V), int); r[ids] = np.arange(len(ids)); return V[ids], r[g], N[ids]
        return garde(~fi), garde(fi)
    def poser(s, dehors, dedans, forme=None, mat=.7, emi=0.0, mat_in=.5, emi_in=.03, lum_in=.85, dens=1.0, **k):
        for i in range(s.n):
            o, d = s.valve(i, forme=forme, **k); w = s.poids(i)
            vg = lambda p: (s.coord(p)[0] * PI2, 0 * p[:, 0])
            s.C.piece(f"{s.nom}{i}", o, w, lambda p, n, pl: dehors(*s.coord(p), p, n, pl), vague=vg, masque=lambda p: (mat, emi, ss(.80, 1.0, np.abs(s.coord(p)[1])) * .9), dens=dens)
            s.C.piece(f"{s.nom}{i}_in", d, w, lambda p, n, pl: dedans(*s.coord(p), p, n, pl), vague=vg, dedans=True, masque=lambda p: (mat_in, emi_in, lum_in * (1 - .75 * ss(.1, .95, s.coord(p)[0]))), dens=dens * .85, occ=.75)
    def ouvre(s, d, k, angles, retard=None, tor=0.0):
        """k(i) -> degré d'ouverture 0..1 (dépasse au rebond) ; angles : flexion des trois os en degrés."""
        for i in range(s.n):
            a = s.az(i); ax = az(a + np.pi / 2); x = np.atleast_1d(k(i)); x = np.broadcast_to(x, 3) if len(x) == 1 else x
            for j in range(3): d[f"{s.nom}{i}_{j}"] = (O3, axe_angle(ax, angles[j] * x[j]) @ (axe_angle(az(a), tor * x[j]) if tor else np.eye(3)), 1.0)
        return d

def nid(C, z, R, graines, peint_p, peint_g, fibre, nf=12, lf=.30, tris=500):
    """Cœur moelleux : coussin de pulpe, graines lumineuses, collerette de fibres."""
    f = U(.03, ell((0, 0, z), (R, R, R * .42)), *[ell(az(i * PI2 / 7 + .2) * R * .72 + A(0, 0, z + R * .16), R * .30) for i in range(7)])
    C.piece("pulpe", mailler(f, (-R * 1.3, -R * 1.3, z - R * .6), (R * 1.3, R * 1.3, z + R * .75), tris), "nid", peint_p, dedans=True, mat=.5, emi=.05, fente=.45, occ=.8)
    for i in range(graines): a = PI2 * i / graines; C.piece("graine", bille(az(a) * R * .52 + A(0, 0, z + R * .42), R * (.17 if i % 2 else .21), 9, 6), "nid", peint_g, dedans=True, mat=1.0, emi=.42, fente=.25, occ=.3)
    for i in range(nf): a = PI2 * (i + .5) / nf; C.piece("fibre", feuille(az(a) * R * .85 + A(0, 0, z), az(a) * .45 + A(0, 0, 1), az(a) * -1, lf * (1 + .15 * (-1) ** i), .058, creux=.4, courbe=.42, ep=.008, nl=5, nw=1), "nid", fibre, dedans=True, mat=.5, emi=.08, fente=.45, occ=.6)

def base_commune(C, H):
    C.ose("racine", (0, 0, 0), (0, 0, .10), None); C.ose("corps", (0, 0, .06), (0, 0, H * .45), "racine"); C.ose("coeur", (0, 0, H * .36), (0, 0, H * .36 + .15), "corps"); C.ose("nid", (0, 0, .14), (0, 0, .34), "corps"); C.dist_ao = .5
def sepales(C, n, z, r_, l, w, peint, dec=.0, inc=.25, os="corps", **k):
    for i in range(n): a = PI2 * i / n + dec; C.piece("sepale", feuille(az(a) * r_ * .5 + A(0, 0, z), az(a) + A(0, 0, inc), (0, 0, 1), l * (1 + .12 * (-1) ** i), w, creux=.22, courbe=.38, ep=.02, nl=7, nw=2, ondul=.10), os, peint, **k)
def racines(C, n, r_, l, peint, dec=0.3, gros=.06):
    for i in range(n):
        a = PI2 * i / n + dec; d, t = az(a), az(a + np.pi / 2) * (-1) ** i; C.piece("racine", tube([d * r_ * .3 + A(0, 0, .15), d * r_ + A(0, 0, .13), d * (r_ + l * .5) + t * .06 + A(0, 0, .05), d * (r_ + l) + t * .20 + A(0, 0, .015)], [gros * 1.3, gros, gros * .7, gros * .25], 6, 2), "racine", peint, mat=.25)
def vrille(C, base_, dir_, h, gros, peint, os="corps", tours=1.6):
    d = A(*dir_); u = np.cross(d, A(0, 0, 1)); u = u / np.linalg.norm(u) if np.linalg.norm(u) > .1 else A(1, 0, 0); P_ = [A(*base_)]; R = h * .34; c = A(*base_) + d * h * .75
    for i in range(1, 11): t = i / 10; a = t * tours * PI2; r_ = R * (1 - .72 * t); P_.append(A(*base_) * (1 - ss(0, .3, t)) + ss(0, .3, t) * (c + d * r_ * -np.cos(a) + u * r_ * np.sin(a)) + d * 0)
    C.piece("vrille", tube([tuple(x) for x in P_], np.linspace(gros, gros * .4, 11), 7, 2), os, peint, mat=.5)

# --- mouvements communs
def respire(C, fl, T, n_bat=2, amp=.022, entre=1.2):
    """Souffle calme, une petite secousse curieuse, valves qui frémissent."""
    def f(t):
        b = np.sin(PI2 * n_bat * t / T); e = 1 + amp * b; c = np.exp(-((t - T * .7) / .09) ** 2) * np.sin((t - T * .7) * 42)
        d = {"corps": (O3, A(1.2 * np.sin(PI2 * t / T) + 2.6 * c, 1.0 * np.cos(PI2 * t / T), 1.5 * c), (e ** 1.0, 1 / e ** .6)), "nid": (O3, O3, .80)}
        for F_, ang in fl: F_.ouvre(d, lambda i: .5 + .5 * np.sin(PI2 * (n_bat * t / T - i * .13)), [entre * x for x in (1, .5, .5)])
        return d
    C.clip("attente", T, f)
def secoue(C, fl, plus=None):
    D = .8
    def f(t):
        z = cles((0, 1), (.07, .84), (.17, 1.10), (.28, .95), (.40, 1.03), (.55, .99), (D, 1))(t)[0]; w = np.exp(-4.2 * t) * np.sin(PI2 * 4.2 * t); p = cles((0, 0), (.07, 0), (.17, 1), (.32, .25), (.44, .5), (D, 0))(t)[0]
        d = {"corps": (A(0, 0, max(0, z - 1) * .25), A(4 * w, 11 * w, 5 * w), (z ** -.55, z)), "nid": (O3, O3, .80)}
        for F_, ang in fl: F_.ouvre(d, lambda i: p * (1 + .4 * np.sin(i * 2.1)), [7, 3, 4])
        if plus: plus(d, t, w)
        return d
    C.clip("secoue", D, f)
def eclosion(ti, i, retard=.018):
    """Ouverture d'une valve à l'instant ti : claque, dépasse, revient, se pose. Le bout traîne."""
    def g(t, l):
        u = t - ti - i * retard - l * .035
        if u <= 0: return 0.0
        return 1 - np.exp(-6.2 * u) * np.cos(PI2 * 1.75 * u) if u < 3 else 1.0
    return lambda t: A(g(t, 0), g(t, 1), g(t, 2))
def gonfle_avant(t, ti, t0=0.0):
    """Montée : enfle, tremble de plus en plus vite, se ramasse, bondit. Renvoie (largeur, hauteur, tremblement, fente, bond)."""
    x = np.clip((t - t0) / (ti - .12 - t0), 0, 1); mont = x * x * (3 - 2 * x)
    tr = mont ** 1.5 * np.sin(PI2 * (7 * (t - t0) + 5.5 * (t - t0) ** 2 / max(ti - t0, .3))) * (t < ti); l = 1 + .115 * mont + .03 * mont * np.sin(PI2 * 2.6 * t); h = 1 + .05 * mont
    k = cles((ti - .12, 0), (ti - .01, 1), (ti + .07, -1.35), (ti + .22, .42), (ti + .38, -.18), (ti + .56, .06), (ti + .8, 0))(t)[0] if t > ti - .12 else 0.0
    if t >= ti: q = np.exp(-(t - ti) * 9); l = 1 + (l - 1) * q; h = 1 + (h - 1) * q
    return l * (1 + .10 * k), h * (1 - .17 * k), tr, mont * (t < ti), max(0, -k) * .10

BO = [hexa("9a6236"), hexa("5e3722")]
bois = lambda p, n, pl: mel(BO[1], BO[0], ss(-.2, .7, n[:, 2]) * (.75 + .3 * bruit(p, 20, 7)))

def coffre_0():
    C = Chose("coffre_0", 1.55, 1024); base_commune(C, 1.5)
    C.palettes = [dict(v1=hexa("2f8f3f"), v2=hexa("7fd038"), v3=hexa("d9f46a"), rouge=hexa("ff8f5a"), i1=hexa("ffb765"), i2=hexa("f0607e"), i3=hexa("ffe3a0"), sep=hexa("3f9f4a"), sep2=hexa("a9e04e"), gr=hexa("ffc63a"))]
    fl = Fleur(C, "v", [(.10, .10), (.40, .19), (.535, .44), (.52, .74), (.375, 1.05), (.19, 1.29), (.085, 1.45), (.030, 1.60), (.008, 1.68)], 4, dec=np.pi / 4 + .35, bombe=.075, arete=.030, ep=.040, ourlet=.024)
    def dehors(t, u, i, p, n, pl):
        w = np.abs(u); k = mel(pl["v1"], pl["v2"], ss(.05, .75, t + .16 * bruit(p, 5, 2))); k = mel(k, pl["v3"], ss(.62, 1.0, t) * .8); k = mel(k, k * A(.62, .78, .7), ss(.35, .05, t) * .6)
        ne = np.abs(np.mod(t * 9 - w * 1.5, 1) - .5) * 2; k = mel(k, pl["v3"], ss(.86, .97, ne) * (1 - ss(.70, .85, w)) * ss(.02, .15, w) * .65); k = mel(k, k * A(.66, .84, .62), ss(.60, .80, ne) * (1 - ss(.80, .90, ne)) * (1 - ss(.70, .85, w)) * .55)
        k = mel(k, pl["v3"], (1 - ss(.035, .075, w * (1.2 - t))) * .95); k = mel(k, pl["v3"], ss(.84, .92, w) * .85); k = mel(k, pl["rouge"], ss(.90, 1.02, t) * .8)
        r = np.random.default_rng(4)
        for _ in range(26): a, b, s = r.uniform(.12, .8), r.uniform(-.7, .7), r.uniform(.010, .022); k = mel(k, pl["rouge"], (1 - ss(s * .7, s, np.hypot(t - a, (u - b + .05 * i) * .30))) * .85)
        return k
    def dedans(t, u, i, p, n, pl):
        w = np.abs(u); k = mel(pl["i3"], pl["i1"], ss(.05, .4, t)); k = mel(k, pl["i2"], ss(.35, .95, t)); ne = np.abs(np.mod(u * 3.2 + .5, 1) - .5) * 2; k = mel(k, pl["i3"], (1 - ss(.0, .22, ne)) * .55 * (1 - ss(.85, 1, t))); return mel(k, pl["v2"], ss(.90, .99, w) * .6)
    fl.poser(dehors, dedans, mat=.72, dens=1.1)
    sp = lambda p, n, pl: mel(mel(pl["sep"], pl["sep2"], ss(-.1, .8, n[:, 2])), pl["sep2"], ss(.45, .75, np.hypot(p[:, 0], p[:, 1])) * .7)
    sepales(C, 5, .15, .30, .52, .165, sp, dec=.1, mat=.5); racines(C, 5, .22, .36, bois)
    nid(C, .26, .27, 5, lambda p, n, pl: mel(pl["i2"], pl["i3"], ss(-.1, .7, n[:, 2])), "gr", lambda p, n, pl: mel(pl["i1"], pl["i3"], ss(.35, .6, p[:, 2])), nf=10, lf=.34)
    vrille(C, tuple(az(2.2) * .16 + A(0, 0, .14)), (-.62, .62, .52), .46, .026, "sep2")
    ANG = (34, 30, 46); C.pose_ouverte = fl.ouvre({"nid": (O3, O3, 1.1)}, lambda i: 1.0, ANG); respire(C, [(fl, ANG)], 3.0); secoue(C, [(fl, ANG)])
    ti = 1.10
    def ouv(t):
        l, h, tr, fe, b = gonfle_avant(t, ti); d = {"corps": (A(.010 * tr, 0, b), A(1.6 * tr, 2.6 * tr, 3 * tr), (l, h)), "nid": (O3, O3, .80 + .32 * eclosion(ti, 2)(t)[0])}
        return fl.ouvre(d, lambda i: eclosion(ti, i)(t) + fe * (.085 + .035 * np.sin(t * 41 + i * 2)), ANG)
    C.clip("ouverture", 2.6, ouv); C.livrer(instant=ti, lumiere="ffd26a")

def coffre_1():
    C = Chose("coffre_1", 1.5, 1024); base_commune(C, 1.45)
    C.palettes = [dict(v1=hexa("2a2f8f"), v2=hexa("2f86d6"), v3=hexa("58e0d2"), or_=hexa("ffc84a"), i1=hexa("ffc070"), i2=hexa("f2557c"), i3=hexa("ffe6ae"), i4=hexa("a92a80"), sep=hexa("4a2f8f"), sep2=hexa("9a6bf0"), gr=hexa("6ff5e6"))]
    fl = Fleur(C, "v", [(.12, .12), (.47, .17), (.68, .40), (.665, .70), (.49, .98), (.25, 1.17), (.095, 1.31), (.035, 1.45), (.008, 1.54)], 6, dec=.3, bombe=.095, arete=.026, ep=.045, ourlet=.026)
    lo = [Fleur(C, f"l{j}_", [(.05, .0), (.17, .04), (.235, .17), (.20, .33), (.10, .46), (.03, .57), (.006, .63)], 3, dec=a + np.pi, c=tuple(az(a) * .86 + A(0, 0, .07)), parent=f"loge_{j}", bombe=.035, arete=.012, ep=.022, ourlet=.012) if C.ose(f"loge_{j}", tuple(az(a) * .62 + A(0, 0, .10)), tuple(az(a) * .86 + A(0, 0, .30)), "racine") is None else None for j, a in enumerate((-np.pi / 2 + .62, -np.pi / 2 - .75, np.pi / 2 + .1))]
    def dehors(t, u, i, p, n, pl, petit=False):
        w = np.abs(u); k = mel(pl["v1"], pl["v2"], ss(.05, .65, t + .15 * bruit(p, 5, 2))); k = mel(k, pl["v3"], ss(.50, .98, t) * .9); nr = 8 if petit else 13; m = 2 if petit else 3   # écailles en tuiles, plus claires au bord
        yy = t * nr; best = np.zeros(len(t)); ton = np.zeros(len(t))
        for o in (1, 0):
            l = np.floor(yy) + o; x = (np.mod(u * m / 2 + .5 * (l % 2) + .5, 1) - .5) * 2; y = yy - l; e = np.hypot(x * .98, y / 1.05 + .0); d_ = (y > -1.2) & (e < 1.0) if o == 0 else (e < 1.0) & (y < 0); best = np.where(d_, e, best); ton = np.where(d_, l % 2, ton)
        k = k * (.86 + .14 * ton)[:, None]; k = mel(k, np.clip(k * 1.45 + .07, 0, 1), ss(.35, .86, best) * .75 * (1 - ss(.92, .97, best))); k = mel(k, k * A(.42, .42, .62), ss(.90, .99, best) * .8)
        k = mel(k, pl["or_"], (1 - ss(.045, .07, w * (1.25 - t)))); k = mel(k, pl["or_"], ss(.87, .92, w)); k = mel(k, pl["or_"], ss(.90, .94, t)); return k
    def dedans(t, u, i, p, n, pl):
        w = np.abs(u); k = mel(pl["i3"], pl["i1"], ss(.05, .30, t)); k = mel(k, pl["i2"], ss(.25, .65, t)); k = mel(k, pl["i4"], ss(.60, 1.0, t)); ne = np.abs(np.mod(u * 2.6 + .5, 1) - .5) * 2; k = mel(k, pl["i3"], (1 - ss(.0, .2, ne)) * .5 * (1 - ss(.7, .95, t)))
        r = np.random.default_rng(9)
        for _ in range(12): a, b, s = r.uniform(.45, .92), r.uniform(-.65, .65), r.uniform(.012, .024); k = mel(k, pl["i1"], (1 - ss(s * .7, s, np.hypot(t - a, (u - b) * .34))) * .9)
        return mel(k, pl["or_"], ss(.88, .95, w))
    fl.poser(dehors, dedans, mat=.85, nt=15, ni=5, dens=1.1)
    for j, L in enumerate(lo):
        L.poser(lambda *a: dehors(*a, petit=True), dedans, mat=.85, nt=8, nu=7, ni=3, dens=1.15); c = L.c; C.piece("perle", bille(c + A(0, 0, .16), .10, 12, 8), f"loge_{j}", "gr", dedans=True, mat=1.0, emi=.8, occ=.3)
        C.piece("col", tube([tuple(c * A(.45, .45, 0) + A(0, 0, .14)), tuple(c * A(.8, .8, 0) + A(0, 0, .055)), tuple(c + A(0, 0, .08))], [.09, .085, .10], 9, 3), f"loge_{j}", bois, mat=.3)
        for q in range(3): b = PI2 * q / 3 + 1; C.piece("petit_sepale", feuille(c + A(0, 0, .02), az(b) + A(0, 0, .5), (0, 0, 1), .27, .09, courbe=.5, ep=.014, nl=5, nw=1), f"loge_{j}", lambda p, n, pl: mel(pl["sep"], pl["sep2"], ss(-.1, .8, n[:, 2])), mat=.6)
    sp = lambda p, n, pl: mel(mel(pl["sep"], pl["sep2"], ss(-.1, .85, n[:, 2])), pl["v3"], ss(.62, .95, np.hypot(p[:, 0], p[:, 1])) * .8)
    sepales(C, 6, .15, .42, .56, .19, sp, dec=.55, mat=.6); racines(C, 6, .30, .50, bois, dec=.1, gros=.07)
    nid(C, .28, .36, 7, lambda p, n, pl: mel(pl["i2"], pl["i3"], ss(-.1, .7, n[:, 2])), "gr", lambda p, n, pl: mel(pl["i1"], pl["i3"], ss(.35, .6, p[:, 2])), nf=12, lf=.36, tris=480)
    ANG = (38, 34, 48); AL = (40, 34, 42); C.pose_ouverte = fl.ouvre({"nid": (O3, O3, 1.1)}, lambda i: 1.0, ANG)
    for L in lo: L.ouvre(C.pose_ouverte, lambda i: 1.0, AL)
    respire(C, [(fl, ANG)] + [(L, AL) for L in lo], 3.4); secoue(C, [(fl, ANG)] + [(L, AL) for L in lo], lambda d, t, w: [d.__setitem__(f"loge_{j}", (O3, A(9 * w, 9 * np.exp(-4 * t) * np.sin(PI2 * 4.2 * t - 1 - j), 0), 1.0)) for j in range(3)])
    ti = 1.60; tl = (.45, .78, 1.08)
    def ouv(t):
        l, h, tr, fe, b = gonfle_avant(t, ti, .25); sec = sum(np.exp(-(t - x) * 9) * np.sin((t - x) * 34) * (t > x) for x in tl); d = {"corps": (A(.010 * tr, 0, b), A(1.6 * tr + 2 * sec, 2.4 * tr, 2.6 * tr), (l, h)), "nid": (O3, O3, .80 + .32 * eclosion(ti, 2)(t)[0])}
        fl.ouvre(d, lambda i: eclosion(ti, i, .014)(t) + fe * (.075 + .03 * np.sin(t * 41 + i * 2)), ANG)
        for j, (L, x) in enumerate(zip(lo, tl)):
            l_, h_, tr_, fe_, b_ = gonfle_avant(t, x, x - .42); d[f"loge_{j}"] = (A(0, 0, b_ * .6), A(5 * tr_, 5 * tr_, 0), (l_, h_)); L.ouvre(d, lambda i: eclosion(x, i, .02)(t) + fe_ * .08, AL)
        return d
    C.clip("ouverture", 3.1, ouv); C.livrer(instant=ti, instants_loges=list(tl), lumiere="ffb86a")

def coffre_2():
    C = Chose("coffre_2", 1.95, 1024); base_commune(C, 1.6)
    C.palettes = [dict(v1=hexa("3a0f4f"), v2=hexa("8a1f6e"), v3=hexa("d8397e"), or_=hexa("ffc93a"), or2=hexa("c4761a"), or3=hexa("fff0a0"), i1=hexa("ffe2a0"), i2=hexa("ffa94e"), i3=hexa("e8407c"), n1=hexa("ffeacb"), n2=hexa("ff9fc4"), n3=hexa("9a2f98"), gem=hexa("40f0d0"), gr=hexa("ffd23a"))]
    fl = Fleur(C, "v", [(.12, .13), (.44, .19), (.60, .45), (.585, .78), (.43, 1.10), (.245, 1.32), (.165, 1.46), (.150, 1.56)], 6, dec=.0, bombe=.080, arete=.030, ep=.042, ourlet=.026)
    pe = Fleur(C, "p", [(.10, .15), (.30, .20), (.42, .42), (.40, .72), (.27, 1.00), (.10, 1.18), (.02, 1.27)], 6, dec=np.pi / 6, bombe=.03, arete=.010, ep=.020, ourlet=.0, larg=1.0)
    def dehors(t, u, i, p, n, pl):
        w = np.abs(u); k = mel(pl["v1"], pl["v2"], ss(.05, .62, t + .12 * bruit(p, 5, 2))); k = mel(k, pl["v3"], ss(.50, .98, t) * .85); k = mel(k, np.clip(k * 1.35, 0, 1), (1 - ss(.1, .6, w)) * .4)
        # filigrane d'or : nervures en volutes symétriques
        # filigrane d'or : rinceau, deux feuilles par étage qui partent de la nervure
        f = np.mod(t * 6.2 + .1, 1); x, y = w - .40, (f - .52) * .86; ca, sa = np.cos(.95), np.sin(.95); q1, q2 = x * ca + y * sa, -x * sa + y * ca; lf = np.abs(q2) / (.150 * np.clip(1 - (q1 / .34) ** 2, 1e-3, 1) ** 1.2) + 9 * (np.abs(q1) > .335)
        g = (1 - ss(.80, 1.0, lf)) * ss(.42, .62, lf); g = np.maximum(g, (1 - ss(.018, .032, np.abs(q2))) * (np.abs(q1) < .24)); g = np.maximum(g, 1 - ss(.040, .058, np.hypot(w - .70, (np.mod(f + .5, 1) - .5) * .86 + .05))); g = np.maximum(g, 1 - ss(.026, .040, np.hypot(w - .30, (np.mod(f + .5, 1) - .5) * .86)))
        g = g * ss(.04, .08, t) * (1 - ss(.80, .86, t)) * (1 - ss(.76, .80, w)); k = mel(k, np.clip(k * 1.5 + .04, 0, 1), (1 - ss(.35, .6, lf)) * .5 * (t > .06) * (t < .84))
        k = mel(k, pl["or_"], g); k = mel(k, mel(pl["or_"], pl["or3"], ss(.3, .9, n[:, 2])), (1 - ss(.05, .075, w * (1.2 - .7 * t)))); k = mel(k, mel(pl["or2"], pl["or_"], ss(.86, .93, w)), ss(.83, .87, w)); return mel(k, pl["or_"], ss(.86, .90, t))
    def dedans(t, u, i, p, n, pl):
        w = np.abs(u); k = mel(pl["i1"], pl["i2"], ss(.05, .35, t)); k = mel(k, pl["i3"], ss(.30, .85, t)); ne = np.abs(np.mod(u * 3.1 + .5, 1) - .5) * 2; k = mel(k, pl["or_"], (1 - ss(.05, .20, ne)) * ss(.1, .3, t) * .8); return mel(k, pl["or_"], np.maximum(ss(.85, .92, w), ss(.86, .92, t)))
    fl.poser(dehors, dedans, mat=.92, nt=16, ni=5, dens=1.12)
    def pd(t, u, i, p, n, pl): k = mel(pl["n3"], pl["n2"], ss(.0, .45, t)); k = mel(k, pl["n1"], ss(.4, .95, t)); ne = np.abs(np.mod(u * 2.3 + .5, 1) - .5) * 2; k = mel(k, pl["n3"], (1 - ss(.0, .18, ne)) * .35 * (1 - ss(.6, .9, t))); return mel(k, pl["or_"], ss(.93, .98, t))
    pe.poser(pd, pd, mat=.6, nt=10, nu=7, ni=5, emi_in=.2, forme=lambda t: min(1.0, .62 + 1.1 * np.sin(np.pi * min(t * .9 + .05, 1)) ** 1.2 * .5), dens=.95)
    # crête : au bout de chaque valve, une feuille d'or et sa gemme ; fermées, elles font une couronne
    orf = lambda p, n, pl: mel(mel(pl["or2"], pl["or_"], ss(-.3, .5, n[:, 2] + .4)), pl["or3"], ss(1.68, 1.95, p[:, 2]) * .8)
    for i in range(6):
        a = fl.az(i); d, ta = az(a), az(a + np.pi / 2); b = d * .165 + A(0, 0, 1.52); o = f"v{i}_2"; C.piece("crete", feuille(b, d * .38 + A(0, 0, 1), d, .42, .105, creux=.30, courbe=-.30, ep=.020, nl=6, nw=2), o, orf, mat=.98, emi=.10)
        for s in (1, -1): C.piece("crete_petite", feuille(b + ta * s * .05, d * .45 + ta * s * .55 + A(0, 0, .8), d, .23, .055, creux=.25, courbe=-.35, ep=.014, nl=5, nw=1), o, orf, mat=.98, emi=.10)
        C.piece("gemme", bille(b + d * .035 + A(0, 0, .03), (.048, .048, .060), 8, 5), o, "gem", mat=1.0, emi=.75, occ=.3)
    sp = lambda p, n, pl: mel(mel(pl["or2"], pl["or_"], ss(-.2, .7, n[:, 2])), pl["or3"], ss(.55, .85, np.hypot(p[:, 0], p[:, 1])) * .6)
    sepales(C, 6, .16, .36, .55, .165, sp, dec=np.pi / 6, mat=.95, emi=.05); racines(C, 6, .26, .42, lambda p, n, pl: mel(pl["or2"] * .55, pl["or2"], ss(-.2, .7, n[:, 2])), dec=0, gros=.062)
    nid(C, .27, .26, 6, lambda p, n, pl: mel(pl["i3"], pl["i1"], ss(-.1, .7, n[:, 2])), "gr", lambda p, n, pl: mel(pl["i2"], pl["i1"], ss(.35, .6, p[:, 2])), nf=9, lf=.30, tris=320)
    ANG = (46, 26, 8); AP = (24, 22, 40); C.pose_ouverte = pe.ouvre(fl.ouvre({"nid": (O3, O3, 1.1)}, lambda i: 1.0, ANG), lambda i: 1.0, AP); respire(C, [(fl, ANG)], 3.6, amp=.018, entre=1.0); secoue(C, [(fl, ANG)])
    ti = 2.05
    def ouv(t):
        l, h, tr, fe, b = gonfle_avant(t, ti, .35); lev = cles((0, 0), (.30, -.0), (1.0, .16), (1.85, .30), (ti, .26), (ti + .20, -.0), (ti + .5, 0), (3.6, 0))(t)[0]   # elle s'élève, puis retombe en s'ouvrant
        d = {"racine": (A(0, 0, 0), O3, 1.0), "corps": (A(.008 * tr, 0, b + lev * .5), A(1.3 * tr, 2.0 * tr, cles((0, 0), (.9, -8), (ti - .1, 14), (ti + .3, 0), (3.6, 0))(t)[0] + 2 * tr), (l, h)), "nid": (O3, O3, .80 + .34 * eclosion(ti + .25, 2)(t)[0])}
        fl.ouvre(d, lambda i: eclosion(ti, i, .012)(t) + fe * (.070 + .03 * np.sin(t * 41 + i * 2)), ANG); return pe.ouvre(d, lambda i: eclosion(ti + .26, i, .035)(t) - .02 * fe, AP)
    C.clip("ouverture", 3.6, ouv); C.livrer(instant=ti, lumiere="ffdf8a", nervures=1.0)

if __name__ == "__main__":
    for n in sys.argv[1:] or "012": globals()["coffre_" + n]()
