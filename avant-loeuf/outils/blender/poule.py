"""Poule, poussin et gueule du monstre. python3 poule.py -> modeles/poule.glb, poussin.glb, gueule.glb
Repère Godot : x droite, y haut, -z devant. Couleur de sommet des plumes : R ombre, G hasard, B région (0 corps, .25 poitrail, .5 camail, .75 aile, 1 queue), A souplesse."""
import sys, numpy as np
from sdf import *
from glb import ecrit, Tas
SORTIE = "../../modeles/"
def P(x, h, f): return V(x, h, -f)
UVC = {"ronde": 0, "ronde2": 1, "lance": 2, "duvet": 3, "remige": 4, "queue": 5, "touffe": 6, "fond": 7}

class Oiseau:
    def __init__(s, e, os_, corps, peau, segs, graine=1):
        s.e = e; s.os = os_; s.nom = [o[0] for o in os_]; s.corps = corps; s.segs = segs; s.rng = np.random.default_rng(graine); s.plumes = Tas(); s.loin = Tas(); s.chair = Tas()
    def b(s, n): return s.nom.index(n)
    def poids(s, p, noms=None, k=.012):
        """Quatre os les plus proches, selon la distance à leur segment."""
        l = [(n, a, b, r) for n, a, b, r in s.segs if noms is None or n in noms]
        d = np.stack([np.maximum(cone(p, a, b, r, r), -.02 * s.e) for _, a, b, r in l], -1); w = np.exp(-(d - d.min(-1, keepdims=True)) / (k * s.e))
        o = np.argsort(-w, -1)[:, :4]; w = np.take_along_axis(w, o, -1); i = np.array([s.b(x[0]) for x in l])[o]
        if i.shape[1] < 4: z = 4 - i.shape[1]; i = np.pad(i, ((0, 0), (0, z))); w = np.pad(w, ((0, 0), (0, z)))
        return i, np.where(w < .02, 0, w)
    def raide(s, n, os_): i = np.zeros((n, 4), int); i[:, 0] = s.b(os_); w = np.zeros((n, 4)); w[:, 0] = 1; return i, w
    def carte(s, tas, p, f, L, W, case, col, segs=2, h0=.002, h1=.008, os_=None, courbe=1.4, surface=None, larg=2, noms=None):
        """Une plume qui épouse la surface : p racine, f direction."""
        sd = surface or s.corps; f = f / np.linalg.norm(f); q = p[None].copy(); ligne = [q[0]]; dirs = []
        g = grad(sd, q)[0]; pas = L / segs
        for i in range(segs):
            t = (i + 1) / segs; g = grad(sd, q)[0]; d = f - g * (f @ g); d /= max(np.linalg.norm(d), 1e-6); dirs.append(d)
            q = q + d * pas; q = projette(sd, q, h0 + h1 * t ** courbe, 3); f = d * .8 + f * .2; ligne.append(q[0])
        ligne = np.array(ligne); ligne[0] = projette(sd, p[None], h0 * .2, 2)[0]
        u = UVC[case]; cu, cv = u % 4 * .25, u // 4 * .5; pos = []; nor = []; uv = []
        for i in range(segs + 1):
            d = dirs[min(i, segs - 1)]; g = grad(sd, ligne[i:i + 1])[0]; c = np.cross(d, g); c /= np.linalg.norm(c); t = i / segs
            for j in range(larg):
                a = (j / (larg - 1) - .5) * W; r = ligne[i] + c * a
                if t < 1 or W > .02 * s.e: r = projette(sd, r[None], h0 * (.2 if i == 0 else 1) + h1 * t ** courbe, 2)[0]
                pos.append(r); nor.append(grad(sd, r[None])[0] * .75 + d * .12 + c * a / W * .5); uv.append((cu + .004 + .242 * j / (larg - 1), cv + (1 - t) * .494 + .003))
        idx = []
        for i in range(segs):
            for j in range(larg - 1): a = i * larg + j; idx += [(a, a + 1, a + larg), (a + 1, a + larg + 1, a + larg)]
        n = len(pos); j, w = s.raide(n, os_) if os_ else [np.repeat(k, n, 0) for k in s.poids(p[None], noms)]
        t = np.repeat(np.arange(segs + 1) / segs, larg); c = np.tile(np.array(col, float), (n, 1)); c[:, 0] *= .45 + .55 * np.clip(t * 1.7, 0, 1); c[:, 3] *= t
        tas.met(np.array(pos), np.array(nor), np.array(uv), c, j, w, idx)
    def lame(s, tas, a, d, c, n, L, W, case, col, os_, segs=3, tombe=0., asym=0.):
        """Grande plume libre : racine a, direction d, côté c, normale n."""
        u = UVC[case]; cu, cv = u % 4 * .25, u // 4 * .5; pos = []; nor = []; uv = []; idx = []; m = 3
        for i in range(segs + 1):
            t = i / segs; o = a + d * L * t - n * tombe * L * t * t
            for j in range(m): k = j / (m - 1) - .5; pos.append(o + c * (k + asym * .1) * W - n * abs(k) * W * .16); nor.append(n + c * k * .7); uv.append((cu + .004 + .242 * (j / (m - 1)), cv + (1 - t) * .494 + .003))
        for i in range(segs):
            for j in range(m - 1): q = i * m + j; idx += [(q, q + 1, q + m), (q + 1, q + m + 1, q + m)]
        k = len(pos); j, w = s.raide(k, os_) if isinstance(os_, str) else os_(np.array(pos)); t = np.repeat(np.arange(segs + 1) / segs, m); cc = np.tile(np.array(col, float), (k, 1)); cc[:, 3] *= t; cc[:, 0] *= .6 + .4 * np.clip(t * 2, 0, 1)
        tas.met(np.array(pos), np.array(nor), np.array(uv), cc, j, w, idx)
    def dessous(s, tas, tris, pas, bas, haut, ombre=.42, noms=None):
        f = lambda p: s.corps(p) + .0015 * s.e; p, t = maille(f, bas, haut, pas); p, t = allege(p, t, tris); p = projette(f, p); t = oriente(p, t, f); n = grad(f, p); j, w = s.poids(p, noms)
        uv = np.stack([.76 + (np.arctan2(p[:, 0], p[:, 1] - haut[1] * .5) / 6.283 + .5) * .23, .505 + np.mod(p[:, 2] / (haut[2] - bas[2]) + .5, 1) * .49], -1)
        c = np.tile([ombre, .5, 0, 0], (len(p), 1)); s.regions(p, c); tas.met(p, n, uv, c, j, w, t); return p, t
    def regions(s, p, c): pass
    def solide(s, f, bas, haut, pas, tris, kind, coul, os_=None, noms=None, uv=None, k=.012):
        """Chair, bec, écailles : sdf maillée dans la surface « chair ». kind dans A : 0 peau, .25 bec, .5 écailles, .75 oeil, 1 gencive."""
        p, t = maille(f, bas, haut, pas); p, t = allege(p, t, tris); p = projette(f, p, 0, 3); t = oriente(p, t, f); n = grad(f, p); c = np.zeros((len(p), 4)); c[:, :3] = coul(p, n) if callable(coul) else coul; c[:, 3] = kind
        j, w = s.raide(len(p), os_) if os_ else s.poids(p, noms, k); u = uv(p, n) if uv else np.stack([p[:, 2], p[:, 1] + p[:, 0] * .6], -1) * 34 / s.e
        s.chair.met(p, n, u, c, j, w, t); return p
    def oeil(s, c, r, cote, os_):
        """Sphère ; UV polaires autour de l'axe du regard."""
        N = 18; M = 9; ax = V(cote, .10, -.32); ax /= np.linalg.norm(ax); h = np.cross(ax, V(0, 1, 0)); h /= np.linalg.norm(h); v = np.cross(h, ax); pos = []; uv = []; idx = []
        for i in range(M + 1):
            a = i / M * 1.9
            for k in range(N): b = k / N * 2 * np.pi; pos.append(ax * np.cos(a) + (h * np.cos(b) + v * np.sin(b)) * np.sin(a)); uv.append((.5 + .5 * np.sin(b) * a / 1.9, .5 + .5 * np.cos(b) * a / 1.9))
        for i in range(M):
            for k in range(N): q = i * N + k; w = i * N + (k + 1) % N; idx += [(q, w, q + N), (w, w + N, q + N)]
        n = np.array(pos); j, w = s.raide(len(n), os_); s.chair.met(c + n * r, n, np.array(uv), np.tile([1, 1, 1, .75], (len(n), 1)), j, w, idx)

def mixe(a, b, t): return np.array(a) * (1 - t[:, None]) + np.array(b) * t[:, None]
def lisse(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)

def poule():
    os_ = [("racine", -1, P(0, 0, 0)), ("corps", 0, P(0, .215, -.005)), ("queue", 1, P(0, .255, -.115)), ("cou1", 1, P(0, .262, .085)), ("cou2", 3, P(0, .305, .118)), ("cou3", 4, P(0, .350, .134)), ("tete", 5, P(0, .392, .146)), ("bec", 6, P(0, .394, .160))]
    for c, x in (("d", 1), ("g", -1)):
        n = len(os_); os_ += [("cuisse_" + c, 1, P(.044 * x, .190, .005)), ("jambe_" + c, n, P(.047 * x, .150, .042)), ("tarse_" + c, n + 1, P(.042 * x, .092, -.026)), ("pied_" + c, n + 2, P(.042 * x, .012, .008)),
                              ("aile_" + c, 1, P(.068 * x, .262, .058)), ("bras_" + c, 1, P(.060 * x, .268, .050)), ("coude_" + c, n + 5, P(.150 * x, .272, .030)), ("main_" + c, n + 6, P(.235 * x, .272, .050))]
    def corps(p):
        q = p.copy(); q[..., 0] = np.sqrt(q[..., 0] ** 2 + 1e-8)
        d = ellipse(q, P(0, .212, .000), V(.079, .078, .118), -.18); d = unit(d, ellipse(q, P(0, .205, .068), V(.066, .072, .066)), .03); d = unit(d, ellipse(q, P(0, .238, -.092), V(.052, .046, .062), -.5), .035)
        d = unit(d, ellipse(q, P(0, .165, -.045), V(.062, .046, .070)), .03); d = unit(d, cone(q, P(0, .245, .070), P(0, .305, .118), .050, .033), .035); d = unit(d, cone(q, P(0, .305, .118), P(0, .352, .134), .033, .0225), .02)
        d = unit(d, cone(q, P(0, .352, .134), P(0, .386, .146), .0225, .0175), .012); d = unit(d, cone(q, P(.042, .180, .005), P(.045, .128, .022), .040, .017), .022); return unit(d, cone(q, P(.045, .128, .022), P(.0425, .098, -.018), .016, .0085), .012)
    pr = {o[0]: o[2] for o in os_}
    segs = [("corps", P(0, .215, -.08), P(0, .215, .06), .075), ("queue", P(0, .262, -.13), P(0, .30, -.17), .035), ("cou1", pr["cou1"], pr["cou2"], .034), ("cou2", pr["cou2"], pr["cou3"], .025), ("cou3", pr["cou3"], pr["tete"], .02), ("tete", P(0, .398, .150), P(0, .402, .170), .018)]
    for c in "dg": segs += [("cuisse_" + c, pr["cuisse_" + c] - V(0, .012, 0), pr["jambe_" + c], .026), ("jambe_" + c, pr["jambe_" + c], pr["tarse_" + c], .013), ("tarse_" + c, pr["tarse_" + c], pr["pied_" + c], .006), ("pied_" + c, pr["pied_" + c], pr["pied_" + c] + P(0, 0, .03), .006)]
    s = Oiseau(1, os_, corps, None, segs); rng = s.rng; tronc = ["corps", "queue", "cou1", "cou2", "cou3", "tete", "cuisse_d", "cuisse_g", "jambe_d", "jambe_g"]
    def reg(p, c):
        f = -p[:, 2]; h = p[:, 1]; cou = lisse(.245, .285, h) * lisse(.03, .08, f); c[:, 2] = np.where(cou > .5, .5, np.where((f > .05) & (h < .27), .25, np.where(f < -.12, 1, 0)))
    s.regions = reg; bas, haut = V(-.11, .07, -.21), V(.11, .42, .18)
    p, t = s.dessous(s.plumes, 1500, .0045, bas, haut, noms=tronc); s.dessous(s.loin, 420, .007, bas, haut, .8, tronc)
    def flux(q):
        f = -q[2]; h = q[1]; n = grad(corps, q[None])[0]; cou = lisse(.245, .30, np.array([h]))[0] * lisse(.03, .08, np.array([f]))[0]; cuisse = lisse(.165, .13, np.array([h]))[0] * (abs(q[0]) > .02); ventre = lisse(.0, -.6, np.array([n[1]]))[0] * (1 - cuisse)
        poit = lisse(.02, .08, np.array([f]))[0] * (1 - cou); d = P(0, -.28, -1) * (1 - cou) + P(0, -1, -.42) * cou * 1.6 + P(0, -.9, 0) * poit + P(0, -1.3, 0) * cuisse + P(0, .1, -.6) * ventre; return d + V(np.sign(q[0]) * .12 * cou, 0, 0), cou, cuisse, ventre, poit
    def pose(tas, k, segs):
        def ray(q): f = -q[:, 2]; h = q[:, 1]; cou = lisse(.25, .32, h) * lisse(.03, .08, f); tete = lisse(.355, .385, h); return (.0125 * (1 - cou) + .0074 * cou) * (1 - .45 * tete) * np.where(h < .14, .72, 1) * k
        for q in semis(p, t, ray, rng):
            f = -q[2]; h = q[1]
            if f > .163 or h < .099 or (h > .378 and f > .152): continue
            d, cou, cuisse, ventre, poit = flux(q); d = d / np.linalg.norm(d) + rng.normal(0, .07, 3); g = rng.random(); tete = lisse(.35, .385, np.array([h]))[0]; e = k ** .9 * rng.uniform(.88, 1.12)
            if cou > .5: s.carte(tas, q, d, (.046 - .028 * tete) * e, (.0125 - .005 * tete) * e, "lance", (1, g, .5, .5), segs, .0012, .0055 * (1 - .6 * tete), noms=tronc)
            elif ventre > .55 or (cuisse > .4 and h < .15): s.carte(tas, q, d, .034 * e, .026 * e, "duvet" if g < .6 else "ronde2", (.85, g, .0, .6), segs, .001, .009, noms=tronc)
            else: s.carte(tas, q, d, (.036 + .010 * lisse(-.03, -.13, np.array([f]))[0]) * e, .0245 * e * (1 - .2 * poit), "ronde" if g < .6 else "ronde2", (1, g, .25 if poit > .5 else 0, .35), segs, .0015, .0075, noms=tronc)
    pose(s.plumes, 1.0, 2); pose(s.loin, 2.1, 1)
    # Aile repliée : épouse le flanc, du moignon vers la croupe.
    aile = lambda q: unit(corps(q) - .004, ellipse(np.stack([np.abs(q[..., 0]), q[..., 1], q[..., 2]], -1), P(.058, .228, -.012), V(.030, .048, .098), -.12), .02)
    for x, c in ((1, "d"), (-1, "g")):
        for tas, pas in ((s.plumes, 1), (s.loin, 2)):
            for r in range(0, 9, pas):   # rémiges, du bas vers le haut
                a = P(.075 * x, .196 + .0085 * r, .012 - .004 * r); a = projette(aile, a[None], .001)[0]; s.carte(tas, a, P(0, .10 - .016 * r, -1), (.150 - .004 * r) * (1 if pas == 1 else 1.02), .024 * pas ** .8, "remige", (.92, rng.random(), .75, .2), 4 // pas, .0015 + .0007 * r, .002, "aile_" + c, surface=aile, larg=3 if pas == 1 else 2)
            for rang, (y0, f0, n, L, W, h) in enumerate(((.206, .030, 8, .062, .024, .006), (.214, .048, 8, .046, .021, .0075), (.226, .062, 7, .036, .018, .0085), (.238, .070, 5, .030, .017, .0095))):
                for i in range(0, n, pas):
                    a = P(.08 * x, y0 + i * .0088, f0 - .004 * i + rng.normal(0, .001)); a = projette(aile, a[None], .001)[0]; s.carte(tas, a, P(0, .02 - .16 * (1 - i / n) * (rang > 0), -1), L * rng.uniform(.93, 1.07) * pas ** .5, W * pas ** .8, "ronde", (1, rng.random(), .75, .2), 3 // pas, h * .75, .003, "aile_" + c, surface=aile)
    # Queue en toit
    for tas, pas in ((s.plumes, 1), (s.loin, 2)):
        for x in (1, -1):
            for i in range(0, 8, pas):
                k = i / 7; a = P(x * (.004 + .016 * k), .268 - .020 * k, -.118 - .004 * k); d = P(x * (.05 + .30 * k), .86 - .62 * k, -.74 - .16 * k); d /= np.linalg.norm(d); n = np.cross(d, P(0, .35, 1)); n = n / np.linalg.norm(n) * x * -1
                n = n if n[0] * x > 0 else -n; c = np.cross(n, d); s.lame(tas, a, d, c, n, .122 - .020 * k, .030 * pas ** .5, "queue", (.9 - .02 * i, rng.random(), 1, .4), "queue", 3, .10)
            for i in range(0, 7, pas):
                k = i / 6; a = P(x * (.012 + .022 * k), .276 - .030 * k, -.098); d = P(x * (.14 + .3 * k), .62 - .52 * k, -.8); d /= np.linalg.norm(d); n = np.cross(d, P(0, .3, 1)); n = n / np.linalg.norm(n); n = n if n[0] * x > 0 else -n; s.lame(tas, a, d, np.cross(n, d), n, .072, .027 * pas ** .5, "ronde", (1, rng.random(), .9, .4), "queue", 2, .3)
    # Aile ouverte, cachée (os à l'échelle 0) tant qu'elle ne bat pas.
    for x, c in ((1, "d"), (-1, "g")):
        def po(q, x=x, c=c):
            d = np.abs(q[:, 0]); a = lisse(.145, .165, d); m = lisse(.225, .245, d); j = np.zeros((len(q), 4), int); j[:, 0] = s.b("bras_" + c); j[:, 1] = s.b("coude_" + c); j[:, 2] = s.b("main_" + c); w = np.zeros((len(q), 4)); w[:, 0] = 1 - a; w[:, 1] = a * (1 - m); w[:, 2] = a * m; return j, w
        def au(ox):   # poids pris à la racine de la plume
            return lambda q: tuple(np.repeat(k, len(q), 0) for k in po(np.array([[ox, 0, 0]])))
        haut_ = V(0, 1, 0)
        for i in range(20):
            k = i / 19; X = .062 + .205 * k; f = .030 + .018 * np.sin(k * 3) - .010 * k; ang = -.10 + 1.25 * max(0, k - .45) ** 1.25 * 1.6; d = P(np.sin(ang) * x, 0, -np.cos(ang)); L = .118 + .035 * np.sin(k * 2.6) - .02 * (k > .95); s.lame(s.plumes, P(X * x, .2715 + .0006 * (i % 2), f), d, np.cross(d, haut_) * x, haut_, L, .032, "remige", (.95, rng.random(), .75, .5), au(X), 3, .10, asym=x)
        for rang, (n, L, f0, y) in enumerate(((15, .066, .036, .2745), (15, .048, .046, .2775), (13, .036, .056, .280))):
            for i in range(n):
                k = i / (n - 1); X = .055 + .200 * k; f = f0 + .016 * np.sin(k * 3) - .008 * k; ang = -.06 + 1.0 * max(0, k - .5) ** 1.3 * 1.6; d = P(np.sin(ang) * x, 0, -np.cos(ang)); s.lame(s.plumes, P(X * x, y, f), d, np.cross(d, haut_) * x, haut_, L, .027, "ronde", (1, rng.random(), .75, .4), au(X), 2, .12); s.lame(s.plumes, P(X * x, .2690 - .002 * rang, f), d, np.cross(d, haut_) * x, -haut_, L, .027, "ronde2", (.7, rng.random(), .75, .4), au(X), 2, -.05) if rang < 2 else None
        bras = lambda q: unit(cone(q, P(.050 * x, .268, .050), P(.150 * x, .272, .032), .016, .010), cone(q, P(.150 * x, .272, .032), P(.262 * x, .272, .054), .010, .005), .01)
        bp, bt = maille(bras, V(-.29 if x < 0 else .02, .24, -.08), V(-.02 if x < 0 else .29, .30, .0), .006); bp, bt = allege(bp, bt, 160); bt = oriente(bp, bt, bras); j, w = po(bp); s.plumes.met(bp, grad(bras, bp), np.tile([.87, .75], (len(bp), 1)) + bp[:, [0, 2]], np.tile([.6, .5, .75, 0], (len(bp), 1)), j, w, bt)
    # Tête : peau rouge, crête simple à cinq dents, barbillons, oreillons.
    crane = lambda q: unit(ellipse(q, P(0, .4005, .153), V(.0168, .0182, .0232), .15), unit(ellipse(q, P(0, .3965, .171), V(.0112, .0115, .0135)), cone(q, P(0, .378, .143), P(0, .394, .150), .0165, .0165), .01), .010)
    rouge = (.36, .024, .020)
    def coul_tete(p, n):
        f = -p[:, 2]; g = np.sin(p[:, 0] * 900) * np.sin(p[:, 1] * 800) * np.sin(p[:, 2] * 850); return mixe(rouge, (.36, .055, .045), np.clip(.5 + g * .5, 0, 1) * .6) * (1 - .25 * lisse(.385, .375, p[:, 1]))[:, None]
    s.solide(crane, V(-.03, .36, -.20), V(.03, .43, -.12), .0016, 560, 0, coul_tete, "tete")
    dents = [(.182, .4225, .0060), (.1725, .4355, .0070), (.160, .4430, .0078), (.1465, .4420, .0080), (.132, .4330, .0078)]
    def crete(q):
        d = cone(q, P(0, .411, .180), P(0, .417, .156), .0055, .0062); d = unit(d, cone(q, P(0, .417, .156), P(.001, .414, .130), .0062, .0050), .006); d = unit(d, cone(q, P(.001, .414, .130), P(.002, .410, .119), .0050, .0028), .004)
        for f, h, r in dents: d = unit(d, cone(q, P(0, .413, f - .001), P(.0025 * np.sin(f * 300), h, f - .005), r, .0022), .004)
        q2 = q.copy(); return np.maximum(d, np.abs(q[..., 0] - .0015 * np.sin(q[..., 2] * 120)) - .0036 + .08 * np.clip(q[..., 1] - .42, 0, 1))
    s.solide(crete, V(-.012, .395, -.20), V(.012, .462, -.105), .0013, 640, 0, lambda p, n: mixe((.32, .017, .016), (.46, .042, .034), lisse(.415, .45, p[:, 1])), "tete")
    for x in (1, -1):
        barb = lambda q: unit(cone(q, P(.006 * x, .3865, .176), P(.0085 * x, .3745, .173), .0042, .0062), ellipse(q, P(.0092 * x, .3665, .171), V(.0034, .0098, .0078)), .006)
        s.solide(barb, V(min(0, .02 * x), .35, -.19), V(max(0, .02 * x), .395, -.155), .0013, 200, 0, (.30, .018, .017), "tete")
        s.solide(lambda q: ellipse(q, P(.0160 * x, .3885, .1455), V(.0032, .0072, .0056)), V(min(0, .024 * x), .378, -.156), V(max(0, .024 * x), .40, -.136), .0012, 120, 0, (.34, .045, .04), "tete")
        s.oeil(P(.0118 * x, .4055, .1615), .0056, x, "tete")
        # Bourrelet de paupière
        c = P(.0136 * x, .4055, .1622); ax = V(x, .10, -.32); ax /= np.linalg.norm(ax)
        def paup(q): v = q - c; h = v @ ax; r = np.linalg.norm(v - h[..., None] * ax, axis=-1); return np.hypot(r - .0056, h) - .0014
        s.solide(paup, c - .009, c + .009, .0009, 170, 0, (.20, .030, .026), "tete")
    corne = lambda p, n: mixe((.20, .115, .045), (.46, .33, .15), lisse(.178, .200, -p[:, 2]))
    haut_bec = lambda q: np.maximum(unit(cone(q, P(0, .3985, .172), P(0, .3965, .190), .0092, .0058), cone(q, P(0, .3965, .190), P(0, .3885, .2015), .0058, .0012), .004), -(q[..., 1] - (.3915 + .12 * (np.clip(-q[..., 2] - .188, 0, 1)) * -2.2)))
    s.solide(haut_bec, V(-.013, .38, -.206), V(.013, .412, -.165), .0009, 420, .25, corne, "tete")
    bas_bec = lambda q: np.maximum(unit(cone(q, P(0, .3890, .170), P(0, .3878, .186), .0074, .0044), cone(q, P(0, .3878, .186), P(0, .3870, .1955), .0044, .0012), .003), q[..., 1] - .3912)
    s.solide(bas_bec, V(-.012, .376, -.20), V(.012, .394, -.160), .0009, 260, .25, corne, "bec")
    # Tarses et doigts écailleux, ergot, griffes.
    for x, c in ((1, "d"), (-1, "g")):
        g = pr["tarse_" + c]; b = pr["pied_" + c]; o = P(b[0], .010, .008)
        doigts = [(V(np.sin(a), 0, -np.cos(a)), L) for a, L in ((0.05 * x, .050), (.55 * x, .040), (-.50 * x, .042))] + [(V(-.35 * x, 0, .93), .021)]
        def patte(q):
            d = unit(cone(q, g + V(0, .012, -.004), g - V(0, .006, 0), .0085, .0080), cone(q, g, o + V(0, .006, .0), .0066, .0060), .006); d = unit(d, sphere(q, o + V(0, .001, 0), .0082), .006)
            for v, L in doigts:
                m = o + v * L * .5 + V(0, -.0005, 0); d = unit(d, cone(q, o, m, .0058, .0050), .003); d = unit(d, cone(q, m, o + v * L + V(0, -.004, 0), .0050, .0036), .002)
                for k in (.38, .68): d = unit(d, sphere(q, o + v * L * k + V(0, -.0012, 0), .0056), .002)
            return unit(d, cone(q, o + V(-.004 * x, .024, .004), o + V(-.009 * x, .026, .010), .0026, .0012), .002)
        ambre = lambda p, n: mixe((.36, .22, .055), (.50, .33, .10), np.clip(n[:, 1] * .5 + .5, 0, 1)) * (1 - .35 * lisse(.018, .004, p[:, 1]))[:, None]
        def uvp(p, n): v = lisse(.03, .02, p[:, 1]); a = np.arctan2(p[:, 0] - o[0], -(p[:, 2] - o[2] - (p[:, 1] - .01) * .4)); return np.stack([(1 - v) * a / 6.283 * 2 + v * p[:, 0] * 34, (1 - v) * p[:, 1] * 26 + v * p[:, 2] * 34], -1)
        s.solide(patte, V(o[0] - .055, -.002, -.075), V(o[0] + .055, .115, .05), .0019, 1050, .5, ambre, None, ["tarse_" + c, "pied_" + c, "jambe_" + c], uvp, k=.003)
        for v, L in doigts:
            e = o + v * L + V(0, -.004, 0); s.solide(lambda q: unit(cone(q, e - v * .002, e + v * .007 + V(0, -.0005, 0), .0031, .0020), cone(q, e + v * .007 + V(0, -.0005, 0), e + v * .013 + V(0, -.0045, 0), .0020, .0004), .002), e - .017, e + .017, .0011, 70, .25, (.16, .105, .055), "pied_" + c)
    pl, lo, ch = s.plumes.sort(), s.loin.sort(), s.chair.sort(); print("poule", len(pl["idx"]), "plumes,", len(ch["idx"]), "chair,", len(lo["idx"]), "loin")
    # Chair lointaine : la même, allégée.
    ecrit(SORTIE + "poule.glb", os_, [("pres", [("plumage", pl), ("chair", ch)]), ("loin", [("plumage", lo), ("chair", reduit(ch, .22))])])

def reduit(d, ratio):
    """Allège une chair déjà peinte en gardant ses attributs (sommets les plus proches)."""
    from scipy.spatial import cKDTree
    p, t = allege(d["pos"], d["idx"], len(d["idx"]) * ratio); i = cKDTree(d["pos"]).query(p)[1]; return {**{k: d[k][i] for k in ("nor", "uv", "col", "joints", "poids")}, "pos": p, "idx": t}

def poussin():
    os_ = [("racine", -1, P(0, 0, 0)), ("corps", 0, P(0, .056, 0)), ("queue", 1, P(0, .062, -.034)), ("cou1", 1, P(0, .070, .018)), ("cou2", 3, P(0, .079, .023)), ("cou3", 4, P(0, .086, .026)), ("tete", 5, P(0, .092, .028)), ("bec", 6, P(0, .0925, .040))]
    for c, x in (("d", 1), ("g", -1)):
        n = len(os_); os_ += [("cuisse_" + c, 1, P(.014 * x, .046, .002)), ("jambe_" + c, n, P(.015 * x, .037, .012)), ("tarse_" + c, n + 1, P(.0145 * x, .024, -.004)), ("pied_" + c, n + 2, P(.0145 * x, .004, .004)), ("aile_" + c, 1, P(.024 * x, .066, .012)), ("bras_" + c, 1, P(.022 * x, .066, .010)), ("coude_" + c, n + 5, P(.036 * x, .066, .006)), ("main_" + c, n + 6, P(.050 * x, .066, .004))]
    pr = {o[0]: o[2] for o in os_}
    def corps(p):
        q = p.copy(); q[..., 0] = np.sqrt(q[..., 0] ** 2 + 1e-9); d = ellipse(q, P(0, .054, -.002), V(.0235, .023, .031), .15); d = unit(d, cone(q, P(0, .066, .014), P(0, .090, .026), .0165, .0140), .012); d = unit(d, ellipse(q, P(0, .094, .029), V(.0145, .0145, .0165)), .006)
        d = unit(d, ellipse(q, P(.021, .056, -.002), V(.0055, .0105, .018)), .004); return unit(d, cone(q, P(.0135, .046, .003), P(.0148, .029, .002), .011, .0045), .007)
    segs = [("corps", P(0, .054, -.018), P(0, .054, .012), .021), ("cou1", pr["cou1"], pr["cou2"], .014), ("cou2", pr["cou2"], pr["cou3"], .013), ("tete", P(0, .092, .026), P(0, .095, .034), .014)]
    for c in "dg": segs += [("cuisse_" + c, pr["cuisse_" + c], pr["jambe_" + c], .007), ("jambe_" + c, pr["jambe_" + c], pr["tarse_" + c], .004), ("tarse_" + c, pr["tarse_" + c], pr["pied_" + c], .002), ("pied_" + c, pr["pied_" + c], pr["pied_" + c] + P(0, 0, .01), .002)]
    s = Oiseau(.27, os_, corps, None, segs, 3); rng = s.rng; tronc = ["corps", "cou1", "cou2", "tete", "cuisse_d", "cuisse_g", "jambe_d", "jambe_g"]; bas, haut = V(-.035, .018, -.055), V(.035, .115, .045)
    def reg(p, c): c[:, 2] = np.where(p[:, 1] > .075, .5, 0)
    s.regions = reg; p, t = s.dessous(s.plumes, 900, .0016, bas, haut, .75, tronc); s.dessous(s.loin, 260, .0024, bas, haut, .9, tronc)
    for tas, k, sg in ((s.plumes, 1, 2), (s.loin, 2.3, 1)):
        for q in semis(p, t, lambda q: np.where(q[:, 1] > .075, .0036, .0046) * k, rng):
            if -q[2] > .0455 or q[1] < .026 or min(np.linalg.norm(q - P(.0118 * x, .0965, .0345)) for x in (1, -1)) < .0052: continue
            n = grad(corps, q[None])[0]; d = P(0, -.45, -1) + n * .1 + rng.normal(0, .22, 3) + (P(0, -.8, 0) if q[1] < .05 else 0); g = rng.random(); e = k ** .8 * rng.uniform(.8, 1.2); te = q[1] > .08; s.carte(tas, q, d, (.0095 if te else .0135) * e * (.6 if -q[2] > .039 else 1), (.0085 if te else .0115) * e, "duvet" if g < .7 else "touffe", (1, g, .5 if te else 0, .5), sg, .0002, .0042, noms=tronc, courbe=1.1)
        for x, c in ((1, "d"), (-1, "g")):
            for i in range(0, 5, int(k + .5) if k > 1 else 1): a = projette(corps, P(.026 * x, .050 + .004 * i, .006)[None], .0006)[0]; s.carte(tas, a, P(0, -.12, -1), .026, .0085 * k ** .5, "touffe", (.95, rng.random(), .75, .3), sg, .001, .0015, "aile_" + c)
    for x in (1, -1):
        s.oeil(P(.0108 * x, .0965, .0335), .0036, x, "tete"); c = P(.0119 * x, .0965, .0338); ax = V(x, .1, -.32); ax /= np.linalg.norm(ax)
        def paup(q): v = q - c; h = v @ ax; r = np.linalg.norm(v - h[..., None] * ax, axis=-1); return np.hypot(r - .0037, h) - .0008
        s.solide(paup, c - .006, c + .006, .0006, 200, 0, (.20, .12, .05), "tete")
    corne = lambda p, n: mixe((.40, .20, .075), (.55, .33, .15), lisse(.045, .053, -p[:, 2]))
    s.solide(lambda q: np.maximum(unit(cone(q, P(0, .0935, .040), P(0, .0928, .049), .0056, .0034), cone(q, P(0, .0928, .049), P(0, .0905, .0545), .0034, .0008), .002), .0912 - q[..., 1]), V(-.008, .084, -.057), V(.008, .102, -.036), .0005, 260, .25, corne, "tete")
    s.solide(lambda q: np.maximum(cone(q, P(0, .0905, .039), P(0, .0898, .0525), .0046, .0010), q[..., 1] - .0911), V(-.007, .083, -.056), V(.007, .0925, -.034), .0005, 160, .25, corne, "bec")
    for x, c in ((1, "d"), (-1, "g")):
        g = pr["tarse_" + c]; o = P(.0145 * x, .0030, .004); doigts = [(V(np.sin(a), 0, -np.cos(a)), L) for a, L in ((.05 * x, .0155), (.55 * x, .0125), (-.5 * x, .013))] + [(V(-.3 * x, 0, .95), .007)]
        def patte(q):
            d = unit(cone(q, g + V(0, .005, -.002), g, .0028, .0027), cone(q, g, o + V(0, .002, 0), .0024, .0021), .002); d = unit(d, sphere(q, o, .0027), .002)
            for v, L in doigts: d = unit(d, cone(q, o, o + v * L + V(0, -.0012, 0), .0021, .0011), .0012)
            return d
        s.solide(patte, V(o[0] - .017, -.001, -.023), V(o[0] + .017, .032, .015), .0008, 560, .5, (.46, .27, .11), None, ["tarse_" + c, "pied_" + c, "jambe_" + c], lambda p, n: np.stack([p[:, 0] * 120, p[:, 1] * 90 + p[:, 2] * 120], -1), k=.003)
    pl, lo, ch = s.plumes.sort(), s.loin.sort(), s.chair.sort(); print("poussin", len(pl["idx"]), len(ch["idx"]), len(lo["idx"])); ecrit(SORTIE + "poussin.glb", os_, [("pres", [("plumage", pl), ("chair", ch)]), ("loin", [("plumage", lo), ("chair", reduit(ch, .25))])])

def gueule():
    """La gueule : deux mâchoires de 1 m de long (mise à l'échelle en jeu), gencives, crocs sur deux rangs, langue, membranes. Os : base, haut, bas, langue1..3."""
    os_ = [("base", -1, P(0, 0, 0)), ("haut", 0, P(0, .02, .02)), ("bas", 0, P(0, -.02, .02)), ("langue1", 2, P(0, -.05, .12)), ("langue2", 3, P(0, -.05, .36)), ("langue3", 4, P(0, -.05, .58))]
    s = Oiseau(1, os_, None, None, [], 8); rng = np.random.default_rng(4); bruit = lambda q, k: np.sin(q[..., 0] * k) * np.sin(q[..., 1] * k * 1.13 + 1) * np.sin(q[..., 2] * k * .93 + 2)
    larg = lambda f: .27 * np.sqrt(np.clip(1 - ((f - .22) / .80) ** 2, .02, 1)) * (1 - .25 * np.clip(f, 0, 1) ** 2)
    for sens, os_n in ((1, "haut"), (-1, "bas")):
        def coque(q, sens=sens):
            f = -q[..., 2]; L = larg(f); dehors = ellipse(q, P(0, 0, .30), V(.30, .27 if sens > 0 else .20, .72)); dedans = ellipse(q, P(0, -.02 * sens, .27), V(.225, .185 if sens > 0 else .13, .66)); d = np.maximum(dehors, -dedans); d = np.maximum(d, .012 - q[..., 1] * sens); d = np.maximum(d, -.02 - f); bord = np.hypot(np.abs(q[..., 0]) - L * .93, q[..., 1] * sens - .02) - .030
            d = unit(d, np.maximum(bord, np.maximum(-f - .02, f - .98)), .035); pal = .008 * np.sin(f * 60) * (np.abs(q[..., 0]) < .2) * np.exp(-((dedans) / .02) ** 2); return d + pal + .004 * bruit(q, 38) + .0025 * bruit(q, 90)
        def coul(p, n, sens=sens):
            f = -p[:, 2]; ext = lisse(-.2, .5, n[:, 1] * sens) * lisse(.03, .09, p[:, 1] * sens); g = .5 + .5 * bruit(p, 55); base = mixe((.13, .010, .013), (.30, .050, .050), g * .8); gorge = lisse(.30, .02, f); base = base * (1 - .8 * gorge)[:, None]; return mixe(base, (.012, .007, .008), ext)
        s.solide(coque, V(-.36, -.02 if sens > 0 else -.24, -1.06), V(.36, .32 if sens > 0 else .02, .06), .016, 3400, 1, coul, os_n, uv=lambda p, n: p[:, [0, 2]] * 3 + p[:, [1, 1]])
        # Crocs : rang extérieur long et courbe, rang intérieur plus serré.
        def croc(c, d, L, r):
            t = np.linspace(0, 1, 6); m = 7; cote = np.cross(d, V(0, 0, 1)); cote /= np.linalg.norm(cote); av = np.cross(cote, d); pos = []; idx = []; col = []; nor = []
            for i, k in enumerate(t):
                o = c + d * L * k + V(0, 0, 1) * L * .32 * k * k; rr = r * (1 - k) ** .75 + .0006
                for j in range(m): a = j / m * 2 * np.pi; v = cote * np.cos(a) + av * np.sin(a); pos.append(o + v * rr); nor.append(v + d * .3); q = k ** .6; col.append((*(np.array((.17, .06, .025)) * (1 - q) + np.array((.66, .56, .38)) * q), .25))
            for i in range(5):
                for j in range(m): a = i * m + j; b = i * m + (j + 1) % m; idx += [(a, b, a + m), (b, b + m, a + m)]
            j, w = s.raide(len(pos), os_n); s.chair.met(np.array(pos), np.array(nor), np.array(pos)[:, [0, 1]] * 4, np.array(col), j, w, idx)
        for x in (1, -1):
            for i in range(13):
                f = .10 + .86 * (i / 12) ** .9; L = larg(f); g = (.115 if i % 3 == 1 else .075) * (1.25 if i in (9, 10) else 1) * rng.uniform(.85, 1.15); croc(P(x * L * .95, .012 * sens, f), V(-.10 * x + rng.normal(0, .07), -sens, rng.normal(-.05, .08)) / 1.01, g, .0125 + g * .07)
            for i in range(11): f = .14 + .72 * i / 10; L = larg(f); croc(P(x * (L * .95 - .042), .030 * sens, f), V(-.2 * x + rng.normal(0, .1), -sens, .15), rng.uniform(.04, .06), .010)
    # Langue
    lg = lambda q: unit(unit(ellipse(q, P(0, -.075, .24), V(.12, .038, .24)), ellipse(q, P(0, -.070, .52), V(.075, .026, .22)), .05), ellipse(q, P(0, -.068, .70), V(.040, .016, .10)), .04) + .006 * np.exp(-(q[..., 0] / .012) ** 2) + .003 * bruit(q, 70)
    p, t = maille(lg, V(-.15, -.13, -.84), V(.15, -.02, .03), .013); p, t = allege(p, t, 900); t = oriente(p, t, lg); n = grad(lg, p); f = -p[:, 2]; j = np.tile([3, 4, 5, 0], (len(p), 1)); w = np.stack([1 - lisse(.25, .45, f), lisse(.25, .45, f) * (1 - lisse(.5, .68, f)), lisse(.5, .68, f), f * 0], -1)
    c = np.zeros((len(p), 4)); c[:, :3] = mixe((.17, .015, .022), (.38, .075, .08), np.clip(.5 + .5 * bruit(p, 60), 0, 1)) * (1 - .6 * lisse(.25, .0, f))[:, None]; c[:, 3] = 1; s.chair.met(p, n, p[:, [0, 2]] * 4, c, j, w, t)
    # Joues : membranes tendues entre les deux mâchoires, déchirées.
    for x in (1, -1):
        A, B = 16, 9; pos = []; w = []; col = []
        for i in range(A):
            f = -.015 + .52 * i / (A - 1); L = larg(f) * .98
            for k in range(B): b = k / (B - 1); creux = np.sin(b * np.pi); pos.append(P(x * (L - .05 * creux * (1 - i / A)), .022 - .044 * b, f - .30 * creux * (i / (A - 1)) ** 1.5 + .02 * np.sin(k * 2.3) * i / A)); w.append((1 - b, b)); r = .35 + .4 * creux * (i / A); col.append((.24 * r + .03, .02 * r + .004, .022 * r + .006, 1))
        idx = []
        for i in range(A - 1):
            for k in range(B - 1): q = i * B + k; idx += [(q, q + 1, q + B), (q + 1, q + B + 1, q + B)]
        pos = np.array(pos); j = np.tile([1, 2, 0, 0], (len(pos), 1)); ww = np.zeros((len(pos), 4)); ww[:, :2] = w; s.chair.met(pos, np.tile([x, 0, .3], (len(pos), 1)), pos[:, [2, 1]] * 4, np.array(col), j, ww, idx)
    # Gosier : tunnel noir.
    N = 20; pos = []; nor = []; idx = []
    for i, (f, r) in enumerate(((.10, .20), (.0, .17), (-.10, .11), (-.16, .001))):
        for k in range(N): a = k / N * 2 * np.pi; pos.append(P(np.cos(a) * r * 1.15, np.sin(a) * r * .85, f)); nor.append(V(-np.cos(a), -np.sin(a), 0))
    for i in range(3):
        for k in range(N): a = i * N + k; b = i * N + (k + 1) % N; idx += [(a, b, a + N), (b, b + N, a + N)]
    pos = np.array(pos); j, w = s.raide(len(pos), "base"); s.chair.met(pos, np.array(nor), pos[:, :2] * 3, np.tile([.012, .001, .002, 1], (len(pos), 1)), j, w, idx)
    # Le dehors porte les plumes de la poule : c'est sa propre tête qui s'ouvre.
    for sens, os_n in ((1, "haut"), (-1, "bas")):
        dehors = lambda q, sens=sens: ellipse(q, P(0, 0, .30), V(.306, .276 if sens > 0 else .206, .73)); p, t = maille(dehors, V(-.33, -.3, -1.1), V(.33, .3, .5), .03); c = p[t].mean(1); t = t[(c[:, 1] * sens > .03) & (c[:, 2] < .0) & (c[:, 2] > -.86)]
        for q in semis(p, t, lambda q: np.full(len(q), .044), rng):
            e = rng.uniform(.85, 1.15); s.carte(s.plumes, q, V(rng.normal(0, .1), .02 * sens, 1), .155 * e, .066 * e, "lance" if rng.random() < .6 else "ronde2", (1, rng.random(), .5, .6), 2, .002, .035, os_n, surface=dehors)
        # Collerette hérissée à la charnière
        for i in range(16):
            a = np.pi * (i + .5) / 16; n = V(np.cos(a), np.sin(a) * sens, .25); n /= np.linalg.norm(n); d = V(np.cos(a) * .45, np.sin(a) * sens * .45, .9); d /= np.linalg.norm(d); s.lame(s.plumes, V(np.cos(a) * .285, np.sin(a) * sens * (.26 if sens > 0 else .195), .0), d, np.cross(n, d), n, .20 * rng.uniform(.8, 1.2), .085, "lance", (1, rng.random(), .5, .8), os_n, 2, .15)
    ch = s.chair.sort(); pl = s.plumes.sort(); print("gueule", len(ch["idx"]), len(pl["idx"])); ecrit(SORTIE + "gueule.glb", os_, [("pres", [("chair", ch), ("plumage", pl)])])

if __name__ == "__main__":
    for n in sys.argv[1:] or ["poule", "poussin", "gueule"]: globals()[n]()
