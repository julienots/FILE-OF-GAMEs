"""5. RAMPANT : chose blafarde des racines. Création originale sur anatomie MakeHuman (CC0) étirée : quatre membres trop longs, cou de serpent, tête lisse fendue de haut en bas."""
from humain import *
import pickle
S = 2048; rng = np.random.default_rng(5); K = 1.12
c = charger(dict(gender=.7, age=.62, muscle=.42, weight=.05, proportions=.35, height=.55), {"armslegs/hand-fingers-length-incr": .8, "torso/torso-scale-depth-decr": .4, "neck/neck-scale-horiz-decr": .5}, 1.95)
ix = {n: i for i, n in enumerate(c["noms"])}; hi = quads(c["corps"], 2); V0 = hi.V.copy(); Wh = transport(V0, c["V"], c["W"], 3); D, rib, ver = sculpter(c, V0, hi.normales(), Wh, 1.5, .055, .8); w = lambda *n: Wh[:, [ix[x] for x in n]].sum(1)
sp = dict(bassin=(.95, .88), dos1=(1.1, .78), dos2=(1.05, .80), dos3=(1., .86), cou=(3.0, .72), clav=(1.0, .92), bras=(1.75, .82), avant=(1.95, .80), main=(1.45, .95), doigtsa=(2.0, .95), doigtsb=(2.0, .92), pouce=(1.9, .95), cuisse=(1.25, .72, (.05, -1, .02)), tibia=(1.45, .74, (.02, -1, -.05)), pied=(1.35, .9), orteil=(1.8, 1.))
f, A, Q = etirer(c, sp); hi.V = f(V0, Wh); N = hi.normales(); hi.V = hi.V + N * (D * 1.1 + ver * .012)[:, None]; b0 = hi.V[:, 1].min(); hi.V = (hi.V - [0, b0, 0]) * K; A = {n: (a - [0, b0, 0]) * K for n, a in A.items()}; Q = {n: (a - [0, b0, 0]) * K for n, a in Q.items()}; hi.at = dict(W=Wh.astype(np.float32), rib=rib.astype(np.float32), ver=ver.astype(np.float32)); hd_ = (w("tete", "machoire") - .30); cou = couper(hi, lambda P: hd_)
# --- tête : fuseau lisse, un peu vrillé, sans rien ; la fente fait le visage
CT = A["tete"] + np.array([0, .100, .050]) * K; R3 = np.array([.078, .165, .125]) * K
def surf(d, g=1.): d = norm(np.asarray(d, float)); X, Y, Z = d[..., 0], d[..., 1], d[..., 2]; b = sm(0, -1., Y); r = np.stack([X * R3[0] * (1 - .30 * b), Y * R3[1], Z * R3[2] * np.where(Z > 0, 1., .92) * (1 - .10 * b) + .030 * K * b * sm(-.2, .6, Z)], -1); r[..., 0] -= np.sign(X) * .010 * K * np.exp(-((Y - .15) / .3) ** 2) * sm(.3, .8, np.abs(X)); return CT + r * g
def sphere(n1, n2, g=1.):
    la, lo = np.meshgrid(np.linspace(0, 2 * np.pi, n2, endpoint=False), np.linspace(-np.pi / 2, np.pi / 2, n1)); dd = np.stack([np.sin(la) * np.cos(lo), np.sin(lo), np.cos(la) * np.cos(lo)], -1).reshape(-1, 3); T = [(j * n2 + i, j * n2 + (i + 1) % n2, (j + 1) * n2 + (i + 1) % n2) for j in range(n1 - 1) for i in range(n2)] + [(j * n2 + i, (j + 1) * n2 + (i + 1) % n2, (j + 1) * n2 + i) for j in range(n1 - 1) for i in range(n2)]; return orienter(Mail(*souder(surf(dd, g), np.array(T), 1e-6)))
crane = sphere(90, 110); crane.V += crane.normales() * ((fbm(crane.V, 16, 3, 3) - .5) * .010 + .0045 * np.exp(-((np.abs(crane.V[:, 0]) - .012) / .007) ** 2) * sm(-.02, .05, crane.V[:, 2] - CT[2]))[:, None]
stalk = tube(lisse_courbe([A["cou"] * .3 + A["tete"] * .7, A["tete"] + [0, .02, 0], CT + [0, -.05, -.02]], 8), np.linspace(.040, .050, 8) * K, 18)
hc = voxel(unir([boucher(Mail(cou.V, cou.T)), Mail(crane.V, crane.T), stalk]), .0046, 2)
def fondre(m, n):
    """Lissage franc de l'anneau où le cou coupé rejoint la tige : aucun ressaut."""
    e = m.aretes(); N_ = len(m.V); G_ = sparse.coo_matrix((np.ones(len(e) * 2), (np.r_[e[:, 0], e[:, 1]], np.r_[e[:, 1], e[:, 0]])), (N_, N_)).tocsr(); dg_ = np.maximum(np.asarray(G_.sum(1)).ravel(), 1)[:, None]; bd = cou.V[np.abs(w_cou) < .02]; y0, y1 = bd[:, 1].min(), bd[:, 1].max(); y = m.V[:, 1]; print("  raccord du cou", y0.round(3), y1.round(3), "tete", A["tete"].round(3)); w_ = (sm(y0 - .055, y0 - .015, y) * sm(y1 + .045, y1 + .010, y) * (np.linalg.norm(m.V[:, [0, 2]] - A["tete"][[0, 2]], axis=1) < .16))[:, None]
    for _ in range(n): m.V = m.V + w_ * .6 * (G_ @ m.V / dg_ - m.V)
hdv = attributs(cou.V, Mail(hi.V, hi.T, None, hd=hd_.astype(np.float32)), ["hd"])[0]; w_cou = hdv; fondre(hc, 160)
# fente verticale : lame dentelée + poche intérieure
ZF = CT[2] - .035 * K
def lame():
    nz, ny = 26, 90; Y, Z = np.meshgrid(np.linspace(CT[1] - .160 * K, CT[1] + .180 * K, ny), np.linspace(ZF, CT[2] + .22 * K, nz)); mi = .006 * np.sin(Y * 37) + .003 * np.sin(Y * 91 + 1); h = .0022 + .0035 * np.abs(((Y * 58) % 1) - .5) * sm(ZF, CT[2] + .05, Z); e = sm(CT[1] - .155 * K, CT[1] - .11 * K, Y) * .8 + .2; a, b = mi + h * e, mi - h * e; V = np.concatenate([np.stack([a, Y, Z], -1).reshape(-1, 3), np.stack([b, Y, Z], -1).reshape(-1, 3)]); n = nz * ny; T = []
    for j in range(nz - 1):
        for i in range(ny - 1): p = j * ny + i; T += [(p, p + 1, p + ny + 1), (p, p + ny + 1, p + ny), (n + p, n + p + ny + 1, n + p + 1), (n + p, n + p + ny, n + p + ny + 1)]
    B_ = [j * ny for j in range(nz)] + [(nz - 1) * ny + i for i in range(1, ny)] + [j * ny + ny - 1 for j in range(nz - 2, -1, -1)] + [i for i in range(ny - 2, 0, -1)]
    for p, q in zip(B_, B_[1:] + B_[:1]): T += [(p, q, n + q), (p, n + q, n + p)]
    return orienter(Mail(V, np.array(T)))
def moins(m, L):
    bpy = bpy_(); a = vers_bpy(m, "a"); bs = []
    for i, x in enumerate(L): b = vers_bpy(x, "b%d" % i); bs.append(b); d = a.modifiers.new("b%d" % i, "BOOLEAN"); d.operation = "DIFFERENCE"; d.object = b; d.solver = "FLOAT" if "FLOAT" in [q.identifier for q in d.bl_rna.properties["solver"].enum_items] else "FAST"
    o = de_bpy(a); [bpy.data.objects.remove(x, do_unlink=True) for x in [a] + bs]; return o
poche = sphere(30, 40, 1.); poche.V = CT + [0, .0, .012 * K] + (poche.V - CT) * [.70, .84, .78]; hc2 = moins(hc, [lame(), poche]); at = attributs(hc2.V, hi, ["W", "rib", "ver"]); q = hc2.V; print("corps", len(hc), "->", len(hc2), q.min(0).round(2), q.max(0).round(2))
dans = np.linalg.norm((q - CT - [0, 0, .012 * K]) / (R3 * [.70, .84, .78]), axis=1); ouv = sm(1.10, 1.02, dans) * sm(-.10, -.02, (q[:, 2] - ZF) + .1) * (np.linalg.norm(q - CT, axis=1) < .25)
tt = sm(A["tete"][1] - .07, A["tete"][1] + .02, q[:, 1]) * (np.linalg.norm(q[:, [0, 2]] - CT[[0, 2]], axis=1) < .24); W0 = at[0].copy(); W0[:, ix["cou"]] += W0[:, ix["tete"]] + W0[:, ix["machoire"]]; W0[:, [ix["tete"], ix["machoire"]]] = 0; W0 *= 1 - tt[:, None]; W0[:, ix["tete"]] += tt; W0 /= W0.sum(1, keepdims=True)
mi = .006 * np.sin(q[:, 1] * 37); pav = sm(ZF - .010, ZF + .055, q[:, 2] + .25 * np.abs(q[:, 0])) * tt * sm(CT[1] - .158 * K, CT[1] - .105 * K, q[:, 1]) * sm(CT[1] + .178 * K, CT[1] + .125 * K, q[:, 1] - .3 * (q[:, 2] - CT[2])); hc2.at = dict(W=W0.astype(np.float32), rib=at[1], ver=at[2], ouv=ouv.astype(np.float32), pav=pav.astype(np.float32), tt=tt.astype(np.float32))
# --- dents aiguilles, langue, griffes
dents, qd = [], []; sel = hc2.V
for sg in (1, -1):
    for rang, nb in ((0, 21), (1, 15)):
        for y in np.linspace(CT[1] - .125 * K, CT[1] + .125 * K, nb):
            y = y + rng.normal() * .003; xx = .006 * math.sin(y * 37) + sg * (.0035 if rang == 0 else .016) ; k = (np.abs(sel[:, 1] - y) < .012) & (np.abs(sel[:, 0] - xx) < .010) & (hc2.at["ouv"] < .5); zf = (sel[k][:, 2].max() if k.any() else CT[2] + .1) - (.010 if rang == 0 else .024); lo = rng.uniform(.026, .050) * (1.15 if rang == 0 else .9) * K; dents.append(meche([(xx + sg * .004, y, zf - .012), (xx - sg * lo * .30, y + rng.normal() * .003, zf + lo * .28), (xx - sg * lo * .62, y + rng.normal() * .006, zf + lo * .75)], [.0050 * K, .0034 * K, 0], .9, 3)); qd.append(sg)
LG = lisse_courbe([CT + [0, -.05, -.02], CT + [.004, -.04, .05], CT + [-.004, -.055, .09], CT + [.006, -.10, .085], CT + [0, -.13, .055]], 12) ; lang = tube(LG, np.interp(np.linspace(0, 1, 12), [0, .5, .9, 1], [.018, .013, .007, .002]) * K, 6)
o0 = squelette(c); mb0 = membres(o0, c=charger(dict(gender=.7, age=.62, muscle=.42, weight=.05, proportions=.35, height=.55), {}, 1.95, True)); gri = []; md = lambda n: A[n]
# Les deux lèvres se touchent presque : on décime, déplie et cuit la gueule OUVERTE, puis on la referme par l'inverse exacte.
HZ = np.array([.030 * K, CT[1], ZF - .012]); OUV = math.radians(42)
def charniere(V, wl, inverse=False):
    """wl : poids signé de la mâchoire (+ gauche, - droite)."""
    V = np.asarray(V, float).copy(); wl = np.asarray(wl, float)
    for sg in (1, -1): k = wl * sg > 1e-5; w_ = np.abs(wl[k])[:, None, None]; a = OUV * sg; R_ = np.array([[math.cos(a), 0, math.sin(a)], [0, 1, 0], [-math.sin(a), 0, math.cos(a)]]); M_ = np.eye(3) * (1 - w_) + R_ * w_; h_ = HZ * [sg, 1, 1]; V[k] = h_ + np.einsum("nij,nj->ni", np.linalg.inv(M_) if inverse else M_, V[k] - h_)
    return V
hc2.at["wl"] = (pav * W0[:, ix["tete"]] * np.where(q[:, 0] > mi + .003 * np.sin(q[:, 1] * 91 + 1), 1, -1)).astype(np.float32); hco = Mail(charniere(hc2.V, hc2.at["wl"]), hc2.T, None, **hc2.at)
wd = np.concatenate([np.full(len(g.V), sg) for g, sg in zip(dents, qd)]).astype(np.float32); dn_ = unir(dents); dn_o = Mail(charniere(dn_.V, wd), dn_.T, None, wl=wd)
pavG = decimer_l(Mail(hco.V, hco.T), 8450, [(CT, .21 * K, 1.8), (A["cou"] * .35 + A["tete"] * .65, .10 * K, 1.5), (Q["main_g"], .16, 1.45), (Q["main_d"], .16, 1.45)])
P = [("corps", pavG, Mail(hco.V, hco.T)), ("dents", dn_o, None), ("langue", lang, None)]; print({n: len(b) for n, b, _ in P}, sum(len(b) for _, b, _ in P))
def gros(V): k = np.exp(-(np.linalg.norm(V - CT, axis=1) / (.20 * K)) ** 4); return V + (V - CT) * (k * 1.1)[:, None]
t = assembler(P, S, gros, .014, .35, 3); PO, VO = t.P.copy(), t.m.V.copy() # positions ouvertes
def refermer(X, pi): # pi : pièce de chaque point
    wl = np.zeros(len(X), np.float32); k = pi == 0; wl[k], = attributs(X[k], hco, ["wl"]); k = pi == 1; wl[k] = dn_o.at["wl"][cKDTree(dn_o.V).query(X[k])[1]]; return charniere(X, wl, True)
pv_ = np.zeros(len(t.m.V), int)
for i_, k_ in enumerate(("corps", "dents", "langue")): pv_[np.unique(t.m.T[slice(*t.tr[k_])])] = i_
t.P = refermer(PO, t.piece).astype(np.float32); t.m.V = refermer(VO, pv_); p, n = t.P, t.N; c1 = t.est("corps"); b1, b2, b3, b4 = fbm(p, 5, 4, 1), fbm(p, 20, 4, 2), fbm(p, 80, 3, 3), fbm(p, 260, 2, 4); rb, vr, ov, te, wa = attributs(PO, hco, ["rib", "ver", "ouv", "tt", "W"]); ov = ov * c1
# peau de noyé : craie, veines bleues, hématomes, terre aux extrémités
t.pose(np.ones_like(b1), "8f8a80", .62); t.pose(sm(.40, .65, b1) * .7, "7a7672"); t.pose(sm(.48, .70, b2) * .55, "9c958a", .4); t.pose(sm(.55, .72, fbm(p, 9, 4, 9)) * .65, "5b4f58", .42); t.pose(sm(.60, .74, fbm(p, 14, 4, 10)) * .55, "4e5140", .45)
ve = craquelures(p, 9, .035, 11, .55) * sm(.42, .58, fbm(p, 4, 3, 12)); v2 = craquelures(p, 24, .05, 13, .6) * sm(.48, .6, fbm(p, 7, 3, 14)); t.pose(ve * .55, "3d4658"); t.pose(v2 * .40, "4a4252"); t.h += ve * .0014
t.pose(sm(.35, .9, rb) * .35, "a59d8f", .4); t.pose(sm(.3, .0, rb) * sm(.5, .9, wa[:, ix["dos2"]] + wa[:, ix["dos3"]]) * .30, "453d42"); pl = fbm(p * [1, .3, 1], 55, 3, 16); t.h += c1 * ((pl - .5) * .0035 + (b4 - .5) * .0010 - craquelures(p, 60, .08, 17, .7) * .0006)
ext = np.clip(wa[:, [ix[x + s] for x in ("doigtsa", "doigtsb", "pouce", "pied", "orteil") for s in ("_g", "_d")]].sum(1) + .55 * wa[:, [ix[x + s] for x in ("main",) for s in ("_g", "_d")]].sum(1), 0, 1) * c1; t.pose(ext * sm(.15, .55, b2 + ext * .35) * .9, "15110e", .5); av_ = np.clip(wa[:, [ix["avant_g"], ix["avant_d"], ix["tibia_g"], ix["tibia_d"]]].sum(1), 0, 1); t.pose(av_ * sm(.46, .62, b2 * .6 + b1 * .4) * .8, "241d18", .55)
dg = np.clip(wa[:, [ix[x + s] for x in ("doigtsb", "orteil") for s in ("_g", "_d")]].sum(1), 0, 1) * c1; t.pose(dg * sm(.5, .95, dg) * .8, "070606", .22)
pla = c1 * (1 - te) * sm(.685, .74, fbm(p, 8, 5, 21)); t.pose(pla * .9, "24100f", .3, h=-.003); t.pose(sm(0, .3, pla) * sm(.7, .3, pla) * .8, "150b0d", .3)
# tête : craie tendue, fente bordée de chair
t.pose(te * c1 * .5, "a09a8e", .34); t.pose(te * c1 * sm(.5, .7, b2) * .5, "7d7274", .36); fx = np.abs(p[:, 0] - .006 * np.sin(p[:, 1] * 37)); lev = te * c1 * (1 - ov) * sm(.026, .004, fx) * sm(ZF - .01, ZF + .05, p[:, 2]); t.pose(lev * .9, "4a1a1a", .18); t.pose(lev * sm(.4, .9, lev), "260a0c", .14); rid = te * c1 * (1 - ov) * sm(.07, .02, fx) * sm(ZF, ZF + .06, p[:, 2]); t.h += rid * np.sin(p[:, 1] * 420 + b2 * 6) * .0011
t.pose(ov, "3a0d10", .14); t.pose(ov * sm(.45, .7, b3) * .8, "5b2222", .12); pz = np.linalg.norm((p - CT - [0, 0, .012 * K]) / (R3 * [.70, .84, .78]), axis=1); t.pose(ov * sm(.115 * K, .02 * K, p[:, 2] - CT[2] + .02) * .95, "080102", .25); t.h += ov * np.sin(p[:, 1] * 120 + b2 * 14 + p[:, 2] * 40) * .0012 * sm(.3, .7, b1); t.pose(ov * craquelures(p, 40, .06, 23, .5) * .6, "120305", .15)
dn = t.est("dents"); t.pose(dn, "8d8262", .25); t.pose(dn * sm(.4, .7, b3) * .7, "3c2c18", .3); la = t.est("langue"); t.pose(la, "4a1c22", .12); t.pose(la * sm(.4, .7, b3) * .6, "1d090d", .12)
t.pose(sm(.65, .2, t.ao) * .7 * (1 - ov), "120f12", .6); cv = np.clip(t.courbure(2), -1, 1); t.pose(sm(.15, .6, cv) * .25 * c1 * (1 - ext), "b0a898", .36); t.pose(sm(.15, .6, -cv) * .35 * c1, "2a2328"); t.ru = np.clip(t.ru - .14 * sm(.5, .7, fbm(p, 6, 3, 25)), .06, .9)
t.runes = ve * c1 * (1 - ext) * .28 + ov * sm(.05, .0, p[:, 2] - ZF) * .10; t.fiss = np.clip(c1 * craquelures(p, 11, .05, 31, .5) * sm(.45, .6, b1), 0, 1); t.yeux = np.zeros_like(b1); t.al *= (.92 - .50 * c1 * (1 - ov) * (1 - ext * .5))[:, None]; t.al[:] = np.where((c1 * (1 - ov) > .5)[:, None], t.al * np.array([1.0, .98, .93], np.float32), t.al); t.ecrire("rampant", None, None, 1024, 1024)
# --- squelette
o = Os()
for x in c["noms"]:
    if x not in ("machoire", "cou"): o(x, "cou2" if x == "tete" else c["par"][x], A[x], Q[x] if x != "tete" else CT + [0, .1, 0])
    elif x == "cou": a, b = A["cou"], A["tete"]; o("cou0", "dos3", a, a + (b - a) / 3)("cou1", "cou0", a + (b - a) / 3, a + (b - a) * 2 / 3)("cou2", "cou1", a + (b - a) * 2 / 3, b)
hz = np.array([.030 * K, CT[1], ZF - .012]); o("gueule_g", "tete", hz, hz + [.02, 0, .12]); o("gueule_d", "tete", hz * [-1, 1, 1], hz * [-1, 1, 1] + [-.02, 0, .12]); o("langue0", "tete", LG[0], LG[4]); o("langue1", "langue0", LG[4], LG[8]); o("langue2", "langue1", LG[8], LG[11])
no = list(o); IX = {x: i for i, x in enumerate(no)}; m = t.m; W = np.zeros((len(m.V), len(no))); som = lambda k: np.unique(m.T[slice(*t.tr[k])]); i = som("corps"); wb, wl_ = attributs(VO[i], hco, ["W", "wl"]); pv = np.abs(wl_)
for x in c["noms"]:
    if x not in ("cou", "machoire"): W[i, IX[x]] = wb[:, ix[x]]
u, _ = seg(m.V[i], A["cou"], A["tete"]); wc = wb[:, ix["cou"]]; u = u * 3; W[i, IX["cou0"]] = wc * sm(1.4, .6, u); W[i, IX["cou2"]] = wc * sm(1.6, 2.4, u); W[i, IX["cou1"]] = wc - W[i, IX["cou0"]] - W[i, IX["cou2"]]
g_ = np.minimum(pv, W[i, IX["tete"]]); cote = wl_ > 0; W[i, IX["gueule_g"]] = g_ * cote; W[i, IX["gueule_d"]] = g_ * ~cote; W[i, IX["tete"]] -= g_
i = som("dents").min()
for g, sg in zip(dents, qd): W[i:i + len(g.V), IX["gueule_g" if sg > 0 else "gueule_d"]] = 1; i += len(g.V)
i = som("langue"); u = cKDTree(LG).query(m.V[i])[1] / 11 * 3; W[i, IX["langue0"]] = sm(1.4, .6, u); W[i, IX["langue2"]] = sm(1.6, 2.4, u); W[i, IX["langue1"]] = 1 - W[i, IX["langue0"]] - W[i, IX["langue2"]]
W /= np.maximum(W.sum(1, keepdims=True), 1e-9); pickle.dump(dict(m=m, W=W, os=o, K=K, paumes={s: [x for x in mb0 if x["n"] == "b" + s][0]["paume"] for s in "gd"}), open(TMP + "/rampant.pkl", "wb")); print("os", len(o), {k: o[k][1].round(2).tolist() for k in ("bassin", "dos3", "tete", "bras_g", "avant_g", "main_g", "cuisse_g", "tibia_g", "pied_g")}, Q["doigtsb_g"].round(2))
