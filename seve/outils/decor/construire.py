"""Construit une arène : pierres, haies, souches, rondins, bordure, arbres du fond, champ, sol peint."""
import os, tempfile
import sys, json
from scipy.ndimage import label, find_objects, gaussian_filter as flou, distance_transform_edt as edt, binary_closing, binary_erosion
from formes import *
import champ as ch, plans, sol, objets, themes, allege
from biomes import B
from arbres import racines, bosses, fleur
S = plans.RACINE + "/decor/"; N = 8; LX, LZ = 72, 50     # étendue des cartes de hauteur
def eroder(m, d): return edt(np.pad(m, 1, mode="edge"))[1:-1, 1:-1] / N > d
def monde(p): return p[:, 0] - 20, p[:, 1] - 11
def souche(rng, r, h, c, n=16):
    k = np.array([(0, 1.5), (.08, 1.28), (.25, 1.08), (.55, .98), (.88, .96), (.97, .92), (1.0, .82)]); a = np.linspace(0, 2*np.pi, n + 1); g = rng.random()*6; P = []; C = []; U = []
    for y, q in k:
        for t in a: b = 1 + .1*(1 - y)*np.cos(5*t + g) + .035*np.cos(7*t - g) + .03*np.cos(3*t); P.append((np.cos(t)*r*q*b, y*h - .03, np.sin(t)*r*q*b)); C.append(V(*c)*(.55 + .5*y)); U.append((t/6.2832*1.5, y*h))
    j = n + 1; i = (np.arange(len(k) - 1)[:, None]*j + np.arange(n)).ravel(); P = np.array(P); G = P.reshape(-1, j, 3); nn = nrm(np.cross(np.gradient(G, axis=0), np.gradient(G, axis=1))).reshape(-1, 3); nn *= np.sign((nn*P*V(1, 0, 1)).sum())
    f = M(P, nn, np.c_[C, np.where(P[:, 1] < h*.5, .12, .7)], np.r_[np.c_[i, i+1, i+j], np.c_[i+1, i+j+1, i+j]], U, (0, 1)); Q = []; D = []; W = []
    for q in (0, .28, .52, .72, .83):
        for t in a: b = 1 + .035*np.cos(7*t - g) + .03*np.cos(3*t); Q.append((np.cos(t)*r*q*b, h - .03 + .0*q, np.sin(t)*r*q*b)); D.append(V(.93, .77, .55)*(.86 + .16*(int(q*20) % 2)) if q < .8 else V(.6, .42, .29)); W.append((q*r*5, t*.02))
    i = (np.arange(4)[:, None]*j + np.arange(n)).ravel(); d = M(np.array(Q), np.tile(V(0, 1, 0), (len(Q), 1)), np.array(D), np.r_[np.c_[i, i+1, i+j], np.c_[i+1, i+j+1, i+j]], np.array(W), (0, .5)); return joint([f, d])
def rondin(rng, L, r, c):
    n = 9; x = np.linspace(-L/2, L/2, n); p = np.c_[x, r*.82 + .03*np.sin(x*2 + rng.random()*6), .05*np.sin(x*1.4)]; g = rng.random()*6; rr = r*(1 + .05*np.sin(x*3 + g)); m = tube(p, rr, 12, bosses(g, .06, 5), V(*c)*.95, False, 0, 1); m.C[:, 3] = .8; m.C[:, :3] *= (.62 + .42*np.clip(m.P[:, 1]/(1.8*r), 0, 1))[:, None]; o = [m]
    for s in (-1, 1):
        for q0, q1, co in ((0, .45, V(.93, .77, .55)), (.45, .8, V(.86, .68, .46)), (.8, 1.0, V(.58, .4, .27))):
            a = np.linspace(0, 2*np.pi, 13); y0 = p[0 if s < 0 else -1]; P = np.r_[[y0 + V(s*.03*(1-q), np.cos(t)*r*q, np.sin(t)*r*q) for q in (q0, q1) for t in a]]; j = np.arange(12); o.append(M(P, np.tile(V(s, .1, 0), (26, 1)), co, np.r_[np.c_[j, j+1, j+13], np.c_[j+1, j+14, j+13]]))
    if L > 1.6: b = tube(courbe([(L*.12, r*1.4, 0), (L*.15, r*2.1, .1), (L*.2, r*2.45, .12)], 5), [r*.34, r*.28, r*.25, r*.24, r*.23], 8, None, V(*c)*.9, True, 0, 1); b.C[:, 3] = .5; o.append(b)
    return joint(o)
def champi(rng, r, c=(.88, .3, .22)):
    pi = tube([(0, 0, 0), (.01, r*.8, 0), (0, r*1.5, 0)], [r*.34, r*.26, r*.24], 6, None, V(.95, .9, .8), False, 0, 0); n, k = 4, 9; P = [(np.cos(t)*r*np.sin(f*1.571), r*1.95 - r*.8*f**2.4, np.sin(t)*r*np.sin(f*1.571)) for f in np.linspace(0, 1, n) for t in np.linspace(0, 6.2832, k)]; P = np.array(P); i = (np.arange(n-1)[:, None]*k + np.arange(k-1)).ravel()
    return joint([pi, M(P, np.c_[P[:, 0], np.full(len(P), r*.5), P[:, 2]], c, np.r_[np.c_[i, i+1, i+k], np.c_[i+1, i+k+1, i+k]])])
def fougere(rng, r, haut, bas, n=7):
    o = []; a0 = rng.random()*6
    for i in range(n):
        a = a0 + i*2*np.pi/n + rng.normal(0, .15); d = V(np.cos(a), 0, np.sin(a)); L = r*rng.uniform(.8, 1.15); s = V(-np.sin(a), 0, np.cos(a)); k = 5; P = []; C = []
        for j in range(k): f = j/(k-1); q = d*L*f + V(0, L*(.75*f - .62*f*f) + .02, 0); w = L*.16*np.sin(np.pi*(.12 + f*.86)); c = np.array(bas) + (np.array(haut) - np.array(bas))*(.25 + .75*f); P += [q - s*w + V(0, w*.35, 0), q, q + s*w + V(0, w*.35, 0)]; C += [c, c*.8, c]
        i3 = (np.arange(k-1)[:, None]*3 + np.arange(2)).ravel(); o.append(M(P, np.tile(nrm(V(0, 1, 0) + d*.25), (3*k, 1)), np.c_[np.array(C), np.full(3*k, rng.random())], np.r_[np.c_[i3, i3+1, i3+3], np.c_[i3+1, i3+4, i3+3]]))
    return joint(o)
def arbre_fond(rng, b, v, i):
    """Arbre du pourtour, vu de haut : couronne ronde (ou sapin enneigé)."""
    haut, bas = b["fond"][v % len(b["fond"])]; tr = V(*b["tronc"])
    if i == "givre":
        H = rng.uniform(4.2, 5.4); t = tube([(0, 0, 0), (.03, 1, 0), (0, 2.2, 0)], [.34, .24, .2], 7, None, tr, False, 0, 1); P = []; NN = []; et = 5
        for e in range(et):
            y0 = .75 + e*(H - 1.2)/et; R = 1.55*(1 - e/et*.82); n = int(30*(1 - e/et*.62))
            for an in np.arange(n)*2*np.pi/n + e: 
                for q in (1.0, .62): P.append((np.cos(an + q)*R*q, y0 + (1 - q)*.85 + rng.normal(0, .04), np.sin(an + q)*R*q)); NN.append((np.cos(an + q)*.75, .75, np.sin(an + q)*.75))
        P = np.array(P + [(0, H, 0)]*3); NN = nrm(np.array(NN + [(0.3, 1, 0), (-.2, 1, .2), (0, 1, -.3)])); f = feuilles(P, NN, .62, rng, haut, bas, "losange", 1.2, 0, .8); w = np.clip(NN[:, 1]*1.3 - .45 + rng.normal(0, .3, len(NN)), 0, 1).repeat(4)[:, None]; f.C[:, :3] = f.C[:, :3]*(1 - w*.85) + V(.93, .96, 1)*w*.85
        cone = [ (y, r) for y, r in zip(np.linspace(.6, H, 8), np.linspace(1.15, .02, 8))]; c = tube([(0, y, 0) for y, _ in cone], [r for _, r in cone], 9, None, V(*bas)*.8, False, 0, 0); return t, joint([f, M(c.P, c.N, np.c_[c.C[:, :3], np.full(len(c.P), .5)], c.T)])
    h = rng.uniform(1.9, 2.7); t = tube(courbe([(0, -.05, 0), (.12, h*.5, .05), (-.05, h, 0), (0, h*1.35, 0)], 7), np.array([.42, .3, .25, .22, .2, .18, .12]), 8, bosses(v), tr, False, 0, 1); n = rng.integers(4, 6); a = rng.random()*6; R = rng.uniform(.95, 1.2)
    cs = [(0, h + 1.15, 0)] + [(np.cos(a + k*6.2832/n)*R*.82, h + .45 + rng.uniform(-.2, .25), np.sin(a + k*6.2832/n)*R*.82) for k in range(n)]; rs = [R] + list(R*rng.uniform(.66, .84, n)); return t, touffes(cs, rs, rng, haut, bas, .5, 24, "losange", .86, 1, .15, .08)
def tuile_herbe(b, rng):
    """Touffe de hautes herbes : 11 brins courbés, larges, lisibles de haut."""
    o = []; haut, bas = map(np.array, b["herbe"])
    for i in range(12):
        a = i*2.399; R = .05 + .3*np.sqrt(i/12); d = V(np.cos(a), 0, np.sin(a)); L = rng.uniform(.72, 1.05); s = nrm(np.cross(d, V(0, 1, 0)) + rng.normal(0, .25, 3)*V(1, 0, 1)); P = []; C = []; U = []; pen = .22 + .5*np.sqrt(i/12)
        for f in (0, .4, .75): w = .085*(1 - f*.45); q = d*(R*.6 + pen*L*f*f) + V(0, L*(f - .12*f*f), 0); c = bas + (haut - bas)*f; P += [q - s*w, q + s*w]; C += [c*.92, c*1.04]; U += [(0, f), (1, f)]
        P.append(d*(R*.6 + pen*L) + V(0, L*.86, 0)); C.append(np.clip(haut*1.12, 0, 1)); U.append((.5, 1)); o.append(M(P, np.tile(nrm(V(0, 1, 0) + d*.35), (7, 1)), np.c_[np.array(C), np.full(7, rng.random())], [(0,1,2),(1,3,2),(2,3,4),(3,5,4),(4,5,6)], U))
    return joint(o)
def bouquet(b, rng):
    """Petite touffe fleurie qui sort quand l'arbre grandit (environ 40 triangles)."""
    o = []
    for k in range(7):
        a = k*2.4; d = V(np.cos(a), 0, np.sin(a)); s = V(-np.sin(a), 0, np.cos(a)); L = rng.uniform(.2, .34); o.append(M(np.array([-s*.045, s*.045, d*L*.6 - s*.05 + V(0, L*.7, 0), d*L*.6 + s*.05 + V(0, L*.7, 0), d*L*1.15 + V(0, L*.8, 0)]), np.tile(nrm(V(0, 1, 0) + d*.3), (5, 1)), np.c_[np.array([(.16, .42, .22)]*2 + [(.42, .72, .34)]*2 + [(.56, .84, .4)]), np.full(5, rng.random())], [(0, 1, 2), (1, 3, 2), (2, 3, 4)], [(0, 0), (1, 0), (0, .6), (1, .6), (.5, 1)]))
    for a in (0, 2.2, 4.1):
        p = V(np.cos(a)*.13, .3 + .05*np.sin(a), np.sin(a)*.13); r = .13; t = np.arange(10)*.6283 + a; q = np.where(np.arange(10) % 2 == 0, 1, .42); P = np.r_[[p + V(0, .01, 0)], p + np.c_[np.cos(t)*r*q, .03*q, np.sin(t)*r*q]]; j = np.arange(10); o.append(M(P, np.tile(V(0, 1, 0), (11, 1)), np.c_[np.r_[[(1, .8, .25)], np.ones((10, 3))], np.full(11, .5)], np.c_[np.zeros(10, int), 1 + j, 1 + (j + 1) % 10], np.tile((0, 1), (11, 1))))
    return joint(o)
def rives(i, car="~"):
    a = np.isin(np.array([list(l) for l in plans.complete(i)]), list(car)).astype(float); m = flou(np.pad(np.kron(a, np.ones((N, N))), 24, mode="edge"), .62*N)[24:-24, 24:-24]; y, x = np.mgrid[0:22*N, 0:40*N]; p = np.stack([np.abs(x/N - 20), y/N], -1); m = m - (0 if B[i].get("coule") else .9)*np.clip(1 - np.minimum(np.minimum(x, 40*N - x), np.minimum(y, 22*N - y))/N/.8, 0, 1); return m + .11*bruit(p, 1.3, 21) + .05*bruit(p, 3.2, 22) > .5
def anciens(i, b, rng, ps, fs, me, dans, pose, sym, gauche):
    # rochers
    r_ = gauche(ch.masque(i, "#", .22)); full = ch.masque(i, "#", .22); d = edt(np.pad(full, 40, mode="edge"))[40:-40, 40:-40]/N
    q = poisson(gauche(d > .42), N, rng, .92); X, Z = monde(q); li = []
    for x, z in zip(X, Z):
        e = d[int((z + 11)*N), int((x + 20)*N)]; r = min(.92, e + rng.uniform(.12, .24)); h = np.interp(e, [.4, 1.2], [1.05, 1.75])*rng.uniform(.88, 1.15); k = rng.uniform(.9, 1.15); li.append(pierre(rng, (r*k, h, r/k), np.array(b["roche"])*rng.uniform(.93, 1.06), 3, rng.integers(7, 10), 13).bouge((x, -.08, z), rng.random()*6))
    bord = gauche((d > .06) & (d < .3)); q = poisson(bord, N, rng, 1.05); X, Z = monde(q)
    for x, z in zip(X, Z): r = rng.uniform(.22, .4); li.append(pierre(rng, (r, r*1.5, r*.9), np.array(b["roche"])*rng.uniform(.9, 1.08), 1, 6, 10).bouge((x, -.05, z), rng.random()*6))
    for m in li: pose(m, ps); pose(sym(m), ps)
    # haies
    full = ch.masque(i, "b", .22); d = edt(np.pad(full, 40, mode="edge"))[40:-40, 40:-40]/N; la, n = label(gauche(full))
    for k in range(1, n + 1):
        q = poisson((la == k) & (d > .36), N, rng, .78); X, Z = monde(q)
        if not len(q): continue
        cs = [(x, .5 + .22*min(d[int((z+11)*N), int((x+20)*N)], 1) + rng.uniform(-.05, .12), z) for x, z in zip(X, Z)]; rs = [min(.78, d[int((z+11)*N), int((x+20)*N)] + rng.uniform(.14, .26)) for x, z in zip(X, Z)]
        m = touffes(cs, rs, rng, *b["haie"], .31, 84, "losange", .92, 1, .1, .06); pose(m, fs); pose(sym(m), fs)
        if b["semis"] in ("fleurs", "lueurs", "neige"):
            sel = [j for j in rng.permutation(len(cs))[:max(1, len(cs)//2)]]
            for j in sel:
                dd = nrm(V(rng.normal(0, .5), 1, rng.uniform(.1, .7))); c = b["fleurs"][rng.integers(3)]
                for u in range(2): dd2 = nrm(dd + rng.normal(0, .35, 3)); f = fleur(V(*cs[j]) + dd2*rs[j]*1.02, dd2, rng.uniform(.1, .15), rng, c); f.W[:, 0] *= 4 if i == "marais" else 1; me += [f, sym(f)]
    # souches et rondins
    for car in "sr":
        a = np.isin(np.array([list(l) for l in plans.complete(i)]), [car]); a[:, 20:] = False; la, n = label(a)
        for z, x in find_objects(la):
            w, h = x.stop - x.start, z.stop - z.start; c = V((x.start + x.stop)/2 - 20, 0, (z.start + z.stop)/2 - 11); li = []
            traverse = x.stop == 20
            if car == "s":
                if traverse and w == 2 and h == 2: c[0] = -1.02
                r = .42*min(w, h) + .06; li.append(souche(rng, r, .55 + .28*min(w, h), b["bois"]).bouge(c, rng.random()*6))
                for t in rng.random(3)*6: q = rng.uniform(.09, .17); li.append(champi(rng, q, [(.86, .3, .24), (.93, .62, .3)][rng.integers(2)]).bouge(c + V(np.cos(t)*r*1.12, 0, np.sin(t)*r*1.12)))
            else:
                ll = w - .15; rr = .5
                for u in range(h): li.append(rondin(rng, ll*(1 - .1*u), rr, np.array(b["bois"])*rng.uniform(.92, 1.06)).bouge(c + V(rng.normal(0, .06), 0, (u - (h-1)/2)*.98), rng.normal(0, .03)))
                if h > 1: li.append(rondin(rng, ll*.82, rr*.86, np.array(b["bois"])*1.02).bouge(c + V(.05, .74, 0), rng.normal(0, .05)))
            for m in li: pose(m, ps); pose(sym(m), ps)
def construire(i):
    b = B[i]; rng = np.random.default_rng(sum(map(ord, i))); g = ch.groupes(i); ps = []; fs = []; dans = []; me = []; mf = []     # solides, feuillages, et ce qui bloque
    def pose(m, l, bloque=True): l.append(m); (dans.append(m) if bloque else None)
    sym = lambda m: M(m.P*V(-1, 1, 1), m.N*V(-1, 1, 1), m.C, m.T, m.U, m.W)
    def gauche(m): m = m.copy(); m[:, L2:] = False; return m
    L2 = 160
    neuf = hasattr(themes, "pose_" + i); vs = []; vf = []
    if neuf: o = themes.obstacles(i, rng); ps, fs, me, mf, vs, vf, dans = o.ps, o.fs, o.me, o.mf, o.vs, o.vf, o.col
    else: anciens(i, b, rng, ps, fs, me, dans, pose, sym, gauche)
    # champ de collision tiré des formes réelles (projection à hauteur de corps)
    bas = [M(m.P, m.N, m.C, m.T[(m.P[m.T][:, :, 1].min(1) < .95)]) for m in dans]; f = hauteurs([joint(bas)], 40, 22, N*2, 3) > .22; f = binary_closing(np.pad(f, 12, mode="edge"), iterations=6)[12:-12, 12:-12]; f = f[::2, ::2] | f[1::2, ::2] | f[::2, 1::2] | f[1::2, 1::2]
    f = flou(np.pad(f.astype(float), 16, mode="edge"), 1.3)[16:-16, 16:-16] > .5
    f |= f[:, ::-1]; nu = f.copy()      # champ livré sans arbres ni source : scripts/arene.gd les ajoute (et sait les retirer)
    for a in g["arbres"]: f |= ch.disque(a, ch.R_ARBRE)
    f |= ch.disque(g["source"], ch.R_SOURCE); f |= f[:, ::-1]
    eau = rives(i); eau |= eau[:, ::-1]; vue = rives(i, "~="); vue |= vue[:, ::-1]; herbe = ch.masque(i, "g", .4) & ~f & (ch.signe(eau) > .45) & ~ch.disque(g["source"], 2.7); herbe |= herbe[:, ::-1]; ch.ecrire(i, ch.signe(f), ch.signe(eau), herbe, ch.signe(nu)); libre = ch.signe(f | eau)
    if i in ("clairiere", "marais", "chene", "automne", "verger", "ruines"):
        q = poisson(gauche(ch.signe(eau) < -.42), N, rng, 1.05); X, Z = monde(q)
        for x, z in zip(X, Z):
            if rng.random() < .25: continue
            r = rng.uniform(.24, .38); t = np.linspace(.3, 6.0, 11) + rng.random()*6; P = np.r_[[(0, 0, 0)], np.c_[np.cos(t)*r, np.full(11, .012), np.sin(t)*r]]; k = np.arange(1, 11); hh, bb = map(np.array, b["herbe"]); m = M(P, np.tile(V(0, 1, 0), (12, 1)), np.r_[[bb*1.1], np.tile(hh*.8 + bb*.2, (11, 1))], np.c_[np.zeros(10, int), k, k + 1]).bouge((x, -.13, z)); me += [m, sym(m)]
            if rng.random() < .5: m = fleur(V(x, -.1, z), (.1, 1, .2), .17, rng, b["fleurs"][2 if i != "automne" else 0]); m.W[:, 0] *= 5 if i == "marais" else 1; me += [m, sym(m)]
    E = sol.large(ch.signe(vue), i)
    # bordure
    eau_m = lambda x, z: ch.signe(vue)[int(np.clip((z + 11)*N, 0, 175)), int(np.clip((x + 20)*N, 0, 319))]; mer = lambda x, z: B[i].get("mer") and eau_m(x, z) < .2
    li = []; lf = []; per = []; pas = 1.12
    for x in np.arange(-20.6, 20.7, pas): per += [(x, -11.55, 0), (x, 11.5, 2)]
    for z in np.arange(-10.6, 10.7, pas): per += [(-20.55, z, 1), (20.55, z, 1)]
    for x, z, s in per:
        t = bruit(np.array([[x*.35, z*.35]]), 1.4, 5)[0]
        if neuf:
            if mer(x, z):
                if rng.random() < .3: ps.append(themes.ilot(rng).bouge((x, -.12, z - .3)))
                continue
            if not (s == 0 and abs(x) < 3.2 and i in ("ruines", "canyon")): themes.bordure(i, o, rng, x, z, s, t)
            continue
        if t > .0: r = rng.uniform(.68, .88); li.append(pierre(rng, (r, rng.uniform(1.0, 1.7)*(.75 if s == 2 else 1), r*.95), np.array(b["roche"])*rng.uniform(.9, 1.05), 3, 8, 13).bouge((x + rng.normal(0, .08), -.08, z + rng.normal(0, .08)), rng.random()*6))
        else: lf.append((x + rng.normal(0, .08), rng.uniform(.5, .72), z + rng.normal(0, .08), rng.uniform(.68, .84)))
    for x in np.arange(-22, 22.1, 1.5): lf += [(x + rng.normal(0, .3), .75, -13.0 + rng.normal(0, .25), rng.uniform(.9, 1.2)), (x + rng.normal(0, .3), .45, 12.9 + rng.normal(0, .25), rng.uniform(.8, 1.05))]
    for z in np.arange(-11, 11.1, 1.5): lf += [(s*(22.1 + rng.normal(0, .25)), .7, z + rng.normal(0, .3), rng.uniform(.9, 1.15)) for s in (-1, 1)]
    if neuf:
        for x, y, z, r in lf:
            if not (B[i].get("mer") and E[int((z + 25)*N), int((x + 36)*N)] < .35) and not (z < -12 and abs(x) < 5.4): themes.lisiere(i, o, rng, x, z, 0 if z < -12 else (2 if z > 12 else 1))
        themes.repere(i, o, rng); lf = []
    else: ps += li
    for k in range(0, len(lf), 1): c = lf[k]; fs.append(touffes([c[:3]], [c[3]], rng, *b["haie"], .42, 44, "losange", .9, 1, .0, .06))
    # petites plantes au pied des obstacles
    m = (libre > .02) & (libre < .3) & (ch.signe(f) < .4) & ~herbe; q = poisson(gauche(m), N, rng, 1.15); X, Z = monde(q)
    for x, z in zip(X, Z):
        if min(np.hypot(x - a[0], z - a[1]) for a in g["arbres"] + [g["source"]]) < 2.2: continue
        k = rng.random()
        if neuf:
            t, m = themes.petit(i, rng); m = m.bouge((x, 0, z), rng.random()*6); l = mf if t == "mf" else me; l += [m, sym(m)]; continue
        if k < .7 or i == "givre": m = fougere(rng, rng.uniform(.3, .46), *b["herbe"], 6).bouge((x, 0, z)); mf += [m, sym(m)]
        else:
            for u in range(3): c = champi(rng, rng.uniform(.06, .13), [(.86, .34, .26), (.93, .66, .34)][rng.integers(2)] if i != "marais" else (.45, .95, .9)); c.W[:, 0] = .7 if i == "marais" else 0; c = c.bouge((x + rng.normal(0, .16), 0, z + rng.normal(0, .16))); me += [c, sym(c)]
    # arbres du pourtour
    mods = [themes.fond(i, rng, v) if neuf else arbre_fond(rng, b, v, i) for v in range(3)]; pts = []; ecart = 4.4 if B[i].get("mer") else 2.75
    for _ in range(6000):
        x, z = rng.uniform(-30, 30), rng.uniform(-20.5, 17.5); dx, dz = abs(x) - 20, abs(z) - 11
        if (dx < 3.4 and dz < (3.6 if z < 0 else 4.4)) or max(dx - 13, 0): continue
        if neuf and z < -12 and abs(x) < 9: continue
        if all((x - p[0])**2 + (z - p[1])**2 > ecart**2 for p in pts): pts.append((x, z))
    arb = [(x, z, rng.uniform(-.55, .55), rng.uniform(1.0, 1.35), int(rng.integers(3))) for x, z in pts]
    if B[i].get("mer"): arb = [a[:4] + (2,) for a in arb]
    # occlusion par la carte de hauteur (les voûtes et couronnes hautes n'assombrissent pas le sol sous elles)
    J = lambda l: joint(l) if l else None
    solide, feuil, pe, pf, vos, vof = map(J, (ps, fs, me, mf, vs, vf)); H = hauteurs([m for m in (solide, feuil) if m], LX, LZ, 16); HV = hauteurs([m for m in (solide, feuil, vos, vof) if m], LX, LZ, 16)
    for m, k0, k1, h_ in ((solide, .62, .48, H), (feuil, .62, .46, H), (pe, .5, .6, H), (pf, .6, .5, H), (vos, .82, .26, H), (vof, .62, .46, HV)):
        if m is None: continue
        a = ciel(h_, LX, LZ, 16, m.P + m.N*.08, portee=2.0); m.C[:, :3] = np.clip(m.C[:, :3]*(k0 + k1*a)[:, None], 0, 1)
    HG = hauteurs([m for m in (solide, feuil) if m] + [t.bouge((x, 0, z), r, e) for x, z, r, e, v in arb for t in mods[v] if t is not None], LX, LZ, 16, .4)
    # ombres portées : silhouettes simples ; puis on retire ce que la caméra ne peut jamais voir
    hors = lambda m: m if m is None else allege.garde(m, (np.abs(m.P[m.T].mean(1)[:, 0]) < 23.5) & (np.abs(m.P[m.T].mean(1)[:, 2]) < 14.2))
    omb = allege.ombre([m for m in map(hors, (solide, vos)) if m], [m for m in map(hors, (feuil, vof)) if m]); avant = sum(len(m.T) for m in (solide, feuil, pe, pf, vos, vof) if m)
    solide, feuil, pe, pf, vos, vof = allege.visibles([(solide, 0), (feuil, 1), (pe, 0), (pf, 1), (vos, 0), (vof, 1)], [m for m in (solide, feuil) if m])
    # découpage en morceaux pour que la caméra élimine ce qu'elle ne voit pas
    n = {}
    for nom, m in (("solide", solide), ("feuille", feuil), ("menu_s", pe), ("menu_f", pf), ("voute_s", vos), ("voute_f", vof), ("ombre", omb)):
        if m is None: continue
        c = m.P[m.T].mean(1); pas_ = 12 if nom[0] in "mv" else 16 if nom == "ombre" else 8; kx = np.clip(((c[:, 0] + 24)/pas_).astype(int), 0, 5); kz = np.clip(((c[:, 2] + 13.5)/9).astype(int), 0, 2)
        if nom in ("ombre", "voute_s", "voute_f"): kz[:] = 0
        for u in range(6):
            for v in range(3):
                t = m.T[(kx == u) & (kz == v)]
                if len(t): s, inv = np.unique(t, return_inverse=True); n[f"{nom}_{u}{v}"] = M(m.P[s], m.N[s], m.C[s], inv.reshape(-1, 3), m.U[s], m.W[s])
    for v, (t, f_) in enumerate(mods):      # un seul maillage par modèle : bois et feuilles ensemble
        if f_ is None: n[f"fond_bois_{v}"] = allege.visibles([(t, 0)], [t], True)[0]
        else: f_ = joint([oriente(t), f_]); n[f"fond_feuille_{v}"] = allege.visibles([(f_, 1)], [f_], True)[0]
    n["herbe"] = tuile_herbe(b, rng); n["bouquet"] = bouquet(b, rng); n["sol"] = sol.maillage(E)
    q = poisson(herbe, N, rng, .4); X, Z = monde(q); gr = [[round(x, 2), round(z, 2), round(rng.random()*6.28, 2), round(rng.uniform(.82, 1.18), 2)] for x, z in zip(X, Z)]
    j = json.load(open(f"{plans.RACINE}/data/arenes/{i}.json")); j["herbe"] = gr; j["fond"] = [[round(float(v), 2) for v in a] for a in arb]; j["ponts"] = [[s*x - l/2 - .4, z - h/2 - .3, s*x + l/2 + .4, z + h/2 + .3] for x, z, l, h in themes.ponts(i) for s in (1, -1)]; json.dump(j, open(f"{plans.RACINE}/data/arenes/{i}.json", "w"))
    glb(S + i + ".glb", n); np.savez_compressed(os.path.join(tempfile.gettempdir(), f"seve_{i}.npz"), H=HG, mur=ch.signe(f), eau=ch.signe(eau), vue=E, herbe=herbe)
    print(i, "avant", avant, {k: sum(len(m.T) for q, m in n.items() if q.split("_")[0] == k) for k in ("solide", "feuille", "menu", "voute", "ombre", "herbe", "sol")}, "fond", [len(m.T) for q, m in n.items() if q.startswith("fond")], len(arb), "touffes", len(gr))
if __name__ == "__main__":
    for i in sys.argv[1:] or B: construire(i); objets.poser(i); sol.peindre(i)
