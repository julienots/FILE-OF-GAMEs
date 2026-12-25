"""Sylve, cerf-esprit de la forêt : bois immenses où poussent des feuilles de lumière, cape de lierre, lance de bois vivant."""
from legende import *
FIN[0] = .50
P = Legende("sylve", 2.05); P.reflet = .6
squelette(P, bassin=.60, torse=.75, cou=1.08, sommet=1.72, epaule=(.225, .0, .985), coude=(.375, .04, .815), poignet=(.485, -.03, .645), main=.17, hanche=(.12, .02, .56), genou=(.135, -.055, .335), cheville=(.14, .045, .115), pointe=.13,
    oeil=(.158, -.215, 1.435), sourcil=(.15, -.28, 1.56), oreille=((.235, .03, 1.50), (.50, .07, 1.53)), machoire=((0, -.24, 1.245), (0, -.44, 1.20)), canon=(0, -.03, 1.02), extra_1=("torse", (0, .19, 1.03), (0, .27, .74)), extra_2=("extra_1", (0, .27, .74), (0, .36, .40)))
P.palettes = [
    dict(poil=hexa("dda262"), poil2=hexa("9c5a34"), creme=hexa("f8e6c4"), sombre=hexa("5c3226"), truffe=hexa("3a2426"), rose=hexa("f2a596"), iris=hexa("2fae76"), blanc=hexa("fffdf4"), cil=hexa("40241f"), bois=hexa("7a4c2e"), bois2=hexa("4a2c20"), bois3=hexa("b98452"), mousse=hexa("7fb03a"), lum=hexa("2fe08a"), lum2=hexa("c8ff6a"), lierre=hexa("1c6e48"), lierre2=hexa("0d4238"), lierre3=hexa("4aa552"), or_=hexa("ffa91e"), sabot=hexa("3b2a2c"), langue=hexa("e07a86")),
    dict(poil=hexa("a9482b"), poil2=hexa("6a2320"), creme=hexa("ffe2b0"), sombre=hexa("3a1a1e"), truffe=hexa("2a1418"), rose=hexa("ff9a7a"), iris=hexa("ffb52a"), blanc=hexa("fff6e2"), cil=hexa("2a1216"), bois=hexa("4b3540"), bois2=hexa("2b1f2c"), bois3=hexa("8a6a6a"), mousse=hexa("d98a2a"), lum=hexa("ff9420"), lum2=hexa("ffdf4a"), lierre=hexa("c2352b"), lierre2=hexa("7a1830"), lierre3=hexa("f08a2c"), or_=hexa("ffe07a"), sabot=hexa("2a1a20"), langue=hexa("e07a86")),
    dict(poil=hexa("33478f"), poil2=hexa("1d2560"), creme=hexa("bcd6ff"), sombre=hexa("141a45"), truffe=hexa("0f1230"), rose=hexa("c58bff"), iris=hexa("ff6ad5"), blanc=hexa("f6f4ff"), cil=hexa("0e1232"), bois=hexa("d9d2f2"), bois2=hexa("9a8fd0"), bois3=hexa("ffffff"), mousse=hexa("8b5bd6"), lum=hexa("f052d8"), lum2=hexa("ffb0f4"), lierre=hexa("5a35a8"), lierre2=hexa("2e1d70"), lierre3=hexa("a56bff"), or_=hexa("8ff4ff"), sabot=hexa("e6e0ff"), langue=hexa("e07ad0"))]
# --- tête : museau fin, joues rondes
sc = (.158, -.215, 1.435)
crane = U(.075, ell((0, .01, 1.42), (.285, .275, .255)), miroir(ell((.13, -.12, 1.33), (.13, .13, .12))), cone((0, -.17, 1.365), (0, -.42, 1.265), .148, .092), ell((0, -.465, 1.262), (.098, .085, .078)))
tete = S(.022, crane, miroir(ell(sc, (.118, .115, .125))), lambda p: np.hypot(p[..., 2] - 1.212 - .35 * np.clip(np.abs(p[..., 0]) - .02, 0, 1) ** 1.2, np.minimum(p[..., 1] + .30, 0) * 0 + np.maximum(p[..., 1] + .27, 0)) - .009)
def meche(p, n, L, d=(0, .75, -.65), f=58): return ss(.10, .8, flot(p, d, f, .12, 5))
def p_tete(p, n, L):
    x, y, z = np.abs(p[:, 0]), p[:, 1], p[:, 2]; c = mel(L["poil"], L["poil2"], ss(1.34, 1.66, z + .28 * y) * .85 + ss(.05, .25, y) * .3); c = mel(c, c * .80, meche(p, n, L) * .5)
    c = mel(c, L["creme"], ss(1.315, 1.27, z - .10 * ss(-.3, -.1, y)) * ss(.12, -.02, y)); c = mel(c, L["creme"], ss(1.18, .98, np.hypot((x - .158) / .165, (z - 1.435) / .175)) * (y < -.02) * .9)
    c = mel(c, L["sombre"], ss(.055, .02, x) * ss(-.10, -.25, y) * ss(1.30, 1.36, z) * .55)
    g = np.min([np.hypot(x - a, z - b) - r for a, b, r in ((.03, 1.63, .018), (.085, 1.655, .015), (.14, 1.655, .012), (.215, 1.30, .014), (.245, 1.335, .011))], 0); c = mel(c, L["creme"], ss(.008, .0, g) * (y < .05))
    c = mel(c, L["rose"], ss(.075, .02, np.hypot(x - .215, z - 1.315)) * (y < -.05) * .4); c = mel(c, L["langue"] * .45, ss(.016, .008, np.abs(z - 1.212 - .35 * np.clip(x - .02, 0, 1) ** 1.2)) * (y < -.26) * (x < .12)); m = l_front(p, n, L); return mel(c, L["lum"], m)
def l_front(p, n, L, *q):
    """Signe de l'esprit au front : losange et deux feuilles."""
    x, y, z = np.abs(p[:, 0]), p[:, 1], p[:, 2]; a = np.abs(x) / .030 + np.abs(z - 1.565) / .050; b = np.hypot((x - .058 - .4 * (z - 1.56)) / .020, (z - 1.572) / .040); return np.maximum(ss(1.15, .9, a), ss(1.1, .85, b)) * (y < -.05)
P.piece("tete", mailler(tete, (-.42, -.56, 1.04), (.42, .34, 1.74), 2300), "tete", p_tete, lumi=l_front)
P.piece("levre", mailler(I(.012, ell((0, -.355, 1.199), (.078, .142, .042)), plan((0, 0, 1.217), (0, 0, 1))), (-.13, -.55, 1.10), (.13, -.18, 1.26), 200), "machoire", lambda p, n, L: mel(L["creme"], L["langue"] * .5, ss(1.204, 1.216, p[:, 2])))
P.piece("truffe", mailler(U(.02, ell((0, -.535, 1.300), (.068, .036, .042)), ell((0, -.535, 1.265), (.030, .026, .034))), (-.11, -.60, 1.19), (.11, -.46, 1.37), 190), "tete", lambda p, n, L: mel(L["truffe"], L["truffe"] * .4, 1 - ss(.010, .018, np.hypot(np.abs(p[:, 0]) - .036, (p[:, 2] - 1.294) * 1.2))), mat=.95)
oeil(P, sc, .115, tris=115, ouvert=47, penche=7, gros=.72, pup=.38, paup="poil", regard=(-.07, .0), sx=.94)
sourcil(P, [(.085, 1.605), (.155, 1.632), (.235, 1.60)], [.012, .024, .010], "poil2", sur=tete, e=.008)
# cils : une virgule sombre qui étire le regard
P.piece2("cil", mailler(courbe([face(tete, .235, 1.50, .006), face(tete, .285, 1.515, .012), (.325, -.13, 1.555)], [.013, .012, .003]), (.2, -.32, 1.44), (.38, -.04, 1.6), 90), "tete", "cil")
# oreilles à l'horizontale, creuses
eo, ed = A(.225, .03, 1.50), A(.29, .05, .045)
def fo(p):
    q = (p - eo) @ base(ed, A(0, -.62, .78)); t = np.clip(q[..., 0] / .40, -.25, 1.3); pr = np.clip(1.0 - np.abs((t - .36) / .66) ** 2.3, .0, 1) ** .72; l = .118 * pr + .004; return np.maximum((np.hypot(q[..., 2] / l, (q[..., 1] + .035 + .05 * t * t) / (.060 * pr + .008)) - 1) * (.045 * pr + .006), np.abs(q[..., 0] - .18) - .24)
ore = S(.014, fo, ell(tuple(eo + ed * .52 + A(0, -.052, .062)), (.135, .062, .062), base(ed, A(0, -.62, .78))))
P.piece2("oreille", mailler(ore, (.14, -.16, 1.34), (.72, .24, 1.76), 460), (["tete", "oreille_{c}"], .05), lambda p, n, L: mel(mel(L["poil"], L["poil2"], ss(.36, .52, np.abs(p[:, 0]))), mel(L["creme"], L["rose"], ss(.45, .28, np.abs(p[:, 0])) * .7), ss(.35, .6, -n[:, 1] * .7 + n[:, 2] * .55) * ss(.25, .3, np.abs(p[:, 0]))))
cr_ = U(.020, *[courbe([o, (o[0] + d[0] * .45 + b[0], o[1] + d[1] * .45 + b[1], o[2] + d[2] * .45 + b[2]), (o[0] + d[0], o[1] + d[1], o[2] + d[2])], [.080, .066, .007], ((1, 0, 0), 1.1)) for o, d, b in (
    ((.0, .02, 1.665), (.03, .07, .13), (0, -.04, .03)), ((0, .12, 1.63), (-.03, .19, .08), (0, .0, .05)), ((0, .21, 1.54), (.03, .21, -.02), (0, .01, .05)), ((0, .255, 1.42), (-.03, .17, -.10), (0, .03, .03)), ((0, .24, 1.30), (.03, .13, -.16), (0, .05, .02)))])
meches_ = U(.006, *[courbe([o, tuple(A(*o) + A(*d) * .5 + A(*b)), tuple(A(*o) + A(*d))], [.060, .052, .005]) for o, d, b in (((.02, -.05, 1.655), (.115, -.265, -.055), (.02, -.02, .085)), ((-.03, -.05, 1.655), (-.10, -.24, -.01), (-.02, -.02, .085)), ((.0, -.03, 1.665), (.01, -.23, .085), (0, .01, .075)), ((.045, .0, 1.66), (.15, -.10, .08), (.01, 0, .06)))])
P.piece("houppe", mailler(meches_, (-.24, -.38, 1.50), (.26, .10, 1.88), 520), "tete", lambda p, n, L: mel(mel(L["creme"], L["poil"], ss(-.12, -.30, p[:, 1]) * .6), L["poil2"], ss(-.1, .8, flot(p, (0, .9, .2), 50, .12, 3)) * .5))
P.piece("criniere", mailler(cr_, (-.2, -.16, 1.05), (.2, .50, 1.88), 620), "tete", lambda p, n, L: mel(L["creme"], L["poil2"], ss(-.1, .8, flot(p, (0, .8, .4), 50, .12, 3)) * .5))
# --- bois immenses
B0 = [(.105, .02, 1.60), (.185, .085, 1.76), (.36, .13, 1.90), (.56, .10, 2.06), (.655, .0, 2.26), (.62, -.10, 2.44)]
BR = [([(.135, .04, 1.67), (.165, -.10, 1.745), (.150, -.225, 1.90)], [.047, .037, .010]), ([(.30, .115, 1.86), (.275, .03, 2.02), (.215, -.035, 2.20)], [.047, .038, .010]), ([(.50, .115, 2.00), (.455, .19, 2.17), (.375, .22, 2.35)], [.045, .035, .010]), ([(.585, .07, 2.10), (.735, .10, 2.17), (.84, .06, 2.32)], [.045, .034, .009]), ([(.64, -.03, 2.32), (.755, -.08, 2.40), (.80, -.12, 2.52)], [.033, .026, .008])]
fb = U(.028, courbe(B0, [.074, .070, .062, .053, .040, .010]), *[courbe(a, b) for a, b in BR], ell((.105, .015, 1.605), (.082, .080, .045)))
bois = lambda p: fb(p) + .0045 * np.sin(p[..., 0] * 95 + p[..., 2] * 30 + 2 * np.sin(p[..., 2] * 21) + p[..., 1] * 60)
def p_bois(p, n, L): x = np.abs(p[:, 0]); r = np.sin(x * 95 + p[:, 2] * 30 + 2 * np.sin(p[:, 2] * 21) + p[:, 1] * 60); h = np.clip(np.hypot(x, p[:, 2] - 1.6) / .95, 0, 1); c = mel(mel(L["bois2"], L["bois"], ss(0, .3, h)), L["bois3"], ss(.45, 1.0, h) * .9); c = mel(c, L["bois2"], ss(.35, .95, r) * .5); return mel(c, L["mousse"], ss(.1, .5, n[:, 2] + .5 * bruit(p, 24, 3)) * ss(1.80, 1.66, p[:, 2]))
P.piece2("bois", mailler(bois, (.0, -.29, 1.52), (.94, .33, 2.62), 1750, pas=.0095), "tete", p_bois, mat=.2, dens=.85, occ=.7)
g = np.random.default_rng(7); fl = []
def pousse(o, d, k, L, ec=55):
    """Bouquet de k feuilles autour de la direction d."""
    d = norm(A(*d)); a = norm(np.cross(d, A(.3, .2, 1))); b = np.cross(d, a)
    for i in range(k): t = PI2 * i / k + g.random(); e = np.radians(ec * (.55 + .5 * g.random())) if k > 1 else 0; v = d * np.cos(e) + (a * np.cos(t) + b * np.sin(t)) * np.sin(e); fl.append(feuille(tuple(A(*o) - v * .01), v, d + A(0, -.35, .5), L * (.85 + .3 * g.random()), 1.15, courbe_=.2, pas=.36, plie=.22))
pousse((.62, -.10, 2.44), (-.1, -.4, .9), 3, .24); pousse((.150, -.225, 1.90), (-.1, -.4, .9), 2, .20); pousse((.215, -.035, 2.20), (-.3, -.3, .9), 3, .22); pousse((.375, .22, 2.35), (-.4, .2, .9), 3, .23); pousse((.84, .06, 2.32), (.5, -.1, .85), 3, .23); pousse((.80, -.12, 2.52), (.35, -.35, .85), 2, .19)
for o, d in (((.45, .13, 1.99), (.1, -.7, .5)), ((.58, .09, 2.10), (.3, .8, .4)), ((.25, .02, 2.06), (.7, -.4, .5)), ((.655, .01, 2.24), (-.8, .2, .5))): pousse(o, d, 1, .17)
P.piece2("feuilles", colle(*fl), "tete", lambda p, n, L, q: mel(mel(L["lum"] * .82, L["lum"], ss(0, .16, q[:, 2])), L["lum2"], np.maximum(nervures(q, 6, .05), ss(.35, .0, q[:, 1]) * .5)), lumi=lambda p, n, L, q: .72 + .28 * nervures(q, 6, .05), occ=.25, dens=.8)
# --- corps : poitrail fier, taille fine, cuisses de cerf
cp = corps(P, ((0, .02, .70), (.195, .17, .19)), ((0, -.005, .93), (.225, .185, .165)), bras=(.080, .068, .062), jambes=(.118, .060, .050), k=.06, plus=(miroir(ell((.125, .02, .53), (.105, .125, .13))),))
def p_corps(p, n, L): x, y, z = np.abs(p[:, 0]), p[:, 1], p[:, 2]; c = mel(L["poil"], L["poil2"], ss(-.05, .2, y) * .5); c = mel(c, c * .80, meche(p, n, L, (0, .15, -1)) * .5); c = mel(c, L["creme"], ss(.02, -.08, y) * ss(.16, .10, x) * ss(.55, .62, z)); return mel(c, L["sombre"], ss(.40, .28, z) + ss(.40, .47, x) * (z < .75))
P.piece("corps", mailler(cp, (-.58, -.27, .04), (.58, .30, 1.18), 1700), OS_CORPS, p_corps)
# collerette de grandes mèches
def coll():
    f = [ell((0, .0, 1.075), (.205, .185, .085)), cone((0, .0, 1.08), (0, .0, 1.26), .165, .13)]
    for a, r, l, zz in [(a, .15, .20, 1.10) for a in np.linspace(-150, 150, 8)] + [(a, .12, .26, 1.06) for a in (-42, 0, 42)] + [(-20, .10, .33, 1.02), (20, .10, .33, 1.02)]:
        t = np.radians(a); d = A(np.sin(t), -np.cos(t), 0); o = A(0, 0, zz) + d * r; f.append(courbe([tuple(o), tuple(o + d * (.085 + .04 * (zz < 1.05)) + A(0, 0, -l * .45)), tuple(o + d * .075 + A(0, 0, -l))], [.062, .052, .006]))
    return U(.010, *f)
P.piece("collerette", mailler(coll(), (-.34, -.34, .64), (.34, .30, 1.34), 1500), "torse", lambda p, n, L: mel(mel(L["creme"], L["poil"], ss(1.02, .74, p[:, 2]) * .55), L["poil2"], ss(.1, .8, flot(p, (0, 0, 1), 46, .10, 9)) * .42))
# fermoir de sève
P.piece("fermoir", mailler(ell(tuple(sur(coll(), 0, .985, .012)), (.050, .036, .064)), sur(coll(), 0, .985) - .1, sur(coll(), 0, .985) + .1, 130), "torse", lambda p, n, L: mel(L["or_"], np.clip(L["or_"] * 1.3 + .1, 0, 1), ss(.95, 1.02, p[:, 2])), mat=1.0, lumi=.8, occ=.2)
P.piece("serti", mailler(tore(tuple(sur(coll(), 0, .985, .004)), .058, .016, (0, -1, .1), 1), sur(coll(), 0, .985) - .1, sur(coll(), 0, .985) + .1, 220), "torse", "bois", mat=.4)
# --- cape de lierre : drapé et tuiles de feuilles
def cape(X):
    u, v = X[:, 0], X[:, 1]; a = u * (1.42 - .22 * v); r = .215 + .05 * v + .15 * np.clip(v, 0, 2) ** 2.2 + .035 * v * np.cos(u * 11); z = 1.11 - .80 * v + .05 * np.abs(u) ** 2 * v; ep_ = 1 + .10 * np.sin(np.pi * np.clip(v * 2.6, 0, 1)); return np.stack([np.sin(a) * r * 1.15 * ep_, np.cos(a) * r * .95 + .03 + .10 * v, z], 1)
bas_ = [(x, 1.0 + .07 * np.cos(x * 9.5) - .10 * abs(x)) for x in np.linspace(1.0, -1.0, 13)]
P_cape = lambda V: (lambda t: [("torse", 1 - ss(0, .28, t)), ("extra_1", ss(0, .28, t) * (1 - ss(.35, .85, t))), ("extra_2", ss(.35, .85, t))])(np.clip((1.11 - V[:, 2]) / .80, 0, 1))
P.piece("cape", voile(contour_lisse([(-1.0, 0, 0), (0, -.03), (1.0, 0, 0)] + bas_, 3), cape, ep=.013, bord=.06, pas=.21), P_cape, lambda p, n, L, q: mel(mel(L["lierre"], L["lierre2"], ss(.2, 1, q[:, 1]) * .6 + .25 * (.5 + .5 * np.sin(q[:, 0] * 22))), L["poil2"] * .7, (1 - q[:, 3]) * .0) * np.where(q[:, 3:] > .5, 1, .62), mat=.1)
tl = []
for r_, (v, m) in enumerate([(.86, 8), (.62, 7), (.38, 7), (.16, 6), (.0, 6)]):
    for i in range(m):
        u = (i - (m - 1) / 2) / ((m - 1) / 2) * (.93 if m % 2 else .88); h = 1e-3; X = np.array([[u, v], [u, v + h], [u + h, v]]); M = cape(X); d, w = norm(M[1] - M[0]), norm(M[2] - M[0]); n_ = np.cross(w, d); n_ = n_ if n_[1] * np.cos(u * 1.2) + n_[0] * np.sin(u * 1.2) > 0 else -n_
        tl.append(feuille(tuple(M[0] + n_ * .014 - d * .03), d + n_ * (.12 + .22 * g.random()) + w * g.normal() * .28, n_ + w * g.normal() * .2, .20 + .07 * g.random(), .95, C=LIERRE, courbe_=.28, plie=.12, pas=.42, pb=.34)); tl[-1][3][:, 3] += r_ * 2 + (g.random() < .4) * 20   # attr 3 : rangée, une sur trois est veinée de lumière
def p_lierre(p, n, L, q): r = (q[:, 3] % 20) // 2; dv = (q[:, 3] % 2) > .5; c = mel(L["lierre"], L["lierre3"], ss(.1, .9, q[:, 1]) * .55 + .09 * r); c = mel(c, L["lierre2"], ss(.10, .0, q[:, 2]) * .6 + ss(.3, 0, q[:, 1]) * .5); c = np.where(dv[:, None], c, c * .6); return mel(c, mel(L["lierre3"], L["lum"], q[:, 3] >= 20), nervures(q, 5, .05) * (.6 + .4 * (q[:, 3] >= 20)) * dv)
P.piece("tuiles", colle(*tl), P_cape, p_lierre, lumi=lambda p, n, L, q: nervures(q, 5, .05) * (q[:, 3] >= 20) * ((q[:, 3] % 2) > .5) * .85, mat=.15, occ=.8)
# --- pagne de feuilles longues, ceinture de lianes
cein = coquille(cp, .034, lambda p: np.abs(p[..., 2] - .655 - .02 * np.sin(np.arctan2(p[..., 0], -p[..., 1]) * 3)) - .026, .012)
P.piece("ceinture", mailler(cein, (-.3, -.28, .56), (.3, .3, .76), 330), ["bassin", "torse"], lambda p, n, L: mel(L["bois"], L["bois3"], ss(.2, .9, np.sin(np.arctan2(p[:, 0], -p[:, 1]) * 22 + p[:, 2] * 150))), mat=.2)
pg = []
for a, l in [(a, .27) for a in (-150, -105, -66, 66, 105, 150)] + [(-24, .31), (24, .31), (0, .36), (180, .22)]:
    t = np.radians(a); d = A(np.sin(t), -np.cos(t), 0); o = A(d[0] * .185, d[1] * .165 + .01, .665); pg.append(feuille(tuple(o), A(0, 0, -1) + d * .34, d, l, .78, courbe_=.10, plie=.14, pas=.3)); pg[-1][3][:, 3] += 2 * (a == 0)
P.piece("pagne", colle(*pg), (["bassin", "cuisse_g", "cuisse_d"], .07), lambda p, n, L, q: mel(mel(mel(L["lierre2"], L["lierre"], ss(.1, .8, q[:, 1])), L["lierre3"], nervures(q, 6, .035) * .8), L["or_"], (q[:, 3] >= 2) * ss(.07, .03, q[:, 2])) * np.where((q[:, 3:] % 2) > .5, 1, .6), mat=.15)
# --- bras : brassards d'écorce, mains
M, E_ = A(*P.J["poignet"]), A(*P.J["coude"]); u_ = P.J["u"]
br = cone(tuple(M - u_ * .155), tuple(M - u_ * .01), .072, .088)
P.piece2("brassard", mailler(lambda p: br(p) + .009 * np.sin(((p - M) @ u_) * 40 + 6 * np.arctan2(p[..., 1], p[..., 2])) , M - .26, M + .16, 250), "avant_bras_{c}", lambda p, n, L: mel(L["bois"], L["bois2"], ss(.1, .8, np.sin(((p * np.where(p[:, :1] < 0, A(-1, 1, 1), 1) - M) @ u_) * 75 + 1.5 * np.sin(p[:, 1] * 30)))), mat=.2)
f_, b_, h_ = poing(P, .112, gros=1.05); P.piece2("main", mailler(f_, b_, h_, 660), "main_{c}", lambda p, n, L: mel(L["sombre"], L["sombre"] * 1.5, ss(-.4, 1, n[:, 2]) * .7), mat=.2)
fb2 = [feuille(tuple(M - u_ * .10 + A(.05, a, .055)), (.35, a * 9, .55), (.6, a * 3, .5), .15, 1.0, pas=.36) for a in (-.045, .045)]; P.piece2("brin", colle(*fb2), "avant_bras_{c}", lambda p, n, L, q: mel(L["lierre3"], L["lierre"], ss(.4, 0, q[:, 1])), mat=.1)
# épaule moussue, à gauche seulement, et ses champignons
E0 = A(*P.J["epaule"]); P.piece("mousse", mailler(lambda p: ell(tuple(E0 + A(.02, .01, .045)), (.128, .125, .078))(p) + .008 * np.sin(p[..., 0] * 70) * np.sin(p[..., 1] * 66 + p[..., 2] * 60), E0 - .17, E0 + .19, 240), (["torse", "bras_g"], .05), lambda p, n, L: mel(L["mousse"] * .62, L["mousse"] * 1.1, ss(-.5, .9, n[:, 2] + .6 * bruit(p, 60, 4))))
for dx, dy, h, r in ((.0, -.05, .085, .052), (.065, .02, .06, .038), (-.02, .06, .05, .032)):
    o = E0 + A(dx + .02, dy, .10); P.piece("pied_ch", tube([tuple(o), tuple(o + A(.006, 0, h * .6)), tuple(o + A(.012, 0, h))], [.017, .013, .012], 6, 2), "bras_g", "creme", occ=.6); P.piece("chapeau", tour([(0, -.35 * r), (.9 * r, -.30 * r), (r, 0), (.75 * r, .5 * r), (.35 * r, .78 * r), (0, .85 * r)], 9, o + A(.012, 0, h), rot(0, 14, 0)), "bras_g", lambda p, n, L: mel(L["lum2"], L["lum"], ss(.3, -.4, n[:, 2])), lumi=.8, occ=.2, mat=.6)
# --- pattes : canon fin, fanon, sabot fendu
C = A(*P.J["cheville"])
def sabot(s): return I(.012, U(.012, cone((C[0] + s * .034, .02, .10), (C[0] + s * .045, -.045, .030), .042, .058), ell((C[0] + s * .040, -.095, .026), (.046, .062, .034))), plan((0, 0, .004), (0, 0, -1)))
P.piece2("sabot", mailler(lambda p: np.minimum(sabot(1)(p), sabot(-1)(p)), (.01, -.18, -.02), (.27, .13, .18), 380), "pied_{c}", lambda p, n, L: mel(mel(L["sabot"], L["sabot"] * 1.9, ss(-.02, -.15, p[:, 1]) * .5), L["lum"], ss(.007, .003, np.abs(p[:, 2] - .066)) * .9), lumi=lambda p, n, L: ss(.007, .003, np.abs(p[:, 2] - .066)) * .8, mat=.75)
fan = U(.015, *[courbe([tuple(C + A(np.sin(t) * .02, np.cos(t) * -.02, .085)), tuple(C + A(np.sin(t) * .068, -np.cos(t) * .068, .045)), tuple(C + A(np.sin(t) * .088, -np.cos(t) * .088, -.022))], [.040, .034, .006]) for t in np.linspace(0, PI2, 7, endpoint=False)])
P.piece2("fanon", mailler(fan, C - .15, C + .16, 380), (["jambe_{c}", "pied_{c}"], .05), lambda p, n, L: mel(L["creme"], L["poil"], ss(.16, .22, p[:, 2])))
# --- lance de bois vivant
O = P.p_arme; X = lambda x, y, z: tuple(O + A(x, y, z))
def brin(ph, r, z0=-.66, z1=.70, n=13): return courbe([X(np.cos(ph + 9 * t) * r * (.6 + .8 * t), np.sin(ph + 9 * t) * r * (.6 + .8 * t), z0 + (z1 - z0) * t) for t in np.linspace(0, 1, n)], [.012] + [.024] * (n - 2) + [.022])
griffe = [courbe([X(np.cos(a) * .03, np.sin(a) * .012, .64), X(np.cos(a) * .125, np.sin(a) * .03, .745), X(np.cos(a) * .105, np.sin(a) * .02, .88), X(np.cos(a) * .15, 0, .955)], [.030, .024, .017, .004]) for a in (0, np.pi)]
P.piece("lance", mailler(U(.010, brin(0, .017), brin(np.pi, .017), *griffe), X(-.2, -.08, -.70), X(.2, .08, .99), 1450, pas=.0085), "arme", lambda p, n, L: mel(mel(L["bois"], L["bois2"], ss(.2, .9, np.sin((p - O)[:, 2] * 60 + np.arctan2((p - O)[:, 1], (p - O)[:, 0]) * 2))), L["bois3"], ss(.75, .95, (p - O)[:, 2]) * .8), mat=.25, dens=.85)
LAME = contour_lisse([(0, 0, 0), (.24, .22), (.30, .42), (.17, .74), (0, 1.0, 0), (-.17, .74), (-.30, .42), (-.24, .22)], 5)
P.piece("lame", voile(LAME, lambda q: O + A(0, 0, .69) + np.stack([q[:, 0] * .40, 0 * q[:, 0], q[:, 1] * .43], 1), ep=.010, bord=.2, pas=.19, arete=lambda q: .030 * np.exp(-(q[:, 0] / .10) ** 2) * np.sin(np.pi * np.clip(q[:, 1], 0, 1)) ** .6), "arme", lambda p, n, L, q: mel(mel(L["lum"], L["lum2"], ss(.12, .02, np.abs(q[:, 0]))), L["lum2"], ss(.05, .0, q[:, 2])), lumi=.9, mat=.9, occ=.15)
fl2 = [feuille(X(np.cos(a) * .02, np.sin(a) * .02, z), (np.cos(a), np.sin(a), .55), (0, 0, 1), l, 1.1, pas=.36) for a, z, l in ((.4, .55, .15), (2.8, .50, .13), (4.6, .58, .13), (1.8, -.30, .10), (5.2, -.36, .10))]; P.piece("feuilles_l", colle(*fl2), "arme", lambda p, n, L, q: mel(L["lierre3"], L["lierre"], ss(.5, 0, q[:, 1])), mat=.1)
P.piece("lien", mailler(U(.004, *[tore(X(0, 0, .60 + .024 * i), .040, .013, (.1, 0, 1)) for i in range(3)]), X(-.08, -.08, .56), X(.08, .08, .70), 260), "arme", "or_", mat=.8)
P.ressorts = ["oreille_g", "oreille_d", "extra_1", "extra_2"]

an = AnimL(P, dict(main_d=(-.40, -.20, .80), main_g=(.36, -.10, .66), arme=(10, 0, 14), torse=(-2, 0, -8), tete=(-7, 0, 7), pied_g=(.01, -.04, 0, 0, 10), pied_d=(-.01, .05, 0, 0, 14)), coude=(.75, .5, -.6))
TC = .46; an.course(T=TC, foulee=.66, appui=.31, haut=.21, rebond=.06, penche=13, roulis=4, lacet=10, bassin=-.07, plus={"arme": som(lambda t: A(38, 0, -4), onde((4, 0, 3), TC / 2)), "main_d": A(.02, .02, -.06), "main_g": lambda t: A(.04, .17 * np.sin(PI2 * t / TC + .6), .05), "extra_1": lambda t: A(-20 + 8 * np.sin(PI2 * t / (TC / 2)), 0, 7 * np.sin(PI2 * t / TC)), "extra_2": lambda t: A(-16 + 12 * np.sin(PI2 * t / (TC / 2) - 1), 0, 9 * np.sin(PI2 * t / TC - 1))})
# tir : la lance part en avant, trois traits quittent la lame
an.clip("tir", .54, {"main_d": som(cles((0, (-.02, .10, .06)), (.03, (-.02, .13, .07)), (.075, (.17, -.27, .16)), (.22, (.16, -.24, .15)), (.54, (0, 0, 0))), ressort(.08, (0, .05, .01), 5, 8)), "arme": som(cles((0, (52, 0, -10)), (.03, (62, 0, -12)), (.075, (66, 0, -14)), (.26, (62, 0, -14)), (.54, (0, 0, 0))), ressort(.08, (-6, 0, 0), 6, 9)), "torse": cles((0, (-6, 0, -14)), (.03, (-8, 0, -18)), (.08, (13, 0, 20)), (.24, (10, 0, 17)), (.54, (0, 0, 0))), "tete": cles((0, (4, 0, 10)), (.035, (6, 0, 14)), (.09, (-10, 0, -14)), (.26, (-7, 0, -12)), (.54, (0, 0, 0))),
    "main_g": cles((0, (0, -.08, .10)), (.08, (.10, .16, .06)), (.26, (.08, .12, .05)), (.54, (0, 0, 0))), "sourcil": cles((0, (-.006, 12, 0)), (.25, (-.006, 12, 0)), (.54, (0, 0, 0))), "oreille": ressort(.07, (24, 0, 0), 4, 6), "extra_1": ressort(.07, (-20, 0, 0), 4, 6), "extra_2": ressort(.09, (-24, 0, 0), 4, 5)})
# Racines : il lève la lance à deux mains, la plante, la terre répond
an.clip("super", .90, {"bassin": cles((0, (0,) * 6), (.20, (0, .03, .03, -7, 0, 0)), (.33, (0, -.05, -.15, 14, 0, 0)), (.60, (0, -.04, -.14, 12, 0, 0)), (.90, (0,) * 6)), "torse": cles((0, (0, 0, 0)), (.20, (-20, 0, 6)), (.33, (24, 0, 8)), (.60, (20, 0, 8)), (.90, (0, 0, 0))), "tete": cles((0, (0, 0, 0)), (.20, (-14, 0, 0)), (.34, (4, 0, 0)), (.46, (-14, 0, 0)), (.62, (-12, 0, 0)), (.90, (0, 0, 0))),
    "main_d": cles((0, (0, 0, 0)), (.20, (.24, -.06, .48)), (.31, (.30, -.22, .0)), (.60, (.30, -.22, .0)), (.90, (0, 0, 0))), "main_g": cles((0, (0, 0, 0)), (.20, (-.30, -.18, .66)), (.31, (-.30, -.30, .24)), (.60, (-.30, -.30, .24)), (.90, (0, 0, 0))), "arme": cles((0, (0, 0, 0)), (.12, (-20, 0, -14)), (.20, (-14, 0, -14)), (.31, (-40, 0, -14)), (.60, (-38, 0, -14)), (.90, (0, 0, 0))), "pied_g": cles((0, (0,) * 5), (.18, (.02, -.12, .14, -10, 0)), (.31, (.03, -.16, 0, 0, 0)), (.62, (.03, -.16, 0, 0, 0)), (.76, (.01, -.06, .05, 10, 0)), (.90, (0,) * 5)),
    "machoire": cles((0, 0), (.20, 8), (.33, 22), (.55, 14), (.90, 0)), "sourcil": cles((0, (0, 0, 0)), (.3, (-.012, 14, 0)), (.6, (-.012, 14, 0)), (.90, (0, 0, 0))), "oreille": cles((0, (0, 0, 0)), (.2, (-20, 0, 0)), (.35, (34, 0, 0)), (.90, (0, 0, 0))), "extra_1": cles((0, (0, 0, 0)), (.2, (-20, 0, 0)), (.32, (-60, 0, 0)), (.5, (-34, 0, 0)), (.90, (0, 0, 0))), "extra_2": cles((0, (0, 0, 0)), (.34, (-40, 0, 0)), (.55, (-30, 0, 0)), (.90, (0, 0, 0))), "queue": ressort(.31, (30, 0, 0), 4, 6), "*etire": cles((0, 1), (.2, 1.05), (.33, .91), (.47, 1.03), (.7, 1))})
gestes_base(an, 1.0, attente=3.0, leve=(-.38, -.12, 1.42), plus={"attente": {"extra_1": onde((3, 0, 3), 1.5, .3), "extra_2": onde((4, 0, 4), 1.5, .45)}, "victoire": {"=arme": A(-6, 0, 10), "tete": cles((0, (6, 0, 0)), (1.5, (6, 0, 0)))}, "defaite": {"=arme": A(26, 0, 16)}, "menu": {"main_g": cles((0, (0, 0, 0)), (1.0, (0, 0, 0)), (1.5, (-.14, -.26, .44)), (2.3, (-.13, -.28, .46)), (2.8, (0, 0, 0)), (4.2, (0, 0, 0))), "poing_g": cles((0, (0, 0, 0)), (1.0, (0, 0, 0)), (1.5, (-50, 0, 0)), (2.3, (-56, 0, 0)), (2.8, (0, 0, 0)), (4.2, (0, 0, 0)))}})
# émote « le brame de printemps » : pas de cerf, sabot qui gratte, grand salut des bois
Te = 2.4; s_ = lambda k, d=0.0: (lambda t: np.sin(PI2 * (k * t / Te - d)))
an.clip("emote", Te, {"bassin": lambda t: A(.05 * s_(1)(t), 0, -.03 + .03 * np.cos(PI2 * 4 * t / Te), 0, 6 * s_(1)(t), 8 * s_(1)(t)), "torse": cles((0, (-6, 0, 0)), (.3, (4, -6, -12)), (.6, (-6, 0, -8)), (.9, (4, 6, 12)), (1.2, (-10, 0, 8)), (1.5, (26, 0, 0)), (1.72, (28, 0, 0)), (2.1, (-12, 0, 0)), (Te, (-6, 0, 0))), "tete": cles((0, (-4, 0, 0)), (.3, (7, -10, -8)), (.6, (-6, -4, 0)), (.9, (7, 10, 8)), (1.2, (-14, 0, 0)), (1.5, (20, 0, 0)), (1.64, (14, 9, 0)), (1.78, (18, -9, 0)), (2.1, (-20, 0, 0)), (Te, (-4, 0, 0))),
    "main_d": cles((0, (0, 0, .06)), (.3, (-.03, 0, .0)), (.6, (0, 0, .10)), (.9, (.03, 0, .0)), (1.2, (-.04, .02, .14)), (1.5, (-.14, .06, .02)), (1.78, (-.14, .06, .02)), (2.1, (-.04, -.02, .26)), (Te, (0, 0, .06))), "arme": cles((0, (-6, 0, 0)), (.3, (-10, -10, 0)), (.6, (-6, 0, 0)), (.9, (-10, 10, 0)), (1.2, (-6, 0, 0)), (1.5, (8, -16, 0)), (1.78, (8, -16, 0)), (2.1, (-14, 0, 0)), (Te, (-6, 0, 0))), "main_g": cles((0, (.02, -.06, .20)), (.3, (.08, .02, .06)), (.6, (.02, -.08, .26)), (.9, (-.02, -.12, .10)), (1.2, (.10, 0, .34)), (1.5, (-.16, -.20, .10)), (1.78, (-.16, -.20, .10)), (2.1, (.16, .02, .50)), (Te, (.02, -.06, .20))),
    "pied_g": lambda t: A(.01, -.10 * max(0, s_(2)(t)) * (t < 1.2), .15 * max(0, s_(2)(t)) * (t < 1.2), 20 * max(0, s_(2)(t)) * (t < 1.2), 0), "pied_d": lambda t: A(-.01, -.10 * max(0, -s_(2)(t)) * (t < 1.2), .15 * max(0, -s_(2)(t)) * (t < 1.2), 20 * max(0, -s_(2)(t)) * (t < 1.2), 0) + (A(0, .10 * np.sin(PI2 * (t - 1.25) / .3), .03 + .03 * np.cos(PI2 * (t - 1.25) / .3), 18, 0) if 1.25 < t < 1.85 else 0) , "machoire": cles((0, 4), (1.2, 4), (1.6, 0), (2.0, 24), (2.2, 22), (Te, 4)), "paupiere": cles((0, (.2, .2)), (1.2, (.2, .2)), (1.5, (.8, .8)), (1.8, (.8, .8)), (2.1, (.1, .1)), (Te, (.2, .2))),
    "oreille": lambda t: A(14 * s_(4, .2)(t), 0, 10 * s_(2, .1)(t)), "queue": lambda t: A(-10, 0, 26 * s_(4)(t)), "extra_1": lambda t: A(-12 + 8 * s_(4, .2)(t), 0, -14 * s_(1, .1)(t)), "extra_2": lambda t: A(-8 + 9 * s_(4, .3)(t), 0, -16 * s_(1, .2)(t))}, True)
haut = [("tete", (m * x, y, z), r, 0) for m in (1, -1) for x, y, z, r in ((.62, -.13, 2.50, .24), (.15, -.25, 1.95, .19), (.21, -.05, 2.26, .19), (.37, .23, 2.41, .20), (.86, .05, 2.38, .20))]
if __name__ == "__main__": livrer_l(P, an, halos=haut + [("arme", O + A(0, 0, .88), .34, 0), ("torse", sur(coll(), 0, .985, .02), .13, 1)], couleurs=[["48f09a", "ffb020"], ["ffa030", "ffd040"], ["f060e0", "70e0ff"]], force=.95, rythme=1.9)
