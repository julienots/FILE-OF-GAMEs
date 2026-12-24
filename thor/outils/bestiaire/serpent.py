"""8. JÖRMUNGANDR mort-vivant : tête de 9 m à mâchoire articulée, corps de 60 m en 24 os. Création originale entièrement procédurale. Le corps est un tronçon périodique de 12 m cuit une seule fois et répété cinq fois."""
from humain import *
import pickle
S = 2048; rng = np.random.default_rng(8); L = 12.; R0 = 1.5; DX = np.array([40., 0, 0]); TAU = 2 * math.pi
def per(fn, P):
    """Rend périodique en z (période L) n'importe quel bruit."""
    k = sm(L - 2.6, L, P[:, 2]); a = fn(P); i = k > 0; b = a.copy(); b[i] = fn(P[i] - [0, 0, L]); return a * (1 - k) + b * k
PL = [(3.1, 1.35, 1.7, .62), (7.7, -1.75, 2.1, .58), (10.3, .55, .9, .34)]
def corps_(z, a, fin):
    """Tronçon : z le long, a angle depuis le dos. Renvoie points, plaie, os, écaille."""
    P = np.stack([np.sin(a) * R0, np.cos(a) * R0, z], -1); b = per(lambda q: fbm(q, .55, 4, 1), P); d = 9 * np.ones(len(z))
    for z0, a0, rz_, ra in PL: da = (a - a0 + math.pi) % TAU - math.pi; d = np.minimum(d, np.hypot((z - z0) / rz_, da / ra))
    d = d + (b - .5) * 1.5; pl = sm(1.05, .82, d); co = np.cos(a); r = R0 * (1 + .05 * np.cos(2 * a) + .09 * np.exp(-(((a + math.pi) % TAU - math.pi) / .28) ** 2)); r = r * (1 - .09 * sm(-.55, -.85, co)) + (b - .5) * .34; rb = sm(.25, .85, np.cos(TAU * (z + .35 * np.abs(((a + math.pi) % TAU) - math.pi)) / .75)); r += pl * (-.34 + .25 * rb) + .09 * np.exp(-((d - 1.12) / .10) ** 2); ec = np.zeros_like(r)
    if fin:
        v = z / L * 40; row = np.floor(v); cu = (a / TAU * 30 + .5 * (row % 2)) % 1 - .5; cv = v - row; e1 = (1 - cv) * .55 + (1 - 4 * cu * cu) * .45 + .30 * np.exp(-(cu / .09) ** 2); vb = z / L * 26; e2 = 1 - (vb % 1); ve = sm(-.62, -.72, co); ec = e1 * (1 - ve) + e2 * ve; r += (1 - pl) * (.075 * (1 - ve) * e1 + .085 * ve * e2); r += (per(lambda q: fbm(q, 5, 4, 3), P) - .5) * .07 + pl * (1 - rb) * (per(lambda q: fbm(q * [1, 1, .3], 9, 3, 4), P) - .5) * .12
    return np.stack([np.sin(a) * r, np.cos(a) * r, z], -1), pl * (1 - rb), pl * rb, ec
def grille(nz, na, z0, z1, fin):
    z, a = np.meshgrid(np.linspace(z0, z1, nz + 1), np.arange(na) * TAU / na, indexing="ij"); V, c_, o_, e_ = corps_(z.ravel(), a.ravel(), fin); T = []; i, j = np.meshgrid(np.arange(nz), np.arange(na), indexing="ij"); p = i * na + j; q = i * na + (j + 1) % na; T = np.concatenate([np.stack([p, q, q + na], -1).reshape(-1, 3), np.stack([p, q + na, p + na], -1).reshape(-1, 3)]); m = Mail(V, T, None, chair=c_.astype(np.float32), os=o_.astype(np.float32), ec=e_.astype(np.float32)); N = m.normales(); s = (N * (V * [1, 1, 0])).sum(); m.T = m.T if s > 0 else m.T[:, ::-1].copy(); return m
haut = grille(520, 420, -.8, L + .8, True); bas = grille(22, 22, 0, L, False); bas.at = {}
epines = []
for i in range(7): z0 = .9 + i * L / 7; h = (1.25, .75, 1.5, .45, 1.1, 1.35, .6)[i]; y0 = R0 * 1.02; epines.append(prisme([(y0 - .15, z0 - .55), (y0 + h * .45, z0 - .62), (y0 + h * 1.05, z0 - 1.15), (y0 + h * .62, z0 - .12), (y0 - .15, z0 + .45)], .24, .5))
cotes = []
for z0, a0, s_ in ((2.3, 1.55, 1), (3.05, 1.45, 1), (3.8, 1.5, 1), (7.0, -1.9, -1), (8.5, -1.75, -1)):
    P = [np.array([math.sin(a0 + s_ * da) * r, math.cos(a0 + s_ * da) * r, z0 + dz]) for da, r, dz in ((-.45, 1.22, 0), (-.15, 1.50, .02), (.18, 1.80, .0), (.42, 2.02, -.10), (.62, 2.0, -.25))]; cotes.append(meche(P, [.09, .10, .085, .06, 0], .8, 4))
# --- tête : crâne et mandibule lofées, bosses, os à nu
def lofte(ZK, WX, YT, YB, nz, na, bosse, z0, z1):
    from scipy.interpolate import PchipInterpolator as Pc
    z, a = np.meshgrid(np.linspace(z0, z1, nz), np.arange(na) * TAU / na, indexing="ij"); z, a = z.ravel(), a.ravel(); wx, yt, yb = Pc(ZK, WX)(z), Pc(ZK, YT)(z), Pc(ZK, YB)(z); s, c_ = np.sin(a), np.cos(a); e = .82; x = wx * np.sign(s) * np.abs(s) ** e; ym = (yt * .42 + yb * .58); y = ym + np.where(c_ > 0, (yt - ym), (ym - yb)) * np.sign(c_) * np.abs(c_) ** e; V = np.stack([x, y, z], -1); V = bosse(V, a, z)
    i, j = np.meshgrid(np.arange(nz - 1), np.arange(na), indexing="ij"); p = i * na + j; q = i * na + (j + 1) % na; T = np.concatenate([np.stack([p, q, q + na], -1).reshape(-1, 3), np.stack([p, q + na, p + na], -1).reshape(-1, 3)]).tolist(); n = len(V); V = np.r_[V, [V[:na].mean(0), V[-na:].mean(0)]]; T += [((j + 1) % na, j, n) for j in range(na)] + [((nz - 1) * na + j, (nz - 1) * na + (j + 1) % na, n + 1) for j in range(na)]; return orienter(Mail(V, np.array(T)))
G_ = lambda V, c, r: np.exp(-(np.linalg.norm((V - np.asarray(c)) / np.asarray(r), axis=1)) ** 2)
OE = np.array([1.42, .72, 3.0])
def b_crane(V, a, z):
    X = np.abs(V) * [1, 0, 0] + V * [0, 1, 1]; sg = np.sign(V[:, :1]); d = np.zeros_like(V); d += G_(X, [1.45, 1.35, 3.1], [.55, .40, 1.15])[:, None] * np.c_[sg * .42, np.full(len(V), .38), np.zeros(len(V))]; d += G_(X, [1.95, -.05, 1.6], [.6, .6, 1.1])[:, None] * np.c_[sg * .38, np.full(len(V), -.10), np.zeros(len(V))]
    d[:, 1] += .30 * np.exp(-(X[:, 0] / .20) ** 2) * sm(0, .5, V[:, 1]) * sm(7.6, 6., z); d[:, 1] -= .22 * G_(X, [.55, 1.2, 4.8], [.35, .8, 1.3]); d += G_(X, [.62, .85, 7.5], [.35, .35, .5])[:, None] * np.c_[sg * .16, np.full(len(V), .20), np.zeros(len(V))]; bd = sm(-.62, -.35, V[:, 1]) * sm(.35, .0, V[:, 1]) * sm(1.8, 3., z); d[:, 0] += sg[:, 0] * bd * (.10 + .10 * np.cos(z * TAU / .62)); return V + d
def b_mand(V, a, z):
    X = np.abs(V) * [1, 0, 0] + V * [0, 1, 1]; sg = np.sign(V[:, :1]); d = np.zeros_like(V); hautt = sm(-.9, -.6, V[:, 1]); wi = np.interp(z, [.3, 2, 4, 6, 8], [1.2, 1.55, 1.15, .85, .5]); d[:, 1] -= hautt * .42 * sm(.80, .35, X[:, 0] / wi); d[:, 1] -= .20 * np.exp(-((X[:, 0] - wi * .6) / .2) ** 2) * sm(-.9, -1.1, V[:, 1]); d += G_(X, [1.75, -.9, 1.4], [.5, .6, .8])[:, None] * np.c_[sg * .28, np.full(len(V), -.12), np.zeros(len(V))]; bd = hautt * sm(1.8, 3., z); d[:, 0] += sg[:, 0] * bd * .08 * np.cos(z * TAU / .66 + 1); d[:, 1] -= .22 * G_(X, [0, -.8, 7.6], [.6, .8, .7]); return V + d
crane = lofte([-1.6, -.4, 1.0, 2.4, 3.8, 5.4, 7.0, 8.1, 8.65], [1.22, 1.45, 1.90, 1.92, 1.48, 1.12, .98, .74, .16], [1.24, 1.42, 1.62, 1.62, 1.25, .95, .86, .60, .10], [-1.24, -1.20, -.62, -.40, -.34, -.30, -.34, -.24, -.05], 330, 360, b_crane, -1.6, 8.65)
mand = lofte([.2, .9, 2.2, 3.8, 5.4, 6.8, 7.7, 8.15], [.95, 1.62, 1.66, 1.28, 1.0, .86, .62, .12], [-.80, -.66, -.62, -.62, -.60, -.60, -.58, -.70], [-1.25, -1.62, -1.58, -1.32, -1.12, -1.02, -.96, -.80], 300, 320, b_mand, .2, 8.15)
def detail(m, g0):
    p = m.V; N = m.normales(); f = fbm(p, .42, 4, g0); nu = sm(.50, .555, f + .16 * sm(3.5, 7.5, p[:, 2]) - .10 * sm(1., -.5, p[:, 2]) + .05 * (fbm(p, 3, 3, g0 + 1) - .5)); F, D2 = 0, 0; ce = cellules(p * [1, 1, .72], 3.4, g0 + 2)[0]; ce = np.clip(ce, 0, 1); d = (1 - nu) * (.085 + .06 * (1 - ce)) + (fbm(p, 2.2, 4, g0 + 3) - .5) * .16 + (fbm(p, 9, 3, g0 + 4) - .5) * .045 - nu * craquelures(p, 1.3, .05, g0 + 5, .5) * .06; d += .07 * np.exp(-((nu - .5) / .25) ** 2); m.V = p + N * d[:, None]; m.at = dict(nu=nu.astype(np.float32), ec=(1 - ce).astype(np.float32)); return m
crane, mand = detail(crane, 20), detail(mand, 30); ORB = [bille(OE * [s, 1, 1] + [s * .22, .02, .05], [.52, .33, .50], 24, 30) for s in (1, -1)]; NAR = [bille([s * .72, 1.02, 7.55], [.20, .15, .30], 14, 18) for s in (1, -1)]; c2 = moins(crane, ORB + NAR); c2.at = dict(zip(("nu", "ec"), attributs(c2.V, crane, ["nu", "ec"]))); print("crane", len(crane), "->", len(c2), "mandibule", len(mand), "tronçon", len(haut))
cb = decimer_l(Mail(c2.V, c2.T), 4300, [(OE * [1, 1, 1], 1.0, 1.5), (OE * [-1, 1, 1], 1.0, 1.5)]); mb_ = decimer(Mail(mand.V, mand.T), 2500)
dents, qd = [], []
def bord(m, z, sgx, bas_): k = (np.abs(m.V[:, 2] - z) < .10) & (m.V[:, 0] * sgx > 0); W_ = m.V[k]; x = np.abs(W_[:, 0]).max(); k2 = np.abs(W_[:, 0]) > x * .80; return x * .90, (np.percentile(W_[k2, 1], 12) if bas_ else np.percentile(W_[k2, 1], 88))
for sg in (1, -1):
    for i, z in enumerate(np.linspace(2.5, 8.0, 13)): x, y = bord(crane, z, sg, True); lo = (rng.uniform(.45, .85) + (.75 if i in (9, 11) else 0) + (.35 if i == 5 else 0)) * (0.35 if rng.random() < .12 else 1); dents.append(meche([(sg * x, y + .22, z), (sg * (x + .05), y - lo * .30, z + .03), (sg * (x - .02), y - lo * .72, z - .04), (sg * (x - .10), y - lo, z - .16 * lo)], [.15, .125, .065, 0], .85, 5)); qd.append(0)
    for i, z in enumerate(np.linspace(2.7, 7.6, 11)): x, y = bord(mand, z, sg, False); lo = (rng.uniform(.40, .75) + (.65 if i == 9 else 0)) * (0.3 if rng.random() < .12 else 1); dents.append(meche([(sg * (x - .06), y - .22, z), (sg * (x - .02), y + lo * .30, z), (sg * (x - .06), y + lo * .72, z - .05), (sg * (x - .16), y + lo, z - .16 * lo)], [.14, .115, .06, 0], .85, 5)); qd.append(1)
gorge = cuvette([0, -.72, 2.3], (0, 0, 1), 1.30, .74, 2.6, n=14, k=5); LGU = lisse_courbe([(0, -1.05, 1.0), (.05, -.78, 2.6), (-.08, -.72, 4.2), (.10, -.66, 5.6), (.02, -.80, 6.6)], 9); langue = tube(LGU, np.interp(np.linspace(0, 1, 9), [0, .4, 1], [.42, .34, .06]), 7); lb = []
for sg in (1, -1):
    for i in range(9): z = 1.2 + i * .30 + rng.normal() * .05; x = 1.62 - i * .03; lb.append(meche([(sg * x, -.15, z), (sg * (x + .02), -.45, z + .05), (sg * (x - .04), -.75, z + .02), (sg * (x - .02), -1.05, z - .05), (sg * x, -1.15, z)], [.10, .05, .045, .08, 0], .5, 3))
yeux = [bille(OE * [s, 1, 1] + [s * .08, .02, .05], [.20, .20, .20], 9, 12) for s in (1, -1)]; noms_f = []; voiles = []
for sg in (1, -1):
    for i, (an, lo) in enumerate(((58, 2.6), (92, 3.1), (124, 2.2))):
        b_ = prisme([(0, 0), (.10, -lo * .5), (.55, -lo), (.42, -lo * .62), (.80, -lo * .55), (.62, -lo * .22), (.75, .10), (.3, .25)], .16, .5); a_ = math.radians(an) * sg; b_.V = b_.V @ ry(-sg * 26).T; ca, sa = math.cos(a_), math.sin(a_); y_ = b_.V[:, 1] + 1.25; x_ = b_.V[:, 0]; V = np.stack([y_ * sa + x_ * ca, y_ * ca - x_ * sa, b_.V[:, 2] + .35], -1); voiles.append(Mail(V, b_.T))
for i in range(6): z0 = 3.6 - i * .85; h = (.35, .55, .85, 1.15, 1.35, 1.2)[i]; y0 = (1.45, 1.75, 1.82, 1.72, 1.55, 1.35)[i]; voiles.append(prisme([(y0 - .15, z0 - .38), (y0 + h * .45, z0 - .45), (y0 + h * 1.05, z0 - .95), (y0 + h * .62, z0 - .05), (y0 - .15, z0 + .36)], .24, .5))
barbe, qb = [], []
for i, (x, z, lo) in enumerate(((.55, 6.6, 2.6), (-.60, 6.3, 2.9), (.75, 5.0, 2.0), (-.70, 4.8, 2.3), (.1, 7.2, 2.2), (.9, 3.4, 2.6), (-.95, 3.2, 2.2))): barbe.append(meche([(x, -.95, z), (x * 1.05, -1.2 - lo * .2, z - .05), (x * 1.1, -1.2 - lo * .45, z), (x * 1.05, -1.2 - lo * .75, z - .1), (x * 1.1, -1.2 - lo, z - .05)], [.10, .08, .06, .035, 0], .7, 3)); qb.append(i % 2)
dep = lambda m: Mail(m.V + DX, m.T, None, **m.at)
P = [("corps", dep(bas), dep(haut)), ("crete", dep(unir(epines)), None), ("cotes", dep(unir(cotes)), None), ("crane", cb, Mail(c2.V, c2.T)), ("mand", mb_, Mail(mand.V, mand.T)), ("dents", unir(dents), None), ("gorge", unir([gorge, langue]), None), ("liens", unir(lb), None), ("yeux", unir(yeux), None), ("voiles", unir(voiles), None), ("barbe", unir(barbe), None)]; nb = {n: len(b) for n, b, _ in P}; print(nb, sum(nb.values()) + 4 * (nb["corps"] + nb["crete"] + nb["cotes"]))
def gros(V): k = (V[:, 0] < 20) * 1.; return V * (1 + .30 * k)[:, None]
t = assembler(P, S, gros, .30, 2.5, 3); p, n = t.P.astype(np.float64), t.N; est = t.est; tr = est("corps", "crete", "cotes") > .5; p[tr] -= DX
def F(f, o=4, g=0, et=(1, 1, 1)):
    r = np.empty(len(p), np.float32); fn = lambda q: fbm(q * np.asarray(et), f, o, g); r[~tr] = fn(p[~tr]); r[tr] = per(fn, p[tr]); return r
def Cr(f, l, g, to=.5):
    r = np.empty(len(p), np.float32); fn = lambda q: craquelures(q, f, l, g, to); r[~tr] = fn(p[~tr]); r[tr] = per(fn, p[tr]); return r
b1, b2, b3, b4 = F(.6, 4, 1), F(2.2, 4, 2), F(7, 4, 3), F(22, 3, 4); cc, sk, ma = est("corps"), est("crane"), est("mand"); hc = Mail(haut.V, haut.T, None, **haut.at); ch, os_, ec1 = [np.zeros(len(p), np.float32) for _ in range(3)]; i = cc > .5; a_ = attributs(p[i], hc, ["chair", "os", "ec"]); ch[i], os_[i], ec1[i] = a_; nu = np.zeros(len(p), np.float32); ec2 = nu.copy()
for z_, h_ in ((sk > .5, c2), (ma > .5, mand)): a_ = attributs(p[z_], h_, ["nu", "ec"]); nu[z_], ec2[z_] = a_
peau = np.clip(cc * (1 - ch - os_) + (sk + ma) * (1 - nu), 0, 1); al = est("crete", "voiles"); ven = cc * sm(-.55, -.95, p[:, 1] / np.maximum(np.linalg.norm(p[:, :2], axis=1), 1e-6))
t.pose(np.ones_like(b1), "1a2020", .42); t.pose(sm(.42, .62, b1) * .8, "2a302a", .5); t.pose(sm(.50, .70, b2) * .6, "3d4238", .45); t.pose(sm(.56, .70, F(.9, 4, 9)) * .7, "575a4c", .4); ec_ = np.clip(ec1 + ec2, 0, 1); t.pose(peau * sm(.70, 1.0, ec_) * .45, "6a6d5a", .32); t.pose(peau * sm(.35, .05, ec_) * .8, "070a0a", .7); t.pose(ven * .65, "68644e", .42); t.pose(ven * sm(.5, .7, b2) * .6, "3a3428", .5); t.h += peau * (b4 - .5) * .02
alg = sm(.56, .68, F(1.4, 4, 12, (1, .5, 1))) * sm(-.4, .4, n[:, 1]) * (peau + al); t.pose(alg * .8, "1c2a14", .75); t.h += alg * (F(16, 3, 13, (1, .3, 1)) - .4) * .05; bn = sm(.62, .70, F(1.1, 4, 14)) * (peau + al); cb_ = F(9, 2, 15); t.pose(bn * sm(.52, .62, cb_) * .7, "4c4a40", .85, h=.03); t.pose(bn * sm(.66, .74, cb_), "14140f", .9, h=-.03)
t.pose(ch, "2e100e", .16); t.pose(ch * sm(.42, .65, b3) * .8, "501d17", .14); t.pose(ch * sm(.55, .35, F(5, 4, 16, (1, 1, .3))) * .75, "0c0405", .22); t.h += ch * (b3 - .5) * .06; lz = cc * sm(.02, .3, ch + os_) * sm(.95, .4, ch + os_); t.pose(lz * .7, "14090a", .25)
def osseux(w): t.pose(w, "8c8268", .55); t.pose(w * sm(.40, .62, b2) * .7, "5c5038", .5); t.pose(w * sm(.52, .72, b3) * .6, "3a2f20", .6); t.pose(w * Cr(1.6, .045, 17) * .9, "120d0a", .8); t.h += w * ((b4 - .5) * .022 - Cr(1.6, .045, 17) * .03); t.pose(w * sm(.58, .70, b1) * .7, "23281a", .7)
osseux(os_); osseux(nu * (sk + ma)); osseux(est("cotes")); t.pose((sk + ma) * sm(.1, .5, nu) * sm(.9, .5, nu) * .85, "2a0f0d", .2)
t.pose(al * .5, "26241e", .6); t.pose(al * sm(.45, .65, F(3, 4, 18, (1, .4, .4))) * .6, "5a5342", .5); t.pose(al * sm(.6, .72, b2) * .7, "3a1613", .25)
OEp = lambda q, r: np.minimum(*[np.linalg.norm((p - (OE * [s, 1, 1] + [s * .22, .02, .05])) / r, axis=1) for s in (1, -1)]); eo = OEp(p, [.52, .33, .50]); t.pose(sk * sm(1.7, 1.02, eo) * .85, "160b0b", .25); t.pose(sk * sm(1.10, 1.02, eo), "030303", .5); en = np.minimum(*[np.linalg.norm((p - [s * .72, 1.02, 7.55]) / [.20, .15, .30], axis=1) for s in (1, -1)]); t.pose(sk * sm(1.3, 1.02, en), "050303", .4)
pal = np.clip(sk * sm(-.1, -.5, n[:, 1]) * sm(1.2, 1.8, p[:, 2]) * sm(-.05, -.30, p[:, 1]) + ma * sm(.1, .5, n[:, 1]) * sm(-1.15, -.9, p[:, 1]) * sm(.5, 1.2, p[:, 2]), 0, 1); t.pose(pal * .92, "2c0f10", .13); t.pose(pal * sm(.45, .65, b3) * .7, "571f1c", .12); t.pose(pal * sm(4.5, 1.5, p[:, 2]) * .85, "080203", .25); t.h += pal * np.sin(p[:, 2] * 14 + b2 * 6) * .02
dn = est("dents"); u = np.zeros(len(p)); t.pose(dn, "9a8d68", .28); t.pose(dn * sm(.40, .65, F(5, 3, 19, (1, .3, 1))) * .8, "4a3a22", .35); t.pose(dn * sm(.5, .7, b3) * .4, "1c140d", .5); go = est("gorge"); t.pose(go, "340f12", .12); t.pose(go * sm(1.9, .4, p[:, 2]), "040102", .3); t.pose(go * sm(.45, .7, b3) * .6, "16080a", .15); t.h += go * np.sin(p[:, 2] * 12) * .03; li = est("liens"); t.pose(li, "4b1a17", .15); t.pose(li * sm(.45, .65, b3) * .7, "1a0808", .2); ba = est("barbe"); t.pose(ba, "1a2015", .6); t.pose(ba * sm(.5, .7, b3) * .5, "3a3f28", .6); y_ = est("yeux"); iy = np.minimum(*[np.linalg.norm(p - (OE * [s, 1, 1] + [s * .08, .02, .05]) - norm(np.array([s * .92, .02, .40])) * .20, axis=1) for s in (1, -1)]); t.pose(y_, "6c7058", .10); t.pose(y_ * sm(.17, .13, iy), "2c4a30", .08); t.pose(y_ * sm(.05, .035, iy), "020202", .06)
t.pose(sm(.70, .15, t.ao) * .75 * (1 - y_), "060808", .7); cv = np.clip(t.courbure(2), -1, 1); t.pose(sm(.15, .6, cv) * .22 * (1 - y_), "8a8b78"); t.pose(sm(.15, .6, -cv) * .30, "080a0a"); t.ru = np.clip(t.ru - .10 * sm(.45, .65, F(.8, 4, 23)) + .10 * peau, .10, .9)
fi = Cr(.8, .035, 25, .6); t.runes = np.clip(ch * sm(.55, .30, F(5, 4, 16, (1, 1, .3))) * .35 + peau * fi * sm(.54, .66, F(.5, 3, 26)) * .5 + go * sm(1.6, .0, p[:, 2]) * .5 + pal * sm(3., 1.2, p[:, 2]) * .15, 0, 1); t.fiss = np.clip((peau + nu) * fi, 0, 1); t.yeux = y_ * (.03 + .75 * sm(.165, .12, iy) * sm(.035, .06, iy)); t.ecrire("serpent", None, None, 1024, 1024)
# --- maillage final : cinq tronçons + tête ; repos droit, axe à y = 2
m = t.m; tm = np.zeros(len(m.T), bool); [tm.__setitem__(slice(*t.tr[k_]), True) for k_ in ("corps", "crete", "cotes")]; sel = m.T[tm]; idv = np.unique(sel); inv = np.full(len(m.V), -1); inv[idv] = np.arange(len(idv)); Vm = m.V[idv] - DX; Tm = inv[sel]; Um = m.U[tm]; tap = lambda z: np.interp(z, [-60, -58, -50, -40, -28, -14, -5, 0], [.05, .16, .48, .82, 1.0, .98, .86, .85]); VS, TS, US, ZS = [], [], [], []; o_ = 0; HY = np.array([0, 2., 0])
for i in range(5): V = Vm.copy(); V[:, 2] += -60 + L * i; g_ = tap(V[:, 2])[:, None]; V[:, :2] *= g_; VS.append(V + HY); TS.append(Tm + o_); US.append(Um); o_ += len(V); ZS.append(V[:, 2])
nbod = o_; idh = np.unique(m.T[~tm]); inv[:] = -1; inv[idh] = np.arange(len(idh)); VS.append(m.V[idh] + HY); TS.append(inv[m.T[~tm]] + o_); US.append(m.U[~tm]); V = np.concatenate(VS); T = np.concatenate(TS); U = np.concatenate(US)
o = Os(); J = [np.array([0, 2., -60 + 2.5 * i]) for i in range(25)]
for i in range(24): o("corps_%02d" % i, "corps_%02d" % (i - 1) if i else None, J[i], J[i + 1])
o("tete", "corps_23", HY, HY + [0, 0, 4.]); HM = HY + [0, -.75, 1.0]; o("machoire", "tete", HM, HM + [0, -.2, 5.])
for c_, x in (("a", .6), ("b", -.6)): o.chaine("barbe%s%%d" % c_, "machoire", [HY + [x, -1.0, 5.4], HY + [x, -2.0, 5.4], HY + [x, -2.9, 5.4], HY + [x, -3.8, 5.4]])
no = list(o); IX = {x: i for i, x in enumerate(no)}; W = np.zeros((len(V), len(no))); z = V[:nbod, 2]; u = (z + 60) / 2.5 - .5
for i in range(24): w_ = np.clip(1 - np.abs(u - i), 0, 1); w_ = w_ + ((i == 0) & (u < 0)) * (1 - w_) ; W[:nbod, IX["corps_%02d" % i]] = w_
W[:nbod, IX["tete"]] = np.clip(u - 23, 0, 1)
def som(k_): return inv[np.unique(m.T[slice(*t.tr[k_])])] + nbod
for k_, b_ in (("crane", "tete"), ("mand", "machoire"), ("yeux", "tete"), ("voiles", "tete"), ("gorge", "tete"), ("liens", "tete"), ("barbe", "machoire"), ("dents", "tete")): W[som(k_)] = 0; W[som(k_), IX[b_]] = 1
s = som("crane"); f_ = sm(-.1, -1.5, V[s][:, 2]); W[s, IX["corps_23"]] = f_; W[s, IX["tete"]] = 1 - f_
a0 = som("dents").min()
for g_, q_ in zip(dents, qd): W[a0:a0 + len(g_.V)] = 0; W[a0:a0 + len(g_.V), IX["machoire" if q_ else "tete"]] = 1; a0 += len(g_.V)
s = som("liens"); f_ = sm(-.35, -.95, V[s][:, 1] - 2); W[s, IX["machoire"]] = f_; W[s, IX["tete"]] = 1 - f_; s = som("gorge"); f_ = sm(-.5, -1.1, V[s][:, 1] - 2) * sm(-.2, 1.6, V[s][:, 2]); f_ = np.where(np.arange(len(s)) >= len(gorge.V), 1, f_); W[s, IX["machoire"]] = f_; W[s, IX["tete"]] = 1 - f_
a0 = som("barbe").min()
for g_, q_ in zip(barbe, qb):
    s = slice(a0, a0 + len(g_.V)); y = 2 - V[s][:, 1]; W[s] = 0; b_ = "barbe%s%%d" % "ab"[q_]; k0, k1, k2 = sm(1.0, 1.35, y), sm(1.8, 2.3, y), sm(2.6, 3.2, y); W[s, IX["machoire"]] = 1 - k0; W[s, IX[b_ % 0]] = k0 * (1 - k1); W[s, IX[b_ % 1]] = k0 * k1 * (1 - k2); W[s, IX[b_ % 2]] = k0 * k1 * k2; a0 += len(g_.V)
W /= np.maximum(W.sum(1, keepdims=True), 1e-9); V2, T2 = souder(V, T, 1e-4); lien = cKDTree(V).query(V2)[1]; W = W[lien]; bon = (T2[:, 0] != T2[:, 1]) & (T2[:, 1] != T2[:, 2]) & (T2[:, 0] != T2[:, 2]); pickle.dump(dict(m=Mail(V2, T2[bon], U[bon]), W=W, os=o), open(TMP + "/serpent.pkl", "wb")); print("final", bon.sum(), "triangles", len(o), "os", V2.min(0).round(1), V2.max(0).round(1), "poids nuls", (W.sum(1) < .5).sum())
