"""6. HEIMDALL, le Veilleur crevé : dieu mort en armure. Modèle « ange » du développeur, ailes arrachées, halo brisé, or noirci, poix qui coule du heaume, espadon ébréché."""
from humain import *
import pickle
H = 6.3; S = 2048; K = H; rng = np.random.default_rng(6)
hi0 = source("ange", H); V = hi0.V; x, y, z = (V / K).T; ax = np.abs(x)
# --- régions (unités du modèle : hauteur 1)
aile = lambda P: (sm(.075, .100, np.abs(P[:, 0])) * (P[:, 2] < -.018 - .25 * np.maximum(0, .16 - np.abs(P[:, 0]))) > .5) & (np.abs(P[:, 0]) > .075 + .10 * sm(.42, .32, P[:, 1])) & ((P[:, 1] < .62) | (P[:, 1] > .70) | (P[:, 2] < -.045))
nc, comp = composantes(hi0); taille = np.bincount(comp)
# --- arrachements : aile droite réduite à son moignon, aile gauche mitée, halo rompu
def champ(P):
    p = P / K; X, Y, Z = p.T; a = np.abs(X); al = aile(p); f = fbm(p, 9, 4, 3) - .5; g = fbm(p * [1.6, .5, 1], 22, 3, 5) - .5; o = np.full(len(p), -1.)
    d = np.where(X < 0, .50 + .9 * np.maximum(0, a - .17) + f * .42 + g * .16 - Y, .235 + f * .30 + g * .12 - Y); o = np.where(al, d, o)
    trou = np.where(al, .030 + .02 * f - np.minimum(np.linalg.norm((p - [.215, .52, -.07]) * [1, .6, 0], axis=1), np.linalg.norm((p - [.27, .66, -.07]) * [1, .55, 0], axis=1) + .008) + g * .06, -1); o = np.maximum(o, trou)
    an = np.arctan2(X, Y - .845); r = np.hypot(X, Y - .845); hal = (Z < -.03) & (r > .068) & (r < .17) & (a < .15); o = np.where(hal, np.maximum(o, .36 - np.abs(an - .42) + f * .5), o); return o * K
hi = couper(Mail(hi0.V, hi0.T), champ); hi = Mail(*souder(hi.V, hi.T, 1e-4)); n_, cc = composantes(hi); k_ = np.bincount(cc); av = np.bincount(cc, aile(hi.V / K).astype(float)) / k_; hi = hi.garder((k_[cc] > 40) & ~((av[cc] > .5) & (k_[cc] < 600))); hi = boucher(hi, lambda P: np.abs(champ(P)) < .012); hi = Mail(*souder(hi.V, hi.T, 1e-4))
# --- corps haute définition : bosses de fer battu, déchirures
hs = subdiviser(hi, 0) if False else hi
imp = np.clip(sm(.73, .77, hi.V[:, 1] / K) * sm(.075, .06, np.abs(hi.V[:, 0]) / K) * (hi.V[:, 2] / K > -.03), 0, 1)
bas = decimer(hi, 13600, imp * .7)
# --- os
def J(*p): return np.array(p, float) * K
o = Os(); o("bassin", "", J(0, .425, .035), J(0, .47, .035))("dos1", "bassin", J(0, .475, .032), J(0, .54, .032))("dos2", "dos1", J(0, .545, .032), J(0, .61, .032))("dos3", "dos2", J(0, .615, .030), J(0, .73, .025))("cou", "dos3", J(0, .735, .025), J(0, .77, .030))("tete", "cou", J(0, .772, .030), J(0, .85, .032))
o("halo", "dos3", J(0, .72, -.055), J(0, .95, -.06))
for n, p, a, b in (("clav_g", "dos3", (.035, .705, .02), (.105, .705, .02)), ("bras_g", "clav_g", (.122, .700, .022), (.147, .60, .021)), ("avant_g", "bras_g", (.148, .599, .021), (.167, .487, .05)), ("main_g", "avant_g", (.168, .484, .052), (.160, .440, .063)), ("cuisse_g", "bassin", (.062, .415, .035), (.082, .30, .039)), ("tibia_g", "cuisse_g", (.082, .296, .036), (.119, .06, .008)), ("pied_g", "tibia_g", (.119, .055, .006), (.128, .012, .075)), ("orteil_g", "pied_g", (.127, .014, .070), (.130, .012, .115)), ("aile0_g", "dos3", (.055, .72, -.055), (.145, .925, -.07)), ("aile1_g", "aile0_g", (.145, .925, -.07), (.245, .72, -.075)), ("aile2_g", "aile1_g", (.245, .72, -.075), (.285, .45, -.075)), ("aile3_g", "aile2_g", (.285, .45, -.075), (.262, .12, -.07)), ("aile4_g", "aile0_g", (.075, .76, -.06), (.155, .60, -.07))): o.miroir(n, p, J(*a), J(*b))
# --- espadon : 4,3 m, pointe brisée, gardé dans le poing droit
def espadon():
    C = [(.30, .13), (.42, .115), (1.2, .112), (1.35, .100), (1.45, .116), (2.4, .104), (2.75, .094), (2.95, .112), (3.36, .092), (3.52, .030), (3.44, -.02), (3.62, -.055), (3.40, -.094), (2.6, -.102), (2.44, -.080), (2.30, -.106), (1.2, -.114), (.42, -.116), (.30, -.13)]; L = prisme(np.array(C), .085, .45); g = [tube([(0, .245 + .05 * abs(u) ** 2 * 3.2, u * .52) for u in np.linspace(-1, 1, 9)], [.028, .036, .044, .05, .062, .05, .044, .036, .028], 7), tube([(0, y_, 0) for y_ in (-.60, -.5, -.3, -.1, .1, .22)], [.036, .040, .037, .040, .037, .040], 8), tube([(0, -.60, 0), (0, -.64, 0), (0, -.71, 0), (0, -.76, 0)], [.03, .078, .078, .03], 8)]; return L, unir(g)
c = np.array([-.160, .448, .062]) * K; lame, garde = espadon(); hv = norm(np.array([0, -.10, 1.])); lame, garde = (placer(m_, c, hv, np.array([-.12, -1, 0.])) for m_ in (lame, garde))
# --- lambeaux d'étoffe à la ceinture, poix pendue au heaume et aux ailes
def pan(cx, zz, larg, haut, lon, s, g):
    nu, nv = 9, 22; V_ = []
    for j in range(nv):
        t = j / (nv - 1)
        for i in range(nu): u = i / (nu - 1) - .5; V_.append((cx + u * larg * (1 + .15 * t) + .03 * math.sin(t * 5 + g), haut - lon * t, zz + s * (.05 * t + .035 * math.cos(u * 11 + g) * (.3 + t))))
    T = [q for j in range(nv - 1) for i in range(nu - 1) for q in ((j * nu + i, (j + 1) * nu + i, (j + 1) * nu + i + 1), (j * nu + i, (j + 1) * nu + i + 1, j * nu + i + 1))]; m_ = Mail(np.array(V_), np.array(T)); m_ = subdiviser(m_, 1); f = fbm(m_.V, 2.2, 4, g) - .5; q = couper(m_, lambda P: np.maximum(haut - lon * (.74 + .3 * np.sin(P[:, 0] * 9 + g)) - f_(P, g) * lon * .7 - P[:, 1], .055 - np.linalg.norm((P - [cx + .1, haut - lon * .45, zz]) * [1, .5, 0], axis=1) + f_(P, g) * .15)); return epaissir(q, .022)
def f_(P, g): return fbm(P, 2.4, 4, int(g * 10)) - .5
pav = pan(0, .118 * K, .52, .432 * K, 1.75, 1, 1.); par = pan(0, -.030 * K, .74, .435 * K, 2.05, -1, 2.3); gou = []
for (px, py, pz), lon, r_ in [((.012, .752, .073), .42, .020), ((-.010, .750, .073), .62, .024), ((.024, .765, .062), .26, .016), ((-.024, .765, .060), .30, .016), ((-.004, .745, .072), .30, .014)]:
    p0 = np.array([px, py, pz]) * K; gou.append(meche([p0 + [0, .05, -.02], p0 + [0, -.02, 0], p0 + [.01, -lon * .5, .005], p0 + [.0, -lon * .86, 0], p0 + [0, -lon, 0]], [r_, r_, r_ * .45, r_ * .8, 0], 1., 4))
P = [("corps", bas, hi), ("lame", lame, None), ("garde", garde, None), ("pan_av", decimer(pav, 420), pav), ("pan_ar", decimer(par, 520), par), ("poix", unir(gou), None)]; print({n: len(b) for n, b, _ in P}, sum(len(b) for _, b, _ in P))
def gros(V_): k = sm(.72, .76, V_[:, 1] / K) * sm(.09, .07, np.abs(V_[:, 0]) / K) * (V_[:, 2] / K > -.035); al = aile(V_ / K); return V_ + (V_ - J(0, .80, .03)) * (k * .45)[:, None] - np.where(al[:, None], (V_ - J(0, .5, -.07)) * .14, 0)
t = assembler(P, S, gros, .05, 1.1)
# couleur d'origine transférée au plus proche, coin par coin du modèle source
d_ = cuire(Mail(bas.V, bas.T, t.m.U[:len(bas.T)]), S, hi0, dict(col=TMP + "/ange_col.png"), ("col",), .05)["col"]; src = lin(t.prendre(d_)); pc = t.P; p = pc / K; n = t.N; c1 = t.est("corps"); lum = src @ np.array([.3, .59, .11], np.float32); mort = c1 * (lum < .004); sat = (src[:, 0] - src[:, 2]) / (src.max(1) + 1e-4); dore = sm(.62, .80, sat) * sm(.03, .1, lum) * c1; al = aile(p) * c1; lib = lum - .22; t.h += c1 * np.clip(lib, -.25, .3) * .05
b1, b2, b3 = fbm(pc, 1.6, 5, 1), fbm(pc, 7, 5, 2), fbm(pc, 32, 4, 3)
def noirci(m_, r0=.42, g=0):
    q = sm(.36, .60, b1 * .6 + b2 * .5 - .05 + g); t.matiere(m_, 17, 1.1, (.62, .60, .60), .25, .004, r0, .88); t.matiere(m_ * q, 9, 1.0, (.55, .55, .58), .5, .008, .72, .25); return q
noirci(c1); t.matiere(c1 * dore * sm(.60, .40, b1 * .5 + b2 * .5), 11, .8, (.52, .38, .25), .6, .003, .36, .95); t.pose(c1 * dore * sm(.55, .70, b2) * .75, "171210", .6, .5)
t.al *= (1 - c1 * .55 * sm(.22, .05, lum))[:, None]
# ailes : os et plumes calcinées, gris cendre aux bords
t.matiere(al, 21, .9, (.55, .56, .60), .4, .008, .82, .0); t.pose(al * sm(.42, .66, fbm(p * [1, .25, 1], 30, 4, 9)) * .75, "0b0b0d", .75); t.pose(al * sm(.25, .55, lum) * .45, "77736a", .8); t.h += al * (fbm(p * [1, .12, 1], 160, 3, 10) - .5) * .022
# fissures incandescentes froides sous l'or, gravure runique sur le plastron
fi = craquelures(p, 13, .045, 4, .5) * sm(.50, .70, fbm(p, 5, 3, 12)) * c1 * (1 - al); t.pose(fi, "050506", .7, .1, -.022); t.fiss = fi; veine = craquelures(p, 13, .014, 4, .5) * sm(.56, .72, fbm(p, 5, 3, 12)) * c1 * (1 - al)
# poix : du heaume, sur le plastron et le long des jambes
co = np.zeros_like(lum); X, Y, Z = p.T; onde = .004 * np.sin(Y * 90) + .010 * (fbm(p, 14, 3, 15) - .5)
for cx, y0, y1, w_ in [(.012, .79, .50, .0050), (-.011, .79, .44, .0062), (.028, .785, .60, .0042), (-.030, .785, .56, .0045), (.002, .77, .62, .0036), (.055, .72, .40, .004), (-.062, .71, .30, .005), (.085, .40, .08, .005), (-.088, .36, .03, .006)]: co = np.maximum(co, sm(w_, w_ * .45, np.abs(X - cx - onde)) * sm(y1, y1 + .05, Y) * sm(y0 + .01, y0 - .005, Y) * (Z > -.01))
aX = np.abs(X); lig = .781 + .69 * (aX - .004); fente = c1 * (Z > .02) * np.maximum(sm(.0042, .0024, np.abs(Y - lig) - .0005) * sm(.034, .030, aX) * (aX > .002), sm(.0048, .0030, np.abs(aX - .0032)) * sm(.735, .742, Y) * (Y < .786)); t.pose(fente, "020203", .3, 0.); t.pose(co * c1, "040405", .10, .0, .012); px_ = t.est("poix"); t.pose(px_, "050506", .10)
oeil = c1 * fente * np.exp(-((aX - .0165) / .0042) ** 2 - ((Y - lig) / .0021) ** 2); t.yeux = oeil
# épée
la = t.est("lame"); u = (pc - c) @ hv; v = (pc - c) @ norm(np.array([-.12, -1, 0.]) - hv * 0); noirci(la, .30, -.06); gor = la * sm(.020, .012, np.abs(v)) * sm(.5, .6, u) * sm(3.0, 2.8, u); t.pose(gor, "0b0b0c", .5, .6, -.006); s_ = (u * 5.2) % 1.; tr = np.minimum.reduce([np.abs(s_ - .5) * .19 + .001 * 0, np.where(np.abs(v) < .034, np.abs((v + .034) - ((u * 5.2) % 1 - .5) * .10 * np.where(np.floor(u * 5.2) % 2 == 0, 1, -1)), 1), np.where(np.floor(u * 5.2) % 3 == 1, np.abs((v - .01) + ((u * 5.2) % 1 - .5) * .13), 1)]); ru = la * sm(.0085, .004, tr) * sm(.036, .030, np.abs(v)) * sm(.6, .7, u) * sm(2.85, 2.7, u); t.pose(ru, "0a0c10", .4, .4, -.006); t.runes = np.clip(ru * (.55 + .6 * sm(.4, .6, b2)) + veine * .8, 0, 1); bord = la * sm(.055, .095, np.abs(v)); t.pose(bord * sm(.7, .35, b2), "87857f", .25, .95); t.pose(la * sm(.5, .66, fbm(pc, 3.4, 5, 18)) * sm(3.6, 1.8, u + b2) * .0 + la * sm(2.2, 3.2, u + (b1 - .5) * 2) * .85, "0a0405", .22, .2); noirci(t.est("garde"), .4); t.matiere(t.est("garde") * sm(.5, .4, b2), 11, .5, (.24, .19, .14), .5, .001, .4, .9)
# étoffe
et = t.est("pan_av", "pan_ar"); f = fbm(pc * [1, .3, 1], 9, 4, 19); t.matiere(et, 10, .5, (.42, .20, .20), .7, .010, .92, 0.); t.pose(et * sm(.38, .62, f), "120b0c", .85); t.pose(et * sm(1.75, .9, pc[:, 1]) * .7, "0a0908", .6); tr_ = np.abs(np.abs(pc[:, 0]) - .20); t.pose(et * sm(.018, .010, tr_) * sm(.6, .45, b2), "6a5330", .5, .7)
t.pose(sm(.62, .2, t.ao) * .8, "040405", .75); cv = np.clip(t.courbure(2), -1, 1); met = c1 * (1 - al); t.pose(met * sm(.10, .5, cv) * .55 * sm(.62, .42, b1), "b09a70", .30, .95); t.pose(c1 * sm(.10, .0, Y) * .6, "15110d", .8, .1); giv = c1 * sm(.55, .95, n[:, 1]) * sm(.5, .66, b2) * (np.abs(X) > .06); t.pose(giv * .4, "7d8894", .7, 0., .006)
t.ecrire("heimdall", None, None, 1024, 1024)
# --- poids
o0 = list(o); X_, Y_, Z_ = (bas.V / K).T; al_ = aile(bas.V / K); halo = (np.hypot(X_, Y_ - .845) > .062) & (np.hypot(X_, Y_ - .845) < .185) & (Z_ < -.028) & (np.abs(X_) < .145) & (Y_ > .755) & ~al_
ailes = [n_ for n_ in o0 if n_.startswith("aile")]; inter = {n_: ~al_ for n_ in ailes}; inter["halo"] = ~halo; g_ = X_ > 0
for n_ in o0:
    if n_.startswith("aile"): inter[n_] = ~al_ | (g_ if n_.endswith("_d") else ~g_)
    elif n_ == "halo": pass
    elif n_[-2:] in ("_g", "_d"): inter[n_] = al_ | halo | (g_ if n_.endswith("_d") else ~g_)
    else: inter[n_] = (al_ | halo) if n_ != "dos3" else halo & (Y_ > .80)
Wb = poids(bas, o, H / 130, inter, 6., lisse=3); Wb[halo & (Y_ > .80)] = np.eye(len(o0))[o0.index("halo")]
o.chaine("pav%d", "bassin", [np.array([0, .432 * K, .118 * K]), np.array([0, .432 * K - .62, .118 * K + .03]), np.array([0, .432 * K - 1.2, .118 * K + .06]), np.array([0, .432 * K - 1.75, .118 * K + .07])]); o.chaine("par%d", "bassin", [np.array([0, .435 * K, -.030 * K]), np.array([0, .435 * K - .7, -.030 * K - .03]), np.array([0, .435 * K - 1.4, -.030 * K - .06]), np.array([0, .435 * K - 2.05, -.030 * K - .08])])
no = list(o); m = t.m; W = np.zeros((len(m.V), len(no)))
def pw(nom): a, b = t.tr[nom]; return np.unique(m.T[a:b])
i = pw("corps"); W[i[:, None], np.arange(len(o0))] = transport(m.V[i], bas.V, Wb, 1)
for k in ("lame", "garde"): W[pw(k), no.index("main_d")] = 1
for k, b_, L in (("pan_av", "pav", 1.75), ("pan_ar", "par", 2.05)):
    i = pw(k); h = np.clip((m.V[i, 1].max() - m.V[i, 1]) / L * 3, 0, 3); r_ = sm(.35, 0, h); W[i, no.index("bassin")] = r_
    for s in range(3): W[i, no.index(b_ + str(s))] = (1 - r_) * (np.maximum(0, 1 - np.abs(h - s - .5)) + (h < .5) * (s == 0) * (.5 - h) + (h > 2.5) * (s == 2) * (h - 2.5))
i = pw("poix"); tt = m.V[i, 1] / K > .68; tt &= m.V[i, 2] > 0; W[i[tt], no.index("tete")] = 1; tt = (m.V[i, 2] > 0) & ~tt; W[i[tt], no.index("tete")] = 1; q = i[m.V[i, 2] <= 0]
from scipy.spatial import cKDTree as _K
if len(q):
    ncc, cc = composantes(Mail(m.V, m.T[t.tr["poix"][0]:t.tr["poix"][1]]))
    for u_ in np.unique(cc[q]): j = q[cc[q] == u_]; h_ = j[np.argmax(m.V[j, 1])]; W[j[:, None], np.arange(len(o0))] = Wb[_K(bas.V).query(m.V[h_])[1]]
W /= np.maximum(W.sum(1, keepdims=True), 1e-9); mb = membres_ange = []
pickle.dump(dict(m=m, W=W, os=o, K=K), open(TMP + "/heimdall.pkl", "wb"))
