"""10. PENDU : offrande d'Odin restée à la branche. Sac de jute sur la tête, nuque rompue, bras trop longs ; la corde monte et ne tient à rien. Création originale, anatomie MakeHuman (CC0)."""
from humain import *
import pickle
S = 2048; rng = np.random.default_rng(10); TAU = 2 * math.pi; HM = 1.86
MAC = dict(gender=.85, age=.62, muscle=.42, weight=.10, proportions=.42, height=.5); c = charger(MAC, {"torso/torso-scale-depth-decr": .3}, HM); ix = {n: i for i, n in enumerate(c["noms"])}; hi = quads(c["corps"], 2); V0 = hi.V.copy(); Wh = transport(V0, c["V"], c["W"], 3); k0 = 1.95 / HM; N0 = hi.normales(); D, rib, ver = sculpter(dict(c, head={n: v * k0 for n, v in c["head"].items()}), V0 * k0, N0, Wh, 1.35, .045, .95); D /= k0; w = lambda *n: Wh[:, [ix[x] for x in n]].sum(1)
hm = hi.copie(); hm.V = V0 + N0 * np.minimum(D, 0)[:, None] * .25; h_ = c["head"]; BR = [h_["bras_g"], h_["avant_g"], h_["main_g"]]; JA = [h_["cuisse_g"], h_["tibia_g"], h_["pied_g"]]; yh, yk, yn = h_["cuisse_g"][1], h_["tibia_g"][1], h_["cou"][1]; YS = h_["tete"][1] - .015
bra_ = cKDTree(V0); arm = np.clip(w(*[x + s for x in ("bras", "avant", "main", "doigtsa", "doigtsb", "pouce") for s in ("_g", "_d")]), 0, 1); mi = lambda P: arm[bra_.query(P)[1]]
def dents_(P, g, a=.05, f=7): an = np.arctan2(P[:, 0], P[:, 2]); return a * (np.abs((an * f / TAU + g) % 1 - .5) * 2 - .5) + (fbm(np.stack([np.cos(an), np.sin(an), P[:, 0] * 0], -1), 3, 3, int(g * 10)) - .5) * a * 2.4
def ch_chem(P): b = mi(P) > .35; t_ = abscisse(c, P, BR)[0]; man = t_ - np.where(P[:, 0] > 0, 1.18, .62) + (fbm(P, 24, 3, 7) - .5) * .5; col = P[:, 1] - (yn - .012) + .55 * np.maximum(0, .07 - np.abs(P[:, 0])) * (P[:, 2] > 0); tr = np.maximum((yh - .035 + dents_(P, .3)) - P[:, 1], col); tr = np.maximum(tr, .06 - np.linalg.norm((P - [.10, 1.20 * HM / 1.95, .10]) / [1, 1.6, 1], axis=1) + (fbm(P, 20, 3, 8) - .5) * .07); return np.where(b, man * .25, tr)
def ch_bra(P): return np.maximum(np.maximum(P[:, 1] - (yh + .075), np.where(P[:, 0] > 0, yk - .22, yk + .10) + dents_(np.c_[P[:, 0] - np.sign(P[:, 0]) * .1, P[:, 1:]], .7, .06, 4) - P[:, 1]), np.where(mi(P) > .3, 1., -1.))
def ch_sac(P): return np.maximum(YS - .055 - P[:, 1] + .012 * np.sin(np.arctan2(P[:, 0], P[:, 2] - .02) * 9), np.where(mi(P) > .3, 1., -1.))
chem = coque(hm, ch_chem, .013, 14, True, -.002); bra = coque(hm, ch_bra, .010, 10, True, -.002); sac = coque(hm, ch_sac, .020, 70, True, -.002)
chem.V += chem.normales() * (np.sin(chem.V[:, 1] * 40 + np.sin(chem.V[:, 0] * 30) * 2.2 + chem.V[:, 2] * 18) * .0045 + (fbm(chem.V * [1, .5, 1], 13, 3, 4) - .5) * .020)[:, None]; bra.V += bra.normales() * (np.sin(bra.V[:, 1] * 55 + bra.V[:, 0] * 22) * .004 + (fbm(bra.V, 13, 3, 5) - .5) * .014)[:, None]
q = sac.V; an = np.arctan2(q[:, 0], q[:, 2] - .02); se = sm(YS + .075, YS - .01, q[:, 1]); oe = c["oeil"]; BO = np.array([0, oe[1] - .070, oe[2] + .02]); sac.V += sac.normales() * (.0085 * np.sin(an * 13 + np.sin(q[:, 1] * 30) * 1.2) * (.25 + .75 * se) + (fbm(q * [1, .6, 1], 15, 3, 6) - .5) * .020 - .010 * se)[:, None]
a = np.abs(sac.V[:, 0]); sac.V[:, 2] -= .030 * np.exp(-(((a - oe[0]) / .017) ** 2 + ((sac.V[:, 1] - oe[1]) / .015) ** 2)) * (sac.V[:, 2] > .02) + .034 * np.exp(-((sac.V[:, 0] / .026) ** 2 + ((sac.V[:, 1] - BO[1] + .008) / .024) ** 2)) * (sac.V[:, 2] > .02)
nu = Mail(hi.V + N0 * (D + .005 * ver)[:, None], hi.T, None, W=Wh.astype(np.float32), rib=rib.astype(np.float32)); cache = np.maximum(np.maximum(-ch_chem(V0) - .035, -ch_bra(V0) - .035), -ch_sac(V0) - .03); d0 = np.maximum(np.maximum(ch_chem(V0) * -1 - .035, ch_bra(V0) * -1 - .035), np.where(mi(V0) > .3, -1., np.maximum(V0[:, 1] - (YS - .010), (w('tete', 'machoire') - .42) * .2))); nu = couper(nu, lambda P: d0)
sp = dict(dos1=(1.08, .92), dos2=(1.05, .92), cou=(2.1, .82), tete=(1.02, 1.0), bras=(1.14, .92), avant=(1.34, .90), main=(1.18, 1.), doigtsa=(1.45, .95), doigtsb=(1.6, .92), pouce=(1.35, .95), cuisse=(1.02, .90, (.03, -1, .01)), tibia=(1.08, .90, (.0, -1, -.03)), pied=(1.05, .95))
f, A, Q = etirer(c, sp); X_ = [nu, chem, bra, sac]; b0 = None
for i, m_ in enumerate(X_): Wm = transport(m_.V, V0, Wh, 3); (Wm if i != 3 else Wm); 
def tete_seule(V, W): t_ = sm(YS - .02, YS + .03, V[:, 1])[:, None] * (mi(V) < .3)[:, None]; W = W * (1 - t_); W[:, ix["tete"]] += t_[:, 0]; return W
WW = [transport(m_.V, V0, Wh, 3) for m_ in X_]; WW[3] = tete_seule(sac.V, WW[3]); fV = lambda V, W: f(V, W); un = np.zeros((1, len(ix))); un[0, ix["tete"]] = 1; E1 = [f((oe * [s, 1, 1] + [0, 0, .001])[None], un)[0] for s in (1, -1)]; B1 = f(BO[None], un)[0]
for m_, W_ in zip(X_, WW): m_.V = f(m_.V, W_); m_.at = dict(m_.at, W=W_.astype(np.float32)) if m_ is not nu else dict(W=W_.astype(np.float32), rib=m_.at["rib"])
b0 = nu.V[:, 1].min(); sh = np.array([0, b0, 0]); [setattr(m_, "V", m_.V - sh) for m_ in X_]; A = {n: a_ - sh for n, a_ in A.items()}; Q = {n: a_ - sh for n, a_ in Q.items()}; E1 = [e - sh for e in E1]; B1 = B1 - sh; 
# --- sac : forme propre, serrée au cou, orbites et bouche aspirées
YB_ = A["cou"][1] * .36 + A["tete"][1] * .64; YT_ = sac.V[:, 1].max() + .012; ZC = (E1[0][2] + A["tete"][2]) / 2 - .012; ny_, na_ = 230, 260; u_, a_ = np.meshgrid(np.linspace(0, 1, ny_), np.arange(na_) * TAU / na_, indexing="ij"); u_, a_ = u_.ravel(), a_.ravel(); prof = np.interp(u_, [0, .05, .10, .16, .26, .42, .58, .74, .87, .95, .985, 1], [.100, .088, .058, .064, .092, .110, .114, .108, .086, .054, .028, .0]); zc_ = np.interp(u_, [0, .12, .4, 1], [A["cou"][2] * .4 + A["tete"][2] * .6, A["cou"][2] * .4 + A["tete"][2] * .6, ZC, ZC]); yy_ = YB_ - .030 + (YT_ - YB_ + .030) * u_
pli = np.exp(-((u_ - .10) / .14) ** 2); dr = pli * (.0095 * np.sin(a_ * 11 + 1.3 * np.sin(a_ * 3)) + .004 * np.sin(a_ * 23 + 2)); dr += .006 * np.sin(a_ * 5 + u_ * 14) * sm(.2, .5, u_) * sm(1, .8, u_); prof = np.maximum(prof + dr * (u_ > 0), 0); sac = Mail(np.stack([np.sin(a_) * prof * .90, yy_, zc_ + np.cos(a_) * prof * 1.12], -1), np.concatenate([np.stack([(i * na_ + np.arange(na_)), i * na_ + (np.arange(na_) + 1) % na_, (i + 1) * na_ + (np.arange(na_) + 1) % na_], -1) for i in range(ny_ - 1)] + [np.stack([(i * na_ + np.arange(na_)), (i + 1) * na_ + (np.arange(na_) + 1) % na_, (i + 1) * na_ + np.arange(na_)], -1) for i in range(ny_ - 1)]))
if (sac.normales() * (sac.V - [0, YB_ + .15, ZC])).sum() < 0: sac.T = sac.T[:, ::-1].copy()
q = sac.V; dv = q[:, 2] > ZC; q[:, 2] -= dv * (.030 * sum(np.exp(-(((q[:, 0] - e[0] * 1.05) / .021) ** 2 + ((q[:, 1] - e[1]) / .018) ** 2)) for e in E1) + .040 * np.exp(-((q[:, 0] / .030) ** 2 + ((q[:, 1] - B1[1] + .006) / .027) ** 2)) - .012 * np.exp(-((q[:, 0] / .016) ** 2 + ((q[:, 1] - (E1[0][1] + B1[1]) / 2 - .006) / .026) ** 2))); q += sac.normales() * ((fbm(q * [1, .55, 1], 17, 4, 6) - .5) * .020)[:, None]
sac.V[:, 0] += .010 * sm(.5, 1, u_); sac.at = dict(W=np.eye(len(ix), dtype=np.float32)[np.full(len(sac.V), ix["tete"])]); wc_ = sm(.16, .04, u_).astype(np.float32); sac.at["W"][:, ix["tete"]] = 1 - wc_ * .6; sac.at["W"][:, ix["cou"]] = wc_ * .6; X_[3] = sac; E1 = [np.array([e[0] * 1.05, e[1], q[(np.abs(q[:, 0] - e[0] * 1.05) < .006) & (np.abs(q[:, 1] - e[1]) < .006), 2].max() + .003]) for e in E1]
print("haut", sac.V[:, 1].max().round(3), "cou", A["cou"].round(3), "tete", A["tete"].round(3), "main", A["main_g"].round(2))
# --- corde : noeud coulant au cou, brin qui monte derrière l'oreille gauche
NC = np.array([0, YB_ - .030 + (YT_ - YB_ + .030) * .105, A["cou"][2] * .4 + A["tete"][2] * .6]); col = [NC + [math.sin(a_) * .064, .010 * math.cos(a_ - 2.2) + .004 * math.sin(3 * a_), math.cos(a_) * .076] for a_ in np.linspace(0, TAU, 15)]; KN = NC + np.array([.060, .030, -.052]); LC = 1.75; brin = [KN + [0, y, 0] for y in np.linspace(-.05, LC, 14)]
def rope(P, r_, k): return tube(P, r_, k)
cordes = [rope(col, .0145, 6), rope(brin, np.r_[np.full(12, .0145), .013, .010], 6)] + [rope([KN + [math.sin(a_) * .024, y, math.cos(a_) * .024] for a_ in np.linspace(0, TAU, 8)], .012, 5) for y in (-.025, -.003, .019, .041)] + [meche([KN + [0, LC - .02, 0], KN + np.array([dx, LC + .05, dz]), KN + np.array([dx * 2.1, LC + .10 + .03 * dx * 20, dz * 2])], [.007, .005, 0], 1., 3) for dx, dz in ((.02, .01), (-.02, .012), (.004, -.024), (-.012, -.014))]
fers, qf = [], []
for s in "gd": # poignets liés : brin rompu
    P0 = A["main_" + s] * .94 + A["avant_" + s] * .06; dd = norm(A["main_" + s] - A["avant_" + s]); u1 = norm(np.cross(dd, [0, 0, 1.])); u2 = np.cross(dd, u1)
    for j in range(3): fers.append(rope([P0 - dd * (.016 * j) + (u1 * math.cos(a_) * 1.05 + u2 * math.sin(a_)) * .031 for a_ in np.linspace(0, TAU, 10)], .0068, 5)); qf.append("avant_" + s)
    fers.append(meche([P0 + u1 * .03, P0 + u1 * .045 + [0, -.05, 0], P0 + u1 * .04 + [0, -.13, .01], P0 + u1 * .05 + [0, -.19, 0]], [.0065, .006, .005, 0], 1., 3)); qf.append("avant_" + s)
pans, qp = [], []; bas_ = chem.V[(chem.V[:, 1] < np.percentile(chem.V[mi(chem.V + sh) < .3][:, 1], 9))]; bas_ = bas_[np.abs(bas_[:, 0]) < .22]
for i in range(20):
    a_ = i / 20 * TAU + rng.normal() * .06; di = np.array([math.sin(a_), 0, math.cos(a_)]); j = np.argmax(bas_[:, [0, 2]] @ di[[0, 2]] - .5 * np.abs(bas_[:, [0, 2]] @ np.array([di[2], -di[0]]))); p_ = bas_[j]; L = rng.uniform(.16, .46); pans.append(meche([p_ + [0, .05, 0], p_ + di * .006 - [0, L * .35, 0], p_ + di * .012 - [0, L * .72, 0] + rng.normal(size=3) * .012, p_ + di * .010 - [0, L, 0]], [rng.uniform(.026, .046), .040, .026, 0], .16, 4, di)); qp.append((0 if di[2] > .35 else 1 if di[0] > 0 else 2, p_[1]))
yeux = unir([bille(e + [0, 0, -.002], [.0048, .0048, .0040], 6, 8) for e in E1])
main_ = lambda s: (Q["main_" + s], .10, 1.5)
bN = decimer_l(Mail(nu.V, nu.T), 3300, [main_("g"), main_("d")]); P = [("corps", bN, Mail(nu.V, nu.T)), ("chemise", decimer(Mail(chem.V, chem.T), 1300), Mail(chem.V, chem.T)), ("braies", decimer(Mail(bra.V, bra.T), 900), Mail(bra.V, bra.T)), ("sac", decimer(Mail(sac.V, sac.T), 1500), Mail(sac.V, sac.T)), ("corde", unir(cordes), None), ("liens", unir(fers), None), ("pans", unir(pans), None), ("yeux", yeux, None)]; print({n: len(b) for n, b, _ in P}, sum(len(b) for _, b, _ in P))
CS = (E1[0] + E1[1]) / 2 * [0, 1, .3]
def gros(V): k = np.exp(-(np.linalg.norm(V - CS, axis=1) / .20) ** 4); return V + (V - CS) * (k * .7)[:, None]
t = assembler(P, S, gros, .014, .35, 3); p, n = t.P, t.N; est = t.est; b1, b2, b3, b4 = fbm(p, 5, 4, 1), fbm(p, 20, 4, 2), fbm(p, 80, 3, 3), fbm(p, 260, 2, 4); cc = est("corps"); rb, wa = attributs(p, nu, ["rib", "W"]); rb = rb * cc; wg = lambda *x_: np.clip(wa[:, [ix[y + s] for y in x_ for s in ("_g", "_d")]].sum(1), 0, 1) * cc
# chair : cireuse en haut, sang tombé aux mains, aux avant-bras et aux pieds
t.pose(np.ones_like(b1), "6f6a5f", .5); t.pose(sm(.42, .65, b1) * .7, "5a564f"); t.pose(sm(.5, .7, b2) * .5, "7d7566", .42); t.pose(sm(.56, .70, fbm(p, 9, 4, 9)) * .6, "474a3c", .5); liv = np.clip(wg("main", "doigtsa", "doigtsb", "pouce", "pied", "orteil") + wg("avant", "tibia") * sm(.42, .60, b1 * .5 + b2 * .5) , 0, 1); t.pose(liv * .85, "3a2a34", .4); t.pose(wg("doigtsb", "orteil", "doigtsa") * .8, "17100f", .4); ve = craquelures(p, 14, .045, 11, .6); t.pose(cc * ve * .6, "2b2230", .5); t.h += cc * ((b3 - .5) * .003 + (b4 - .5) * .001 - ve * .0008); t.pose(sm(.35, .9, rb) * .3, "8b8372", .45)
pla = cc * sm(.68, .73, fbm(p, 8, 5, 21)); t.pose(pla, "2a100e", .22, h=-.003); cur = cc * lisere(np.linalg.norm(p - NC, axis=1) - .066, .030); t.pose(cur * .8, "2c1418", .4)
# toile : lin gris, crasse, coulures ; tissage en relief
et = est("chemise", "braies", "pans"); t.matiere(et, 10, .30, (.55, .50, .42), .6, .0025, .92, 0.); t.pose(est("braies") * .55, "2a241d", .95); t.pose(et * sm(.45, .65, b1) * .6, "2b261e", .95); t.pose(et * sm(.55, .7, fbm(p * [1, .22, 1], 16, 4, 12)) * .7, "1a1512", .85); t.pose(et * sm(.95, .55, p[:, 1]) * .5, "15110d", .95); sg_ = et * sm(.58, .66, fbm(p * [1, .45, 1], 6, 4, 13)) * sm(.75, 1.1, p[:, 1]); t.pose(sg_ * .85, "2a0c0a", .45); sa = est("sac"); tr1 = np.sin(p[:, 1] * TAU / .0052) * np.sin(np.arctan2(p[:, 0], p[:, 2] - .02) * 130); t.pose(sa, "413524", .95); t.h += sa * tr1 * .0007; t.pose(sa * sm(.1, -.7, tr1) * .5, "1f180e"); t.pose(sa * sm(.42, .62, b1) * .7, "2a2217", .95); t.pose(sa * sm(.52, .70, b2) * .5, "191309", .95)
eo = np.minimum(*[np.linalg.norm((p - e)[:, :2] / [1.25, 1.0], axis=1) for e in E1]); av = sa * (p[:, 2] > CS[2] + .02); t.pose(av * sm(.034, .010, eo + (b3 - .5) * .012) * .9, "0b0706", .6); t.pose(av * sm(.012, .006, eo + (b3 - .5) * .006), "010101", .9); co = av * sum(sm(.0085, .002, np.abs(p[:, 0] - e[0] - .004 * np.sin(p[:, 1] * 60 + i * 2))) * sm(e[1] + .002, e[1] - .012, p[:, 1]) * sm(e[1] - (.13, .09)[i], e[1] - .02, p[:, 1]) for i, e in enumerate(E1)); t.pose(co * .85, "160706", .3)
bo = np.linalg.norm((p - B1)[:, :2] / [1.15, 1.0], axis=1); t.pose(av * sm(.060, .022, bo + (b2 - .5) * .05) * .9, "1e0a08", .35); t.pose(av * sm(.022, .012, bo + (b3 - .5) * .010), "040202", .25); t.pose(av * sm(.020, .008, np.abs(p[:, 0] + .003 * np.sin(p[:, 1] * 50))) * sm(B1[1], B1[1] - .03, p[:, 1]) * .8, "1a0807", .3)
cd = est("corde", "liens"); t.pose(cd, "5c4c33", .95); lo = p[:, 1] - NC[1]; tq = np.sin((lo * 190 + np.arctan2(n[:, 0], n[:, 2]) * 2)); t.h += cd * tq * .0022; t.pose(cd * sm(.1, -.8, tq) * .7, "1e170f"); t.pose(cd * sm(.45, .68, b2) * .6, "2f2618"); t.pose(est("corde") * sm(.12, .0, lo) * sm(.4, .6, b2) * .8, "250b09", .6)
y_ = est("yeux"); t.pose(y_, "c8c0a0", .1); t.pose(sm(.70, .2, t.ao) * .7 * (1 - y_), "0c0908", .8); cv = np.clip(t.courbure(2), -1, 1); t.pose(sm(.15, .6, cv) * .25 * (1 - y_), "9a907a"); t.pose(sm(.15, .6, -cv) * .3, "14100e"); fi = craquelures(p, 11, .05, 31, .5); t.runes = cc * ve * sm(.5, .65, fbm(p, 4, 3, 33)) * .22; t.fiss = np.clip((cc + sa * .5) * fi, 0, 1); t.yeux = y_ * .9; t.al *= (.92 - .34 * cc)[:, None]; t.ecrire("pendu", None, None, 1024, 1024)
# --- squelette et poids
o = squelette(c); O2 = Os()
for x in c["noms"]:
    if x != "machoire": O2(x, c["par"][x], A[x], Q[x])
for i in range(5): O2("corde%d" % i, "cou" if i == 0 else "corde%d" % (i - 1), KN + [0, LC * i / 5, 0], KN + [0, LC * (i + 1) / 5, 0])
yp = bas_[:, 1].mean() + .02
for a_, d_ in zip("agd", ((0, .13), (.15, 0), (-.15, 0))): O2.chaine("pan%s%%d" % a_, "bassin", [np.array([d_[0], yp, d_[1]]), np.array([d_[0] * 1.05, yp - .20, d_[1] * 1.05]), np.array([d_[0] * 1.08, yp - .42, d_[1] * 1.08])])
no = list(O2); IX = {x: i for i, x in enumerate(no)}; m = t.m; W = np.zeros((len(m.V), len(no))); som = lambda k: np.unique(m.T[slice(*t.tr[k])])
for k_, m_ in (("corps", nu), ("chemise", chem), ("braies", bra), ("sac", sac)):
    i = som(k_); wb = attributs(m.V[i], m_, ["W"])[0]
    for x in c["noms"]: W[i, IX["tete" if x == "machoire" else x]] += wb[:, ix[x]]
W[som("yeux"), IX["tete"]] = 1; i = som("corde"); u = (m.V[i][:, 1] - KN[1]) / LC * 5; dk = np.linalg.norm((m.V[i] - KN)[:, [0, 2]], axis=1); br = u > .30
for j, kk in enumerate(i):
    if not br[j]: W[kk, IX["cou"]] = 1
    else:
        x = min(max(u[j] - .5, 0), 4); a_ = int(x); W[kk, IX["corde%d" % a_]] = 1 - (x - a_)
        if a_ < 4: W[kk, IX["corde%d" % (a_ + 1)]] = x - a_
def pieces(k_, L, fn):
    a = som(k_).min()
    for x, q_ in zip(L, fn): W[a:a + len(x.V)] = 0; yield x, q_, slice(a, a + len(x.V)); a += len(x.V)
for x, q_, s_ in pieces("liens", fers, qf): W[s_, IX[q_]] = 1
for x, (q_, y0), s_ in pieces("pans", pans, qp): u = (y0 - x.V[:, 1]); n_ = "pan%s%%d" % "agd"[q_]; k1 = sm(-.02, .06, u); k2 = sm(.14, .28, u); W[s_, IX["bassin"]] = 1 - k1; W[s_, IX[n_ % 0]] = k1 * (1 - k2); W[s_, IX[n_ % 1]] = k1 * k2
W /= np.maximum(W.sum(1, keepdims=True), 1e-9); mb0 = membres(squelette(c), c=charger(MAC, {}, HM, True)); pickle.dump(dict(m=m, W=W, os=O2, KN=KN, LC=LC, paumes={s: [x for x in mb0 if x["n"] == "b" + s][0]["paume"] for s in "gd"}), open(TMP + "/pendu.pkl", "wb")); print("os", len(O2), "poids nuls", (W.sum(1) < .5).sum())
