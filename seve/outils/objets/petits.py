"""Noix d'or, fruits lumineux, couronne, terrier et champignon-ressort.  python petits.py [noix ressort ...]"""
import sys
from base import *
az = lambda a: A(np.cos(a), np.sin(a), 0)

def noix():
    C = Chose("noix", .80); C.sol_ao = False; r = A(.315, .30, .355); c = A(0, 0, .38)
    C.palettes = [dict(or1=hexa("ffd23e"), or2=hexa("f59a16"), or3=hexa("9a4a0c"), clair=hexa("fff3a8"), seve=hexa("ffb524"), vert=hexa("9fd63c"), vert2=hexa("3f8f2c"), bois=hexa("8a5426"))]
    def sillon(p):
        q = (p - c) / r; a = np.arctan2(q[..., 0], q[..., 1]); z = q[..., 2]; s = np.sign(np.cos(a)); b = np.arctan2(q[..., 0], np.abs(q[..., 1]))   # b : angle depuis la couture opposée
        w = b * 4.6 + .75 * np.sin(z * 5 + s * 1.3) + .35 * np.sin(z * 11 + b * 3); v = np.abs(np.sin(w)); w2 = np.abs(np.sin(z * 5.2 + 1.5 * np.sin(b * 3 + s) + s)); return np.minimum(ss(.0, .55, v), ss(.0, .40, w2) * .5 + .5), np.abs(np.hypot(q[..., 0] * 0, q[..., 1]))
    def f(p):
        q = p - c; h, cou = sillon(p); pt = ell(c, r)(p); pole = ss(1.0, .70, np.abs(q[..., 2]) / r[2]); d = pt - .036 * h * pole
        arete = np.maximum(np.abs(q[..., 1]) - .026, np.abs(np.linalg.norm(q / r, axis=-1) - 1) * .3 - .050); t = np.clip(.5 + .5 * (arete - d) / .03, 0, 1); d = arete + (d - arete) * t - .03 * t * (1 - t)
        return np.minimum(d, U(.03, cone(c + A(0, 0, .28), c + A(0, 0, .42), .11, .015))(p))
    def peint(p, n, pl):
        q = p - c; h, _ = sillon(p); k = mel(pl["or3"], pl["or2"], ss(.0, .5, h)); k = mel(k, pl["or1"], ss(.45, 1, h) * ss(-.7, .5, n[:, 2] + .3)); k = mel(k, pl["clair"], ss(.75, 1, h) * ss(.35, .9, n[:, 2]) * .8)
        e = np.abs(q[:, 1]); k = mel(k, pl["clair"], (1 - ss(.018, .030, e)) * .85); k = mel(k, pl["or3"] * .8, (1 - ss(.010, .018, np.abs(e - .046)))); return k
    C.piece("noix", mailler(f, c - .46, c + .46, 1500), "racine", peint, mat=.95, emi=.05, occ=1.0)
    C.piece("tige", tube([(0, 0, .72), (.01, .01, .80), (.05, .02, .86)], [.030, .022, .026], 6, 2), "racine", "bois", mat=.2)
    fe = lambda p, n, pl: mel(mel(pl["vert2"], pl["vert"], ss(-.2, .8, n[:, 2])), pl["clair"], (1 - ss(.0, .5, np.abs(bruit(p, 30, 2)))) * .15)
    for a, l in ((.3, .30), (2.4, .27), (4.4, .22)): C.piece("feuille", feuille((0, 0, .75), az(a) + A(0, 0, .35), (0, 0, 1), l, l * .30, courbe=.45, nl=6), "racine", fe, mat=.5, occ=.5)
    C.os.clear(); C.livrer(battement=.35)

def fruit(nom, fait, **k):
    C = Chose(nom, .66); C.sol_ao = False; fait(C); C.os.clear(); C.livrer(battement=.3, **k)
def vitesse(C):
    """Goutte vrillée prise par le vent, deux ailes d'érable : file même à l'arrêt."""
    C.palettes = [dict(a=hexa("1fb88a"), b=hexa("b6f23c"), c=hexa("f4ffb0"), aile=hexa("56d9c0"), aile2=hexa("e6fff0"), tige=hexa("2f7a4a"))]
    axe = [(0, -.10, .20), (0, -.02, .32), (0, .07, .43), (.0, .19, .53), (.0, .33, .57)]; rs = [.155, .185, .135, .07, .022]; P_, R_ = lisse_courbe(axe, rs, 8); T_ = np.gradient(P_, axis=0); T_ /= np.linalg.norm(T_, axis=1, keepdims=True)
    def local(p):
        k = ((p[:, None] - P_[None]) ** 2).sum(-1).argmin(1); u = np.cross(T_[k], A(1, 0, 0)); u /= np.linalg.norm(u, axis=1, keepdims=True); v = p - P_[k]; return k / (len(P_) - 1), np.arctan2(v[:, 0], (v * u).sum(1))
    g = courbe(axe, rs)
    def f(p):
        s = p.shape[:-1]; q = p.reshape(-1, 3); o = np.concatenate([(lambda b: (lambda t, a: g(b) - .020 * (1 - ss(.55, .95, t)) * np.abs(np.sin(a * 2.5 + t * 5.0)))(*local(b)))(x) for x in np.array_split(q, max(1, len(q) // 30000))]); return o.reshape(s)
    def peint(p, n, pl):
        t, a = local(p); w = np.abs(np.sin(a * 2.5 + t * 5.0)); k = mel(pl["a"], pl["b"], ss(.15, .8, w)); k = mel(k, pl["c"], ss(.80, 1, w) * .75); return mel(k, pl["a"] * .8, ss(.6, 1, t))
    C.piece("fruit", mailler(f, (-.26, -.34, -.02), (.26, .42, .66), 900), "racine", peint, mat=.85, emi=.42)
    ai = lambda p, n, pl: mel(mel(pl["aile"], pl["aile2"], ss(.12, .36, np.abs(p[:, 0]))), pl["a"], (1 - ss(.0, .25, np.abs(np.sin(np.arctan2(p[:, 1] - .12, np.abs(p[:, 0]) + .02) * 9)))) * .45)
    for s in (1, -1): C.piece("aile", feuille((s * .06, .08, .42), (s * .95, .62, .28), (0, -.25, 1), .44, .125, creux=.22, courbe=-.12, nl=8, pointe=.62), "racine", ai, mat=.6, emi=.30, occ=.6)
    for s in (1, -1): C.piece("ailette", feuille((s * .03, .12, .40), (s * .45, .95, .55), (0, -.4, 1), .27, .07, creux=.22, courbe=-.1, nl=6), "racine", ai, mat=.6, emi=.30, occ=.6)
def force(C):
    """Cœur de braise serré dans des écailles-flammes."""
    C.palettes = [dict(a=hexa("ff3b1f"), b=hexa("ff9a1f"), c=hexa("ffe65a"), d=hexa("8f1024"), tige=hexa("6fae2f"))]
    f = U(.06, ell((0, 0, .29), (.215, .215, .23)), miroir(ell((.085, 0, .42), (.115, .13, .10))), cone((0, 0, .2), (0, 0, .055), .12, .02))
    C.piece("coeur", mailler(f, (-.32, -.32, -.0), (.32, .32, .60), 520), "racine", lambda p, n, pl: mel(mel(pl["d"], pl["a"], ss(.05, .35, p[:, 2])), pl["b"], ss(.1, .5, p[:, 2]) * (.5 + .5 * bruit(p, 9, 3)) * .6), mat=.8, emi=.5)
    def ec(p, n, pl): r_ = np.hypot(p[:, 0], p[:, 1]); t = ss(.17, .34, r_ + .22 * (p[:, 2] - .2)); return mel(mel(pl["a"], pl["b"], ss(.0, .55, t)), pl["c"], ss(.45, 1.0, t))
    for z, r0, nb, l, dec, inc in ((.14, .15, 6, .23, 0, .75), (.27, .205, 7, .25, .5, .85), (.40, .175, 6, .23, 0, 1.25)):
        for i in range(nb): a = PI2 * (i + dec) / nb; d = az(a); C.piece("ecaille", feuille(d * r0 * .92 + A(0, 0, z - .03), d + A(0, 0, inc), d * -1 + A(0, 0, 1), l, l * .34, creux=.35, courbe=-.42, ep=.022, nl=6, nw=1, pointe=.7), "racine", ec, mat=.7, emi=.42, occ=.7)
    C.piece("tige", tube([(0, 0, .46), (.0, .02, .56), (.05, .03, .63)], [.040, .026, .032], 6, 2), "racine", "tige", mat=.3)
def bouclier(C):
    """Grosse baie nacrée tenue dans une coupe de pétales épais."""
    C.palettes = [dict(a=hexa("5a4fe0"), b=hexa("8fb4ff"), c=hexa("eef6ff"), d=hexa("2a1f86"), pet=hexa("7d6bf2"), pet2=hexa("ffd76a"), et=hexa("ffe08a"))]
    b = lambda p, n, pl: mel(mel(mel(pl["d"], pl["a"], ss(.12, .34, p[:, 2])), pl["b"], ss(.3, .54, p[:, 2]) * .9), pl["c"], (1 - ss(.02, .05, np.abs(np.hypot(p[:, 0] + .06, p[:, 1] + .08) - .09))) * ss(.45, .5, p[:, 2]) * .0)
    C.piece("baie", bille((0, 0, .34), (.225, .225, .215), 20, 13), "racine", b, mat=1.0, emi=.40, occ=.8)
    def pe(p, n, pl):
        r_ = np.hypot(p[:, 0], p[:, 1]); a = np.arctan2(p[:, 1], p[:, 0]); u = np.abs(np.mod(a / PI2 * 5 + .5, 1) - .5) * 2; k = mel(pl["d"], pl["pet"], ss(.05, .25, p[:, 2])); k = mel(k, pl["b"], (1 - ss(.0, .16, u)) * .55 * ss(.08, .2, p[:, 2])); return mel(k, pl["pet2"], ss(.60, .78, u + .55 * ss(.24, .40, p[:, 2])) * ss(.10, .2, p[:, 2]))
    for i in range(5):
        a = PI2 * i / 5; S = []
        for t in np.linspace(0, 1, 7):
            th = np.radians(172 - 98 * t); R = .262 + .03 * t ** 3; w = .60 * max(np.sin(np.pi * (.12 + .80 * t)) ** .7, .1); x = np.linspace(-1, 1, 5); aa = a + x * w; ex = R + .018 * (1 - x ** 2); pt = lambda rr: np.stack([rr * np.sin(th) * np.cos(aa), rr * np.sin(th) * np.sin(aa), .34 + rr * np.cos(th) + .0 * x], 1)
            S.append(np.vstack([pt(ex + .016), pt(ex - .014)[::-1]]))
        C.piece("petale", anneau_sections(np.array(S)), "racine", pe, mat=.8, emi=.18, occ=.8)
    for i in range(5): a = PI2 * (i + .5) / 5; C.piece("sepale", feuille(az(a) * .02 + A(0, 0, .555), az(a) + A(0, 0, .55), (0, 0, 1), .135, .045, courbe=-.35, ep=.012, nl=5), "racine", "et", mat=.8, emi=.4, occ=.4)

def couronne():
    C = Chose("couronne", .24, 256); C.sol_ao = False; C.palettes = [dict(a=hexa("ffd84a"), b=hexa("f39a1a"), c=hexa("fff6b8"), d=hexa("a8560f"), g=hexa("ff5a3c"))]; R = .20
    n = 24; a = np.linspace(0, PI2, n, endpoint=False); S = []
    for t in a: b = np.linspace(0, PI2, 5, endpoint=False) + t * 2; S.append(np.stack([(R + .020 * np.cos(b)) * np.cos(t), (R + .020 * np.cos(b)) * np.sin(t), .035 + .026 * np.sin(b)], 1))
    S = np.array(S + [S[0]]); V, F, N = anneau_sections(S, False); N[:5] += N[-5:]; N[-5:] = N[:5]; N /= np.linalg.norm(N, axis=1, keepdims=True); C.piece("cercle", (V, F, N), "racine", lambda p, n, pl: mel(pl["b"], pl["a"], ss(-.2, .7, n[:, 2])), mat=.9, emi=.12)
    fe = lambda p, n, pl: mel(mel(pl["d"], pl["b"], ss(.02, .09, p[:, 2])), mel(pl["a"], pl["c"], ss(.13, .24, p[:, 2])), ss(.05, .15, p[:, 2]))
    for i in range(9):
        a = PI2 * i / 9; g = 1.22 if i % 3 == 0 else .95; d = az(a); ta = az(a + np.pi / 2); C.piece("feuille", feuille(d * R * 1.02 + A(0, 0, .02), d * .22 + ta * .12 + A(0, 0, 1), d, .21 * g, .078, creux=.28, courbe=-.20, ep=.011, nl=6, nw=1, pointe=.55), "racine", fe, mat=.95, emi=.14)
        b = a + PI2 / 18; e = az(b); C.piece("feuille2", feuille(e * R * .96 + A(0, 0, .02), e * .10 + A(0, 0, 1), e, .145, .070, creux=.25, courbe=-.15, ep=.010, nl=5, nw=1, pointe=.55), "racine", fe, mat=.95, emi=.14)
    for i in range(3): a = PI2 * i / 3; C.piece("baie", bille(az(a) * (R + .028) + A(0, 0, .062), .030, 8, 6), "racine", "g", mat=1.0, emi=.5, occ=.5)
    C.os.clear(); C.livrer(battement=.2)

def terrier():
    C = Chose("terrier", .55); C.palettes = [dict(t=hexa("8a5230"), t2=hexa("5d3220"), t3=hexa("b9763f"), noir=hexa("1a0c12"), rac=hexa("c08a55"), rac2=hexa("7a4a2c"), pi=hexa("b8b2a6"), pi2=hexa("8d8f9c"), h=hexa("86c43a"), h2=hexa("3f8a34"), fl=hexa("fff4d8"), jaune=hexa("ffc93a"))]
    def f(p):
        a = np.arctan2(p[..., 1], p[..., 0]); r_ = np.hypot(p[..., 0], p[..., 1]); R = .60 + .045 * np.sin(a * 3 + .6) + .03 * np.sin(a * 5 + 2); h = .235 + .05 * np.sin(a * 2 + 1.1) + .03 * np.sin(a * 7)   # bourrelet de terre, plus haut au fond
        h = h + .07 * np.clip(np.sin(a), 0, 1); d = (np.hypot((r_ - R) / np.where(r_ < R, .185, .30 + .06 * np.sin(a * 4 + .4) + .05 * np.sin(a * 9)), p[..., 2] / h) - 1) * .17; m = .034 * bruit(p.reshape(-1, 3), 15, 4).reshape(p.shape[:-1]) + .012 * bruit(p.reshape(-1, 3), 34, 5).reshape(p.shape[:-1]); return np.maximum(d - m, -p[..., 2] - .02)
    def terre(p, n, pl):
        r_ = np.hypot(p[:, 0], p[:, 1]); b = bruit(p, 22, 6); k = mel(pl["t2"], pl["t"], ss(-.4, .3, b)); k = mel(k, pl["t3"], ss(.2, .8, n[:, 2]) * ss(-.2, .5, b) * .8); k = mel(k, pl["noir"], ss(.54, .40, r_) * ss(.30, .10, p[:, 2])); return mel(k, pl["h2"], ss(.82, .95, r_) * .55)
    C.piece("terre", mailler(f, (-1.02, -1.02, -.03), (1.02, 1.02, .46), 1000), "racine", terre, mat=.12)
    C.piece("trou", tour([(0, 0), (.52, 0), (.54, .03), (.30, .014), (0, .012)], 20), "racine", lambda p, n, pl: mel(pl["noir"] * .5, pl["noir"] * 1.3, ss(.2, .5, np.hypot(p[:, 0], p[:, 1]))), occ=0)
    ra = lambda p, n, pl: mel(pl["rac2"], pl["rac"], ss(-.3, .7, n[:, 2]) * (.7 + .3 * bruit(p, 26, 7)))
    for a, e, s in ((.75, .55, 1), (2.2, .5, -1), (3.9, .42, 1)):
        d, ta = az(a), az(a + np.pi / 2) * s; H = .30 if np.sin(a) < .2 else .37; C.piece("racine", tube([d * 1.0 + ta * .22 * e + A(0, 0, -.02), d * .86 + ta * .08 + A(0, 0, H * .72), d * .62 + A(0, 0, H + .05), d * .42 - ta * .10 + A(0, 0, H - .06), d * .33 - ta * .22 + A(0, 0, .13)], [.055, .058, .05, .038, .016], 7, 2), "racine", ra, mat=.2)
        C.piece("radicelle", tube([d * .62 + A(0, 0, H + .05), d * .50 + ta * .16 + A(0, 0, H + .02), d * .40 + ta * .24 + A(0, 0, H - .11)], [.03, .022, .008], 5, 2), "racine", ra, mat=.2)
    rg = np.random.default_rng(8)
    for a, r_ in ((-1.25, .93), (-2.6, .90), (1.45, .95), (.05, .92), (3.0, .96)):
        for j in range(3): b = a + rg.uniform(-.18, .18); C.piece("brin", feuille(az(b) * (r_ + rg.uniform(-.05, .05)) + A(0, 0, .02), az(b + rg.uniform(-1, 1)) * .55 + A(0, 0, 1), az(b), rg.uniform(.18, .30), .032, creux=.3, courbe=.28, ep=.007, nl=4, nw=1), "racine", lambda p, n, pl: mel(pl["h2"], pl["h"], ss(.02, .2, p[:, 2])), mat=.2, occ=.6)
    for a, r_, s in ((-.75, .86, .085), (-.52, .97, .055), (2.62, .93, .07), (-1.95, .92, .06)): C.piece("caillou", bille(az(a) * r_ + A(0, 0, s * .5), (s * 1.2, s, s * .8), 9, 6), "racine", lambda p, n, pl: mel(pl["pi2"], pl["pi"], ss(-.1, .8, n[:, 2])), mat=.3)
    c = az(-1.62) * .93
    for i in range(6): C.piece("petale", feuille(c + A(0, 0, .16), az(i * PI2 / 6) + A(0, 0, .25), (0, 0, 1), .075, .028, courbe=.1, ep=.006, nl=4, nw=1), "racine", "fl", occ=.3)
    C.piece("fleur", bille(c + A(0, 0, .172), (.03, .03, .022), 8, 5), "racine", "jaune", occ=.3); C.piece("tigelle", tube([c, c + A(.01, 0, .16)], [.012, .010], 5, 2), "racine", "h2")
    C.os.clear(); C.livrer(rayon=.95)

def ressort_():
    C = Chose("ressort", .80); C.ose("racine", (0, 0, 0), (0, 0, .1), None); C.ose("tige_1", (0, 0, .02), (0, 0, .22), "racine"); C.ose("tige_2", (0, 0, .22), (0, 0, .44), "tige_1"); C.ose("chapeau", (0, 0, .44), (0, 0, .72), "tige_2"); C.ose("centre", (0, 0, .70), (0, 0, .80), "chapeau")
    for i in range(4): a = PI2 * i / 4 + np.pi / 4; C.ose(f"bord_{i}", tuple(az(a) * .34 + A(0, 0, .60)), tuple(az(a) * .74 + A(0, 0, .48)), "chapeau")
    C.palettes = [dict(a=hexa("ffb52e"), b=hexa("ff7a2a"), c=hexa("ffe98a"), m=hexa("e0349a"), m2=hexa("8f1f7a"), cr=hexa("ffe2b4"), cr2=hexa("e2b98c"), lam=hexa("ffd9b8"), lam2=hexa("c9698a"), h=hexa("86c43a"), h2=hexa("3f8a34"))]
    pr = [(0, .735), (.10, .738), (.22, .760), (.34, .762), (.47, .728), (.59, .660), (.68, .570), (.722, .490), (.715, .445), (.67, .435), (.58, .465), (.42, .500), (.25, .505), (.12, .47)]
    V, F, N = tour(pr, 32); a = np.arctan2(V[:, 1], V[:, 0]); r_ = np.hypot(V[:, 0], V[:, 1]); k = ss(.35, .72, r_); V[:, 2] += k * (.030 * np.sin(a * 5 + .5) + .018 * np.sin(a * 3)); V[:, :2] *= (1 + k * .035 * np.sin(a * 5 + 1.6))[:, None]; N = normales(V, F)
    def chap(p, n, pl):
        r_ = np.hypot(p[:, 0], p[:, 1]); a = np.arctan2(p[:, 1], p[:, 0]); r2 = r_ + .012 * np.sin(a * 5 + 1) + .008 * np.sin(a * 9); k = mel(pl["c"], pl["a"], ss(.05, .35, r2)); k = mel(k, pl["b"], ss(.38, .66, r2)); k = mel(k, pl["m"], ss(.60, .70, r2))
        for R, w in ((.17, .035), (.37, .040), (.55, .028)): k = mel(k, pl["cr"] if R != .37 else pl["m"], 1 - ss(w, w + .012, np.abs(r2 - R)))
        k = mel(k, pl["m"], 1 - ss(.065, .08, r2)); 
        for i in range(10): b = PI2 * i / 10 + .2; q = np.hypot(p[:, 0] - .46 * np.cos(b), p[:, 1] - .46 * np.sin(b)); k = mel(k, pl["cr"], 1 - ss(.022, .030, q))
        ds = n[:, 2] < -.15; L = np.abs(np.sin(a * 22)); g = mel(pl["lam2"], pl["lam"], ss(.05, .6, L)); g = mel(g, pl["m2"], ss(.60, .72, r_) * .7); return np.where((ds & (r_ < .70))[:, None], g, k)
    def pch(V):
        r_ = np.hypot(V[:, 0], V[:, 1]); a = np.arctan2(V[:, 1], V[:, 0]); d = {"centre": ss(.36, .08, r_) * (V[:, 2] > .6)}; b = ss(.36, .70, r_) * .85; t = 0
        w = [np.clip(np.cos(a - PI2 * i / 4 - np.pi / 4), 0, 1) ** 1.6 for i in range(4)]; t = sum(w)
        for i in range(4): d[f"bord_{i}"] = b * w[i] / t
        d["chapeau"] = 1 - d["centre"] - b; return d
    C.piece("chapeau", (V, F, N), pch, chap, mat=.85, dens=1.25, occ=.9)
    zz = np.linspace(-.01, .50, 17); T = [(0, -.01)] + [(.165 + .040 * abs(np.sin(np.pi * (z / .165))) ** .7 + .06 * ss(.12, .0, z), z) for z in zz] + [(0, .5)]
    C.piece("tige", tour(T, 18), lambda V: {"tige_1": ss(.30, .14, V[:, 2]), "tige_2": ss(.14, .30, V[:, 2]) * ss(.50, .40, V[:, 2]), "chapeau": ss(.40, .50, V[:, 2])}, lambda p, n, pl: mel(pl["cr2"], pl["cr"], ss(.166, .200, np.hypot(p[:, 0], p[:, 1]))), mat=.35)
    rg = np.random.default_rng(3)
    for a in (-1.2, .6, 2.6):
        for j in range(4): b = a + rg.uniform(-.35, .35); C.piece("brin", feuille(az(b) * rg.uniform(.20, .30), az(b) * .7 + A(0, 0, 1), az(b), rg.uniform(.16, .24), .035, creux=.3, courbe=.35, ep=.007, nl=5, nw=1), "racine", lambda p, n, pl: mel(pl["h2"], pl["h"], ss(.02, .2, p[:, 2])), mat=.2, occ=.6)
    c = az(-.45) * .33; C.piece("petit_pied", tour([(0, 0), (.035, 0), (.028, .10), (0, .11)], 8, c), "racine", "cr"); C.piece("petit", tour([(0, .09), (.075, .085), (.088, .11), (.06, .155), (0, .175)], 14, c), "racine", lambda p, n, pl: mel(pl["b"], pl["a"], ss(.09, .17, p[:, 2])), mat=.8, occ=.7)
    s_ = lambda t, T, d=0: np.sin(PI2 * (t / T - d))
    def etat(z, inc=(0, 0), creux=0, bord=0, tr=0):
        """z : écrasement (1 = repos), centre qui se creuse, bord qui se relève (degrés)."""
        d = {"tige_1": (O3, A(inc[0], inc[1], 0), (z ** -.55, z)), "tige_2": (O3, A(inc[0], inc[1], 0), 1.0), "chapeau": (O3, A(inc[0] * .6, inc[1] * .6, tr), (z ** .35, 1 / z * (1 + (z - 1) * .55), z ** .35)), "centre": (A(0, 0, creux), O3, 1.0)}
        for i in range(4): a = PI2 * i / 4 + np.pi / 4; b = bord if np.ndim(bord) == 0 else bord[i]; ax = az(a + np.pi / 2); d[f"bord_{i}"] = (O3, A(-ax[0] * b, -ax[1] * b, 0) * 1.0, 1.0)
        return d
    T = 2.6; C.clip("attente", T, lambda t: etat(1 + .030 * s_(t, T / 2), (2.2 * s_(t, T), 2.2 * s_(t, T, .25)), .006 * s_(t, T / 2, .2), [4 * s_(t, T / 2, .15 + i * .06) for i in range(4)]))
    def reb(t):
        z = cles((0, 1), (.07, .46), (.17, 1.52), (.27, .80), (.37, 1.15), (.48, .93), (.60, 1.03), (.75, 1))(t)[0]; cr = cles((0, 0), (.06, -.13), (.16, .10), (.26, -.05), (.38, .025), (.55, -.01), (.75, 0))(t)[0]; b = cles((0, 0), (.08, 34), (.19, -34), (.31, 20), (.43, -11), (.57, 5), (.75, 0))(t)[0]; return etat(z, (0, 0), cr, b, 0)
    C.clip("rebond", .75, reb); C.livrer(instant=.07, rayon=.72)

F_ = dict(noix=noix, couronne=couronne, terrier=terrier, ressort=ressort_, fruit_vitesse=lambda: fruit("fruit_vitesse", vitesse), fruit_force=lambda: fruit("fruit_force", force), fruit_bouclier=lambda: fruit("fruit_bouclier", bouclier))
if __name__ == "__main__":
    for n in sys.argv[1:] or F_: F_[n]()
