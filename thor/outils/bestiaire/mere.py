"""6. LA MÈRE DES PENDUS : souche morte devenue torse de femme, bras de branches, ventre ouvert sur une braise, quatre pendus à sa ramure. Création originale, anatomie MakeHuman (CC0)."""
from humain import *
import pickle
S = 2048; rng = np.random.default_rng(6); K = 4.3; YH = 3.05
c = charger(dict(gender=.02, age=.72, muscle=.35, weight=.08, proportions=.4, height=.5), {"armslegs/hand-fingers-length-incr": .6}, 1.95)
ix = {n: i for i, n in enumerate(c["noms"])}; hi = quads(c["corps"], 2); V0 = hi.V.copy(); Wh = transport(V0, c["V"], c["W"], 3); w = lambda *n: Wh[:, [ix[x] for x in n]].sum(1)
D, rib, ver = sculpter(c, V0, hi.normales(), Wh, 1.3, .03, .7); oe = c["oeil"]; BO = np.array([0, oe[1] - .072, oe[2] + .020]); ht = w("tete", "machoire")
# visage : joues avalées, menton tiré vers le bas par le cri
D -= ht * .010 * np.exp(-((np.abs(V0[:, 0]) - .046) / .016) ** 2 - ((V0[:, 1] - BO[1] - .012) / .024) ** 2) * sm(0, .04, V0[:, 2] - oe[2] + .04)
desc = lambda P: .040 * sm(BO[1] + .004, BO[1] - .030, P[:, 1]); V1 = V0.copy(); V1[:, 1] -= desc(V0) * ht * sm(oe[2] - .09, oe[2] - .03, V0[:, 2])
sp = dict(bassin=(1.05, .92), dos1=(1.22, .84), dos2=(1.18, .88), dos3=(1.05, .96), cou=(1.55, .80), tete=(1.06, .98), clav=(1.12, 1.), bras=(1.65, .86), avant=(1.95, .84), main=(1.55, 1.0), doigtsa=(2.3, 1.15), doigtsb=(2.7, 1.05), pouce=(2.2, 1.1))
f, A, Q = etirer(c, sp); org = A["bassin"].copy(); g = lambda V: (V - [0, org[1], org[2]]) * K + [0, YH, 0]; hi.V = f(V1, Wh); hi.V = g(hi.V + hi.normales() * (D * 1.15 + ver * .008)[:, None]); A = {n: g(a) for n, a in A.items()}; Q = {n: g(a) for n, a in Q.items()}; un = np.zeros((1, len(ix))); un[0, ix["tete"]] = 1; fe = lambda p: g(f(np.asarray(p, float)[None], un))[0]
hi.at = dict(W=Wh.astype(np.float32), rib=rib.astype(np.float32)); BRA = [x + s for x in ("bras", "avant", "main", "doigtsa", "doigtsb", "pouce") for s in ("_g", "_d")]; hb = np.clip(w(*BRA) * 3, 0, 1); buste = couper(hi, lambda P: np.where(hb > .3, -1., (YH - .10) - P[:, 1])); OG = fe(oe); OD = OG * [-1, 1, 1]; BM = fe(BO - [0, .014, 0])
# --- souche : fibres torses, contreforts, racines
ny, nt = 130, 200; yy, th = np.meshgrid(np.linspace(-.30, YH + .55, ny), np.linspace(0, 2 * np.pi, nt, endpoint=False), indexing="ij"); s_ = np.clip(yy / YH, -.1, 1.2)
ray = np.interp(s_, [-.1, 0, .15, .4, .7, .92, 1.05, 1.2], [1.75, 1.42, .98, .74, .60, .60, .50, .25]); tw = th + 1.1 * s_; lob = 1 + (.24 * np.cos(5 * tw + .6) + .15 * np.cos(8 * tw + 2)) * sm(.75, 0, s_) + .10 * np.cos(13 * tw + 3 * np.sin(yy * 1.3)) + .05 * np.cos(29 * tw + yy * 2); ray = ray * lob; asp = np.interp(s_, [0, .7, 1.05], [1, .92, .70]); P_ = np.stack([np.sin(th) * ray * 1.05, yy, np.cos(th) * ray * asp], -1).reshape(-1, 3)
T_ = [(i * nt + j, i * nt + (j + 1) % nt, (i + 1) * nt + (j + 1) % nt) for i in range(ny - 1) for j in range(nt)] + [(i * nt + j, (i + 1) * nt + (j + 1) % nt, (i + 1) * nt + j) for i in range(ny - 1) for j in range(nt)]; n_ = len(P_); P_ = np.r_[P_, [[0, -.30, 0], [0, YH + .55, 0]]]; T_ += [((j + 1) % nt, j, n_) for j in range(nt)] + [((ny - 1) * nt + j, (ny - 1) * nt + (j + 1) % nt, n_ + 1) for j in range(nt)]; souche = orienter(Mail(P_, np.array(T_)))
rac = []
for i in range(11):
    a = i * 2 * math.pi / 11 + rng.normal() * .15; L = rng.uniform(1.9, 3.3); d = np.array([math.sin(a), 0, math.cos(a)]); t_ = np.array([-d[2], 0, d[0]]); ond = rng.normal(size=5) * .24; P = [d * .55 + [0, .75, 0]] + [d * (.95 + L * k / 4) + t_ * ond[k] * k / 2 + [0, (.26, .16, .20, .02, -.20)[k], 0] for k in range(5)]; C_ = lisse_courbe(P, 34); rac.append(tube(C_, np.interp(np.linspace(0, 1, 34), [0, .3, .7, 1], [.34, .23, .13, .035]) * rng.uniform(.8, 1.2), 14))
    if i % 2: rac.append(tube(lisse_courbe([C_[16], C_[16] + d * .5 + t_ * .5 + [0, .02, 0], C_[16] + d * .9 + t_ * 1.1 - [0, .28, 0]], 16), np.linspace(.12, .03, 16), 10))
lian = []
for i in range(9): # racines qui remontent sur les hanches et les flancs
    a = i * 2 * math.pi / 9 + .35; a = a if abs(math.sin(a / 2)) > .33 else a + .9; q = lambda y, r, da=0.: np.array([math.sin(a + da) * r * 1.12, y, math.cos(a + da) * r * .78]); lian.append(tube(lisse_courbe([q(1.6, .60), q(2.4, .62, .2), q(3.1, .66, .35), q(3.8, .47, .5), q(4.5, .40, .75)], 30), np.linspace(.13, .025, 30), 10))
print("os", {n: A[n].round(2).tolist() for n in ("dos1", "dos2", "dos3", "cou", "tete", "bras_g", "avant_g", "main_g")}, Q["doigtsb_g"].round(2), "oeil", OG.round(2), "bouche", BM.round(2), "haut", hi.V[:, 1].max().round(2))
corps = voxel(unir([boucher(Mail(buste.V, buste.T)), souche] + rac + lian), .021, 1); bz = np.clip(attributs(corps.V, hi, ["W"])[0][:, [ix[x] for x in BRA]].sum(1) * 3, 0, 1) * (np.linalg.norm(corps.V[:, [0, 2]], axis=1) > .95) * (corps.V[:, 1] > 1.2); corps.lisser(90, .5, np.exp(-((corps.V[:, 1] - 2.98) / .30) ** 4) * (1 - bz)); e0 = fbm(corps.V * [1, .22, 1], 5.5, 4, 40); bois_ = sm(4.9, 3.5, corps.V[:, 1]) * (1 - bz); wa = attributs(corps.V, hi, ["W"])[0]; av = wa[:, [ix[x + s] for x in ("avant", "main", "doigtsa", "doigtsb", "pouce") for s in ("_g", "_d")]].sum(1) * bz; corps.V += corps.normales() * ((np.abs(e0 - .5) * -2 + .45) * (.12 * bois_ + .030 * av * (1 - np.clip(wa[:, [ix[x + s] for x in ("doigtsa", "doigtsb", "pouce") for s in ("_g", "_d")]].sum(1), 0, 1))))[:, None]
# --- ventre fendu, gueule, orbites
zb = hi.V[(np.abs(hi.V[:, 0]) < .1) & (np.abs(hi.V[:, 1] - (A["dos1"][1] * .4 + A["dos2"][1] * .6)) < .12), 2].max(); CV = np.array([.03, A["dos1"][1] * .55 + A["dos2"][1] * .45 + .05, zb - .10]); RV = np.array([.27, .74, .42]); k = K
def fente(P): q = P - CV; q = q.copy(); q[:, 0] += .05 * np.sin(q[:, 1] * 7) ; return q
ven = bille([0, 0, 0], RV, 50, 60); ven.V[:, 0] = ven.V[:, 0] * (1 + .30 * np.cos(ven.V[:, 1] * 21) * sm(-.1, .3, ven.V[:, 2])) - .05 * np.sin(ven.V[:, 1] * 7); ven.V += CV
gue = bille(BM - [0, 0, .020 * k], np.array([.0235, .036, .046]) * k, 26, 32); orb = [bille(o_ + np.array([0, -.002, .012]) * k, np.array([.0165, .0135, .026]) * k, 20, 26) for o_ in (OG, OD)]; tr_ = moins(corps, [ven, gue] + orb); at = attributs(tr_.V, hi, ["W", "rib"]); q = tr_.V; print("corps", len(corps), "->", len(tr_), q.min(0).round(2), q.max(0).round(2))
W0 = at[0].copy(); jam = [ix[x + s] for x in ("cuisse", "tibia", "pied", "orteil") for s in ("_g", "_d")]; W0[:, ix["bassin"]] += W0[:, jam].sum(1); W0[:, jam] = 0; bq = np.clip(at[0][:, [ix[x] for x in BRA]].sum(1) * 3, 0, 1) * (np.linalg.norm(q[:, [0, 2]], axis=1) > .95) * (q[:, 1] > 1.2); bas = (sm(YH + .75, YH - .10, q[:, 1]) * (1 - bq))[:, None]; W0 *= 1 - bas; W0[:, ix["bassin"]] += bas[:, 0]; W0 /= np.maximum(W0.sum(1, keepdims=True), 1e-9); ell = lambda P, C, R: np.linalg.norm((P - C) / R, axis=1)
tr_.at = dict(W=W0.astype(np.float32), rib=(at[1] * sm(4.2, 4.8, q[:, 1])).astype(np.float32), bz=bq.astype(np.float32)); bas_ = decimer_l(Mail(tr_.V, tr_.T), 9500, [((OG + BM) * [0, .5, .5], .17 * k, 2.0), (CV, .62, 1.35), (Q["doigtsa_g"], 1.0, 1.7), (Q["doigtsa_d"], 1.0, 1.7)])
# --- pièces : dents, échardes du ventre, coeur de braise, yeux, chevelure, ramure, pendus
dents, ech = [], []
for sg, nb in ((1, 11), (-1, 10)):
    for x in np.linspace(-.8, .8, nb): y0 = BM[1] + sg * .034 * k * math.sqrt(1 - x * x * .8); p0 = np.array([x * .022 * k, y0 + sg * .01, BM[2] + .012 * k * (1 - abs(x))]); L = rng.uniform(.05, .10); dents.append(meche([p0 + [0, sg * .03, 0], p0 - [0, sg * L * .5, -.012], p0 - [x * .01, sg * L, 0]], [.018, .013, 0], .7, 3))
for i, y in enumerate(np.linspace(-.60, .60, 13)):
    for sg in (1, -1): r_ = math.sqrt(max(0, 1 - (y / RV[1]) ** 2)); L = rng.uniform(.16, .36) * r_ + .06; p0 = CV + [sg * (RV[0] * r_ + .03) - .05 * math.sin(y * 7), y + rng.normal() * .03, .10]; ech.append(meche([p0 + [sg * .06, 0, -.08], p0 + [-sg * L * .15, .02, .10], p0 + [-sg * L * .65, rng.normal() * .05, .09], p0 + [-sg * L, rng.normal() * .09, -.02]], [.040, .034, .020, 0], .8, 4))
coeur = bille(CV - [0, .02, .16], [.17, .24, .15], 11, 14); coeur.V += coeur.normales() * ((fbm(coeur.V, 6, 3, 50) - .5) * .12)[:, None]; att = [tube(lisse_courbe([CV + np.array(a_), CV + np.array(a_) * [.6, .7, 1] + [.02, 0, .02], CV + np.array([a_[0] * .3, a_[1] * .28 - .02, -.14])], 6), np.linspace(.035, .02, 6), 5) for a_ in ((.05, .66, -.10), (-.08, .60, -.18), (.17, -.50, -.12), (-.14, -.55, -.10), (.0, -.66, -.05), (.22, .15, -.2), (-.22, .05, -.2))]
yeux = [bille(o_ + np.array([0, -.002, .0]) * k, np.array([.0072, .0072, .0072]) * k, 7, 9) for o_ in (OG, OD)]
cr = A["tete"] * [0, 1, 1]; CT = np.array([0, (OG[1] + hi.V[:, 1].max()) / 2, (OG[2] + cr[2]) / 2 - .10]); RT = np.array([.078, .105, .100]) * k; chev, qc = [], []
for i in range(46):
    a = (i / 46) * 2 * math.pi * .999 + rng.normal() * .05; fr = abs(((a + math.pi) % (2 * math.pi)) - math.pi); el = rng.uniform(.45, 1.15) if fr > .5 else rng.uniform(.95, 1.3); d = np.array([math.sin(a) * math.cos(el), math.sin(el), math.cos(a) * math.cos(el)]); p0 = CT + d * RT * .84; h_ = np.array([math.sin(a), 0, math.cos(a)]); L = rng.uniform(1.5, 3.1) * (1 if fr > .5 else .55)
    hz = lambda r, y: np.array([CT[0], y, CT[2]]) + h_ * [r * 1.0, 0, r * 1.05]; e_ = 1.0 + .5 * (fr > 2) ; P = [p0, p0 + d * [.10, .05, .10], hz(.50, CT[1] - .10), hz(.54 * e_, CT[1] - L * .30), hz(.60 * e_ + rng.normal() * .08, CT[1] - L * .6) + rng.normal(size=3) * .06, hz(.62 * e_ + rng.normal() * .12, CT[1] - L) + rng.normal(size=3) * .10]; r0 = rng.uniform(.035, .075) * (1 if fr > .5 else .6); chev.append(meche(lisse_courbe(P, 9), np.interp(np.linspace(0, 1, 9), [0, .2, .7, 1], [1, .95, .55, 0]) * r0, .9, 3)); qc.append(0 if fr > 2.0 else (1 if math.sin(a) > 0 else 2))
ram, qr = [], []
def branche(p, d, L, r, n, cote, prof=0):
    d = norm(np.asarray(d, float)); P = [np.asarray(p, float)]
    for j in range(n): d = norm(d + rng.normal(size=3) * .22 + [0, .06, 0]); P.append(P[-1] + d * L / n)
    ram.append(meche(P, np.linspace(r, r * .15, n + 1), 1., 6 if prof == 0 else 4 if prof == 1 else 3)); qr.append(cote)
    if prof < 2:
        for j in ((1, 2, 3) if prof == 0 else (1, 2)):
            if j < n: branche(P[j], d + rng.normal(size=3) * .75, L * .5, r * (1 - j / n * .8) * .55, 4 if prof == 0 else 3, cote, prof + 1)
    return P
ep = A["dos3"]; crochets = []
for sg, c_ in ((1, 0), (-1, 1)):
    o0 = np.array([sg * .42, A["bras_g"][1] - .10, A["bras_g"][2] - .22]); G1 = branche(o0, (sg * .95, .62, -.25), 2.5, .19, 6, c_); G2 = branche(o0 + [-sg * .18, .05, -.08], (sg * .45, 1.0, -.55), 2.4, .16, 6, c_); G3 = branche(o0 + [0, -.5, -.05], (sg * .8, .18, -.95), 1.9, .12, 5, c_); crochets += [(G1[-2], c_), (G2[-2], c_)] if sg > 0 else [(G1[-3], c_), (G3[-2], c_)]
cp = charger(dict(gender=.6, age=.6, muscle=.4, weight=.12, proportions=.4, height=.5), {}, 1.75); hp = quads(cp["corps"], 1); Wp = transport(hp.V, cp["V"], cp["W"], 3); Dp = sculpter(dict(cp, head={n: v * 1.95 / 1.75 for n, v in cp["head"].items()}), hp.V * 1.95 / 1.75, hp.normales(), Wp, 1.2, .045, .8)[0]
corde, pend, hpend, qp = [], [], [], []
for i, (cr_, c_) in enumerate(crochets):
    fp, Ap, Qp = etirer(cp, dict(cou=(1.35, .9, (.30, .95, .12 + .1 * i)), tete=(1., 1., (.45 - .3 * (i % 2), .80, .42)), bras=(1., .85, (.10 + .04 * i, -1, .04)), avant=(1.05, .85, (.03, -1, .10 + .05 * i)), pied=(1., .95, (.02, -.95, .35)), cuisse=(1., .85), tibia=(1., .82))); h_ = Mail(fp(hp.V, Wp), hp.T); h_.V += h_.normales() * (Dp * .9)[:, None]; no_ = Ap["cou"] * .35 + Ap["tete"] * .65; L = (1.15, 1.55, .8, 1.3)[i]; ac = np.asarray(cr_, float); R_ = ry((25, -70, 140, -15)[i]); h_.V = (h_.V - no_) @ R_.T + ac - [0, L, 0]; hpend.append(h_); pend.append(decimer_l(h_, 640, [(ac - [0, L - .16, 0], .2, 1.3)])); qp.append((ac, L, c_))
    P = [ac + [0, .10, 0], ac - [0, L * .35, 0], ac - [0, L * .7, 0], ac - [.02, L - .03, 0]]; corde.append(unir([tube(P, .030, 5), tube([ac - np.array([0, L, 0]) + np.array([math.sin(a) * .085, .01 * math.sin(3 * a), math.cos(a) * .085]) for a in np.linspace(0, 2 * math.pi, 9)], .024, 4), tube([ac + np.array([math.sin(a) * .07, math.cos(a) * .07, 0]) for a in np.linspace(0, 2 * math.pi, 7)], .028, 4)]))
P = [("corps", bas_, Mail(tr_.V, tr_.T)), ("dents", unir(dents), None), ("echardes", unir(ech), None), ("coeur", unir([coeur] + att), None), ("yeux", unir(yeux), None), ("cheveux", unir(chev), None), ("ramure", unir(ram), None), ("corde", unir(corde), None)] + [("p%d" % i, a_, b_) for i, (a_, b_) in enumerate(zip(pend, hpend))]; print({n: len(b) for n, b, _ in P}, sum(len(b) for _, b, _ in P))
CF = (OG + BM) * [0, .5, .5]
def gros(V): k1 = np.exp(-(np.linalg.norm(V - CF, axis=1) / (.13 * K)) ** 4); return V + (V - CF) * (k1 * 1.1)[:, None]
t = assembler(P, S, gros, .06, 1.2, 3); p, n = t.P, t.N; est = t.est; c1 = est("corps"); b1, b2, b3, b4 = fbm(p, 1.3, 4, 1), fbm(p, 5, 4, 2), fbm(p, 20, 4, 3), fbm(p, 70, 3, 4); rb, wa, bzz = attributs(p, tr_, ["rib", "W", "bz"]); S_ = lambda *x: wa[:, [ix[y + s] for y in x for s in ("_g", "_d")]].sum(1)
main_ = np.clip(S_("main", "doigtsa", "doigtsb", "pouce") + S_("avant") * .75 + S_("bras") * .15, 0, 1); vis = np.clip(wa[:, ix["tete"]] + wa[:, ix["machoire"]], 0, 1) * c1; bo = np.clip(sm(5.2, 3.7, p[:, 1] + (b1 - .5) * 1.8 + (b2 - .5) * .9) * (1 - bzz) + sm(.30, .62, main_ + (b2 - .5) * .9), 0, 1) * c1
# écorce morte partout, puis peau de noyée sur le buste et le visage
fib = fbm(p * [1, .18, 1], 16, 4, 11); t.matiere(np.ones_like(b1), 4, 1.5, (.62, .60, .60), .55, .030); t.pose(sm(.55, .35, fib) * .65, "0f0c0a", .85, h=-.012); t.pose(sm(.55, .75, fib) * .35, "6a635a", .7, h=.008); t.pose(sm(.54, .70, b1) * .35 * sm(.1, .6, n[:, 1] + .3), "3c4030", .8)
pe = c1 * (1 - bo); t.pose(pe, "7b756b", .42, h=0); t.h *= 1 - pe * .9; t.pose(pe * sm(.42, .62, b2) * .6, "5f5a58", .45); t.pose(pe * sm(.52, .72, fbm(p, 2.6, 4, 12)) * .6, "463d46", .4); t.pose(pe * sm(.55, .70, b3) * .35, "8e877a", .38); ve = craquelures(p, 2.2, .035, 13, .6); t.pose(pe * ve * .75, "1d1a1e", .5); t.h += pe * (ve * .008 + (b4 - .5) * .006 + (fbm(p * [1, .35, 1], 26, 3, 14) - .5) * .010)
t.pose(pe * sm(.3, .9, rb) * .3, "938b7c", .4); lz = c1 * sm(.18, .5, bo) * sm(.82, .5, bo); t.pose(lz * .7, "1a1210", .5, h=-.010); co = pe * sm(.60, .52, np.abs(fbm(p * [.8, .10, .8], 7, 3, 15) - .5) * 9) ; t.pose(co * sm(5.9, 4.9, p[:, 1]) * .55, "120b0a", .22)
# bouche, orbites, ventre
eg = np.minimum(ell(p, OG + np.array([0, -.002, .012]) * k, np.array([.0165, .0135, .026]) * k), ell(p, OD + np.array([0, -.002, .012]) * k, np.array([.0165, .0135, .026]) * k)); bg_ = ell(p, BM - [0, 0, .020 * k], np.array([.0235, .036, .046]) * k); t.pose(vis * sm(2.4, 1.05, eg) * .85, "17100f", .4); t.pose(vis * sm(1.12, 1.02, eg), "040203", .5); t.pose(vis * sm(1.55, 1.05, bg_) * .8, "1c0d0c", .25); t.pose(vis * sm(1.10, 1.02, bg_), "070203", .3); cou_ = vis * sm(1.9, 1.1, eg) * 0 + vis * sm(.012 * k, .002 * k, np.abs(np.abs(p[:, 0]) - OG[0] - .006 * np.sin(p[:, 1] * 9))) * sm(OG[1] + .01, OG[1] - .05, p[:, 1]) * sm(BM[1] - .5, BM[1], p[:, 1]) * sm(OG[2] - .10, OG[2] + .02, p[:, 2]); t.pose(cou_ * .85, "0a0606", .18)
fp_ = fente(p); ev = np.linalg.norm(fp_ / RV, axis=1); ins = c1 * sm(1.10, 1.0, np.linalg.norm(fp_ / (RV * [1.32, 1.04, 1.04]), axis=1)); bv = c1 * (1 - ins) * sm(2.1, 1.1, ev) * (p[:, 2] > CV[2] - .15); t.pose(bv * .9, "2a0e0b", .2); t.h += bv * (b3 - .5) * .05; t.matiere(ins, 13, .5, (.55, .30, .24), 1., .02, .22); t.pose(ins * sm(.45, .62, b3) * .8, "120403", .25); pf = ins * sm(.16, -.25, fp_[:, 2]); t.pose(pf * .45, "3a1206", .3)
t.pose(est("dents"), "6d6046", .3); t.pose(est("dents") * sm(.4, .7, b4) * .7, "261b10", .4); e_ = est("echardes"); t.pose(e_, "5d5343", .5); t.pose(e_ * sm(.45, .6, b3), "1c120d", .5); hc = est("coeur"); t.pose(hc, "2b0d08", .25); vc = craquelures(p, 7, .10, 16, .5); t.pose(hc * vc, "8a3208", .3); t.h -= hc * vc * .01; ch_ = est("cheveux"); t.pose(ch_ * .75, "120d0b", .6); t.pose(ch_ * sm(.5, .7, fbm(p * [1, .12, 1], 40, 3, 17)) * .5, "463a30", .6); y_ = est("yeux"); t.pose(y_, "c8a070", .1)
rm = est("ramure"); t.pose(rm * .35, "3a342e", .8); cd = est("corde"); t.pose(cd, "6a5a3e", .9); t.h += cd * np.sin((p[:, 1] + .5 * np.arctan2(n[:, 0], n[:, 2]) * .05) * 160) * .006; t.pose(cd * sm(.45, .7, b4) * .7, "2a2116", .9)
pp = est("p0", "p1", "p2", "p3"); t.h *= 1 - pp; t.pose(pp, "5b5148", .55); t.pose(pp * sm(.40, .62, b3) * .7, "39302b", .5); t.pose(pp * sm(.55, .70, b2) * .8, "231714", .4); t.pose(pp * craquelures(p, 9, .06, 18, .5) * .6, "120c0b", .6); t.h += pp * ((b4 - .5) * .008 + (b3 - .5) * .010)
for i, (ac, L, _) in enumerate(qp): y = ac[1] - L - p[:, 1]; tq = est("p%d" % i) * sm(.10, .16, y + (b3 - .5) * .1) * sm(1.05, .78, y + (b2 - .5) * .75); t.matiere(tq, 10, .35, (.42, .36, .30), .6, .006); t.pose(tq * sm(.45, .65, b2) * .7, "15110f", .9)
t.pose(sm(.70, .15, t.ao) * .75 * (1 - ins) * (1 - hc), "0a0808", .8); cv = np.clip(t.courbure(2), -1, 1); t.pose(sm(.15, .6, cv) * .25 * (1 - ins), "8d8476"); t.pose(sm(.15, .6, -cv) * .35, "0e0b0a")
br = craquelures(p, 3.0, .040, 19, .6); auto = sm(1.25, .15, np.linalg.norm((p - CV) / [1, 1.5, 1], axis=1)) * (p[:, 2] > CV[2] - .5); t.runes = np.clip(hc * (.18 + .82 * vc) + pf * (.28 + .5 * craquelures(p, 5, .07, 20, .5)) + c1 * (1 - ins) * br * auto * .8, 0, 1); t.fiss = np.clip(c1 * np.maximum(br, ve * .7), 0, 1); t.yeux = y_.copy(); t.al *= (.95 - .42 * pe * (1 - ins))[:, None]; t.ecrire("mere", None, None, 1024, 1024)
# --- squelette
o = Os(); o("socle", None, (0, 0, 0), (0, 1.3, 0))("bassin", "socle", (0, 1.3, 0), A["dos1"])
garde = [x for x in c["noms"] if x != "bassin" and x[:-2] not in ("cuisse", "tibia", "pied", "orteil")]
for x in garde: o(x, c["par"][x], A[x], Q[x])
for i, d in enumerate([(0, 0, -.55), (.55, 0, .10), (-.55, 0, .10)]): d = np.array(d); o.chaine("chev%s%%d" % "abc"[i], "tete", [CT + d * .9, CT + d + [0, -.75, 0], CT + d * 1.15 + [0, -1.5, 0], CT + d * 1.2 + [0, -2.3, 0]])
for s, sg in (("g", 1), ("d", -1)): o("ram_" + s, "dos3", (sg * .42, A["bras_g"][1] - .10, A["bras_g"][2] - .22), (sg * 2., A["bras_g"][1] + 1.1, A["bras_g"][2] - .8))
for i, (ac, L, c_) in enumerate(qp): o("corde%d" % i, "ram_" + "gd"[c_], ac, ac - [0, L, 0])("pendu%d" % i, "corde%d" % i, ac - [0, L, 0], ac - [0, L + 1.5, 0])
no = list(o); IX = {x: i for i, x in enumerate(no)}; m = t.m; W = np.zeros((len(m.V), len(no))); som = lambda k: np.unique(m.T[slice(*t.tr[k])]); i = som("corps"); V = m.V[i]; wb = attributs(V, tr_, ["W"])[0]
for x in garde + ["bassin"]: W[i, IX[x]] = wb[:, ix[x]]
so = sm(2.5, .7, V[:, 1]) * W[i, IX["bassin"]]; W[i, IX["socle"]] = so; W[i, IX["bassin"]] -= so; cage = W[i][:, [IX["bras_g"], IX["bras_d"], IX["clav_g"], IX["clav_d"]]]
for k_ in ("dents", "yeux"): W[som(k_), IX["tete"]] = 1
kd = som("dents"); W[kd, IX["machoire"]] = (m.V[kd][:, 1] < BM[1]) * 1.; W[kd, IX["tete"]] = 1 - W[kd, IX["machoire"]]
for k_ in ("echardes", "coeur"): j = som(k_); W[j] = 0; wv = cKDTree(m.V[i]).query(m.V[j] if k_ == "echardes" else np.tile(CV + [0, 0, .3], (len(j), 1)), k=6)[1]; W[j] = W[i][wv].mean(1)
def pieces(k_, L, fn):
    a = som(k_).min()
    for x, q_ in zip(L, fn): W[a:a + len(x.V)] = 0; yield x, q_, slice(a, a + len(x.V)); a += len(x.V)
for x, q_, s_ in pieces("cheveux", chev, qc):
    u = np.clip((CT[1] - .05 - x.V[:, 1]) / .75, -1, 3); b_ = "chev%s%%d" % "abc"[q_]; w0 = sm(.0, .35, u); W[s_, IX["tete"]] = 1 - w0; h0 = sm(.6, 1.2, u); h1 = sm(1.6, 2.2, u); W[s_, IX[b_ % 0]] = w0 * (1 - h0); W[s_, IX[b_ % 1]] = w0 * h0 * (1 - h1); W[s_, IX[b_ % 2]] = w0 * h0 * h1
for x, q_, s_ in pieces("ramure", ram, qr): u = sm(.15, .55, np.linalg.norm(x.V - o["ram_" + "gd"[q_]][1], axis=1)); W[s_, IX["ram_" + "gd"[q_]]] = u; W[s_, IX["dos3"]] = 1 - u
for x, q_, s_ in pieces("corde", corde, range(4)): W[s_, IX["corde%d" % q_]] = 1
for i_ in range(4): W[som("p%d" % i_), IX["pendu%d" % i_]] = 1
W /= np.maximum(W.sum(1, keepdims=True), 1e-9); mb0 = membres(squelette(c), c=charger(dict(gender=.02, age=.72, muscle=.35, weight=.08, proportions=.4, height=.5), {}, 1.95, True)); pickle.dump(dict(m=m, W=W, os=o, paumes={s: [x for x in mb0 if x["n"] == "b" + s][0]["paume"] for s in "gd"}), open(TMP + "/mere.pkl", "wb")); print("os", len(o), "poids nuls", (W.sum(1) < .5).sum())
