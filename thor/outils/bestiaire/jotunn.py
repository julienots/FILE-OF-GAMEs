"""3. JÖTUNN : géant de basalte et de givre. Modèle « roche » du développeur, reproportionné (jambes longues, tête petite et basse), gueule fendue au burin, barbe de glace. BETE_VAR=hrungnir : la montagne debout, trente mètres."""
from humain import *
import pickle
VAR = os.environ.get("BETE_VAR", "jotunn"); HR = VAR == "hrungnir"; HT = 30. if HR else 5.; S = 2048; NOM = "roche"; full = source(NOM); mid = moyen(NOM); e_ = full.V[:, 1].max(); full.V *= .8167 / e_; mid.V *= .8167 / mid.V[:, 1].max(); rng = np.random.default_rng(31 if HR else 30)
ZG = .125; 
def ym(x, z): return .541 - .10 * np.maximum(np.abs(x) - .05, 0) - .10 * (z - .20) + .007 * np.sin(x * 61 + 1.)
def cran(x, g): q = x * 34 + g; return (np.abs(q % 1 - .5) * 2) * .010 * (.5 + bruit(np.stack([x * 0 + g, x, x * 0], -1), 40, g))
def coin():
    """Le vide de la gueule : coin dentelé, plus ouvert devant, un côté déchiré plus haut."""
    nx, nz = 60, 24; X, Z = np.meshgrid(np.linspace(-.145, .145, nx), np.linspace(ZG, .34, nz)); h = (.003 + .017 * sm(ZG, .22, Z)) * sm(.146, .118, np.abs(X)) + .0004; up = ym(X, Z) + h * (1 + .8 * sm(.02, .10, X)) + cran(X, 3) * sm(ZG, .2, Z) * sm(.14, .11, np.abs(X)); lo = ym(X, Z) - h - cran(X, 8) * sm(ZG, .2, Z) * sm(.14, .11, np.abs(X)); V = np.concatenate([np.stack([X, up, Z], -1).reshape(-1, 3), np.stack([X, lo, Z], -1).reshape(-1, 3)]); n = nx * nz; T = []
    for j in range(nz - 1):
        for i in range(nx - 1): a = j * nx + i; T += [(a, a + nx, a + nx + 1), (a, a + nx + 1, a + 1), (n + a, n + a + nx + 1, n + a + nx), (n + a, n + a + 1, n + a + nx + 1)]
    B_ = [j * nx for j in range(nz)] + [(nz - 1) * nx + i for i in range(1, nx)] + [j * nx + nx - 1 for j in range(nz - 2, -1, -1)] + [i for i in range(nx - 2, 0, -1)]
    for a, b in zip(B_, B_[1:] + B_[:1]): T += [(a, b, n + b), (a, n + b, n + a)]
    return orienter(Mail(V, np.array(T)))
def creuser(m, c):
    bpy = bpy_(); a, b = vers_bpy(m, "a"), vers_bpy(c, "b"); d = a.modifiers.new("b", "BOOLEAN"); d.operation = "DIFFERENCE"; d.object = b; d.solver = "FLOAT" if "FLOAT" in [x.identifier for x in d.bl_rna.properties["solver"].enum_items] else "FAST"; o = de_bpy(a); [bpy.data.objects.remove(x, do_unlink=True) for x in (a, b)]; return o
YF = .505
def xf(y): return .204 + .012 * sm(.36, .50, y)
def aisselle(sg):
    """Le modèle a les bras soudés aux flancs : fente en coin, du bas jusque sous l'épaule."""
    ny, nz = 34, 60; Y, Z = np.meshgrid(np.linspace(.30, YF, ny), np.linspace(-.30, .16, nz)); on = .007 * np.sin(Z * 31 + 1) + .005 * np.sin(Y * 57 + Z * 20); e = np.interp(Y, [.30, .40, .47, YF], [.017, .015, .010, .0015]); g_ = lambda t: np.stack([sg * (xf(Y) + on * sm(YF, .46, Y) + t * e), Y, Z], -1).reshape(-1, 3); V = np.concatenate([g_(1), g_(-1)]); n = ny * nz; T = []
    for j in range(nz - 1):
        for i in range(ny - 1): a = j * ny + i; T += [(a, a + 1, a + ny + 1), (a, a + ny + 1, a + ny), (n + a, n + a + ny + 1, n + a + 1), (n + a, n + a + ny, n + a + ny + 1)]
    B_ = [j * ny for j in range(nz)] + [(nz - 1) * ny + i for i in range(1, ny)] + [j * ny + ny - 1 for j in range(nz - 2, -1, -1)] + [i for i in range(ny - 2, 0, -1)]
    for a, b in zip(B_, B_[1:] + B_[:1]): T += [(a, b, n + b), (a, n + b, n + a)]
    return orienter(Mail(V, np.array(T)))
CN = coin(); cr = creuser(Mail(mid.V, mid.T), CN)
for sg_ in (1, -1): cr = creuser(cr, aisselle(sg_))
cr = nettoyer(cr, 300); print("creusé", len(mid), "->", len(cr))
def sculpte(V, N=None):
    """Efface l'enfantin : gros yeux rentrés au fond de la fente, nez aplati, arcade abaissée."""
    V = V.copy(); x, y, z = V.T; a = np.abs(x); d = np.linalg.norm((np.stack([a, y, z], 1) - [.046, .618, .215]) / [1.5, 1., 1.6], axis=1); V[:, 2] -= .034 * np.exp(-(d / .026) ** 2); nz_ = np.exp(-(np.linalg.norm((V - [0, .585, .275]) / [2.2, 1., 1.], axis=1) / .016) ** 2); V[:, 2] -= .014 * nz_; V[:, 1] -= .012 * sm(.66, .63, y) * sm(.625, .635, y) * sm(.19, .23, z) * sm(.12, .09, a); return V
for m_ in (cr, full): m_.V = sculpte(m_.V)
# --- squelette d'origine, poids, nouvelles proportions
Vm = cr.V; ce = lambda q, d, r: centrer(Vm, np.array(q, float), d, r)
C = {}; hd, tl, par = {}, {}, {}
def b_(n, p, a, b):
    for s, sg in ((("_g", 1), ("_d", -1)) if n.endswith("_g") else (("", 1),)): k = n[:-2] + s if s else n; hd[k] = np.array(a, float) * [sg, 1, 1]; tl[k] = np.array(b, float) * [sg, 1, 1]; par[k] = (p[:-2] + s if p.endswith("_g") else p)
el, po, ge, ch = ce((.335, .415, -.06), (.6, -.8, .1), .09), ce((.415, .265, -.02), (.4, -.9, .2), .09), ce((.15, .150, -.03), (0, 1, 0), .10), ce((.155, .065, -.06), (0, 1, 0), .09); print("coude %s poignet %s genou %s cheville %s" % tuple(x.round(3) for x in (el, po, ge, ch)))
b_("bassin", "", (0, .235, -.04), (0, .29, -.045)); b_("dos1", "bassin", (0, .29, -.045), (0, .39, -.05)); b_("dos2", "dos1", (0, .39, -.05), (0, .49, -.06)); b_("dos3", "dos2", (0, .49, -.06), (0, .63, -.07)); b_("cou", "dos3", (0, .60, -.01), (0, .60, .06)); b_("tete", "cou", (0, .60, .06), (0, .62, .24)); b_("machoire", "tete", (0, .545, .075), (0, .50, .26)); b_("clav_g", "dos3", (.08, .575, -.06), (.21, .565, -.06)); b_("bras_g", "clav_g", (.225, .55, -.065), el); b_("avant_g", "bras_g", el, po); b_("main_g", "avant_g", po, po + [.02, -.075, .02]); b_("doigtsa_g", "main_g", po + [.02, -.075, .02], (.43, .135, .02)); b_("doigtsb_g", "doigtsa_g", (.43, .135, .02), (.375, .10, .035)); b_("pouce_g", "main_g", po + [-.055, -.02, .03], (.315, .19, .05)); b_("cuisse_g", "bassin", (.105, .245, -.035), ge); b_("tibia_g", "cuisse_g", ge, ch); b_("pied_g", "tibia_g", ch, (.16, .02, .03))
c = dict(noms=list(hd), head=hd, tail=tl, par=par); o0 = squelette(c); no = c["noms"]; ix = {n: i for i, n in enumerate(no)}
tete_ = lambda V: (V[:, 2] > .045 + .10 * np.maximum(0, .60 - V[:, 1]) * 0) & (V[:, 1] > .465 + .55 * np.maximum(0, .15 - V[:, 2])) & (np.abs(V[:, 0]) < .165)
def regle(V, W):
    """La tête est un bloc ; sous la fente tout suit la mâchoire."""
    k = sm(.015, .11, V[:, 2]) * sm(.41, .50, V[:, 1] - .55 * np.maximum(0, .15 - V[:, 2])) * sm(.185, .130, np.abs(V[:, 0])); W = W * (1 - k[:, None]); jaw = (V[:, 1] < ym(V[:, 0], V[:, 2])) * sm(ZG - .055, ZG + .01, V[:, 2]); W[:, ix["machoire"]] += k * jaw; W[:, ix["tete"]] += k * (1 - jaw); return W / W.sum(1, keepdims=True)
I = {}; X_ = np.abs(Vm[:, 0]) - .007 * np.sin(Vm[:, 2] * 31 + 1) - .005 * np.sin(Vm[:, 1] * 57 + Vm[:, 2] * 20); bas_ = Vm[:, 1] < YF; cote = X_ > xf(Vm[:, 1])
# côté bras, côté tronc : par connexité sous l'aisselle fendue (les pieds débordent autant que les coudes)
km, em = composantes(Mail(Vm, cr.T[(Vm[:, 1] < .492)[cr.T].all(1)])); nb_ = np.bincount(em, minlength=km); ymin = np.full(km, 9.); np.minimum.at(ymin, em, Vm[:, 1]); print("  sous l'aisselle :", [(int(nb_[k]), round(float(ymin[k]), 3)) for k in np.argsort(-nb_)[:6] if nb_[k] > 40])
tr_ = (np.bincount(em, cote * 1., km) / nb_ < .5) | (ymin < .06); br_ = np.where(Vm[:, 1] < .492, ~tr_[em], cote); cb_, ct_ = bas_ & br_, bas_ & ~br_
for s, sg in (("g", 1), ("d", -1)):
    au = Vm[:, 0] * sg < .03
    for x_ in ("clav", "bras", "avant", "main", "doigtsa", "doigtsb", "pouce"): I[x_ + "_" + s] = au | ct_
    for x_ in ("avant", "main", "doigtsa", "doigtsb", "pouce"): I[x_ + "_" + s] = I[x_ + "_" + s] | (Vm[:, 1] > YF)
    I["bras_" + s] = I["bras_" + s] | (Vm[:, 0] * sg < .165); I["clav_" + s] = I["clav_" + s] | (Vm[:, 1] < .47)
    for x_ in ("cuisse", "tibia", "pied"): I[x_ + "_" + s] = au | (Vm[:, 0] * sg > .27) | (Vm[:, 1] > .32) | cb_
for x_ in ("bassin", "dos1", "dos2", "dos3"): I[x_] = cb_
W0 = regle(Vm, poids(cr, o0, .011, I, 5., .02, 8, ("machoire",))); Wf = regle(full.V, transport(full.V, Vm, W0, 3))
sp = dict(bassin=(1., .92), dos1=(1.12, .86), dos2=(1.12, .94), dos3=(1.02, 1.04), cou=(1.25, .8), tete=(.70, .66), machoire=(.72, .70), clav=(1.05, .95), bras=(1.35, .86), avant=(1.40, .88), main=(1.05, .90), doigtsa=(1.25, .9), doigtsb=(1.35, .85), pouce=(1.3, .9), cuisse=(2.55, .90, (.045, -1, .03)), tibia=(2.45, .84, (.0, -1, -.06)), pied=(1.2, .95))
if HR: sp.update(tete=(.58, .56), machoire=(.60, .60), dos3=(1.05, 1.12), cuisse=(2.3, 1.02, (.05, -1, .03)), tibia=(2.3, 1.0, (0, -1, -.05)), bras=(1.4, .98), avant=(1.5, 1.05), main=(1.1, 1.05))
f, A, Q = etirer(c, sp); vl = f(cr.V, W0); y0 = vl[:, 1].min(); som_ = np.percentile(vl[np.abs(vl[:, 0]) < .3][:, 1], 99.2) - y0; K = HT / som_; fin = lambda V: (V - [0, y0, 0]) * K
P0m, P0f = cr.V.copy(), full.V.copy(); hi = Mail(fin(vl), cr.T, None, o=P0m.astype(np.float32), W=W0.astype(np.float32)); full.V = fin(f(full.V, Wf)); A = {n: fin(a) for n, a in A.items()}; Q = {n: fin(a) for n, a in Q.items()}; u = K # une unité d'origine en mètres
print("taille", hi.V.min(0).round(2), hi.V.max(0).round(2), "K", round(K, 2))
# --- pièces ajoutées : crocs de pierre, barbe de glace, yeux, éclats
def cristal(p, d, L, r, k=6): d = norm(np.asarray(d, float)); return meche([p - d * L * .15, p + d * L * .66, p + d * L], [r * .78, r, 0], .85, k, (0, 0, 1.) if abs(d[2]) < .8 else (0, 1., 0))
def eclat(p, d, L, r, k=5, n0=None): d = norm(np.asarray(d, float)); return meche([p - d * L * .12, p + d * L * .45, p + d * L], [r, r * .72, 0], .8, k, n0 if n0 is not None else ((0, 0, 1.) if abs(d[2]) < .8 else (0, 1., 0)))
def pose(q, n): W_ = np.zeros((1, len(no))); W_[0, ix[n]] = 1; return fin(f(np.array([q], float), W_))[0]
av = cKDTree(P0m[(P0m[:, 2] > .12)]); crocs, qui = [], []
def front(x, y): k = (np.abs(P0m[:, 0] - x) < .012) & (np.abs(P0m[:, 1] - y) < .02); return P0m[k][:, 2].max() if k.any() else .24
for haut in (1, 0):
    for x in np.linspace(-.105, .105, 13 if haut else 12):
        x = x + rng.normal() * .003; zf = min(front(x, .575), front(x, .505)) - .012 if haut else min(front(x, .505), front(x, .52)) - .012; y = ym(x, zf) + (.021 if haut else -.021) * (1.1 if haut and x > .02 else 1); d = np.array([rng.normal() * .18, -1 if haut else 1, .12]); n_ = "tete" if haut else "machoire"; crocs.append(eclat(pose((x, y, zf), n_), d, rng.uniform(.020, .040) * u * (.8 if haut else 1), rng.uniform(.0055, .0085) * u, 5)); qui.append(n_)
barbe = []
for i in range(17 if not HR else 24):
    x = rng.uniform(-.105, .105); k = (np.abs(P0m[:, 0] - x) < .015) & (P0m[:, 1] < .53) & (P0m[:, 1] > .46) & (P0m[:, 2] > .13) & (P0m[:, 2] < .30) & (np.abs(P0m[:, 0]) < .14); q = P0m[k]; b = q[np.argsort(q[:, 1])[:max(3, len(q) // 6)]]; p = b[rng.integers(len(b))]; barbe.append(eclat(pose(p, "machoire") + [0, .004 * u, 0], (rng.normal() * .10, -1, rng.uniform(-.05, .2)), rng.uniform(.035, .105) * u * (1.15 - 4 * abs(x)), rng.uniform(.006, .011) * u, 5))
oe = [pose((s * .046 * 1.02, .6185, .196), "tete") for s in (1, -1)]; glob = []
for p in oe: a = np.linspace(0, 2 * np.pi, 7)[:-1]; r = .0085 * u; V = [p + [0, 0, r * .8]] + [p + [r * 1.25 * math.cos(q), r * .72 * math.sin(q), 0] for q in a]; glob.append(Mail(np.array(V), np.array([(0, 1 + i, 1 + (i + 1) % 6) for i in range(6)])))
gl_ = []; Nh = hi.normales(); wm = lambda *n: W0[:, [ix[x] for x in n]].sum(1)
def semer(sel, nb, L, r, d0, ec, k=5):
    if k == 6: sel = sel & (hi.V[:, 2] < A["bras_g"][2] + .01 * u) # jamais en avant des épaules
    sel = sel & (np.linalg.norm(hi.V - (A["tete"] + Q["tete"]) / 2, axis=1) > .16 * u)
    c_ = np.nonzero(sel)[0]; pr = []
    for i in rng.permutation(c_):
        if len(pr) >= nb: break
        p = hi.V[i]
        if pr and np.min(np.linalg.norm(np.array(pr) - p, axis=1)) < ec * u: continue
        lo = rng.uniform(*L) * u; dc = norm(Nh[i] * .7 + np.array(d0) + rng.normal(size=3) * (.40 if k == 6 else .2)); dc[2] = min(dc[2], .12) if k == 6 else dc[2]; dc = norm(dc); bt = p + dc * lo * np.array([[.4], [.7], [1.]])
        if k == 6 and ((np.abs(bt[:, 0]) < .27 * u) & (bt[:, 1] > A["machoire"][1] - .12 * u) & (bt[:, 2] > A["tete"][2] - .05 * u)).any(): continue # rien devant le visage
        pr.append(p); R_ = lo * rng.uniform(*r); gl_.append(((cristal if k == 6 else eclat)(p - Nh[i] * R_ * (.95 if k == 6 else 0), dc, lo + R_ * (.7 if k == 6 else 0), R_, k), W0[i])) # la base s'enfonce dans la roche
o_ = P0m; semer((Nh[:, 1] < -.55) & (wm("avant_g", "avant_d", "bras_g", "bras_d") > .7), 16, (.05, .13), (.09, .13), (0, -1.6, 0), .035) # stalactites aux bras
semer((Nh[:, 2] < -.2) & (Nh[:, 1] > -.1) & (wm("dos3", "dos2", "clav_g", "clav_d") > .6), 16 if not HR else 20, (.07, .17) if not HR else (.08, .22), (.14, .22), (0, .55, -.35), .06, 6) # échine hérissée
if HR: semer((Nh[:, 1] > .35) & (wm("clav_g", "clav_d", "bras_g", "bras_d") > .5), 9, (.08, .20), (.14, .22), (0, .9, -.1), .07, 6)
ajout = [("crocs", unir(crocs), None), ("barbe", unir(barbe), None), ("globes", unir(glob), None), ("eclats", unir([g for g, _ in gl_]), None)]
arb = []
if HR: # pins morts plantés sur les épaules et le crâne : ils disent l'échelle
    cs = np.nonzero((Nh[:, 1] > .75) & (hi.V[:, 1] > .72 * HT))[0]; pr = []
    for i in rng.permutation(cs):
        if len(pr) >= 26: break
        p = hi.V[i]
        if pr and np.min(np.linalg.norm(np.array(pr) - p, axis=1)) < .75: continue
        pr.append(p); h = rng.uniform(.9, 1.9); d = norm(np.array([0, 1, 0]) + rng.normal(size=3) * .12); L = [meche([p - d * .15, p + d * h * .5, p + d * h], [.055, .035, 0], 1., 3)]
        for q in range(5): a = rng.uniform(0, 6.28); y = rng.uniform(.3, .85); L.append(meche([p + d * h * y, p + d * h * (y - .03) + np.array([math.cos(a), -.1, math.sin(a)]) * h * .20 * (1.2 - y), p + d * h * (y - .10) + np.array([math.cos(a), -.1, math.sin(a)]) * h * .42 * (1.2 - y)], [.018, .013, 0], 1., 3))
        arb.append((unir(L), W0[i]))
    ajout.append(("pins", unir([g for g, _ in arb]), None))
reste = sum(len(b) for _, b, _ in ajout); TB = (13450 if not HR else 14450) - reste; ct = (A["tete"] + Q["tete"]) / 2; bas = decimer_l(Mail(hi.V, hi.T), TB, [(ct, .125 * u, 1.9), (Q["main_g"], .10 * u, 1.25), (Q["main_d"], .10 * u, 1.25)]); P = [("corps", bas, None)] + ajout; print({n: len(b) for n, b, _ in P}, sum(len(b) for _, b, _ in P))
def gros(V): k = np.exp(-(np.linalg.norm(V - ct, axis=1) / (.15 * u)) ** 4); return V + (V - ct) * (k * .9)[:, None]
t = assembler(P, S, gros, .02 * u, .14 * u); C_ = cuire(Mail(bas.V, bas.T, t.m.U[:len(bas.T)]), S, full, {k: TMP + "/%s_%s.png" % (NOM, k) for k in ("col", "nor")}, ("nor", "col"), .012 * u); nr = t.prendre(C_["nor"]); bon = (np.abs(nr).sum(1) > .05) & (t.piece == 0)
p = t.P; n = t.N; q0, = attributs(p, hi, ["o"]); c1 = t.est("corps"); inn = c1 * (np.abs(q0[:, 1] - ym(q0[:, 0], q0[:, 2])) < .034) * (q0[:, 2] > ZG - .004) * (np.abs(q0[:, 0]) < .145); dfr = np.array([front(x, .505) for x in np.linspace(-.14, .14, 29)]); prof = np.interp(q0[:, 0], np.linspace(-.14, .14, 29), dfr) - q0[:, 2]; inn = inn * sm(.004, .012, prof) * sm(.6, .4, np.abs(n[:, 0]))
bon &= inn < .3; t.nor[bon] = nr[bon] * 2 - 1; src = lin(t.prendre(C_["col"])); lum = src @ np.array([.3, .59, .11], np.float32); src[~bon] = .1; v_ = src[:, 1] - np.maximum(src[:, 0], src[:, 2]); mousse = c1 * bon * sm(.004, .03, src[:, 1] - src[:, 2] * 1.25) * sm(.02, .08, src[:, 1]) * sm(.0, .25, (src[:, 1] - src[:, 2]) / np.maximum(src[:, 1], .01) - .35); cris = c1 * bon * sm(.02, .10, src[:, 2] - src[:, 0] * 1.05) * sm(.5, .3, t.ao * 0 + .3)
m_ = u / 6.6 # échelle des détails : 1 pour le jötunn
e2 = 1.0 if not HR else .55; pd = p / m_ / (e2 * 1.) # détails relativement plus fins sur la montagne
b1, b2, b3, b4 = fbm(pd, 1.5, 4, 1), fbm(pd, 5, 4, 2), fbm(pd, 18, 4, 3), fbm(pd, 60, 3, 4); one = np.ones(len(p), np.float32)
# le cou et les aisselles sont de la peau étirée : la photo y file en traînées, la roche la remplace
qx = np.abs(q0[:, 0]); eti = c1 * np.maximum(sm(-.05, .01, q0[:, 2]) * sm(.20, .13, q0[:, 2]) * sm(.40, .45, q0[:, 1]) * sm(.075, .11, qx) * sm(.27, .20, qx), np.maximum(sm(.12, .16, qx) * sm(.25, .22, qx) * sm(.28, .33, q0[:, 1]) * sm(.54, .50, q0[:, 1]), sm(.50, .46, q0[:, 1]) * sm(.40, .44, q0[:, 1]) * sm(.06, .10, q0[:, 2]) * sm(.20, .16, qx))) * .92
lum = lum * (1 - eti) + eti * (.07 + .16 * b2 * sm(.2, .7, b3)); mousse = mousse * (1 - eti); t.nor = t.nor * (1 - eti[:, None]) + eti[:, None] * np.array([0, 0, 1.], np.float32)
t.matiere(one, 2, 1.7 * m_ * e2, (.30, .31, .35), .30, .030 * m_ * e2, .82, .02); t.matiere(sm(.42, .62, b1) * .7, 15, 1.1 * m_ * e2, (.55, .58, .68), .25, .018 * m_ * e2, .42, .05); t.al *= (.45 + .75 * np.clip(lum / .16, 0, 2.0) * c1 + (1 - c1) * .5)[:, None]
t.h += ((b3 - .5) * .030 + (b4 - .5) * .010) * m_ * e2; st = craquelures(pd * [1, 1.9, 1], 2.6, .035, 5, .7); s2 = craquelures(pd, 8, .04, 7, .6); fi = np.maximum(st, s2 * .7 * sm(.45, .6, b2)); t.h -= fi * .018 * m_ * e2; t.pose(fi * .85, "050506", .85)
t.pose(sm(.55, .75, b2) * .5, "2b2825", .85); t.pose(sm(.58, .70, fbm(pd, 11, 4, 13)) * .6, "0d0d10", .6)
# givre : sur les faces hautes, et partout où il y avait de la mousse
hau = sm(.30, .95, n[:, 1] + (b3 - .5) * .9 + (b2 - .5) * .5); gv = np.clip(np.maximum(hau * sm(.40, .62, b1 + (0 if not HR else .10)) * .85, mousse * sm(.46, .62, b2 * .6 + b3 * .4) * .7), 0, 1) * (1 - inn); t.pose(gv * .8, "59626a", .7, 0., .005 * m_ * e2); t.pose(gv * sm(.42, .62, b4 * .6 + b3 * .4) * .55, "343b42", .6); t.pose(gv * sm(.55, .8, hau) * sm(.5, .7, b2) * .6, "98a2aa", .75); cou_ = sm(.62, .72, fbm(p / m_ / e2 * [1, .16, 1], 9, 4, 17)) * (1 - gv) * sm(.5, -.2, n[:, 1]); t.pose(cou_ * .30, "5d676f", .3)
# cristaux sales, crocs, barbe
gla = np.maximum(np.maximum(cris, t.est("barbe")), t.est("eclats") * 1.); f_ = fbm(pd * [1, .5, 1], 9, 4, 19); t.matiere(gla * .9, 22, 1.2 * m_ * e2, (.80, .95, 1.1), .5, .004 * m_, .12, 0.); t.pose(gla * sm(.5, .7, f_) * .6, "1b2228", .22); ec = t.est("eclats", "barbe"); t.pose(ec * sm(.2, .9, n[:, 1] * .5 + .3 + b2 * .4) * .5, "71808c", .3); t.pose(gla * sm(.6, .72, b3) * .5, "5e6c78", .4); t.pose(gla * sm(.62, .7, fbm(pd, 3, 3, 20)) * .6, "2a211a", .4)
cr_ = t.est("crocs"); t.pose(cr_, "3a3833", .45); t.pose(cr_ * sm(.4, .65, b3) * .8, "15130f", .4); t.pose(cr_ * sm(.65, .75, b4) * .6, "6a665c", .5)
# gueule et yeux
t.pose(inn, "050608", .35); t.pose(inn * sm(.5, .7, b3) * .7, "191015", .2); lue = inn * sm(.02, .09, prof) ; X_ = np.stack([np.abs(q0[:, 0]), q0[:, 1], q0[:, 2]], 1); orb = c1 * np.exp(-(np.linalg.norm((X_ - [.046, .618, .195]) / [1.7, 1., 2.0], axis=1) / .020) ** 2); fen = c1 * sm(.030, .012, np.abs(q0[:, 1] - .620)) * sm(.17, .20, q0[:, 2]) * sm(.10, .085, np.abs(q0[:, 0])) * (q0[:, 2] < .262); t.pose(np.maximum(orb, fen * .8), "030303", .7); gl = t.est("globes"); t.pose(gl, "cfe6f2", .1); t.yeux = gl * 1. + orb * .06
if HR: pi = t.est("pins"); t.pose(pi, "0c0a09", .9); t.pose(pi * sm(.2, .8, n[:, 1]) * .6, "8b959e", .7)
co_ = A["dos2"] * .5 + A["dos3"] * .5; ca = c1 * np.exp(-(np.linalg.norm((p - co_) / [1.15, 1, 3.], axis=1) / (.12 * u)) ** 4) * (n[:, 2] > -.2); t.pose(sm(.65, .2, t.ao) * .85, "030304", .9); cv = np.clip(t.courbure(2), -1, 1); t.pose(sm(.15, .6, cv) * .35 * (1 - inn) * (1 - gl), "5b5e63", .6); t.ru = np.clip(t.ru, .08, .95)
gf = craquelures(pd, 1.3, .022, 41, .55) * sm(.46, .60, fbm(pd, 1.1, 3, 42) + (.45 if HR else .30) * ca); t.runes = np.clip(gf * (.9 if HR else .7) * c1 * (1 - gv * .6) + lue * .35 + gla * sm(.6, .8, f_) * .06, 0, 1); t.pose(gf * c1, "020203", .8, h=-.014 * m_ * e2)
if HR: # le coeur de pierre à trois pointes, sous le sternum
    d = p - (A["dos3"] * .75 + A["dos2"] * .25); X, Y = d[:, 0] / u, d[:, 1] / u; tri = np.maximum(np.maximum(-Y - .035, .87 * X + .5 * Y - .035), -.87 * X + .5 * Y - .035); cz = c1 * (p[:, 2] > A["dos3"][2] + .05 * u) * (n[:, 2] > .1); t.pose(cz * sm(.006, -.002, tri) * .8, "0a0a0c", .4, h=-.02 * m_); t.runes = np.maximum(t.runes, cz * (np.exp(-(tri / .0045) ** 2) + .35 * sm(0, -.03, tri) * sm(.4, .65, b3)))
t.fiss = np.clip(st * .9 + s2 * .5, 0, 1) * (1 - gl); t.al *= .95; t.ecrire(VAR, None, None, 1024, 1024)
# --- squelette final, poids
o = Os(); [o(x, par[x], A[x], Q[x]) for x in no]; m = t.m; W = np.zeros((len(m.V), len(no))); i = np.unique(m.T[slice(*t.tr["corps"])]); W[i] = transport(m.V[i], hi.V, W0, 3)
def suite(nom, L):
    i = np.unique(m.T[slice(*t.tr[nom])]).min()
    for g, w in L: W[i:i + len(g.V)] = w; i += len(g.V)
un = lambda n_: np.eye(len(no))[ix[n_]]
suite("crocs", [(g, un(k)) for g, k in zip(crocs, qui)]); suite("barbe", [(g, un("machoire")) for g in barbe]); suite("globes", [(g, un("tete")) for g in glob]); suite("eclats", gl_)
if HR: suite("pins", arb)
W /= W.sum(1, keepdims=True); pickle.dump(dict(m=m, W=W, os=o, u=u, HT=HT), open(TMP + "/%s.pkl" % VAR, "wb")); print({k: A[k].round(2).tolist() for k in ("bassin", "bras_g", "avant_g", "main_g", "cuisse_g", "tibia_g", "pied_g", "tete")})
