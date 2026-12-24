"""10. CELUI QUI REGARDE : silhouette noire filiforme, ramure faite de bras et de mains, visage lisse où s'ouvrent les yeux. Création originale sur anatomie MakeHuman (CC0) étirée."""
from humain import *
import pickle
S = 2048; rng = np.random.default_rng(10); K = 3.07
c = charger(dict(gender=.8, age=.80, muscle=.38, weight=.05, proportions=.35, height=.6), {"armslegs/hand-fingers-length-incr": .8, "torso/torso-scale-depth-decr": .3, "neck/neck-scale-horiz-decr": .4}, 1.95, True)
ix = {n: i for i, n in enumerate(c["noms"])}; hi = quads(c["corps"], 2); V0 = hi.V.copy(); Wh = transport(V0, c["V"], c["W"], 3); D, rib, ver = sculpter(c, V0, hi.normales(), Wh, 1.5, .045, .8); w = lambda *n: Wh[:, [ix[x] for x in n]].sum(1)
DO = ["d%d%s" % (i, j) for i in (2, 3, 4, 5) for j in "ab"]; sp = dict(bassin=(1., .80), dos1=(1.05, .72), dos2=(1.0, .74), dos3=(1., .82), cou=(2.3, .70), tete=(1, 1), clav=(.88, .85), bras=(2.55, .80), avant=(2.85, .80), main=(1.7, .85), pouce=(2.2, .85), cuisse=(1.16, .74, (.02, -1, .02)), tibia=(1.28, .74, (.01, -1, -.05)), pied=(1.3, .85), orteil=(1.6, .9)); sp.update({d: (2.5, .85) for d in DO})
f, A, Q = etirer(c, sp); lo = min((A["orteil_g"][1], A["pied_g"][1])); hi.V = f(V0, Wh); N = hi.normales(); hi.V = hi.V + N * (D * 1.15 + ver * .010)[:, None]; bas = hi.V[:, 1].min(); hi.V[:, 1] -= bas; hi.V *= K
A = {n: (a - [0, bas, 0]) * K for n, a in A.items()}; Q = {n: (a - [0, bas, 0]) * K for n, a in Q.items()}; hi.at = dict(W=Wh.astype(np.float32), rib=rib.astype(np.float32), ver=ver.astype(np.float32), hd=(w("tete", "machoire") - .30).astype(np.float32)); tr_ = hi; cou = couper(hi, lambda P: hi.at["hd"])
# --- crâne lisse
CT = A["tete"] + np.array([0, .235, .06]); 
def face(d):
    d = norm(np.asarray(d, float)); X, Y, Z = d[..., 0], d[..., 1], d[..., 2]; b = sm(.0, -1., Y); r = np.stack([X * .232 * (1 - .42 * b) * (1 + .10 * sm(-.1, .7, Y)), Y * .46 * (1 + .06 * b), Z * np.where(Z > 0, .262, .285) * (1 - .22 * b * (Z < 0)) * (1 - .05 * sm(.2, .9, Y))], -1); r[..., 0] -= np.sign(X) * .020 * np.exp(-((Y - .12) / .3) ** 2) * sm(.35, .8, np.abs(X)); r[..., 2] += .02 * np.exp(-((Y + .15) / .5) ** 2) * sm(.6, 1, Z); r[..., 2] += .05 * b; return CT + r
def dr(la, lo_): la, lo_ = la * RAD, lo_ * RAD; return np.array([math.sin(la) * math.cos(lo_), math.sin(lo_), math.cos(la) * math.cos(lo_)])
def oeil(la, lo_, r, q=0.):
    d = dr(la, lo_); p = face(d); a, b = face(dr(la + 1, lo_)) - p, face(dr(la, lo_ + 1)) - p; n = norm(np.cross(a, b)); v = norm(np.array([0, 1., 0]) - n * n[1]); u = np.cross(v, n); g = q * RAD; u, v = u * math.cos(g) + v * math.sin(g), v * math.cos(g) - u * math.sin(g); return dict(p=p, n=n, u=u, v=v, r=r, d=d)
GR = [oeil(15, 5, .092, -8), oeil(-24, 24, .064, 14), oeil(-14, -19, .052, 6), oeil(40, -17, .044, -20), oeil(26, 40, .047, 10), oeil(-52, -2, .042, -6)]
PE = []
for _ in range(4000):
    if len(PE) >= 22: break
    la, l2, r = rng.uniform(-105, 105), rng.uniform(-62, 66), rng.choice([.012, .016, .020, .026, .032]); e = oeil(la, l2, r, rng.uniform(-30, 30))
    if all(np.linalg.norm(e["p"] - q["p"]) > 1.55 * (r + q["r"]) + .006 for q in GR + PE): PE.append(e)
n1, n2 = 72, 96; la, lo_ = np.meshgrid(np.linspace(0, 2 * np.pi, n2, endpoint=False), np.linspace(-np.pi / 2, np.pi / 2, n1)); dd = np.stack([np.sin(la) * np.cos(lo_), np.sin(lo_), np.cos(la) * np.cos(lo_)], -1).reshape(-1, 3); T = [(j * n2 + i, j * n2 + (i + 1) % n2, (j + 1) * n2 + (i + 1) % n2) for j in range(n1 - 1) for i in range(n2)] + [(j * n2 + i, (j + 1) * n2 + (i + 1) % n2, (j + 1) * n2 + i) for j in range(n1 - 1) for i in range(n2)]
crane = orienter(Mail(*souder(face(dd), np.array(T), 1e-5))); crane = subdiviser(crane, 1); Nc = crane.normales(); H_ = np.zeros(len(crane.V))
for e in GR: d = np.linalg.norm(crane.V - e["p"], axis=1) / e["r"]; H_ += e["r"] * (.30 * np.exp(-((d - 1.12) / .30) ** 2) - .22 * np.exp(-(d / .75) ** 2))
crane.V += Nc * (H_ + (fbm(crane.V, 9, 3, 3) - .5) * .02)[:, None]
stalk = tube(lisse_courbe([A["cou"] * .35 + A["tete"] * .65, A["tete"] + [0, .02, 0], CT + [0, -.12, -.03]], 8), [.085, .09, .098, .105, .112, .12, .12, .11], 20)
hc = voxel(unir([Mail(cou.V, cou.T), Mail(crane.V, crane.T), stalk]), .0125, 2); at = attributs(hc.V, tr_, ["W", "rib", "ver"]); W0 = at[0]; tt = sm(A["tete"][1] - .16, A["tete"][1] + .05, hc.V[:, 1]) * (np.linalg.norm(hc.V[:, [0, 2]] - CT[[0, 2]], axis=1) < .5); W0 = W0 * (1 - tt[:, None]); W0[:, ix["tete"]] += tt; W0[:, ix["tete"]] += W0[:, ix["machoire"]]; W0[:, ix["machoire"]] = 0; W0 /= W0.sum(1, keepdims=True); hc.at = dict(W=W0, rib=at[1], ver=at[2])
print("corps haute def", len(hc), hc.V.min(0), hc.V.max(0))
# --- bras et mains de la ramure
o0 = squelette(c); pm = np.cross(norm(o0["main_g"][2] - o0["main_g"][1]), c["head"]["d2a_g"] - c["head"]["d5a_g"]); pm = pm * -np.sign(pm[0]); FG = ["d%d%s_g" % (i, j) for i in (2, 3, 4, 5) for j in "ab"]; km = (w("avant_g", "main_g", "pouce_g", *FG) > .5); av = norm(c["head"]["main_g"] - c["head"]["avant_g"]); km &= ((V0 - c["head"]["avant_g"]) @ av) > .03; b_ = Mail(V0 + hi.normales() * 0, hi.T, None, W=Wh); b_.V = V0 + 0; hh = b_.garder(km); 
sel = w("main_g", "pouce_g", *FG); hh_n = hh.normales(); hb = decimer(Mail(hh.V, hh.T), 250, (hh.V @ av > (c["head"]["main_g"] @ av)).astype(float) * .85); Wb = transport(hb.V, hh.V, hh.at["W"], 4); Whh = hh.at["W"]
def main_(curl, ecart, sg):
    """Bras et main redressés selon +Y, paume +Z ; poignet à l'origine, échelle humaine étirée."""
    sp2 = {}; 
    def vers(n, d): u = norm(c["tail"][n] - c["head"][n]); d = norm(np.asarray(d, float)); return rep(d, np.array([0, 0, 1.])) @ rep(u, pm).T
    sp2["avant_g"] = (1.9, .85, vers("avant_g", (0, 1, 0))); sp2["main_g"] = (1.5, .9, vers("main_g", (0, 1, .08)))
    for i, e in zip((2, 3, 4, 5), (-15, -4, 7, 20)):
        a = (e * ecart) * RAD; k1, k2 = curl[i - 2] * 42 * RAD, curl[i - 2] * 100 * RAD
        for j, k_ in (("a", k1), ("b", k2)): sp2["d%d%s_g" % (i, j)] = (2.5, .95, vers("d%d%s_g" % (i, j), (math.sin(a) * math.cos(k_), math.cos(a) * math.cos(k_), math.sin(k_))))
    sp2["pouce_g"] = (2.1, .95, vers("pouce_g", (-.75 * ecart, .75, .25 + curl[4])))
    g, A_, Q_ = etirer(c, sp2); r = [g(x.V, W_) - A_["main_g"] for x, W_ in ((hh, Whh), (hb, Wb))]
    for x in r: x[:, 0] *= sg
    return r, (A_["d3a_g"] - A_["main_g"])[1]
def poser(V, P, ech):
    """Plie un bras droit (+Y) le long de la courbe P : le poignet est à 55 % de la courbe."""
    d = norm(np.gradient(P, axis=0)); L_ = np.r_[0, np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]; ref = np.array([0, .25, 1.]); s_ = V[:, 1] * ech + L_[-1] * .5; s_ = np.maximum(s_, 0); q = np.stack([np.interp(s_, L_, P[:, k]) for k in range(3)], 1) + np.maximum(s_ - L_[-1], 0)[:, None] * d[-1]; D_ = norm(np.stack([np.interp(s_, L_, d[:, k]) for k in range(3)], 1)); z = norm(ref - D_ * (D_ @ ref)[:, None]); x = np.cross(D_, z); return q + (x * V[:, :1] + z * V[:, 2:]) * ech, d, L_
RA, bas_, haut_, os_r = {}, [], [], []; bx = []; bh = []
for s, sg in (("g", 1), ("d", -1)):
    p0 = face(dr(sg * 62, 52)) - [sg * .03, .04, 0]; j = rng.normal(size=(5, 3)) * .05; B_ = lisse_courbe(p0 + np.array([(0, 0, 0), (.34, .30, -.18), (.62, .84, -.30), (.56, 1.42, -.16), (.80, 1.92, .08)]) * [sg, .93 if sg < 0 else 1, 1] + j * [[0], [1], [1], [1], [1]], 14); rr = np.interp(np.linspace(0, 1, 14), [0, .3, .8, 1], [.072, .055, .040, .030]); RA[s] = B_
    bx.append(tube(B_, rr, 8)); Bf = lisse_courbe(B_, 90); rf = np.interp(np.linspace(0, 1, 90), [0, .3, .8, 1], [.072, .055, .040, .030]); h_ = tube(Bf, rf * (1 + .22 * np.cos(np.linspace(0, 1, 90) * 2 * np.pi * 3)), 28); a_ = h_.normales(); h_.V += a_ * ((fbm(h_.V, 9, 4, 9) - .5) * .035 + (fbm(h_.V * [1, .3, 1], 30, 3, 5) - .5) * .014)[:, None]; bh.append(h_)
    TI = [(.13, (.15, .25, 1.), .78), (.30, (.55, .55, .75), .92), (.44, (1., .30, -.10), .98), (.58, (.25, .75, .75), .86), (.70, (-.75, .75, .15), .74), (.82, (.95, .55, -.25), .80), (1.0, None, .72)]
    for k, (t_, d_, L_) in enumerate(TI):
        i_ = t_ * 13; pb = np.array([np.interp(i_, np.arange(14), B_[:, q]) for q in range(3)]); tg = norm(B_[min(13, int(i_) + 1)] - B_[int(min(12, i_))]); d_ = tg if d_ is None else norm(np.array(d_) * [sg, 1, 1] + rng.normal(size=3) * .10); L_ *= rng.uniform(.9, 1.12); la_ = norm(d_ * .6 + [0, .8, 0]); P = lisse_courbe([pb - d_ * .02, pb + d_ * L_ * .38, pb + d_ * L_ * .62 + la_ * L_ * .16, pb + d_ * L_ * .74 + la_ * L_ * .36], 12)
        cu = [np.clip(rng.uniform(.05, .55) + .12 * q, 0, .9) for q in range(4)] + [rng.uniform(0, .5)]; (vh, vb), kn = main_(cu, rng.uniform(.9, 1.7), sg if rng.random() < .8 else -sg); ech = L_ * 1.55; Vb, d, Ls = poser(vb, P, ech); Vh = poser(vh, P, ech)[0]
        g_ = orienter(Mail(Vb, hb.T.copy())); hg = Mail(Vh, hh.T.copy()); r_ = ((hg.normales() * (Vh - Vh.mean(0))).sum(1)).mean(); hg.T = hg.T if r_ > 0 else hg.T[:, ::-1]; pw = poser(np.array([[0, 0, 0.], [0, kn, 0], [0, kn + .16, 0], [1, 0, 0]]), P, ech)[0]; bas_.append(g_); haut_.append(hg); os_r.append(dict(s=s, k=k, t=t_, pw=pw[0], pk=pw[1], pe=pw[2], ax=norm(pw[3] - pw[0]) * sg, base=pb, vb=vb, kn=kn, n=len(g_.V)))
# --- globes et paupières
def calotte(e, r, t0, t1, n=5, m=8, l=80):
    V, T = [], []
    for i in range(n):
        a = (t0 + (t1 - t0) * i / (n - 1)) * RAD
        for j in range(m): b = (-l + 2 * l * j / (m - 1)) * RAD; V.append(e["c"] + r * (e["u"] * math.sin(b) + math.cos(b) * (e["n"] * math.cos(a) + e["v"] * math.sin(a))))
    for i in range(n - 1):
        for j in range(m - 1): a = i * m + j; T += [(a, a + 1, a + m + 1), (a, a + m + 1, a + m)]
    M = Mail(np.array(V), np.array(T)); return M if (M.normales() * (M.V - e["c"])).sum() > 0 else Mail(M.V, M.T[:, ::-1].copy())
globes, pauph, paupb = [], [], []
for e in GR:
    e["c"] = e["p"] - e["n"] * e["r"] * .52; g = calotte(e, e["r"], 80, -80, 7, 7, 80); globes.append(g); pauph.append(calotte(e, e["r"] * 1.075, 33, 165, 5, 7)); paupb.append(calotte(e, e["r"] * 1.06, -34, -140, 4, 7))
# --- basse définition, cuisson
im = np.clip(tt * (hc.V[:, 2] > CT[2] + .02) * .62 + W0[:, [ix[x] for x in c["noms"] if x[0] == "d" and x[1].isdigit() or x[:5] == "pouce" or x[:4] == "main"]].sum(1) * .40 + at[1] * .1, 0, 1); cb = decimer(hc, 8300, im)
P_ = [("corps", cb, hc), ("ramure", unir(bx), unir(bh)), ("mains", unir(bas_), unir(haut_)), ("globes", unir(globes), None), ("pauph", unir(pauph), None), ("paupb", unir(paupb), None)]; print({n: len(b) for n, b, _ in P_}, sum(len(b) for _, b, _ in P_))
def gros(V): k = np.exp(-(np.linalg.norm(V - CT, axis=1) / .55) ** 4); return V + (V - CT) * (k * 1.5)[:, None]
t = assembler(P_, S, gros, .045, 1.2, 3); p, n = t.P, t.N; b1, b2, b3 = fbm(p, 2.2, 4, 1), fbm(p, 9, 4, 2), fbm(p, 34, 3, 3); fin = fbm(p, 120, 2, 4)
co, rm, ma, gl = t.est("corps"), t.est("ramure"), t.est("mains"), t.est("globes"); pa = t.est("pauph", "paupb"); rb, vr = attributs(p, hc, ["rib", "ver"]); tet = np.maximum(co * sm(A["tete"][1] - .55, A["tete"][1] + .12, p[:, 1]) * (np.linalg.norm(p - CT, axis=1) < 1.1), pa)
t.pose(1 - gl, "100e11", .42); t.matiere((1 - gl) * .55, 15, 1.4, (.35, .32, .36), .2, .004); t.pose(sm(.45, .7, b1) * .7, "1c181b", .55); t.pose(sm(.55, .75, b2) * .6, "060507", .26)
pli = fbm(p * [1, .22, 1], 26, 4, 6); t.h += (1 - gl) * ((pli - .5) * .010 + (b3 - .5) * .004 + (fin - .5) * .0016); t.pose((1 - gl) * sm(.52, .7, pli) * .5, "2a2427", .5)
# mains livides aux doigts, de plus en plus noires vers la ramure ; ongles noirs
out = np.zeros(len(p)); 
for q in os_r: d = (p - q["pw"]) @ norm(q["pe"] - q["pw"]); L_ = np.linalg.norm(q["pe"] - q["pw"]); out = np.maximum(out, sm(-.25, .75, d / L_) * (np.linalg.norm(p - q["pk"], axis=1) < L_ * 1.7))
out *= ma; t.pose(out * .85, "5d5450", .55); t.pose(out * sm(.45, .7, b2) * .8, "3a3236", .5); t.pose(ma * craquelures(p, 13, .05, 8, .6) * .5, "1d1118", .4)
liv = tet * sm(.35, .62, b1 * .4 + b2 * .3 + .25); t.pose(liv * .9, "565052", .46); t.pose(tet * sm(.5, .72, fbm(p, 14, 4, 12)) * .7, "38303a", .4); t.pose(tet * craquelures(p, 10, .035, 14, .8) * .6, "2a1424", .38); t.h += tet * craquelures(p, 10, .05, 14, .8) * .0016
bm = attributs(p, hc, ["W"])[0]; dg = co * bm[:, [ix[x] for x in c["noms"] if x[0] == "d" and x[1].isdigit() or x[:5] == "pouce"]].sum(1); t.pose(dg * .7, "030304", .22)
cr = craquelures(p, 2.6, .030, 21, .9) * sm(.45, .6, fbm(p, 1.3, 3, 22)); cf = craquelures(p, 8, .03, 23, .7) * sm(.5, .62, fbm(p, 2.4, 3, 24)); fi = (1 - gl) * (1 - .85 * tet) * np.clip(cr + cf * .7, 0, 1); t.pose(fi, "010101", .2, h=-.006); t.fiss = np.clip(fi + .55 * co * sm(.2, .8, rb) * (1 - tet), 0, 1)
t.runes = (1 - gl) * craquelures(p, 5.5, .03, 31, .9) * sm(.52, .66, fbm(p, 1.7, 3, 32)) * (1 - tet * .7)
# yeux
def iris(q, r2, e, w_, slit=0, lum=1.):
    """q : angle normalisé depuis l'axe (0 centre, 1 bord du globe visible), r2 : angle autour."""
    fib = fbm(np.stack([np.cos(r2) * 3, np.sin(r2) * 3, q * .6 + e["r"] * 90], 1), 5, 3, 3); sc = w_; t.pose(sc, "a89d92", .10, 0.); ve = craquelures(np.stack([np.cos(r2) * q, np.sin(r2) * q, np.full(len(q), e["r"] * 31)], 1), 5, .07, 5, .9) * sm(.35, .9, q); t.pose(sc * ve * .85, "5a1210", .12); t.pose(sc * sm(.75, 1.05, q) * .85, "2a0f10", .2); ir = sc * sm(.50, .46, q); t.pose(ir, "8f8f84", .08); t.pose(ir * sm(.35, .7, fib), "46504a", .08); t.pose(sc * np.exp(-((q - .48) / .035) ** 2), "0b0a0a", .1)
    pu = sm(.20, .17, q) if not slit else sm(1.0, .85, np.hypot(q * np.cos(r2) / .40, q * np.sin(r2) / .10)); t.pose(sc * pu, "010101", .05); t.yeux = np.maximum(t.yeux, sc * lum * (np.maximum(.95 * sm(.52, .44, q) * (.55 + .6 * fib), .22 * sm(1., .4, q)) * (1 - pu)))
for k, e in enumerate(GR):
    v = norm(p - e["c"]); i = gl * (np.abs(np.linalg.norm(p - e["c"], axis=1) - e["r"]) < e["r"] * .03); a = np.arccos(np.clip(v @ e["n"], -1, 1)); iris(a / 1.05, np.arctan2(v @ e["v"], v @ e["u"]), e, i.astype(np.float32), k == 0)
    d = np.linalg.norm(p - e["p"], axis=1) / e["r"]; t.pose(co * sm(1.5, .95, d) * .8, "2a1518", .22); th = np.arctan2((p - e["c"]) @ e["v"], (p - e["c"]) @ e["n"]) / RAD; near = pa * (np.linalg.norm(p - e["c"], axis=1) < e["r"] * 1.2); t.pose(near * np.maximum(sm(47, 34, th) * (th > 0), sm(-46, -35, th) * (th < 0)), "14070a", .16); t.h += near * np.sin(th * .35) * .0012
for k, e in enumerate(PE):
    q = p - e["p"]; r = e["r"]; x, y, z = q @ e["u"] / r, q @ e["v"] / r, q @ e["n"] / r; i = co * (np.abs(z) < 1.4); al = np.abs(y) / np.maximum(.62 * np.maximum(1 - (x / 1.12) ** 2, 0) ** .75 + .0001, 1e-4); d = np.hypot(x, y); t.pose(i * sm(1.9, 1.0, d) * .75, "2a1518", .24); t.h += i * r * (.22 * np.exp(-((al - 1.35) / .35) ** 2) * (np.abs(x) < 1.15) * sm(2., 1.2, d)); ou = i * sm(1.06, .94, al) * (np.abs(x) < 1.12)
    if k % 7 == 6: t.pose(i * np.exp(-(y / .10) ** 2) * (np.abs(x) < 1.1), "080405", .2, h=-.002); continue # celui-là est fermé
    t.h += ou * r * .30 * np.sqrt(np.maximum(1 - d ** 2 * .6, 0)); iris(d * 1.0, np.arctan2(y, x), e, ou, k % 5 == 0, .9); t.pose(i * np.exp(-((al - 1.) / .13) ** 2) * (np.abs(x) < 1.12), "0a0405", .16)
t.pose(sm(.7, .3, t.ao) * .6 * (1 - gl), "030303"); cv = np.clip(t.courbure(2), -1, 1); t.pose((1 - gl) * sm(.2, .7, cv) * .30, "3d363a", .4); t.ru = np.clip(t.ru, .06, .8); t.al *= .9; t.ecrire("regard", None, None, 1024, 1024)
# --- squelette
o = Os()
for x in c["noms"]:
    if x != "machoire": o(x, c["par"][x], A[x], Q[x] if x != "tete" else CT + [0, .4, 0])
curl = {}
for s in "gd":
    B_ = RA[s]; o("ram0_" + s, "tete", B_[0], B_[5]); o("ram1_" + s, "ram0_" + s, B_[5], B_[10]); o("ram2_" + s, "ram1_" + s, B_[10], B_[13])
for q in os_r: b = "ram%d_%s" % (0 if q["t"] < .3 else 1 if q["t"] < .72 else 2, q["s"]); q["b"] = b; q["m"] = "rm%d_%s" % (q["k"], q["s"]); q["f"] = "rf%d_%s" % (q["k"], q["s"]); o(q["m"], b, q["pw"], q["pk"]); o(q["f"], q["m"], q["pk"], q["pe"]); curl[q["m"]] = curl[q["f"]] = q["ax"]
for k, e in enumerate(GR): o("oeil%d" % k, "tete", e["c"], e["c"] + e["n"] * e["r"]); o("paup%d" % k, "tete", e["c"], e["c"] + e["v"] * e["r"]); curl["paup%d" % k] = e["u"]
no = list(o); m = t.m; W = np.zeros((len(m.V), len(no))); IX = {x: i for i, x in enumerate(no)}
def som(nom): a, b = t.tr[nom]; return np.unique(m.T[a:b])
i = som("corps"); wb = transport(m.V[i], hc.V, W0, 3); W[i[:, None], [IX[x] for x in c["noms"] if x != "machoire"]] = wb[:, [ix[x] for x in c["noms"] if x != "machoire"]]
i = som("ramure"); q = m.V[i]; s_ = np.where(q[:, 0] > 0, "g", "d")
for k_, s in zip(range(2), "gd"):
    j = np.nonzero(s_ == s)[0]; u = cKDTree(lisse_courbe(RA[s], 200)).query(q[j])[1] / 199 * 13
    for a, (x0, x1, x2, x3) in (("tete", (-2, -1, .3, 1.2)), ("ram0_" + s, (.3, 1.2, 4.2, 5.8)), ("ram1_" + s, (4.2, 5.8, 9.2, 10.8)), ("ram2_" + s, (9.2, 10.8, 90, 91))): W[i[j], IX[a]] += sm(x0, x1, u) * sm(x3, x2, u)
i = som("mains"); z = np.concatenate([np.full(q["n"], k) for k, q in enumerate(os_r)]); base = i.min(); assert len(i) == len(z)
for k, q in enumerate(os_r): j = i[z == k]; y = q["vb"][:, 1] / q["kn"]; a, b = sm(-.55, .25, y), sm(.75, 1.25, y); W[j, IX[q["b"]]] = 1 - a; W[j, IX[q["m"]]] = a * (1 - b); W[j, IX[q["f"]]] = a * b
for nom, L_, b in (("globes", globes, "oeil%d"), ("pauph", pauph, "paup%d"), ("paupb", paupb, None)):
    i = som(nom); o_ = 0
    for k, g in enumerate(L_): W[i[o_:o_ + len(g.V)], IX[b % k if b else "tete"]] = 1; o_ += len(g.V)
W /= np.maximum(W.sum(1, keepdims=True), 1e-9); mb = []; 
for s, sg in (("g", 1), ("d", -1)): d = norm(Q["main_" + s] - A["main_" + s]); pa_ = pm * [sg, 1, 1]; pa_ = norm(pa_ - d * (pa_ @ d)); mb.append((s, pa_))
pickle.dump(dict(m=m, W=W, os=o, paumes=mb, curl=curl, tines=[(q["m"], q["f"]) for q in os_r]), open(TMP + "/regard.pkl", "wb")); print("os", len(o), "taille", m.V[:, 1].max())
