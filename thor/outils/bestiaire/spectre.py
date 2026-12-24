"""2. SPECTRE : guerrier mort, ennemi invisible et einherjar d'Odin. Modèle « fantome » du développeur : acier terni givré, cape en loques, lueur froide dans les fentes, longue épée spectrale."""
from humain import *
import pickle
H = 2.2; S = 2048; NOM = "fantome"; full = source(NOM); K = H / full.V[:, 1].max(); full.V *= K; mid = moyen(NOM); mid.V *= K
def J(*p): return np.array(p, float) * K
cape = lambda p: (p[:, 1] < .745) & (p[:, 2] < .034 + .018 * sm(.66, .74, p[:, 1])) & (np.abs(p[:, 0]) < .30)
tab = lambda p: (np.abs(p[:, 0]) < .050) & (p[:, 2] > .200) & (p[:, 1] < .555) & (p[:, 1] > .24)
p_ = mid.V / K; main = sm(.375, .40, np.abs(p_[:, 0])); vis = sm(.79, .81, p_[:, 1]) * sm(.07, .06, np.abs(p_[:, 0])); imp = np.clip(vis * .7 + main * .55, 0, 1) * ~cape(p_); bas = decimer(mid, 9700, imp)
# épée longue et fine, droite, à gouttière runique
def epee():
    C = [(.085, .026), (.30, .024), (.95, .019), (1.14, .012), (1.22, .0), (1.14, -.012), (.95, -.019), (.52, -.022), (.485, -.014), (.45, -.023), (.085, -.026)]; L = prisme(np.array(C), .017, .5); g = [tube([(0, .072 - .02 * abs(u) ** 1.5, u * .125) for u in np.linspace(-1, 1, 7)], [.007, .010, .012, .016, .012, .010, .007], 6), tube([(0, y_, 0) for y_ in (-.125, -.06, 0, .06)], [.0115, .0135, .012, .0135], 7), tube([(0, -.122, 0), (0, -.135, 0), (0, -.158, 0), (0, -.17, 0)], [.012, .022, .022, .006], 7)]; return L, unir(g)
o = Os(); o("bassin", "", J(0, .50, .150), J(0, .55, .15))("dos1", "bassin", J(0, .555, .15), J(0, .60, .15))("dos2", "dos1", J(0, .605, .15), J(0, .665, .145))("dos3", "dos2", J(0, .67, .145), J(0, .765, .125))("cou", "dos3", J(0, .77, .128), J(0, .805, .135))("tete", "cou", J(0, .808, .135), J(0, .93, .145))
for n, p, a, b in (("clav_g", "dos3", (.03, .745, .13), (.095, .742, .130)), ("bras_g", "clav_g", (.112, .740, .128), (.236, .738, .122)), ("avant_g", "bras_g", (.238, .738, .122), (.378, .737, .152)), ("main_g", "avant_g", (.380, .737, .154), (.436, .730, .165)), ("doigtsa_g", "main_g", (.438, .730, .165), (.463, .729, .168)), ("doigtsb_g", "doigtsa_g", (.463, .729, .168), (.490, .726, .168)), ("pouce_g", "main_g", (.405, .728, .180), (.438, .718, .196)), ("cuisse_g", "bassin", (.056, .485, .148), (.084, .295, .158)), ("tibia_g", "cuisse_g", (.085, .292, .158), (.110, .070, .100)), ("pied_g", "tibia_g", (.111, .066, .098), (.130, .018, .15)), ("orteil_g", "pied_g", (.130, .016, .152), (.140, .014, .195))): o.miroir(n, p, J(*a), J(*b))
pc = J(-.418, .706, .163); lame, garde = (placer(m_, pc, (0, .0, 1), (-1, 0, 0)) for m_ in epee())
P = [("corps", bas, None), ("lame", lame, None), ("garde", garde, None)]; print({n: len(b) for n, b, _ in P})
def gros(V): k = sm(.79, .82, V[:, 1] / K) * sm(.08, .065, np.abs(V[:, 0]) / K); return V + (V - J(0, .86, .14)) * (k * .5)[:, None]
t = assembler(P, S, gros, .02, .5); C_ = cuire(Mail(bas.V, bas.T, t.m.U[:len(bas.T)]), S, full, {k: TMP + "/%s_%s.png" % (NOM, k) for k in ("col", "nor", "orm")}, ("nor", "col", "orm"), .022); nr = t.prendre(C_["nor"]); k = np.abs(nr).sum(1) > .05; t.nor[k & (t.piece == 0)] = nr[k & (t.piece == 0)] * 2 - 1; src = lin(t.prendre(C_["col"])); om = t.prendre(C_["orm"])
pp = t.P; p = pp / K; n = t.N; c1 = t.est("corps"); lum = src @ np.array([.3, .59, .11], np.float32); cap = cape(p) * c1; ta = tab(p) * c1; tissu = np.maximum(cap, ta); acier = c1 - tissu; b1, b2, b3 = fbm(pp, 4.5, 5, 1), fbm(pp, 17, 5, 2), fbm(pp, 80, 4, 3)
clair = sm(.16, .55, src[:, 1]) # zones cyan du modèle : plastron, fentes
t.matiere(acier, 17, .5, (.95, 1.02, 1.12), .35, .0012, .34, .92); t.al *= (1 + acier * (.9 * np.clip(lum / .16, 0, 2.2) - .75))[:, None]; t.pose(acier * sm(.45, .68, b1 * .5 + b2 * .5) * .75, "1a1d22", .6, .6, -.0004); t.pose(acier * sm(.60, .72, b2) * .5, "3b2b20", .85, .2); t.h += acier * (craquelures(pp, 16, .02, 3) * -.0010 + (b3 - .5) * .0007)
giv = acier * sm(.50, .72, b1 * .55 + b2 * .35 + b3 * .1) * sm(.25, .85, n[:, 1]); t.pose(giv * .55, "a9b8c4", .78, 0., .0008)
f = fbm(p * [1, .22, 1], 42, 4, 6); t.matiere(tissu, 10, .30, (.34, .40, .50), .3, .0020, .9, 0.); t.al *= (1 + tissu * (.8 * np.clip(lum / .12, 0, 2) - .6))[:, None]; t.pose(tissu * sm(.42, .68, f) * .7, "0f1217", .92); t.pose(tissu * sm(.42, .10, p[:, 1] + (b2 - .5) * .3) * .6, "0b0b0c", .8); t.pose(tissu * sm(.60, .78, b1) * .35, "6b7780", .8); t.h += tissu * (np.sin(p[:, 1] * 2200) * np.sin(p[:, 0] * 2200) * .00025 + (f - .5) * .004)
X, Y, Z = p.T; aX = np.abs(X); ey = np.exp(-(((aX - .0235) / .0085) ** 2 + ((Y - .8630 - .32 * (aX - .0235)) / .0030) ** 2)) * (Z > .16) * c1; t.pose(sm(.15, .5, ey), "020303", .4, 0.); t.yeux = ey
ve = acier * craquelures(p, 11, .016, 5, .6) * sm(.50, .66, fbm(p, 5, 3, 8)) * sm(.45, .6, Y); t.runes = np.clip(ve * .9 + acier * sm(.45, .8, clair) * sm(.60, .66, Y) * sm(.80, .76, Y) * .22 * sm(.35, .7, b1), 0, 1); t.fiss = acier * craquelures(pp, 16, .02, 3); t.pose(ve * .6, "0b1118")
la = t.est("lame"); u = pp[:, 2] - pc[2]; v = -(pp[:, 0] - pc[0]); t.matiere(la, 17, .4, (1.5, 1.6, 1.75), .3, .0006, .22, .95); go = la * sm(.0055, .0035, np.abs(v)) * sm(.09, .12, u) * sm(.95, .9, u); t.pose(go, "10151b", .4, .6, -.0016); s_ = u * 21; ru = la * sm(.0016, .0008, np.minimum(np.abs((s_ % 1) - .5) / 21, np.abs(v - ((s_ % 1) - .5) * .009 * np.where(np.floor(s_) % 2 == 0, 1, -1)))) * (np.abs(v) < .0046) * sm(.12, .14, u) * sm(.90, .88, u); t.runes = np.maximum(t.runes, ru); t.pose(la * sm(.5, .68, b2) * .7, "22262b", .5, .7); t.pose(la * sm(.013, .021, np.abs(v)) * .7, "a9b4bd", .18, .95)
ga = t.est("garde"); t.matiere(ga, 8, .3, (.5, .5, .55), .3, .001, .5, .7); t.pose(ga * (np.abs(u) < .06) * (np.abs(v) < .02), "15110f", .7, 0.)
t.pose(sm(.6, .2, t.ao) * .75, "050608", .8); cv = np.clip(t.courbure(2), -1, 1); t.pose(acier * sm(.15, .6, cv) * .4, "7f8b96", .28, .95)
t.ecrire("spectre", None, None, 1024, 1024)
# --- poids : la cape et le tabard ont leurs propres os
no0 = list(o); q = bas.V / K; cp, tb = cape(q), tab(q); x = q[:, 0]; inter = {}
for n_ in no0:
    if n_ in ("dos3",): inter[n_] = np.zeros(len(q), bool)
    elif n_[-2:] in ("_g", "_d"): inter[n_] = cp | tb | ((x > .004) if n_.endswith("_d") else (x < -.004))
    else: inter[n_] = cp | (tb if n_ != "bassin" else np.zeros(len(q), bool))
for n_ in ("cuisse_g", "cuisse_d", "tibia_g", "tibia_d"): inter[n_] = inter[n_] | (q[:, 1] > .53)
for n_ in ("clav_g", "clav_d", "bras_g", "bras_d"): inter[n_] = inter[n_] | (q[:, 1] < .62)
Wb = poids(bas, o, H / 140, inter, 6., lisse=4)
yc = [.735, .60, .46, .32, .17, .06]; zc = [.040, -.028, -.10, -.172, -.225, -.235]
for i, xx in enumerate((.095, .0, -.095)): o.chaine("cape%s%%d" % "gmd"[i], "dos3", [J(xx * (1 + .10 * j), yc[j], zc[j]) for j in range(6)])
o.chaine("tab%d", "bassin", [J(0, .55, .232), J(0, .45, .236), J(0, .36, .234), J(0, .26, .232)])
no = list(o); W = np.zeros((len(q), len(no))); W[:, :len(no0)] = Wb
h = np.interp(-q[:, 1], [-v_ for v_ in yc], range(6)); rac = np.where(cp, sm(.45, .0, h), 0); la_ = np.clip((x + .095 * (1 + .1 * h)) / (.095 * (1 + .1 * h)), 0, 2); tr = np.stack([np.clip(la_ - 1, 0, 1), 1 - np.abs(la_ - 1), np.clip(1 - la_, 0, 1)], 1)
Wc = np.zeros_like(W); Wc[:, no.index("dos3")] = rac
for i in range(3):
    for s in range(5): Wc[:, no.index("cape%s%d" % ("gmd"[i], s))] = (1 - rac) * tr[:, i] * (np.maximum(0, 1 - np.abs(h - s - .5)) + (s == 0) * np.clip(.5 - h, 0, .5) + (s == 4) * np.clip(h - 4.5, 0, .5))
W[cp] = Wc[cp]; h = np.interp(-q[:, 1], [-.55, -.45, -.36, -.26], range(4)); rac = sm(.4, 0, h); Wt = np.zeros_like(W); Wt[:, no.index("bassin")] = rac
for s in range(3): Wt[:, no.index("tab%d" % s)] = (1 - rac) * (np.maximum(0, 1 - np.abs(h - s - .5)) + (s == 0) * np.clip(.5 - h, 0, .5) + (s == 2) * np.clip(h - 2.5, 0, .5))
W[tb] = Wt[tb]; W /= W.sum(1, keepdims=True); W = lisser_poids(bas, W, 2)
m = t.m; WW = np.zeros((len(m.V), len(no))); a, b = t.tr["corps"]; WW[:len(bas.V)] = W; WW[len(bas.V):, no.index("main_d")] = 1
pickle.dump(dict(m=m, W=WW, os=o, K=K), open(TMP + "/spectre.pkl", "wb"))
