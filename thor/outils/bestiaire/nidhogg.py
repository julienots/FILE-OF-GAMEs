"""9. NÍÐHÖGGR : dragon charognard, quatorze mètres. Modèle « dragon » du développeur, couché sur le ventre, étiré, affamé : ailes atrophiées et trouées, flancs ouverts, museau rongé jusqu'à l'os."""
from humain import *
import pickle
S = 2048; rng = np.random.default_rng(9); NOM = "dragon"; full = source(NOM, None, -90); mid = moyen(NOM); mid.V = mid.V @ ry(-90).T; mid.V[:, 1] -= mid.V[:, 1].min(); XC = -.024
def orbites(V):
    """Globes de jouet enfoncés, joues creusées, chanfrein affaissé."""
    V = V.copy(); a = np.abs(V[:, 0]); sg = np.sign(V[:, 0]); q = np.stack([a, V[:, 1], V[:, 2]], 1); k = np.exp(-(np.linalg.norm(q - [.0415, .787, .3545], axis=1) / .0225) ** 4) * .036; e = norm(np.array([.86, .06, .50])); V[:, 0] -= sg * k * e[0]; V[:, 1] -= k * e[1]; V[:, 2] -= k * e[2]
    j = np.exp(-(np.linalg.norm((q - [.044, .752, .365]) / [1.2, .6, 1.7], axis=1) / .024) ** 2) * .013; V[:, 0] -= sg * j; n_ = np.exp(-(np.linalg.norm((q - [.030, .752, .415]) / [1., .6, 1.8], axis=1) / .022) ** 2) * .012; V[:, 0] -= sg * n_; return V
for m_ in (full, mid): m_.V[:, 0] -= XC; m_.V = orbites(m_.V)
Vm = mid.V; hd, tl, par = {}, {}, {}
def b_(n, p, a, b): hd[n], tl[n], par[n] = np.array(a, float), np.array(b, float), p
b_("bassin", "", (0, .265, .02), (0, .29, .10)); b_("dos1", "bassin", (0, .29, .10), (0, .37, .165)); b_("dos2", "dos1", (0, .37, .165), (0, .46, .175)); b_("dos3", "dos2", (0, .46, .175), (0, .56, .155)); b_("cou0", "dos3", (0, .56, .155), (0, .66, .125)); b_("cou1", "cou0", (0, .66, .125), (0, .755, .15)); b_("cou2", "cou1", (0, .755, .15), (0, .785, .245)); b_("tete", "cou2", (0, .785, .245), (0, .735, .48)); b_("machoire", "tete", (0, .738, .31), (0, .665, .44))
q_ = [(0, .265, .02), (0, .27, -.08), (.005, .275, -.18), (.02, .275, -.28), (.05, .28, -.38), (.10, .285, -.49)]
for i in range(5): b_("queue%d" % i, "bassin" if i == 0 else "queue%d" % (i - 1), q_[i], q_[i + 1])
for s, L in (("g", dict(bras=(.115, .50, .195), avant=(.205, .425, .175), main=(.195, .405, .305), doigts=(.185, .375, .355), bout=(.175, .315, .385), cuisse=(.125, .275, .085), tibia=(.185, .245, .225), pied=(.175, .085, .03), orteil=(.215, .035, .19), fin=(.255, .02, .28), aile0=(.085, .515, .105), aile1=(.225, .735, .0), aile2=(.33, .56, -.21), a3=(.38, .42, -.35))), ("d", dict(bras=(-.115, .50, .165), avant=(-.215, .425, .135), main=(-.21, .395, .27), doigts=(-.205, .365, .315), bout=(-.195, .31, .345), cuisse=(-.125, .275, -.03), tibia=(-.215, .235, .085), pied=(-.195, .085, -.11), orteil=(-.275, .035, .03), fin=(-.345, .02, .10), aile0=(-.075, .515, .105), aile1=(-.222, .775, -.02), aile2=(-.285, .62, -.24), a3=(-.30, .50, -.42)))):
    z = "_" + s; b_("clav" + z, "dos3", np.array(L["bras"]) * [.5, 1, 1], L["bras"]); b_("bras" + z, "clav" + z, L["bras"], L["avant"]); b_("avant" + z, "bras" + z, L["avant"], L["main"]); b_("main" + z, "avant" + z, L["main"], L["doigts"]); b_("doigts" + z, "main" + z, L["doigts"], L["bout"]); b_("cuisse" + z, "bassin", L["cuisse"], L["tibia"]); b_("tibia" + z, "cuisse" + z, L["tibia"], L["pied"]); b_("pied" + z, "tibia" + z, L["pied"], L["orteil"]); b_("orteil" + z, "pied" + z, L["orteil"], L["fin"]); b_("aile0" + z, "dos3", L["aile0"], L["aile1"]); b_("aile1" + z, "aile0" + z, L["aile1"], L["aile2"]); b_("aile2" + z, "aile1" + z, L["aile2"], L["a3"])
no = list(hd); ix = {n: i for i, n in enumerate(no)}; o0 = Os(); [o0(n, par[n] or None, hd[n], tl[n]) for n in no]
def my(z): return np.interp(z, [.30, .33, .40, .44, .49], [.740, .738, .711, .690, .690])
x, y, z = Vm.T; I = {}
for s, sg in (("g", 1), ("d", -1)):
    X = x * sg; jb = (X < .092) | (y > .37) | (z < -.20)
    for n in ("cuisse", "tibia", "pied", "orteil"): I[n + "_" + s] = jb if n == "cuisse" else jb | (y > (.33 if n == "tibia" else .13)) | (X < .10)
    br = (X < .085) | (y < .29) | (y > .60) | (z < .085)
    for n in ("bras", "avant", "main", "doigts"): I[n + "_" + s] = br if n == "bras" else br | (X < .13)
    ai = (X < .045) | (y < .39) | (z > .125) | ((y < .5) & (X < .10))
    for n in ("aile0", "aile1", "aile2"): I[n + "_" + s] = ai
for i in range(5): I["queue%d" % i] = (y > .47) | (z > .06) | (np.abs(x) > .20)
loin = (np.abs(x) > .155) | ((z < .09) & (y > .47) & (np.abs(x) > .075)); [I.__setitem__(n, loin) for n in ("dos1", "dos2", "dos3")]; I["bassin"] = (np.abs(x) > .15) | (y > .47); I["tete"] = z < .15
for n in ("cou0", "cou1", "cou2"): I[n] = (y < .50) | (np.abs(x) > .15) | ((z < .06) & (np.abs(x) > .05))
W0 = poids(mid, o0, .0075, I, 5., .015, 10, ("machoire", "clav_g", "clav_d"))
def regle(V, W): k = sm(.255, .30, V[:, 2]) * (V[:, 1] > .60); W = W * (1 - k[:, None]); j = k * (V[:, 1] < my(V[:, 2])) * sm(.305, .335, V[:, 2]) ; W[:, ix["machoire"]] += j; W[:, ix["tete"]] += k - j; return W / np.maximum(W.sum(1, keepdims=True), 1e-9)
nul = W0.sum(1) < .5; W0[nul] = W0[~nul][cKDTree(Vm[~nul]).query(Vm[nul])[1]] if nul.any() else W0[nul]; W0 = regle(Vm, W0); Wf = regle(full.V, transport(full.V, Vm, W0, 3))
# --- repose à plat ventre : direction voulue, allongement, épaisseur, os par os
SP = dict(clav=(1., 1., None), bassin=(1.25, .96, (0, .04, 1)), dos1=(1.40, .90, (0, .16, 1)), dos2=(1.45, .92, (0, .22, 1)), dos3=(1.20, 1.0, (0, .34, 1)), cou0=(1.55, .74, (0, .55, 1)), cou1=(1.60, .70, (0, .62, 1)), cou2=(1.45, .80, (0, .12, 1)), tete=(1.80, 1.36, (0, -.24, 1)), queue0=(1.55, .86, (0, -.10, -1)), queue1=(1.7, .72, (.02, -.16, -1)), queue2=(1.8, .70, (.05, -.12, -1)), queue3=(1.9, .72, (.10, -.03, -1)), queue4=(2.0, .8, (.10, .04, -1)), bras=(1.75, .92, (.86, .10, .18)), avant=(1.70, .84, (.22, -.95, .30)), main=(1.5, 1.05, (.08, -.42, 1)), doigts=(1.7, 1.0, (.06, -.40, 1)), cuisse=(1.25, .72, (.80, .05, .60)), tibia=(1.35, .78, (.12, -.80, -.62)), pied=(1.1, .95, None), orteil=(1.35, .95, None), aile0=(.72, .85, (.62, .62, -.50)), aile1=(.80, .74, (.48, -.05, -1)), aile2=(.82, .70, (.30, -.35, -1)))
def bati():
    A, M, Q = {}, {}, {}
    for n in no:
        l, e, d = (list(SP.get(n) or SP.get(n[:-2]) or SP["tete"]) + [None])[:3]; u = norm(tl[n] - hd[n]); uu = np.outer(u, u); m = e * (np.eye(3) - uu) + l * uu
        if n == "machoire": m = M["tete"]
        elif d is not None:
            d = norm(np.array(d, float) * ([-1, 1, 1] if n.endswith("_d") else [1, 1, 1])); dz = lambda v: math.degrees(math.atan2(-v[1], v[2])); R = rx(dz(d) - dz(u)) if n[-2:] not in ("_g", "_d") and n[:5] != "queue" else entre(u, d); m = R @ m
        elif n[:4] in ("pied", "orte"): v = np.array([.35 * (1 if n.endswith("_g") else -1), 0, 1.]); m = ry(math.degrees(math.atan2(v[0], v[2]) - math.atan2(u[0], u[2]))) @ m
        p = par[n]; A[n] = A[p] + M[p] @ (hd[n] - hd[p]) if p else np.zeros(3)
        if n in ("cuisse_g", "cuisse_d"): A[n] = np.array([.105 * (1 if n[-1] == "g" else -1), .0, .035]) # hanches ramenées à la même hauteur
        if n in ("bras_g", "bras_d"): A[n] = np.array([.100 * (1 if n[-1] == "g" else -1), 0, 0]) + (A["dos3"] + M["dos3"] @ (np.array([0, .49, .185]) - hd["dos3"])) * [0, 1, 1]
        if n in ("clav_g", "clav_d"): A[n] = np.array([.055 * (1 if n[-1] == "g" else -1), 0, 0]) + (A["dos3"] + M["dos3"] @ (np.array([0, .49, .185]) - hd["dos3"])) * [0, 1, 1]
        M[n] = m; Q[n] = A[n] + m @ (tl[n] - hd[n])
    return A, M, Q
A, M, Q = bati(); f = lambda V, W: sum(W[:, i:i + 1] * (A[n] + (V - hd[n]) @ M[n].T) for i, n in enumerate(no)); v1 = f(Vm, W0); K = 14. / np.ptp(v1[:, 2]); tro = W0[:, [ix[a] for a in ("bassin", "dos1", "dos2")]].sum(1) > .8; y0 = np.percentile(v1[W0[:, [ix[a] for a in ('pied_g', 'pied_d', 'orteil_g', 'orteil_d')]].sum(1) > .9, 1], .5); vb = (np.percentile(v1[tro, 1], 1.) - y0) * K; fin = lambda V: (V - [0, y0, 0]) * K; P0 = mid.V.copy(); hi = Mail(fin(v1), mid.T, None, o=P0.astype(np.float32), W=W0.astype(np.float32)); full = Mail(fin(f(full.V, Wf)), full.T, full.U, o=full.V.astype(np.float32), W=Wf.astype(np.float32)); A = {n: fin(a) for n, a in A.items()}; Q = {n: fin(a) for n, a in Q.items()}
print("K", round(K, 2), "boîte", hi.V.min(0).round(2), hi.V.max(0).round(2), {n: A[n].round(2).tolist() for n in ("bassin", "dos3", "cou2", "tete", "bras_g", "avant_g", "main_g", "tibia_g", "pied_g", "pied_d", "aile1_g")})
# --- famine : flancs creusés, côtes, vertèbres ; peau plissée lissée là où le modèle s'est plié
def maigre(m, lis):
    W = m.at["W"]; wt = W[:, [ix[n] for n in ("bassin", "dos1", "dos2", "dos3")]].sum(1); pli = np.clip(W[:, [ix[n] for n in ("dos1", "dos2", "bassin", "dos3")]].max(1), 0, 1); pli = wt * sm(.95, .6, pli)
    m.lisser(lis, .5, np.clip(pli, 0, 1)); N = m.normales(); V = m.V; fl = sm(.25, .75, np.abs(N[:, 0])) * wt; sr = V[:, 2] / .52 + .25 * V[:, 1]; rb = np.cos(sr * TAU); zc = sm(A["dos1"][2] - .3, A["dos1"][2] + .6, V[:, 2]) * sm(A["cou0"][2] + .1, A["dos3"][2] + .4, V[:, 2]); D = fl * zc * (.075 * np.sign(rb) * np.abs(rb) ** .6 - .05); cr = fl * sm(A["dos1"][2] + .3, A["dos1"][2] - .5, V[:, 2]) * sm(A["bassin"][2] - .3, A["bassin"][2] + .5, V[:, 2]); D -= cr * .22
    wd = sm(.585, .625, fbm(V + [3, 0, 0], .62, 4, 41)) * np.clip(wt + W[:, [ix[n] for n in ("cou0", "cou1", "queue0", "queue1", "queue2")] + [ix["cuisse_d"]]].sum(1), 0, 1) * sm(-.75, -.3, N[:, 1]); D += wd * (-.13 + .13 * sm(.2, .8, rb) * zc); D += (fbm(V, 2.6, 4, 43) - .5) * .10 * (1 - W[:, ix["tete"]] - W[:, ix["machoire"]]); m.V = V + N * D[:, None]; m.at["plaie"] = (wd * (1 - sm(.2, .8, rb) * zc)).astype(np.float32); m.at["cote"] = (np.clip(wd * sm(.2, .8, rb) * zc + .0, 0, 1)).astype(np.float32); return m
TAU = 2 * math.pi; hi, full = maigre(hi, 14), maigre(full, 34)
# --- ailes trouées
wa = W0[:, [ix[n] for n in ("aile1_g", "aile2_g", "aile1_d", "aile2_d")]].sum(1); cand = np.nonzero(wa > .85)[0]; trous, pr = [], []
for i in rng.permutation(cand):
    p_ = hi.V[i]
    if len(pr) >= 26: break
    if pr and np.min(np.linalg.norm(np.array(pr) - p_, axis=1)) < .30: continue
    if min(min(np.linalg.norm(p_ - (A[k_] * (1 - u_) + Q[k_] * u_)) for u_ in (0, .15, .3, .45, .6)) for k_ in ("aile1_g", "aile1_d", "aile0_g", "aile0_d")) < .34: continue
    pr.append(p_); b = bille([0, 0, 0], np.array([1, 1.5, 1.]) * rng.uniform(.10, .30), 9, 12); b.V += b.normales() * ((fbm(b.V + p_, 5, 3, 44) - .5) * .28)[:, None]; b.V += p_; trous.append(b)
cr = moins(Mail(hi.V, hi.T), trous); n_c, cc_ = composantes(cr); gr_ = np.bincount(cc_[cr.T[:, 0]], minlength=n_c); cr = Mail(cr.V, cr.T[cc_[cr.T[:, 0]] == gr_.argmax()]).compact(); print("fragments retirés", n_c - 1); cr.at = dict(zip(("W", "o", "plaie", "cote"), attributs(cr.V, hi, ["W", "o", "plaie", "cote"]))); print("troué", len(hi), "->", len(cr))
def pose(q, n): return fin(A_[n] + (np.asarray(q, float) - hd[n]) @ M[n].T)
A_, _, _ = bati(); crocs, qc = [], []
for haut in (1, 0):
    for sg in (1, -1):
        for zz in np.linspace(.345, .468 if haut else .432, 12 if haut else 9):
            yy = np.interp(zz, [.335, .40, .47], [.742, .724, .708]) if haut else np.interp(zz, [.34, .40, .44], [.730, .698, .672]); xx = np.interp(zz, [.34, .40, .47], [.037, .036, .030]); lo = rng.uniform(.014, .030) * (1.5 if zz > .42 and rng.random() < .4 else 1); d = np.array([sg * .15, -1 if haut else 1, .10 if haut else .25]); n_ = "tete" if haut else "machoire"; p0 = np.array([sg * xx, yy - d[1] * .006, zz]); crocs.append(meche([pose(p0, n_), pose(p0 + d * lo * .6, n_), pose(p0 + d * lo + [0, 0, -.004], n_)], [.036, .026, 0], .9, 4)); qc.append(n_)
yeux = [pose((s * .0275, .7855, .3475), "tete") for s in (1, -1)]; glob = unir([bille(p_, [.060, .060, .060], 7, 9) for p_ in yeux])
lamb, ql = [], []
for i in range(20): # lambeaux de chair au cou, au ventre et sous les ailes
    c_ = np.nonzero((cr.at["plaie"] > .3) & (cr.normales()[:, 1] < .2) if i < 20 else (cr.at["W"][:, [ix["aile1_g"], ix["aile1_d"], ix["aile2_g"], ix["aile2_d"]]].sum(1) > .8))[0]; j = c_[rng.integers(len(c_))]; p_ = cr.V[j]; L = rng.uniform(.25, .75); L = min(L, max(.12, p_[1] - .05)); lamb.append(meche([p_ + [0, .04, 0], p_ - [0, L * .3, 0] + rng.normal(size=3) * .03, p_ - [0, L * .7, 0] + rng.normal(size=3) * .04, p_ - [0, L, 0]], [.05, .04, .022, 0], .35, 3)); ql.append(cr.at["W"][j])
ct = pose((0, .755, .37), "tete"); bas = decimer_l(Mail(cr.V, cr.T), 17900, [(ct, 1.35, 1.8), (Q["main_g"], .8, 1.2), (Q["main_d"], .8, 1.2)]); P = [("corps", bas, None), ("crocs", unir(crocs), None), ("globes", glob, None), ("lambeaux", unir(lamb), None)]; print({n: len(b) for n, b, _ in P}, sum(len(b) for _, b, _ in P))
def gros(V): k = np.exp(-(np.linalg.norm(V - ct, axis=1) / 1.35) ** 4); return V + (V - ct) * (k * .9)[:, None]
t = assembler(P, S, gros, .1, 1.6, 3); C_ = cuire(Mail(bas.V, bas.T, t.m.U[:len(bas.T)]), S, full, {k: TMP + "/%s_%s.png" % (NOM, k) for k in ("col", "nor")}, ("nor", "col"), .13); nr = t.prendre(C_["nor"]); c1 = t.est("corps"); bon = (np.abs(nr).sum(1) > .05) & (c1 > .5); t.nor[bon] = nr[bon] * 2 - 1; src = lin(t.prendre(C_["col"])); lum = src @ np.array([.3, .59, .11], np.float32); lum[~bon] = np.median(lum[bon]); lum /= np.median(lum[bon]); print("source : couverture %.2f" % (bon.sum() / c1.sum()))
p, n = t.P, t.N; q0, pl, co, wa = attributs(p, cr, ["o", "plaie", "cote", "W"]); pl, co = pl * c1, co * c1; w = lambda *a: np.clip(wa[:, [ix[q] for q in a]].sum(1), 0, 1) * c1; b1, b2, b3, b4 = fbm(p, .8, 4, 1), fbm(p, 2.6, 4, 2), fbm(p, 9, 4, 3), fbm(p, 30, 3, 4); te = w("tete", "machoire"); ail = w("aile1_g", "aile1_d", "aile2_g", "aile2_d", "aile0_g", "aile0_d")
# cuir de charogne : brun noir, verdâtre au ventre, plaques livides
t.pose(np.ones_like(b1), "221d1a", .5); t.pose(sm(.42, .62, b1) * .8, "35302a", .55); t.pose(sm(.50, .70, b2) * .6, "474034", .5); t.pose(sm(.55, .70, fbm(p, 1.1, 4, 5)) * .7, "3c4230", .5); t.pose(sm(.0, -.7, n[:, 1]) * c1 * (1 - ail) * .55, "6b6450", .42); t.pose(sm(.57, .70, fbm(p, 1.6, 4, 6)) * .5, "4e3a40", .4); t.al *= np.clip(.35 + .65 * lum, .25, 1.9)[:, None]; t.h += (b4 - .5) * .010 + (b3 - .5) * .014
ve = craquelures(p, 1.6, .035, 7, .6); t.pose(ve * .6 * c1, "0c0a0b", .6); t.h -= ve * .008; t.pose(ail * .5, "4a3a30", .4); t.pose(ail * craquelures(p, 3.2, .05, 8, .6) * .7, "1a0d0c", .35); t.pose(ail * sm(.55, .7, b2) * .5, "6e5844", .35)
# museau rongé : os à nu
mu = te * np.clip(sm(.355, .43, q0[:, 2] + (b2 - .5) * .09 + (b3 - .5) * .03) + sm(.60, .68, fbm(p, 1.9, 4, 9)) * .9, 0, 1) * (1 - w("machoire") * .45); hor = te * sm(.052, .070, np.abs(q0[:, 0])) * sm(.33, .30, q0[:, 2]); hor = np.maximum(hor, te * sm(.835, .85, q0[:, 1]))
osn = np.clip(np.maximum(mu, co), 0, 1); bd = sm(.05, .4, osn) * sm(.95, .5, osn); t.pose(bd * .85, "2a0e0c", .2); t.pose(osn, "6a604b", .5); t.pose(osn * sm(.40, .62, b2) * .7, "41372a", .5); t.pose(osn * sm(.52, .72, b3) * .65, "33291c", .6); t.pose(osn * craquelures(p, 3.4, .05, 10, .6) * .9, "100b08", .8); t.h += osn * ((b4 - .5) * .012 - craquelures(p, 3.4, .05, 10, .6) * .014); t.al *= (1 - osn * (1 - np.clip(.45 + .55 * lum, .4, 1.3)))[:, None]
t.pose(hor * .8, "2e2720", .35); t.pose(hor * sm(.4, .7, fbm(p * [1, .4, 1], 9, 3, 11)) * .6, "6a5e48", .35)
t.pose(pl, "33100d", .16); t.pose(pl * sm(.42, .65, b3) * .8, "571d15", .14); t.pose(pl * sm(.55, .35, fbm(p * [1, 1, .4], 6, 4, 12)) * .8, "0d0504", .22); t.h += pl * (b3 - .5) * .05; lz = c1 * sm(.02, .3, pl + co) * sm(.95, .4, pl + co); t.pose(lz * .7, "130809", .25)
gu = te * (1 - mu * .3) * sm(.034, .020, np.abs(q0[:, 1] - my(q0[:, 2]))) * sm(.045, .030, np.abs(q0[:, 0])) * sm(.31, .33, q0[:, 2]) * sm(.6, .3, np.abs(n[:, 0])) * sm(.47, .455, q0[:, 2]); t.pose(gu * .9, "2b0c0c", .14); t.pose(gu * sm(.38, .33, q0[:, 2]) * .9, "070203", .3)
ex = w("doigts_g", "doigts_d", "orteil_g", "orteil_d", "main_g", "main_d"); t.pose(ex * .6, "14110e", .45); eo = np.minimum(*[np.linalg.norm(p - e_, axis=1) for e_ in yeux]); t.pose(te * sm(.42, .16, eo) * .97, "0a0606", .4)
gl = t.est("globes"); av = np.array([.0, -.24, 1.]); iy = np.minimum(*[np.linalg.norm(p - (yeux[i] + norm(np.array([s_ * .80, .05, .60])) * .060), axis=1) for i, s_ in enumerate((1, -1))]); t.pose(gl, "7a7048", .10); t.pose(gl * sm(.055, .045, iy), "5a5a18", .08); t.pose(gl * sm(.014, .008, iy), "020202", .06); cx = t.est("crocs"); t.pose(cx, "887a58", .3); t.pose(cx * sm(.4, .65, b4) * .7, "3a2d1a", .4); la = t.est("lambeaux"); t.pose(la, "241210", .3); t.pose(la * sm(.45, .65, b3) * .7, "160908", .3)
t.pose(sm(.70, .15, t.ao) * .75 * (1 - gl), "070505", .8); cv = np.clip(t.courbure(2), -1, 1); t.pose(sm(.15, .6, cv) * .28 * (1 - gl), "8a7f6a"); t.pose(sm(.15, .6, -cv) * .32, "0a0807"); t.pose(sm(.35, .0, p[:, 1]) * .5 * c1, "17130f", .8)
fi = craquelures(p, .95, .035, 14, .6); t.runes = np.clip(pl * sm(.55, .35, fbm(p * [1, 1, .4], 6, 4, 12)) * .22 + c1 * (1 - osn) * fi * sm(.58, .68, fbm(p, .7, 3, 15)) * .35 + gu * sm(.40, .33, q0[:, 2]) * .25, 0, 1); t.fiss = np.clip(c1 * np.maximum(fi, ve * .6), 0, 1); t.yeux = gl * (.08 + .85 * sm(.06, .045, iy) * sm(.007, .015, iy)); t.ecrire("nidhogg", None, None, 1024, 1024)
m = t.m; W = np.zeros((len(m.V), len(no))); som = lambda k: np.unique(m.T[slice(*t.tr[k])]); i = som("corps"); W[i] = attributs(m.V[i], cr, ["W"])[0]; W[som("globes"), ix["tete"]] = 1
for k_, L_, qs in (("crocs", crocs, qc), ("lambeaux", lamb, ql)):
    a0 = som(k_).min()
    for g_, q_ in zip(L_, qs):
        s_ = slice(a0, a0 + len(g_.V)); W[s_] = 0; a0 += len(g_.V)
        if isinstance(q_, str): W[s_, ix[q_]] = 1
        else: W[s_] = q_
W /= np.maximum(W.sum(1, keepdims=True), 1e-9); o = Os(); [o(n_, par[n_] or None, A[n_], Q[n_]) for n_ in no]; pickle.dump(dict(m=m, W=W, os=o, vb=vb), open(TMP + "/nidhogg.pkl", "wb")); print("os", len(o), "poids nuls", (W.sum(1) < .5).sum())
