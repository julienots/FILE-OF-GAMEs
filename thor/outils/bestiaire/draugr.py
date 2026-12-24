"""1. DRAUGR : noyé mort-vivant. Corps MakeHuman décharné, côtes à nu sous une cotte déchirée, casque rouillé, cheveux trempés, hache barbue."""
from humain import *
H = 1.95; S = 2048
c = charger(dict(gender=1., age=.80, muscle=.40, weight=.06, proportions=.35, height=.6), {"head/head-rectangular": .5, "head/head-fat-decr": .9, "head/head-age-incr": .7, "cheek/cheek-bones-incr": 1., "cheek/cheek-inner-decr": 1., "cheek/cheek-volume-decr": 1., "chin/chin-bones-incr": .6, "nose/nose-scale-horiz-decr": .4, "nose/nose-hump-incr": .5, "nose/nose-volume-decr": .8, "mouth/mouth-upperlip-volume-decr": .8, "mouth/mouth-lowerlip-volume-decr": .8, "stomach/stomach-tone-decr": 1., "neck/neck-scale-horiz-decr": .5, "armslegs/hand-fingers-length-incr": .7, "torso/torso-scale-depth-decr": .3, "eyes/eye-push1-in": .6}, H)
o = squelette(c); hd = c["head"]; mb = membres(o, c=c, H=H); e = c["oeil"]; rng = np.random.default_rng(4)
BRAS = [hd["bras_g"], hd["avant_g"], hd["main_g"], hd["doigtsa_g"], c["tail"]["doigtsb_g"]]; JAM = [hd["cuisse_g"], hd["tibia_g"], hd["pied_g"]]
# --- chair sculptée
hi = quads(c["corps"], 2); V0 = hi.V.copy(); N = hi.normales(); Wh = transport(V0, c["V"], c["W"], 3); ix = {n: i for i, n in enumerate(c["noms"])}; w = lambda *n: Wh[:, [ix[x] for x in n]].sum(1); x, y, z = V0.T; ax = np.abs(x); D = np.zeros(len(V0)); tronc = w("dos1", "dos2", "dos3", "bassin")
ang = np.arctan2(ax, z - .02); cote = ((y - 1.10) + .085 * np.cos(ang) * 1.0 + .02) / .034; zr = sm(1.12, 1.18, y) * sm(1.47, 1.40, y) * sm(.012, .035, ax) * tronc * sm(3.0, 2.5, ang); rib = np.cos(cote * 2 * np.pi); D += zr * (.0062 * np.sign(rib) * np.abs(rib) ** .6 - .0035)
D -= .040 * np.exp(-((y - 1.13) / .085) ** 2) * sm(.02, .09, z) * tronc * sm(.17, .05, ax) # ventre avalé
D += .008 * np.exp(-(x / .012) ** 2) * (.5 + .5 * np.cos(y / .036 * 2 * np.pi)) * sm(0, -.04, z) * sm(1.0, 1.05, y) * sm(1.66, 1.6, y) * (tronc + w("cou")) # vertèbres
D += (fbm(V0, 26, 4, 2) - .5) * .010 * (1 - .75 * w("tete", "machoire")) + (fbm(V0, 90, 3, 5) - .5) * .0030
tb, db = abscisse(c, V0, BRAS); tj, dj = abscisse(c, V0, JAM); D -= .006 * (np.exp(-((tb - .5) / .22) ** 2) + np.exp(-((tb - 1.45) / .25) ** 2)) * w("bras_g", "bras_d", "avant_g", "avant_d") + .012 * (np.exp(-((tj - .5) / .28) ** 2) + np.exp(-((tj - 1.35) / .25) ** 2)) * w("cuisse_g", "cuisse_d", "tibia_g", "tibia_d")
tend = np.sin(np.arctan2(z, ax) * 9 + y * 30) * .0016 * w("avant_g", "avant_d", "main_g", "main_d", "cou"); D += tend
hi.V = V0 + N * D[:, None]
# orbites creuses, nez rongé, plaies
Vx = np.stack([ax, y, z], 1); oc = e + [0, -.002, .012]; de = np.linalg.norm((Vx - oc) / [1.12, .95, 1.6], axis=1); face = sm(.05, .09, z) * w("tete", "machoire")
hi.V[:, 2] += face * (.007 * np.exp(-((y - e[1] - .021) / .008) ** 2) * sm(.062, .03, ax) - .006 * np.exp(-(de / .030) ** 2)) # arcade, orbite enfoncée
for q, rr, k in (((.052, 1.668, .115), .022, .0145), ((.050, 1.640, .108), .020, .010), ((.068, 1.735, .11), .022, .008)): hi.V[:, 0] -= np.sign(x) * k * np.exp(-((Vx - q) ** 2).sum(1) / rr ** 2) * w("tete", "machoire")
hi.V[:, 0] += np.sign(x) * .005 * np.exp(-((Vx - [.060, 1.690, .125]) ** 2 / [.02 ** 2, .008 ** 2, .03 ** 2]).sum(1)) # pommette
nez = np.linalg.norm((Vx - [0, 1.679, .188]) / [.0125, .019, .021], axis=1); boue = np.stack([np.where(x > 0, .038, .029) - ax, .0125 - np.abs(y - 1.6485 + .10 * np.maximum(0, x - .015))], 1).min(1) + (fbm(V0, 130, 3, 40) - .5) * .009; boue = np.where((z > .09) & (z > np.where(x > 0, .10, .13)), boue, -1)
plaies = [((.09, 1.31, .10), .055), ((-.20, 1.40, .05), .05), ((.19, .62, .06), .06), ((-.30, 1.36, .03), .045), ((.055, 1.655, .11), .020), ((.22, .30, .02), .05)]
pl = np.zeros(len(V0))
for p, r in plaies: d = np.linalg.norm(V0 - p, axis=1) / r + (fbm(V0, 45, 3, 9) - .5) * .9; pl = np.maximum(pl, sm(1., .72, d))
hi.V -= hi.normales() * (pl * .0075)[:, None]; hi.at = dict(plaie=pl.astype(np.float32), rib=(zr * np.clip(rib, 0, 1)).astype(np.float32), W=Wh.astype(np.float32), orb=np.exp(-(de / .026) ** 2).astype(np.float32), trou=np.maximum(np.maximum(.0195 * (1 + (fbm(V0, 90, 2, 41) - .5) * .5) - de, (1 + (fbm(V0, 160, 2, 42) - .5) * .5 - nez) * .012), boue).astype(np.float32))
# --- cotte de mailles déchirée
trou = [((.10, 1.26, .12), .105), ((-.13, 1.08, .02), .085), ((.02, 1.33, -.12), .07)]
def champ_maille(P):
    X, Y, Z = P.T; a = np.abs(X); t, d = abscisse(c, P, BRAS); f = fbm(P, 11, 4, 3) - .5; g = Y - 1.525 + .55 * np.maximum(0, .10 - a); b = np.where((a > .165) & (t > .02), (t - .62 - f * .5) * .3, -1.); q = np.maximum(np.maximum(g, .93 + f * .12 - Y), b)
    for p, r in trou: q = np.maximum(q, (r - np.linalg.norm((P - p) * [1, .8, 1], axis=1) + f * .10) * .8)
    return q
hm = hi.copie(); hm.V = V0 + N * np.minimum(D, 0)[:, None] * .3; maille = coque(hm, champ_maille, .013, 14, True, -.003); maille.V += maille.normales() * ((fbm(maille.V, 9, 2, 8) - .5) * .016)[:, None]
# --- braies en loques, bande de cuir, bottine
def champ_braies(P): X, Y, Z = P.T; f = fbm(P, 9, 4, 11) - .5; return np.maximum(np.maximum(Y - 1.0, np.where(X > 0, .53, .34) + f * .30 - Y), (.045 - np.linalg.norm(P - [.17, .74, .10], axis=1) + f * .05))
braies = coque(hm, champ_braies, .011, 10, True, -.002); q = np.abs(braies.V[:, 0]); braies.V += braies.normales() * (np.sin(braies.V[:, 1] * 62 + np.sin(braies.V[:, 0] * 40) * 2 + braies.V[:, 2] * 25) * .0045 + (fbm(braies.V, 14, 3, 4) - .5) * .014)[:, None]
def champ_botte(P): X, Y, Z = P.T; f = fbm(P, 16, 3, 12) - .5; return np.maximum(np.where(X < 0, -1, 1.), Y - .20 - f * .07)
botte = coque(hm, champ_botte, .009, 12, True, -.002)
ceint = coque(hm, lambda P: np.maximum(np.abs(P[:, 1] - 1.005 - .012 * np.sin(np.arctan2(P[:, 0], P[:, 2]))) - .026, np.where(abscisse(c, P, BRAS)[0] > .5, np.where(np.abs(P[:, 0]) > .22, 1, -1), -1)), .024, 14, True, .004)
brac = coque(hm, lambda P: np.maximum(np.maximum(1.10 - abscisse(c, P, BRAS)[0], abscisse(c, P, BRAS)[0] - 1.86), np.where((P[:, 0] < -.2) & (abscisse(c, P, BRAS)[1] < .09), -1., 1.)), .010, 6, True, .002)
# --- jupe de laine : pans déchirés
def jupe():
    n, k = 96, 26; a = np.linspace(0, 2 * np.pi, n, endpoint=False); L = .40; V = []
    for j in range(k):
        t = j / (k - 1); f = .5 + .5 * np.sin(a * 11 + np.sin(a * 3) * 1.4); r = 1 + t * .34 + (f - .5) * (.05 + .16 * t); V.append(np.stack([np.sin(a) * .158 * r, np.full(n, .995 - L * t) + .02 * np.cos(a * 5) * t, .014 + np.cos(a) * .118 * r], 1))
    V = np.concatenate(V); T = [((j * n + i), (j + 1) * n + i, (j + 1) * n + (i + 1) % n) for j in range(k - 1) for i in range(n)] + [((j * n + i), (j + 1) * n + (i + 1) % n, j * n + (i + 1) % n) for j in range(k - 1) for i in range(n)]
    m = Mail(V, np.array(T)); m = m if (m.normales()[5] @ [0, 0, 1]) > 0 else Mail(V, np.array(T)[:, ::-1])
    def ch(P): an = np.arctan2(P[:, 0], P[:, 2]); f = fbm(P * [1, .25, 1], 22, 3, 6) - .5; fente = np.minimum(np.minimum(np.abs(an - .75), np.abs(an + .9)), np.minimum(np.abs(an - 2.2), np.abs(an + 2.4))) * .15 - .012 * sm(.92, .7, P[:, 1]); return np.maximum(.66 + .10 * np.sin(an * 2.3 + 1) + f * .30 - P[:, 1], np.where(P[:, 1] < .90, -fente, -1))
    return epaissir(couper(m, ch), .006)
jup = jupe()
# --- pelisse pourrie : épaules et haut du dos
pelh = coque(hm, lambda P: np.maximum(np.maximum(1.40 + .06 * np.sin(P[:, 0] * 23) + .10 * sm(0, .1, P[:, 2]) - P[:, 1], P[:, 1] - 1.575 + .1 * np.maximum(0, .1 - np.abs(P[:, 0]))), np.where(np.abs(P[:, 0]) > .165, (abscisse(c, P, BRAS)[0] - .22) * .3, -1)), .026, 26, True, -.004)
poils = []; pn = pelh.normales(); cand = np.nonzero((pn @ [0, -.2, 0] > -.19) & (pelh.V[:, 1] < 1.56))[0]; pris = []
for i in rng.permutation(cand):
    p = pelh.V[i]
    if len(pris) > 75: break
    if pris and np.min(np.linalg.norm(np.array(pris) - p, axis=1)) < .036: continue
    pris.append(p); n = pn[i]; L = rng.uniform(.07, .13); g = norm(n * .55 + [n[0] * .2, -1.0, n[2] * .1]); r = rng.uniform(.011, .017); P = [p - n * .012, p + g * L * .45 + n * .008, p + norm(g + [0, -.5, 0]) * L]; poils.append(meche(P, [r, r * .85, 0], .5, 3, n))
# --- casque à nasal, lunette brisée côté gauche
yc = e[1] + .030
def champ_casque(P): return np.maximum(yc + .012 * sm(.0, -.1, P[:, 2]) - P[:, 1], np.where(P[:, 1] > 1.6, -1., 1.))
cas = coque(hm, champ_casque, .013, 40, True, 0); cas.V[:, 1] += sm(yc, 1.96, cas.V[:, 1]) * .018 * np.exp(-(cas.V[:, 0] / .05) ** 2); cas.V += cas.normales() * ((np.exp(-((cas.V[:, 1] - yc - .012) / .013) ** 4) + np.exp(-(cas.V[:, 0] / .013) ** 4)) * .0045 - .006 * sm(.05, .02, np.linalg.norm(cas.V - [.055, 1.86, .06], axis=1)))[:, None]
def nasal():
    zf = cas.V[np.abs(cas.V[:, 0]) < .02][:, 2].max(); P = [(0, yc + .02, zf + .002), (0, yc - .02, zf + .006), (0, yc - .058, zf + .012)]; m = prisme(np.array([(yc + .022, zf - .004), (yc + .020, zf + .006), (yc - .02, zf + .010), (yc - .056, zf + .018), (yc - .060, zf + .010), (yc - .02, zf + .001)]), .022, .25); L = [m]
    a = np.linspace(.15, 2 * np.pi - .5, 11); L.append(tube([(-e[0] - .003 + .026 * math.cos(q), e[1] + .001 + .022 * math.sin(q), e[2] + .024 - .018 * (max(0, -math.cos(q))) ) for q in a], .0046, 5)); a = np.linspace(.5, 2.2, 5); L.append(tube([(e[0] + .003 - .026 * math.cos(q), e[1] + .001 + .022 * math.sin(q), e[2] + .024 - .018 * (max(0, -math.cos(q)))) for q in a], .0046, 5)); return unir(L)
nas = nasal()
# --- cheveux et barbe trempés
hc = (0, e[1] + .02, e[2] - .085); chev = []; gch = []
CH = {"chg": np.array([(.088, 1.70, .050), (.103, 1.60, .062), (.110, 1.49, .098), (.108, 1.36, .120)]), "chd": np.array([(-.088, 1.70, .050), (-.103, 1.60, .062), (-.110, 1.49, .098), (-.108, 1.36, .120)]), "chr": np.array([(0, 1.70, -.055), (0, 1.60, -.085), (0, 1.47, -.135), (0, 1.32, -.135)])}
def meches_cheveux():
    A = np.concatenate([np.linspace(1.05, 2 * np.pi - 1.05, 32), np.linspace(1.2, 2 * np.pi - 1.2, 20) + .04]); L = []
    for i, a in enumerate(A):
        l2 = i >= 32; s_, c_ = math.sin(a), math.cos(a); r = .090 if not l2 else .097; p0 = np.array([s_ * r, yc + .012, hc[2] + c_ * (.100 if not l2 else .107)]); lon = rng.uniform(.28, .46) * (1 if not l2 else .8); av = sm(-.2, .5, c_); j_ = rng.normal(size=(3, 3)) * [.010, 0, .010]
        P = lisse_courbe([p0, p0 + [s_ * .014, -lon * .22, c_ * .010], p0 + [s_ * .026, -lon * .5, .040 * av - .030 * (1 - av)] + j_[0], p0 + [s_ * .030, -lon * .78, .062 * av - .055 * (1 - av)] + j_[1], p0 + [s_ * .022, -lon, .070 * av - .058 * (1 - av)] + j_[2] * 1.6], 7)
        R = rng.uniform(.010, .017); L.append(meche(P, [R * .8, R * 1.1, R * 1.05, R * .95, R * .75, R * .45, 0], .40, 3, (s_, 0, c_)))
    return L
chev = meches_cheveux(); barbe = []
for i in range(17):
    a = -1.05 + 2.1 * i / 16; t = c["tail"]["machoire"]; p0 = np.array([math.sin(a) * .052, t[1] + .012 + .035 * abs(math.sin(a)) ** 2, t[2] - .034 + math.cos(a) * .030]); lon = (.17 - .07 * abs(a)) * rng.uniform(.75, 1.2); R = rng.uniform(.008, .012); barbe.append(meche([p0 + [0, .008, -.008], p0 + [math.sin(a) * .012, -lon * .35, .014 * math.cos(a)], p0 + [math.sin(a) * .010 + rng.normal() * .006, -lon * .7, .012], p0 + [rng.normal() * .012, -lon, .004]], [R, R, R * .7, 0], .5, 3, (math.sin(a), 0, math.cos(a))))
dents = [objet(c, "teeth_teeth_base")[0]]
# --- hache barbue
def hache():
    man = tube([(0, y_, .008 * math.sin(y_ * 6)) for y_ in np.linspace(-.17, .62, 9)], [.017, .0165, .0155, .015, .0155, .016, .0165, .017, .016], 8); C = np.array([(.585, .020), (.600, .070), (.628, .135), (.640, .172), (.600, .196), (.545, .204), (.485, .197), (.440, .180), (.418, .158), (.470, .128), (.515, .080), (.530, .020), (.530, -.030), (.585, -.030)]); f = prisme(C, .030, .42); f.V[:, 0] *= np.interp(f.V[:, 2], [-.03, .03, .09, .2], [1.5, 1.35, .7, .22]); b = [tube([(0, y_, .008 * math.sin(y_ * 6)) for y_ in (-.055, .0, .06)], .0205, 8)]; return man, f, unir(b)
pc, pa, pe = saisie(o, "d", mb); man, fer, cuir = (placer(m, pc, pa, pe) for m in hache())
# --- basse définition
imp = np.clip(Wh[:, [ix["tete"], ix["machoire"]]].sum(1) * (V0[:, 2] > .02) * .75 + w("doigtsa_g", "doigtsb_g", "pouce_g", "doigtsa_d", "doigtsb_d", "pouce_d") * .35, 0, 1)
cache = ((champ_maille(V0) < -.035) & (champ_maille(V0 + N * .001) < -.035)) | (champ_braies(V0) < -.04) | (champ_botte(V0) < -.03) | (champ_casque(V0) < -.012)
hi.at["imp"] = imp.astype(np.float32); vis = hi.garder(~cache); vis = couper(vis, lambda P_: vis.at["trou"])
creux = [cuvette(oc * [sg, 1, 1] + [0, 0, -.004], (.22 * sg, .05, 1), .0245, .0215, .030) for sg in (1, -1)] + [cuvette((0, 1.681, .1715), (0, -.1, 1), .013, .020, .022)]; corps_b = decimer(vis, 4300, vis.at["imp"])
def fuse(L): return unir(L)
P = [("corps", corps_b, hi), ("creux", unir(creux), None), ("maille", decimer(maille, 1500), maille), ("braies", decimer(braies, 800), braies), ("botte", decimer(botte, 230), botte), ("ceinture", decimer(ceint, 260), ceint), ("brassard", decimer(brac, 220), brac), ("jupe", decimer(jup, 900), jup), ("pelisse", decimer(pelh, 420), pelh), ("poils", fuse(poils), None), ("casque", decimer(cas, 420), cas), ("nasal", nas, None), ("cheveux", fuse(chev), None), ("barbe", fuse(barbe), None), ("manche", man, None), ("fer", fer, None), ("cuir", cuir, None)]
P.append(("dents", decimer(dents[0], 420), None))
print({n: len(b) for n, b, _ in P}, sum(len(b) for _, b, _ in P))
def gros(V):
    k = sm(1.58, 1.66, V[:, 1]) * sm(.16, .13, np.abs(V[:, 0])) * sm(.3, .2, np.abs(V[:, 2])); return V + (V - [0, 1.72, .06]) * (k * .55)[:, None]
t = assembler(P, S, None, .010, .35)
# --- peinture
p, n = t.P, t.N; b1, b2, b3 = fbm(p, 7, 4, 1), fbm(p, 24, 4, 2), fbm(p, 95, 3, 3); fin = bruit(p, 620, 4)
c1 = t.est("corps"); pla, ribs, orb = attributs(p, hi, ["plaie", "rib", "orb"]); t.matiere(c1, 3, .22, (1.05, 1.12, 1.10), .4, 0, .5); t.pose(c1 * .55, "5b6664", .5); t.pose(c1 * sm(.40, .62, b1), "3f4a4c"); t.pose(c1 * sm(.52, .75, b2) * .7, "76766a"); t.pose(c1 * sm(.55, .72, fbm(p, 15, 4, 8)) * .8, "23282c"); t.pose(c1 * sm(.6, .8, fbm(p, 38, 3, 18)) * .55, "4d3a3a")
vei = craquelures(p, 13, .05, 3, .6) * sm(.35, .6, fbm(p, 6, 2, 21)); t.pose(c1 * vei * .75, "1d2733", h=.0006); t.pose(c1 * ribs * .45, "9a9a88"); t.h += c1 * ((b3 - .5) * .0022 + (fin - .5) * .0007 - (cellules(p, 210, 3)[0] < .22) * .0004)
t.pose(c1 * sm(.05, .4, pla), "2a0e0c", .28, h=-.001); t.pose(c1 * sm(.55, .8, pla + (b3 - .5) * .5), "8d8468", .55, h=.002); t.pose(c1 * sm(.03, .22, pla) * sm(.5, .2, pla), "120506", .2)
t.pose(c1 * sm(.25, .8, orb), "050505", .35); tm = np.abs(p[:, 0]); coul = c1 * sm(.012, .004, np.abs(tm - e[0] - (e[1] - p[:, 1]) * .15)) * sm(e[1] - .10, e[1] - .02, p[:, 1]) * (p[:, 1] < e[1]) * (p[:, 2] > .08); t.pose(coul * .8, "07070a", .2)
bouche = c1 * sm(.030, .012, np.linalg.norm((p - [0, c["J"]["jaw"][1][1] + .045, c["J"]["jaw"][1][2] - .012]) / [1.3, .7, 1.], axis=1)); t.pose(bouche * .75, "1a0b0b", .3); cx_ = t.est("creux"); t.pose(cx_, "060405", .5)
A = anneaux(); mm = t.est("maille"); r = tuile(A, p, n, .026); rou = fbm(p, 12, 4, 13); t.pose(mm, "3a3835", .5, .75, h=0); t.h += mm * r * .0030; t.pose(mm * sm(.42, .16, r), "060606", .9, .2); t.pose(mm * sm(.42, .62, rou) * .85, "33221a", .82, .2); t.pose(mm * sm(.56, .70, fbm(p, 34, 5, 14)) * .5, "553220", .9, 0.); t.pose(mm * sm(.72, .95, r) * sm(.55, .4, rou) * .6, "8b8a86", .35, .9)
def etoffe(m_, a, b_, ec=.0032, s_=0):
    q = np.sin(p[:, 1] * 2 * np.pi / ec) * np.sin((p[:, 0] + p[:, 2]) * 2 * np.pi / ec); f = fbm(p * [1, .35, 1], 26, 4, 15 + s_); t.pose(m_, a, .88); t.pose(m_ * sm(.4, .7, f), b_, .9); t.h += m_ * (q * .00035 + (f - .5) * .003 + (fbm(p, 130, 2, 5) - .5) * .001)
etoffe(t.est("braies"), "2c2822", "14120f"); etoffe(t.est("jupe"), "31261f", "120f0e", .0036, 3); lo = t.est("jupe", "braies"); t.pose(lo * sm(.86, .55, p[:, 1]) * sm(.35, .6, b1) * .8, "0b0d0c", .45); t.pose(lo * sm(.60, .72, b2) * .5, "4a4f3c", .9)
cu = t.est("botte", "ceinture", "cuir"); f = fbm(p, 40, 4, 16); t.pose(cu, "2a1d14", .55); t.pose(cu * sm(.4, .65, f), "120c09", .5); t.h += cu * ((craquelures(p, 95, .12, 4) * -.0009) + (f - .5) * .002); t.pose(cu * sm(.62, .8, b2) * .5, "5a4a38", .8)
def fer_(m_, g=0, r0=.40, k=.55):
    a = fbm(p, 15, 6, 30 + g); d_ = fbm(p, 80, 4, 31 + g); q = sm(.40, .58, a + (d_ - .5) * .5); t.matiere(m_, 17, .35, (.75, .72, .70), .3, 0, r0, .85); t.matiere(m_ * q, 8, .33, (.55, .47, .42), .45, .0012, .85, .15); t.pose(m_ * sm(.52, .66, d_ + (a - .5) * .6) * .6, "3e281b", .9, 0., .0004); t.pose(m_ * sm(.56, .66, fbm(p, 42, 5, 33 + g)) * .85, "0c0806", .75, .1, -.0010); t.h += m_ * ((d_ - .5) * .0016 - (cellules(p, 150, 6 + g)[0] < .22) * .0005)
fer_(t.est("casque", "nasal", "brassard"), 1)
riv = t.est("casque") * sm(.0042, .0025, np.hypot((np.arctan2(p[:, 0], p[:, 2] - hc[2]) * .09 + .5) % .024 - .012, p[:, 1] - yc - .012)); t.pose(riv, "6a5a48", .5, .6, .0028)
fr = t.est("fer"); fer_(fr, 5, .32); bord = fr * sm(.135, .195, np.linalg.norm(p - (pc + pa * .53), axis=1)); t.pose(bord * sm(.7, .3, b2), "8e8c86", .28, .95); t.pose(fr * sm(.45, .7, fbm(p, 20, 4, 40)) * bord, "1c0505", .3, .1)
rel = (p - pc) @ pa; run = fr * craquelures(p, 26, .06, 11, .1) * sm(.13, .08, np.linalg.norm(p - (pc + pa * .54 + pe * .07), axis=1)); t.pose(run * .6, "0b0b0b", .5, .5, -.001)
bo = t.est("manche"); f = fbm(np.stack([p @ np.cross(pa, pe), rel * .12, p @ pe], 1), 90, 4, 17); t.pose(bo, "2b2119", .7); t.pose(bo * sm(.4, .7, f), "120d0a", .75); t.h += bo * (f - .5) * .003
fo = t.est("pelisse", "poils"); f = fbm(p * [1, .22, 1], 120, 3, 19); t.pose(fo, "231e1a", .8); t.pose(fo * sm(.45, .7, f), "4a4239", .75); t.pose(fo * sm(.5, .7, b1), "0e0d0d", .5); t.h += fo * (f - .5) * .006
hr = t.est("cheveux", "barbe"); f = fbm(p * [1, .06, 1], 330, 3, 20); t.pose(hr, "15140f", .34); t.pose(hr * sm(.42, .7, f), "45433a", .38); t.pose(hr * sm(.55, .75, b1) * .7, "26301f", .4); t.h += hr * (f - .5) * .0012; t.ru = np.where(hr > .5, .46 + .2 * f, t.ru)
de_ = t.est("dents"); ga = sm(.009, .0125, np.abs(p[:, 1] - 1.6435)); t.pose(de_, "9a8c66", .32); t.pose(de_ * sm(.4, .65, fbm(p, 150, 3, 22)) * .8, "3a2a16", .4); ph = np.arctan2(p[:, 0], p[:, 2] - .115) * .052; t.pose(de_ * sm(.0011, .0003, np.abs((ph + .003 * (p[:, 1] < 1.6435)) % .0062 - .0031)) * (1 - ga), "0c0705", .5, h=-.0008); t.pose(de_ * sm(.0016, .0004, np.abs(p[:, 1] - 1.6435)), "0a0504", .5); t.pose(de_ * ga, "2b0f0e", .3)
t.al *= (1 - .30 * c1)[:, None]; t.pose(c1 * sm(.45, .62, fbm(p, 19, 5, 44)) * .55, "2a2a22", .6); t.pose(c1 * sm(.35, .1, p[:, 1]) * .6, "14130e", .5)
# saleté commune : creux noirs, vase au pied, gouttes
t.pose(sm(.65, .25, t.ao) * .75, "070808", .6); bas = sm(.55, .02, p[:, 1]) * sm(.35, .62, b1 + .1); t.pose(bas * .6, "15170f", .5); cv = np.clip(t.courbure(2), -1, 1); met = np.maximum(t.est("casque", "nasal", "brassard"), fr); t.pose(met * sm(.15, .6, cv) * .5, "8a8580", .35, .8); t.pose((1 - met) * sm(.2, .7, -cv) * .35, "060707"); t.ru = np.clip(t.ru - .16 * sm(.5, .7, fbm(p, 10, 3, 25)), .12, 1)
t.yeux = np.zeros_like(t.ru); t.runes = np.zeros_like(t.ru)
# lueur morte au fond des orbites
t.yeux += np.maximum(c1 * 0, cx_) * np.exp(-(np.linalg.norm(np.stack([np.abs(p[:, 0]), p[:, 1], p[:, 2]], 1) - (oc + [0.004, .0, -.032]), axis=1) / .0036) ** 2); t.fiss = c1 * sm(.05, .3, pla) * sm(.5, .25, pla); t.runes = run * sm(.45, .7, fbm(p, 14, 2, 50)) * .7
t.al *= .92; t.ecrire("draugr", None, None, 1024, 512)
# --- squelette complet et poids
for k, L in CH.items(): o.chaine(k + "%d", "tete", L)
JU = {"jav": 0., "jgg": 1.57, "jar": np.pi, "jdd": -1.57}
for k, a in JU.items(): o.chaine(k + "%d", "bassin", [np.array([math.sin(a) * .165, .985, .014 + math.cos(a) * .125]), np.array([math.sin(a) * .19, .80, .014 + math.cos(a) * .148]), np.array([math.sin(a) * .215, .60, .014 + math.cos(a) * .17])])
no = list(o); nb0 = len(c["noms"]); m = t.m; W = np.zeros((len(m.V), len(no)))
def pieceW(nom, fn): a, b = t.tr[nom]; i = np.unique(m.T[a:b]); W[i] = 0; fn(i)
def corpsW(i): W[i[:, None], np.arange(nb0)] = transport(m.V[i], V0, Wh, 4)
def un(nom): return lambda i: W.__setitem__((i, no.index(nom)), 1.)
for k in ("corps", "maille", "braies", "botte", "ceinture", "brassard", "pelisse", "poils"): pieceW(k, corpsW)
for k in ("casque", "nasal", "creux"): pieceW(k, un("tete"))
pieceW("barbe", un("machoire"))
for k in ("manche", "fer", "cuir"): pieceW(k, un("main_d"))
pieceW("dents", lambda i: W.__setitem__((i[:, None], np.arange(nb0)), transport(m.V[i], *(lambda a: (a[0].V, a[1]))(objet(c, "teeth_teeth_base")), 3)))
def chevW(i):
    q = m.V[i]; h = np.clip((1.70 - q[:, 1]) / .12, 0, 3.0); kx = np.stack([sm(-.01, .06, q[:, 0]), sm(.01, -.06, q[:, 0])], 1) * sm(-.03, .03, q[:, 2])[:, None]; kr = np.maximum(1 - kx.sum(1), 0); tot = np.stack([kx[:, 0], kx[:, 1], kr], 1); tot /= tot.sum(1, keepdims=True); rac = np.exp(-(h / .25) ** 2)
    W[i, no.index("tete")] = rac
    for j, k in enumerate(("chg", "chd", "chr")):
        for s in range(3): W[i, no.index(k + str(s))] += (1 - rac) * tot[:, j] * np.maximum(0, 1 - np.abs(h - s - .5)) if s else (1 - rac) * tot[:, j] * np.clip(1.5 - h, 0, 1)
        W[i, no.index(k + "2")] += (1 - rac) * tot[:, j] * np.clip(h - 2.5, 0, 1)
pieceW("cheveux", chevW)
def jupW(i):
    q = m.V[i]; h = np.clip((.985 - q[:, 1]) / .19, 0, 2); a = np.arctan2(q[:, 0], q[:, 2]); rac = sm(.35, 0, h)
    W[i, no.index("bassin")] = rac
    for k, a0 in JU.items(): d = np.abs((a - a0 + np.pi) % (2 * np.pi) - np.pi); f = np.maximum(0, 1 - d / 1.57) * (1 - rac); g_ = sm(.8, 1.3, h); W[i, no.index(k + "0")] += f * (1 - g_); W[i, no.index(k + "1")] += f * g_
pieceW("jupe", jupW); W /= np.maximum(W.sum(1, keepdims=True), 1e-9)
import pickle; pickle.dump(dict(m=m, W=W, os=o, mb=mb), open(TMP + "/draugr.pkl", "wb"))
