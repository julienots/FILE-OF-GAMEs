"""Décors propres aux cinq arènes de la 2.0 : cerisiers, temple, canyon, forêt brûlée, lagon.
Chaque thème sait poser ses obstacles (d'après les lettres du plan), sa bordure, son arrière-plan et ses petites plantes."""
from formes import *
from arbres import racines, bosses, fleur, feuille_grande, perle
from scipy.ndimage import label, find_objects
import plans
C = lambda x: V(*(int(x[i:i+2], 16)/255 for i in (0, 2, 4)))
# ---------------------------------------------------------------- outils
def pousse_y(m, h): m.C[:, 3] = h; return m
def cotes(m, n, a, dec=0.0):
    """Éclaire les côtes d'un tube cannelé (l'angle est dans U)."""
    m.C[:, :3] = np.clip(m.C[:, :3]*(1 + a*np.cos(m.U[:, 0]*6.2832*n + dec))[:, None], 0, 1); return m
def degrade(m, h, k0=.6, k1=1.05):
    m.C[:, :3] = np.clip(m.C[:, :3]*(k0 + (k1 - k0)*np.clip(m.P[:, 1]/h, 0, 1)**.8)[:, None], 0, 1); return m
def facettes(m, k=.7):
    """Sépare les triangles et mélange la normale de face : arêtes franches."""
    m = oriente(m); i = m.T.ravel(); P = m.P[i]; t = P.reshape(-1, 3, 3); f = nrm(np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0])); return M(P, m.N[i]*(1 - k) + np.repeat(f, 3, 0)*k, m.C[i], np.arange(len(i)).reshape(-1, 3), m.U[i], m.W[i])
def tour(prof, seg, couleurs, lobes=None, lueur=0.0, veine=0.0, bout=True):
    """Révolution d'un profil [(rayon, y)...] ; couleurs par anneau."""
    p = np.array(prof, float); c = np.c_[np.zeros(len(p)), p[:, 1], np.zeros(len(p))]; e = np.gradient(p[:, 1]); c[:, 1] += np.where(np.abs(e) < 1e-6, 1e-3*np.arange(len(p)), 0); c[:, 0] = 1e-5*np.arange(len(p))
    k = len(p); a = np.linspace(0, 2*np.pi, seg + 1); t = np.linspace(0, 1, k); R = p[:, 0][:, None]*(np.ones((k, seg + 1)) if lobes is None else lobes(t[:, None], a[None])); P = np.stack([np.cos(a)[None]*R, np.broadcast_to(p[:, 1][:, None], R.shape), np.sin(a)[None]*R], -1)
    da = np.gradient(P, axis=0); db = np.concatenate([(np.roll(P[:, :-1], -1, 1) - np.roll(P[:, :-1], 1, 1)), (P[:, 1:2] - P[:, -2:-1])], 1); N = np.cross(db, da); N = nrm(N + 1e-9); N *= np.sign((N*P*V(1, 0, 1)).sum() or 1)
    i = (np.arange(k - 1)[:, None]*(seg + 1) + np.arange(seg)[None]).ravel(); T = np.r_[np.c_[i, i+1, i+seg+1], np.c_[i+1, i+seg+2, i+seg+1]]; col = np.broadcast_to(np.asarray(couleurs, float), (k, 3)); U = np.stack(np.broadcast_arrays(a[None]/6.2832, p[:, 1][:, None]), -1)
    m = M(P.reshape(-1, 3), N.reshape(-1, 3), np.repeat(col, seg + 1, 0), T, U.reshape(-1, 2), (lueur, veine))
    if bout: b = np.r_[P[-1], [[0, p[-1, 1] + p[-1, 0]*.18, 0]]]; j = np.arange(seg); m = joint([m, M(b, np.tile(V(0, 1, 0), (seg + 2, 1)), col[-1], np.c_[j, j+1, np.full(seg, seg+1)], np.r_[U.reshape(k, seg+1, 2)[-1], [[.5, p[-1, 1]]]], (lueur, veine))])
    return m
def penche(m, ax, az, pivot=(0, 0, 0)):
    c, s = np.cos(ax), np.sin(ax); X = np.array([[1, 0, 0], [0, c, -s], [0, s, c]]); c, s = np.cos(az), np.sin(az); Z = np.array([[c, -s, 0], [s, c, 0], [0, 0, 1]]); p = np.array(pivot, float); q = m.copie(); q.P = q.P - p; q = q.bouge(R=X @ Z); q.P = q.P + p; return q
def boule(p, e, c, n=1, lueur=0.0, mousse=0.0):
    d, T = ico(n); e = np.broadcast_to(np.asarray(e, float), (3,)); return M(d*e + np.asarray(p, float), d/e, np.r_[c, mousse], T, None, (lueur, 0))
def rect(l, h, y=.5): return M([(-l/2, y, -h/2), (l/2, y, -h/2), (l/2, y, h/2), (-l/2, y, h/2)], np.tile(V(0, 1, 0), (4, 1)), (1, 1, 1), [(0, 1, 2), (0, 2, 3)])
def rond(r, y=.5): a = np.linspace(0, 2*np.pi, 17)[:-1]; return M(np.r_[[(0, y, 0)], np.c_[np.cos(a)*r, np.full(16, y), np.sin(a)*r]], np.tile(V(0, 1, 0), (17, 1)), (1, 1, 1), np.c_[np.zeros(16, int), 1 + np.arange(16), 1 + (np.arange(16) + 1) % 16])
def rocher(rng, plans_, r, couleur, n=3, dur=13, mousse=1.0, bosse=.02):
    """Comme pierre(), avec des plans de taille imposés [(normale, distance)]."""
    A = np.array([nrm(V(*p))/h for p, h in plans_]); d, T = geo(3) if n == 3 else ico(n); k = np.maximum(d @ A.T, 0); s = (k**dur).sum(1)**(-1/dur); p = d*s[:, None]; N = nrm((np.maximum(p @ A.T, 0)**(dur - 1)) @ A); p = p + N*(bosse*bruit(p, 3, rng.integers(99)))[:, None]
    face = np.maximum(p @ A.T, 0)**40; face /= face.sum(1, keepdims=True); te = face @ rng.uniform(.9, 1.1, len(A)); e = V(*r); P = p*e; P[:, 1] += e[1]; hh = np.clip(P[:, 1]/(2*r[1]), 0, 1); c = np.array(couleur)[None]*(te*(.62 + .46*hh**.8))[:, None]; return M(P, N/e, np.c_[c, np.full(len(P), mousse)], T, P[:, [0, 1]])
def zones(i, car):
    """Rectangles (cx, cz, largeur, hauteur) des groupes d'une lettre, moitié gauche."""
    a = np.isin(np.array([list(l) for l in plans.complete(i)]), list(car)); a[:, 20:] = False; la, _ = label(a); o = []
    for k, (z, x) in enumerate(find_objects(la)): o.append(((x.start + x.stop)/2 - 20, (z.start + z.stop)/2 - 11, x.stop - x.start, z.stop - z.start, la[z, x] == k + 1))
    return o
# ---------------------------------------------------------------- verger
ROSE = (C("ffeaf2"), C("df7ba6")); ROSE2 = (C("fffaf6"), C("eda9bd")); BOISGRIS = C("b99a7c")
def cerisier(rng, e=1.0, teinte=ROSE):
    a0 = rng.random()*6; ch = courbe([(0, -.05, 0), (.12*np.cos(a0), .38, .12*np.sin(a0)), (-.10*np.cos(a0), .8, -.08), (0, 1.25, 0)], 7)
    b = [tube(ch, np.array([.34, .25, .21, .19, .18, .17, .13]), 9, bosses(a0, .1), np.linspace(.62, 1, 7)[:, None]*C("b08474"), False, 0, 1)]
    for k in range(4): a = a0 + k*1.571; b.append(tube(courbe([(np.cos(a)*.1, .05, np.sin(a)*.1), (np.cos(a)*.34, .09, np.sin(a)*.34), (np.cos(a+.3)*.62, -.04, np.sin(a+.3)*.62)], 5), [.12, .1, .08, .06, .03], 5, None, C("9a7062")*.9, False, 0, 1))
    n = 5; cs = [(0, 1.74, 0)] + [(np.cos(a0 + k*6.2832/n)*.66, 1.28 + rng.uniform(-.1, .16), np.sin(a0 + k*6.2832/n)*.66) for k in range(n)]; rs = [.70] + list(rng.uniform(.46, .58, n))
    f = touffes(cs, rs, rng, *teinte, .34, 74, "losange", .84, 1, .05, .045); d = f.W[:, 1] < 4; f.C[d, :3] = np.clip(f.C[d, :3]*1.12 + V(.10, .05, .08), 0, 1); fl = []
    for k in range(9): d = nrm(V(rng.normal(0, .8), 1, rng.uniform(-.2, 1.3))); j = rng.integers(n + 1); q = V(*cs[j]) + d*rs[j]*V(1, .84, 1)*1.03; fl.append(fleur(q, d, rng.uniform(.1, .15), rng, (1, .985, .97), (.95, .45, .5)))
    s = lambda m: m.bouge(e=e); return s(joint(b)), s(f), s(joint(fl))
def barriere(rng, L):
    """Clôture tordue en bois gris, avec un rosier qui grimpe."""
    o = []; n = max(2, int(round(L/1.05)) + 1); xs = np.linspace(-L/2 + .08, L/2 - .08, n)
    for x in xs:
        h = rng.uniform(.86, 1.12); t = rng.normal(0, .09, 2); m = tube([(x, -.05, 0), (x + t[0]*.4, h*.55, t[1]*.5), (x + t[0], h, t[1])], [.115, .1, .085], 7, bosses(rng.random()*6, .08, 3), BOISGRIS*rng.uniform(.85, 1.05), True, 0, 1); m.C[:, 3] = .55; o.append(degrade(m, h, .6, 1.08))
    for y, dz in ((.34, .1), (.68, .09)):
        for u in range(n - 1):
            a, b = xs[u] - .16, xs[u + 1] + .16; m = tube(courbe([(a, y + rng.normal(0, .05), dz), ((a+b)/2, y + rng.normal(0, .07), dz + .03), (b, y + rng.normal(0, .05), dz)], 4), [.05, .062, .06, .05], 5, None, BOISGRIS*rng.uniform(.92, 1.12), True, 0, 1); m.C[:, 3] = .35; o.append(m)
    m = tube(courbe([(xs[0], .1, .16), (xs[0] + .5, .85, .14), (xs[-1] - .5, .3, .16)], 4), [.045, .05, .05, .045], 5, None, BOISGRIS*.9, True, 0, 1); o.append(m)
    cs = [(x + rng.normal(0, .12), rng.uniform(.1, .3), .02) for x in np.arange(-L/2 + .2, L/2, .62)]; f = touffes(cs, rng.uniform(.2, .3, len(cs)), rng, C("a9d65c"), C("3c7f43"), .24, 60, "losange", .8, 1, .0, .06)
    fl = [fleur((rng.uniform(-L/2, L/2), rng.uniform(.3, .95), rng.uniform(.1, .2)), (rng.normal(0, .3), .8, .6), rng.uniform(.08, .12), rng, C("ff9cc0") if k % 2 else C("fff4ea")) for k in range(int(4*L))]
    return joint(o), f, joint(fl)
def ruche(rng):
    pr = []; co = []; n = 7
    for k in range(n):
        f = k/n; r = .50*np.cos(f*1.35)**.62; y = .42 + .92*f; pr += [(r*.93, y), (r*1.02, y + .066)]; c = C("eab954") if k % 2 else C("d99f3c"); co += [c*.78, c*1.06]
    pr += [(.13, 1.36), (.06, 1.42)]; co += [C("e9b950")]*2; o = [tour(pr, 14, co)]
    o.append(tour([(.60, .30), (.64, .36), (.62, .43), (.40, .44)], 12, [C("8d6547")*.8, C("b0805a"), C("c9986b"), C("a87a55")], bosses(1, .05), 0, .4))
    for a in (.6, 2.2, 3.8, 5.3): o.append(tube([(np.cos(a)*.36, -.02, np.sin(a)*.36), (np.cos(a)*.3, .34, np.sin(a)*.3)], [.075, .07], 5, None, C("7c573e"), False, 0, 1))
    d, T = ico(1); o.append(M(d*V(.13, .11, .06) + V(0, .60, .46), d, C("3a2415"), T))
    for k in range(4): a, h = rng.uniform(-1.0, 1.0), rng.uniform(.65, 1.2); p = V(np.sin(a)*.5, h, np.cos(a)*.42 + .08); o.append(boule(p, (.05, .04, .04), C("ffc93d"))); o.append(boule(p + V(.035, .0, .01), (.03, .036, .036), C("3b2718"), 0)); o.append(boule(p + V(0, .05, 0), (.03, .012, .05), V(1, 1, 1), 0))
    return joint(o)
def planches(rng, L, l, c, vert=False):
    """Tablier de L (sens de la marche, x) sur l : planches inégales, longerons."""
    o = []; x = -L/2
    while x < L/2:
        w = rng.uniform(.26, .36); d = rng.normal(0, .07); y = .035 + rng.uniform(-.008, .012); cc = c*rng.uniform(.93, 1.05); z0, z1 = -l/2 - .1 + d, l/2 + .1 + d; g = .02; s = rng.normal(0, .012)
        P = [(x+g, y, z0), (x+w-g, y, z0+s), (x+w-g, y, z1+s), (x+g, y, z1), (x+g, y-.12, z1), (x+w-g, y-.12, z1+s), (x+w-g, y-.1, z0), (x+w-g, y-.1, z1)]; N = [(0, 1, 0)]*4 + [(0, .1, 1)]*2 + [(1, 0, 0)]*2
        o.append(M(P[:4], N[:4], cc, [(0, 1, 2), (0, 2, 3)], [(0, 0), (.2, 0), (.2, l), (0, l)], (0, .32))); o.append(M([P[3], P[2], P[5], P[4]], [(0, 0, 1)]*4, cc*.55, [(0, 1, 2), (0, 2, 3)]))
        for zc in (z0 + .16, z1 - .16): o.append(boule((x + w/2, y + .004, zc), (.022, .012, .022), C("5a4a42"), 0))
        x += w
    for s in (-1, 1):
        z = s*(l/2 + .02); o.append(tube(courbe([(-L/2 - .1, .03, z), (0, .05, z + rng.normal(0, .02)), (L/2 + .1, .03, z)], 5), [.075]*5, 6, None, c*.8, True, 0, 1))
        for x in (-L/2 + .05, L/2 - .05): m = tube([(x, -.4, z*1.02), (x, .16, z*1.02), (x, .3, z*1.02)], [.1, .095, .08], 7, None, c*.74, True, 0, 1); m.C[:, 3] = .5; o.append(m)
    m = joint(o); m.C[:, 3] *= .8
    if vert: m = m.bouge(ry=np.pi/2)
    return m
# ---------------------------------------------------------------- ruines
PIERRE = C("c3b795"); PIERRE2 = C("a9a78c")
def bloc(rng, l, h, p, mousse=.9, c=None):
    """Pierre de taille usée : coins ronds, un angle cassé, dessus incliné."""
    j = lambda: rng.normal(0, .05); pl = [((1, j(), j()), 1), ((-1, j(), j()), 1), ((j(), j(), 1), 1), ((j(), j(), -1), 1), ((j()*1.4, 1, j()*1.4), 1), ((0, -1, 0), 1), ((rng.choice([-1, 1]), rng.uniform(.8, 1.5), rng.uniform(.2, 1)), rng.uniform(1.0, 1.2)), ((rng.uniform(-1, 1), rng.uniform(.1, .8), 1), rng.uniform(1.04, 1.22)), ((rng.choice([-1, 1]), rng.uniform(-.2, .4), rng.choice([-1, 1])), rng.uniform(1.08, 1.26))]
    return rocher(rng, pl, (l/2, h/2, p/2), (PIERRE if c is None else c)*rng.uniform(.88, 1.06), 3, 9, mousse, .03)
def spirale(p, r, c, lueur, n=(0, 0, 1)):
    """Glyphe gravé : ruban en spirale posé sur une face."""
    t = np.linspace(0, 1, 15); a = t*9.4; q = r*(1 - .85*t); s = nrm(np.cross(V(0, 1, 0), V(*n)) if abs(n[1]) < .9 else V(1, 0, 0)); u = np.cross(V(*n), s); P = []
    for a_, q_ in zip(a, q): d = s*np.cos(a_) + u*np.sin(a_); P += [V(*p) + d*q_, V(*p) + d*(q_ - r*.15)]
    i = np.arange(14)*2; return M(P, np.tile(V(*n), (30, 1)), c, np.r_[np.c_[i, i+1, i+2], np.c_[i+1, i+3, i+2]], None, (lueur, 0))
def muret(rng, l, h, masque=None):
    """Mur en ruine : assises de blocs usés, trouées, lierre qui retombe."""
    o = []; f = []; me = []
    for u in range(h):
        x = 0.0
        while x < l:
            if masque is not None and not masque[u, min(l - 1, int(x + .3))]: x += 1; continue
            w = 1.0 if l - x < 1.6 or rng.random() < .5 else 1.45
            if masque is not None and w > 1.2 and not masque[u, min(l - 1, int(x + 1.2))]: w = 1.0
            c = V(x + w/2 - l/2, 0, u + .5 - h/2); hb = rng.uniform(.70, .98); o.append(bloc(rng, w*1.08, hb, rng.uniform(1.0, 1.14)).bouge(c + V(0, -.05, 0), rng.normal(0, .09)))
            if rng.random() < .62: hs = rng.uniform(.42, .66); ww = w*rng.uniform(.72, .96); o.append(bloc(rng, ww, hs, rng.uniform(.8, .96), 1.0, PIERRE2).bouge(c + V(rng.normal(0, .06), hb - .1, rng.normal(0, .05)), rng.normal(0, .26)))
            if u == h - 1 and rng.random() < .3: me.append(spirale(c + V(0, .42, .555), .21, C("ffd36a"), .55))
            x += w
    for _ in range(max(1, l*h//2)):
        if masque is not None and masque.sum() < 1: break
        x, z = rng.uniform(-l/2 + .3, l/2 - .3), rng.uniform(-h/2 + .3, h/2)
        if masque is not None and not masque[min(h-1, int(z + h/2)), min(l-1, int(x + l/2))]: continue
        f.append(liane(rng, [(x, 1.25, z - .3), (x + .1, 1.35, z), (x + .2, .7, h/2 + .12), (x + .12, .15, h/2 + .2)]))
    for _ in range(2 + l//2): r = rng.uniform(.12, .22); me.append(bloc(rng, r*2, r*1.5, r*1.7, .8, PIERRE2).bouge((rng.uniform(-l/2, l/2), -.04, h/2 + rng.uniform(.12, .3)), rng.random()*6)) if rng.random() < .6 else None
    return joint(o), (joint(f) if f else None), (joint(me) if me else None)
def liane(rng, pts, taille=.24, pas=.13):
    ch = courbe(pts, 9); t = tube(ch, np.full(9, .035), 4, None, C("4e6b34"), False); q = courbe(pts, int(np.linalg.norm(np.diff(ch, axis=0), axis=1).sum()/pas) + 2); n = nrm(rng.normal(0, .5, (len(q), 3)) + V(0, .8, .7))
    return joint([t, feuilles(q + n*.05, n, taille, rng, C("a4d352"), C("4d9a45"), "losange", .8, 0, .9)])
def colonne(rng, h=2.0, casse=True):
    n = 10; seg = 20; pr = [(.41, .20), (.36, .30), (.345, h*.45), (.335, h*.72), (.33, h)]; fl = lambda t, a: 1 + .055*np.cos(n*a)
    f = tour(pr, seg, [PIERRE*.62, PIERRE*.86, PIERRE*1.0, PIERRE*.93, PIERRE*1.08], fl); cotes(f, n, .13)
    top = f.P[:, 1] > h - .01; f.P[top, 1] += (.17*np.cos(np.arctan2(f.P[top, 2], f.P[top, 0]) + rng.random()*6) - .1)*1.0 if casse else 0; f.C[:, 3] = .85
    b = tour([(.50, 0), (.52, .10), (.45, .16), (.47, .20), (.40, .26)], 14, [PIERRE2*.6, PIERRE2*.95, PIERRE2*.8, PIERRE2*1.05, PIERRE2*.9], bosses(2, .02), bout=False); b.C[:, 3] = .9; o = [b, f]
    if not casse: k = tour([(.34, h - .02), (.46, h + .14), (.5, h + .2), (.49, h + .32), (.3, h + .36)], 14, [PIERRE*.8, PIERRE, PIERRE*1.08, PIERRE*1.05, PIERRE2]); k.C[:, 3] = 1; o.append(k)
    a = np.linspace(0, 7.5, 9) + rng.random()*6; l = liane(rng, np.c_[np.cos(a)*.40, np.linspace(.05, h*.86, 9), np.sin(a)*.40], .22, .16); return joint(o), l
def colonne_couchee(rng, L):
    o = []; x = -L/2; n = 10
    while x < L/2 - .3:
        w = min(rng.uniform(.8, 1.15), L/2 - x); m = tour([(.05, 0), (.38, .01), (.42, .05), (.415, w*.5), (.42, w - .1), (.38, w - .05)], 20, [PIERRE2*.8, PIERRE*.8, PIERRE, PIERRE*.96, PIERRE*1.02, PIERRE2*1.05], lambda t, a: 1 + .05*np.cos(n*a)); cotes(m, n, .13); m = m.bouge(R=np.array([[0, 1, 0], [-1, 0, 0], [0, 0, 1]])); m.C[:, 3] = .95; o.append(m.bouge((x, .36, rng.normal(0, .06)), rng.normal(0, .06))); x += w + .04
    m = joint(o); m.C[:, :3] *= (.6 + .45*np.clip(m.P[:, 1]/.8, 0, 1))[:, None]; f = [liane(rng, [(x, .1, -.45), (x + .08, .85, 0), (x + .2, .5, .42), (x + .1, .06, .6)]) for x in np.arange(-L/2 + .5, L/2, 1.3)]; return m, joint(f)
def gardien(rng):
    """Statue de hibou gardien, ailes repliées, yeux qui luisent un peu."""
    g = C("bdb494"); o = [tour([(.66, 0), (.68, .12), (.62, .20), (.64, .26), (.5, .30)], 14, [g*.55, g*.85, g*.75, g*.95, g*.85], bosses(3, .03, 4))]
    co = tour([(.42, .26), (.55, .5), (.58, .85), (.50, 1.18), (.46, 1.34), (.52, 1.52), (.50, 1.74), (.34, 1.92), (.12, 1.98)], 16, [g*.62, g*.78, g*.92, g*.82, g*.72, g*.95, g*1.02, g*1.06, g*1.06], lambda t, a: 1 + .05*np.cos(2*a) + .02*np.cos(5*a)); o.append(co)
    for s in (-1, 1):
        o.append(boule((s*.50, .82, -.02), (.16, .48, .36), g*.86, 1, 0, 1)); m = tube([(s*.30, 1.74, 0), (s*.42, 2.0, -.02), (s*.46, 2.16, -.04)], [.17, .10, .03], 6, None, g*1.0); m.C[:, 3] = 1; o.append(m)
        d = nrm(V(s*.36, .10, 1)); p = V(s*.21, 1.58, .47); o.append(tube([p - d*.05, p + d*.05], [.20, .185], 12, None, g*1.14)); o.append(tube([p + d*.03, p + d*.075], [.12, .10], 10, None, C("9fe07a"), True, .75, 0)); o.append(boule(p + d*.09, (.05, .06, .03), C("37452c"), 0))
    o.append(tube([(0, 1.52, .47), (0, 1.40, .62), (0, 1.30, .60)], [.10, .06, .015], 6, None, C("d9a54a")))
    for k in range(3): o += [tube([(x, .95 - k*.2, .55 + .02*k), (x, .84 - k*.2, .60 + .01*k)], [.075, .02], 5, None, g*.72) for x in ((-.17, .02, .2) if k % 2 == 0 else (-.08, .11))]
    m = joint(o); m.C[:, 3] = np.where(m.W[:, 0] > 0, 0, np.maximum(m.C[:, 3], .85)); return m, liane(rng, [(-.62, .1, .2), (-.5, .9, .34), (.1, .45, .66), (.6, .12, .4)], .2)
def bananier(rng, e=1.0, c=None, n=8):
    o = []; a0 = rng.random()*6; hb = c or ((C("2c6b3a"), C("9ad04f")), (C("1f5c40"), C("63b95a")))
    for k in range(n): a = a0 + k*2.4; h = .1 + .5*(1 - k/n); L = rng.uniform(.95, 1.25)*(1.05 - .3*(1 - k/n)); m = feuille_grande((np.cos(a)*.1, .15 + h, np.sin(a)*.1), (np.cos(a), .75 + .8*(1 - k/n), np.sin(a)), (0, 1, 0), L, L*.46, hb[k % len(hb)], .75); m.C[:, 3] = rng.random(); o.append(allege_feuille(m))
    return joint(o).bouge(e=e)
def allege_feuille(m):
    """Une feuille de 10×5 points ramenée à 5×3."""
    k = (np.array([0, 3, 5, 7, 9])[:, None]*5 + np.array([0, 2, 4])[None]).ravel(); i = (np.arange(4)[:, None]*3 + np.arange(2)).ravel(); return M(m.P[k], m.N[k], m.C[k], np.r_[np.c_[i, i+1, i+3], np.c_[i+1, i+4, i+3]], m.U[k], m.W[k])
# ---------------------------------------------------------------- canyon
OCRE = [C("c4785a"), C("dd9c66"), C("e8bd8c"), C("d1845e"), C("f0d2a8"), C("b96a55")]
def strate(rng, r, h, dec=0, seg=13, ap=1.0):
    """Tour de roche en couches : chaque banc déborde plus ou moins."""
    n = max(3, int(round(h/.30))); pr = []; co = []; ph = rng.random(3)*6; amp = rng.uniform(.05, .10)
    for k in range(n): y = h*k/n; dy = h/n; q = r*(1.05 - .16*k/n)*(1 + rng.uniform(-.06, .07)); c = OCRE[(k + dec) % 6]*rng.uniform(.95, 1.05); pr += [(q*.95, y), (q*1.03, y + dy*.30), (q*1.0, y + dy*.82)]; co += [c*(.60 + .1*k/n), c*1.0, c*1.06]
    pr += [(r*.80, h + .03), (r*.45, h + .07)]; co += [C("e0ae78"), C("e6b984")]
    m = tour(pr, seg, co, lambda t, a: 1 + amp*np.cos(2*a + ph[0] + t) + amp*.8*np.cos(3*a + ph[1]) + .035*np.cos(6*a + ph[2] + 4*t)); m = facettes(m, .45); m.C[:, 3] = np.where(m.P[:, 1] > h*.9, .8, 0); m.P[:, 2] *= ap; return m
def saguaro(rng, h=1.9, bras=2):
    n = 8; v = C("5fa35c"); v2 = C("7fbd62"); o = []; r = .27; hs = np.array([0, .1, .4, .7, .88, .97, 1])*h; o.append(cotes(tour(list(zip(np.array([.85, 1, 1.06, 1, .86, .58, .2])*r, hs)), 16, [v*.55, v*.72, v*.92, v, v2, v2, v2*1.05], lambda t, a: 1 + .13*np.cos(n*a)), n, .20))
    for k in range(bras): s = -1 if k else 1; y = h*rng.uniform(.34, .55); hh = rng.uniform(.4, .65); m = tube(courbe([(s*.15, y, .02), (s*.45, y + .02, .06), (s*.56, y + .22, .07), (s*.55, y + hh, .05)], 8), np.array([.12, .15, .16, .165, .165, .16, .13, .06]), 12, lambda t, a: 1 + .12*np.cos(6*a), np.linspace(.75, 1.08, 8)[:, None]*v); o.append(cotes(m, 6, .18))
    fl = [fleur((0, h + .03, 0), (.1, 1, .3), .17, rng, C("ff8fb0"), C("ffd35a"))] + ([fleur((.56, y + hh + .02, .05), (.2, 1, .3), .12, rng, C("ffd9e2"), C("ffc23a"))] if bras else []); return joint(o + fl)
def oursin(rng, r=.42):
    n = 11; v = C("6fae6a"); m = cotes(tour([(r*.7, 0), (r*.98, r*.35), (r, r*.7), (r*.86, r*1.15), (r*.5, r*1.45), (r*.15, r*1.5)], 22, [v*.55, v*.8, v, v*1.08, v*1.12, C("d8e07a")], lambda t, a: 1 + .10*np.cos(n*a)), n, .24); fl = [fleur((np.cos(a)*r*.3, r*1.5, np.sin(a)*r*.3 + .05), (np.cos(a)*.5, 1, np.sin(a)*.5 + .2), r*.3, rng, C("ff7c5c"), C("ffe27a")) for a in np.arange(3)*2.09 + rng.random()*6]; return joint([m] + fl)
def bois_mort(rng, L, c=C("e3d3b6"), feu=0.0):
    """Tronc blanchi couché, branches dressées comme des côtes."""
    n = 8; x = np.linspace(-L/2, L/2, n); r = np.interp(x, [-L/2, L/2], [.34, .17]); p = np.c_[x, r*.8 + .06*np.sin(x*2), .1*np.sin(x*1.3)]; o = [tube(p, r, 9, bosses(rng.random()*6, .09, 4), c*.92, True, feu, 1)]
    for k in range(int(L*2.1)): x0 = -L/2 + .35 + k*.47; s = 1 if k % 2 else -1; q = np.interp(x0, [-L/2, L/2], [.9, .5])*rng.uniform(.8, 1.1); y = .4; o.append(tube(courbe([(x0, y*.6, 0), (x0 + .1, y + q*.45, s*.34*q), (x0 + .22, y + q*.95, s*.25*q), (x0 + .3, y + q*1.15, s*.02)], 6), np.linspace(.10, .022, 6), 5, None, np.linspace(.85, 1.1, 6)[:, None]*c, False, feu, 1))
    for a in np.arange(4)*1.5 + .4: o.append(tube(courbe([(-L/2 + .1, .3, 0), (-L/2 - .18, .3 + .28*np.sin(a), .3*np.cos(a)), (-L/2 - .3, .3 + .42*np.sin(a), .5*np.cos(a))], 4), [.12, .09, .06, .02], 5, None, c*.86, False, feu, 1))
    m = joint(o); return degrade(m, .9, .62, 1.1)
def voute(rng, a, b, h, r=.60):
    """Arche de roche entre deux points du sol."""
    a, b = V(a[0], -.1, a[1]), V(b[0], -.1, b[1]); t = np.linspace(0, 1, 17); L = np.linalg.norm(b - a); c = a + (b - a)*t[:, None]; c[:, 1] += h*(np.sin(np.pi*t)**.62); c += rng.normal(0, .05, c.shape); rr = r*(1.35 - .55*np.sin(np.pi*t))*(1 + .10*np.sin(t*23 + rng.random()*6)); m = tube(c, rr, 11, lambda t, a: 1 + .12*np.cos(3*a + 5*t) + .06*np.cos(5*a - 9*t), OCRE[1], False); y = np.clip(m.P[:, 1], 0, 3); m = facettes(m, .5); q = m.P.reshape(-1, 3, 3).mean(1)[:, 1]; h_ = len(q)//2; q = (q[:h_] + q[h_:])/2; an = q.reshape(-1, 11); q = (.75*an.mean(1, keepdims=True) + .25*an).ravel(); cy = np.repeat(np.r_[q, q], 3); k = (np.clip(cy, 0, 9)/.42).astype(int) % 6; m.C[:, :3] = np.array(OCRE)[k]*np.clip(.74 + .12*m.P[:, 1], .6, 1.08)[:, None]; m.C[:, 3] = .75; return m
# ---------------------------------------------------------------- cendres
NOIR = C("6d6474"); BRAISE = C("ff7a26")
def orgues(rng, cellules, haut=1.0):
    """Orgues de basalte : prismes à six pans, plus hauts au cœur ; la lave luit au pied."""
    o = []; pas = .56; ce = np.array(cellules, float); dd = lambda p: min(max(abs(p[0] - q[0]), abs(p[1] - q[1])) for q in ce); x0, z0 = ce.min(0) - .5; x1, z1 = ce.max(0) + .5; k = 0
    for u, z in enumerate(np.arange(z0 + .24, z1 + .1, pas*.87)):
        for x in np.arange(x0 + .24 + (u % 2)*pas/2, x1 + .1, pas):
            if dd((x, z)) > .5: continue
            bord = min(1, sum(1 for q in ce if abs(q[0] - x) < 1.1 and abs(q[1] - z) < 1.1)/6); h = (.62 + .95*bord + rng.uniform(-.22, .34))*haut; r = pas*.60; c = NOIR*rng.uniform(.9, 1.18) + V(.02, .0, .04)*rng.random(); g = rng.normal(0, .06, 2); a = np.arange(7)*np.pi/3 + .52 + rng.normal(0, .04)
            P = []; Cc = []
            for y, q, f in ((-.05, 1.0, .30), (h*.45, .99, .72), (h - .09, .97, 1.05), (h, .84, 1.42)): P += [(x + g[0]*y + np.cos(t)*r*q, y + (.05*np.cos(t + k) if y > h*.6 else 0), z + g[1]*y + np.sin(t)*r*q) for t in a]; Cc += [c*f]*7
            i = (np.arange(3)[:, None]*7 + np.arange(6)).ravel(); P = np.array(P); N = P - V(x, 0, z); N[:, 1] = 0; m = facettes(M(P, nrm(N + 1e-9), np.array(Cc), np.r_[np.c_[i, i+1, i+7], np.c_[i+1, i+8, i+7]]), .75); top = M(np.r_[P[-7:], [P[-7:-1].mean(0)]], np.tile(nrm(V(g[0]*2, 1, g[1]*2)), (8, 1)), c*1.5, np.c_[np.arange(6), 1 + np.arange(6), np.full(6, 7)]); m.C[:, 3] = 0; top.C[:, 3] = .55; o += [m, top]; k += 1
    for q in ce:
        if rng.random() < .8: p = V(q[0] + rng.normal(0, .3), .02, q[1] + rng.uniform(.3, .56)); o.append(boule(p, (.30, .035, .13), BRAISE, 1, 1.1))
    return joint(o)
def noirci(m, k=.42): m.C[:, :3] = (m.C[:, :3].mean(1)[:, None]*.55 + m.C[:, :3]*.45)*k*V(1.0, .95, 1.06); return m
def chicot(rng, h=2.2):
    """Tronc calciné debout : cassé net, branches griffues, braises dans les fentes."""
    a0 = rng.random()*6; ch = courbe([(0, -.05, 0), (.08*np.cos(a0), h*.35, .06), (-.10*np.cos(a0), h*.7, 0), (.04, h, 0)], 9); r = np.array([.42, .31, .27, .25, .235, .22, .20, .18, .15]); c = C("76676c"); m = tube(ch, r, 10, lambda t, a: 1 + (.12 + .3*np.exp(-t*9))*np.cos(4*a + a0) + .06*np.cos(7*a), np.linspace(.6, 1.1, 9)[:, None]*c, True, .95, 1); n = m.P[:, 1] > h*.97; m.P[n, 1] += .20*np.cos(3*np.arctan2(m.P[n, 2], m.P[n, 0] - .04)); o = [m]
    for k in range(4): a = a0 + k*1.7; y = h*(.42 + .13*k); L = rng.uniform(.45, .8); b = ch[min(8, int(y/h*8))]; o.append(tube(courbe([b, b + V(np.cos(a)*L*.5, .10, np.sin(a)*L*.5), b + V(np.cos(a+.4)*L*.85, .42, np.sin(a+.4)*L*.85), b + V(np.cos(a+.7)*L, .75, np.sin(a+.7)*L)], 6), np.linspace(.11, .018, 6), 5, None, c*.95, False, 0, 1))
    for k in range(3): a = a0 + 1 + k*2.1; o.append(tube(courbe([(np.cos(a)*.2, .16, np.sin(a)*.2), (np.cos(a)*.5, .08, np.sin(a)*.5), (np.cos(a+.3)*.78, -.05, np.sin(a+.3)*.78)], 5), [.14, .11, .09, .06, .03], 5, None, c*.7, False, .5, 1))
    return joint(o)
def souche_braise(rng, r, h):
    from construire import souche
    m = noirci(souche(rng, r, h, C("8a6a5a")), .95); m.C[:, 3] = 0; t = m.P[:, 1] > h - .05; q = np.hypot(m.P[:, 0], m.P[:, 2])/r; i = t & (q < .62) & (m.N[:, 1] > .9); m.C[i, :3] = BRAISE*(1.15 - .5*q[i])[:, None]; m.W[i] = np.c_[1.25 - 1.1*q[i], np.zeros(i.sum())]; m.P[i, 1] -= .10*(1 - q[i]); return m
def jeunes(rng, e=1.0, n=7):
    """Bouquet de pousses neuves, vert très vif."""
    o = []; a0 = rng.random()*6
    for k in range(n):
        a = a0 + k*2.4; R = .10 + .30*np.sqrt(k/n); h = rng.uniform(.5, .95); b = V(np.cos(a)*R, 0, np.sin(a)*R); s = b + V(np.cos(a)*.12, h, np.sin(a)*.12); t = tube([b, (b + s)/2 + rng.normal(0, .03, 3), s], [.035, .03, .022], 4, None, C("9fcf4c"), False); o.append(t)
        for u in range(3): d = V(np.cos(a + u*2.1), .7, np.sin(a + u*2.1)); m = allege_feuille(feuille_grande(s - V(0, .12*u, 0), d, (0, 1, 0), rng.uniform(.34, .5), .24, (C("5fae3a"), C("d3f06a")), .5)); m.C[:, 3] = rng.random(); o.append(m)
    return joint(o).bouge(e=e)
# ---------------------------------------------------------------- lagon
SABLE = C("f0d8a4")
def nautile(rng, r=.62, c1=C("fff1dc"), c2=C("e98767")):
    """Coquille géante posée sur la tranche : spirale à flammes corail, bouche nacrée."""
    n = 34; t = np.linspace(0, 1, n); a = -.35 + t*2*np.pi*1.75; R = r*np.exp(-t*2.1); q = R*.60; p = np.c_[np.cos(a)*R*.72, np.sin(a)*R*.72, .06*t*r]; col = np.where((np.sin(t*62)[:, None] > .1) & (t[:, None] > .05), c2, c1); m = tube(p, q, 12, lambda t, a: 1 + .035*np.cos(a*2), col, False); y = m.P[:, 1]; b = [m]; tg = nrm(p[0] - p[1]); s = V(0, 0, 1); u = np.cross(tg, s); an = np.linspace(0, 2*np.pi, 13)
    lv = np.array([[p[0] + tg*d + (u*np.cos(x) + s*np.sin(x))*q[0]*k for x in an] for d, k in ((0, 1.0), (.06, 1.16), (.10, 1.10), (.02, .85), (-.16, .5))]); lv = lv.reshape(-1, 3); i = (np.arange(4)[:, None]*13 + np.arange(12)).ravel(); b.append(M(lv, np.tile(tg + V(0, .3, 0), (65, 1)), np.repeat(np.array([c1, c1*1.0, C("ffd9d2"), C("f7a9a0"), C("b5566a")]), 13, 0), np.r_[np.c_[i, i+1, i+13], np.c_[i+1, i+14, i+13]])); m = penche(joint(b), -.72, .25); m.P[:, 1] -= m.P[:, 1].min() + .08; return degrade(m, r, .74, 1.05)
def conque(rng, r=.5):
    n = 30; t = np.linspace(0, 1, n); a = t*2*np.pi*3.2; q = r*(.62*(1 - t)**1.1 + .03); R = q*.72; p = np.c_[np.cos(a)*R, .30 + 1.55*r*(t**.75)*1.35, np.sin(a)*R]; co = np.where(np.sin(t*45)[:, None] > .2, C("f6c9a0"), C("fff0da")); m = tube(p, q, 11, None, co, False); o = [m]
    for k in range(2, 14): i = k*2; d = nrm(V(p[i, 0], .35, p[i, 2])); b = p[i] + d*q[i]*.9; o.append(tube([b, b + d*q[i]*.55], [q[i]*.24, .01], 5, None, C("e58a72")))
    m = joint(o); m = penche(m, .30, -1.12); m.P[:, 1] -= m.P[:, 1].min() + .08; return degrade(m, 1.1, .72, 1.06)
def valve(r, sens, ouv):
    """Une valve en éventail, charnière à l'origine, creux vers le haut (sens 1) ; double face."""
    nu, nv = 29, 6; u = np.linspace(-1.4, 1.4, nu); v = np.linspace(.04, 1, nv); vv, uu = np.meshgrid(v, u, indexing="ij"); on = np.cos(uu*13.5); R = r*(1 + .09*on*vv); P = np.stack([np.sin(uu)*R*vv, sens*(r*.46*vv**1.8 + .045*on*vv*r), np.cos(uu)*R*vv*1.12], -1).reshape(-1, 3); i = (np.arange(nv - 1)[:, None]*nu + np.arange(nu - 1)).ravel(); T = np.r_[np.c_[i, i+1, i+nu], np.c_[i+1, i+nu+1, i+nu]]; g = P.reshape(nv, nu, 3); N = nrm(np.cross(np.gradient(g, axis=0), np.gradient(g, axis=1))).reshape(-1, 3); N *= sens*np.sign(N[:, 1].sum() or 1)
    V_ = vv.ravel()[:, None]; O = (on.ravel()[:, None] + 1)/2; dedans = np.where(V_ > .72, C("35c2b4")*(.75 + .35*O), C("ffd9dc")*(.8 + .2*V_)); dehors = C("fbead2")*(.66 + .36*O)*(1 - .18*(np.sin(V_*19) > .4)); m = joint([oriente(M(P, N, dedans, T, None, (.30, 0))), oriente(M(P - N*.045, -N, dehors, T))]); return penche(m, ouv, 0)
def benitier(rng, r=.95):
    """Bénitier entrouvert, manteau turquoise et perle qui luit."""
    o = [valve(r, 1, .06).bouge((0, .06, -r*.55)), valve(r*.98, -1, -1.72).bouge((0, .16, -r*.55)), boule((0, .40, .06), .21, V(1, .96, .88), 2, .3)]
    return joint(o + [pierre(rng, (q, q*1.3, q*.9), C("cbb79a"), 1, 6, 9, .3).bouge((x, -.04, z)) for x, z, q in ((-.7, -.3, .24), (.66, -.42, .28), (.1, .7, .16))])
def barque(rng, L=2.9, l=1.25, c=C("2f9fb0")):
    """Barque échouée, penchée, peinture écaillée, une planche qui manque."""
    n, k = 11, 9; x = np.linspace(-1, 1, n); th = np.linspace(-1, 1, k); P = []; Q = []; Cc = []; Ci = []
    for i in range(n):
        w = l/2*(1 - abs(x[i])**2.6)**.62 + .02; hh = .62 + .30*x[i]**2; f = .10 + .30*abs(x[i])**3
        for j in range(k):
            s = np.sin(th[j]*1.571); y = f + (hh - f)*(1 - np.cos(th[j]*1.571))**.9; P.append((x[i]*L/2, y, s*w)); Q.append((x[i]*L/2*.95, max(y + .03, .24), s*w*.87)); q = (y - f)/(hh - f + 1e-6); Cc.append(C("fff3dd") if q > .72 else (c if q > .30 else C("c4573f"))*rng.uniform(.86, 1.05)); Ci.append((c if q > .62 else C("d9ac7a"))*(.72 + .32*q)*rng.uniform(.92, 1.06))
    P, Q = np.array(P), np.array(Q); i = (np.arange(n - 1)[:, None]*k + np.arange(k - 1)).ravel(); T = np.r_[np.c_[i, i+1, i+k], np.c_[i+1, i+k+1, i+k]]; NN = nrm(P*V(.25, 0, 1) - V(0, .35, 0)); o = [oriente(M(P, NN, np.array(Cc), T, np.c_[P[:, 1], P[:, 0]], (0, .5))), oriente(M(Q, nrm(P*V(-.25, 0, -1) + V(0, .30, 0)), np.array(Ci), T, np.c_[Q[:, 1], Q[:, 0]], (0, .8)))]
    for s in (0, k - 1): o.append(tube(P[np.arange(n)*k + s] + V(0, .02, 0), np.full(n, .06), 5, None, C("fff0d8"), True, 0, 1))
    for xb in (-.45, .5): o.append(rect(.26, l*.86, .46).bouge((xb*L/2, 0, 0))); o[-1].C[:, :3] = C("c79a68")
    o.append(tube([(-.9, .55, .1), (.2, .72, .35), (.9, .80, .62)], [.035, .035, .035], 5, None, C("d8b07c"))); o.append(boule((1.0, .83, .66), (.24, .03, .10), C("d8b07c"), 1)); m = joint(o); m = penche(m, .24, .05); m.P[:, 1] -= m.P[:, 1].min() + .07; m.C[:, 3] = 0; return m
def palme(base, a, L, rng, v=(C("2f7f48"), C("a9d957")), monte=.42):
    """Palme arquée : nervure et folioles en triangles."""
    d = V(np.cos(a), 0, np.sin(a)); s = V(-np.sin(a), 0, np.cos(a)); n = 9; f = np.linspace(0, 1, n); q = V(*base) + d*(L*f*(1 - .12*f))[:, None] + V(0, 1, 0)*(L*(monte*f - (monte + .55)*f**2.1))[:, None]; P = []; T = []; Cc = []; N = []; c0, c1 = v
    for i in range(n - 1):
        w = L*.34*np.sin(np.pi*(.10 + .86*f[i]))**.7
        for sg in (-1, 1): b = len(P); t = q[i+1] + s*sg*w + d*w*.40 - V(0, 1, 0)*w*(.42 + .2*f[i]); P += [q[i], q[i+1], t]; T.append((b, b+1, b+2)); c = c0 + (c1 - c0)*(.25 + .75*f[i]); Cc += [c*.72, c*.82, c*1.12]; N += [nrm(V(0, 1, 0) + s*sg*.35 + d*.25)]*3
    b = len(P); P += [q[-1], q[-2] + s*.05, q[-2] - s*.05]; T.append((b, b+1, b+2)); Cc += [c1]*3; N += [V(0, 1, 0)]*3; return M(P, N, np.c_[np.array(Cc), np.full(len(P), rng.random())], T, None, (0, 3))
def palmier(rng, h=2.7, n=9, L=1.45, pench=.45):
    a0 = rng.random()*6; dx, dz = np.cos(a0)*pench, np.sin(a0)*pench*.5 - .15; k = 11; t = np.linspace(0, 1, k); ch = np.c_[dx*t**1.7, h*t - .06, dz*t**1.7]; r = (.24 - .10*t + .16*np.exp(-t*12))*(1 + .10*(np.arange(k) % 2)); co = np.where((np.arange(k) % 2)[:, None] == 0, C("a88462"), C("d0aa80")); b = [degrade(tube(ch, r, 8, None, co, True, 0, .3), h, .72, 1.05)]; T = ch[-1]
    for u in range(4): a = a0 + u*1.6; b.append(boule(T + V(np.cos(a)*.17, -.06, np.sin(a)*.17), .115, C("8a5a38"), 1))
    f = [palme(T + V(0, .05, 0), a0 + u*6.2832/n + rng.normal(0, .1), L*rng.uniform(.9, 1.1), rng, monte=.55 if u % 2 else .30) for u in range(n)]; return joint(b), joint(f)
def ilot(rng):
    """Rochers et corail qui affleurent."""
    return joint([pierre(rng, (q, q*rng.uniform(1.0, 1.6), q*.9), C("d9c4a8"), 2, 7, 9, .3).bouge((x, 0, z)) for x, z, q in ((0, 0, rng.uniform(.4, .65)), (.55, .25, .3), (-.45, .3, .24))] + [corail(rng, .7).bouge((-.5, .05, -.3))])
def etoile(rng, r=.2, c=C("ff8a5c")):
    a = np.arange(10)*.6283 + rng.random()*6; q = np.where(np.arange(10) % 2 == 0, 1.0, .42)*r; P = np.r_[[(0, .055, 0)], np.c_[np.cos(a)*q, .012 + .0*q, np.sin(a)*q]]; j = np.arange(10); return M(P, np.r_[[(0, 1, 0)], np.c_[np.cos(a)*.7, np.full(10, .7), np.sin(a)*.7]], np.r_[[c*1.12], np.tile(c*.92, (10, 1))], np.c_[np.zeros(10, int), 1 + j, 1 + (j + 1) % 10])
# ---------------------------------------------------------------- pose des obstacles
class Pose:
    """Ce qu'un thème remplit : solides, feuillages, détails, voûtes percées devant les héros, et collisions."""
    def __init__(s): s.ps, s.fs, s.me, s.mf, s.vs, s.vf, s.col, s.sol = [], [], [], [], [], [], [], []
    def met(s, liste, m, t=(0, 0, 0), ry=0.0, e=1.0):
        """Pose à gauche et en miroir à droite."""
        if m is None or not len(m.P): return
        m = m.bouge(t, ry, e); getattr(s, liste).append(m); getattr(s, liste).append(miroir(m))
def miroir(m): return M(m.P*V(-1, 1, 1), m.N*V(-1, 1, 1), m.C, m.T, m.U, m.W)
def obstacles(i, rng):
    o = Pose(); globals()["pose_" + i](o, rng, i); return o
def ponts(i):
    return [(x, z, l, h) for x, z, l, h, _ in zones(i, "=")]
def pose_verger(o, rng, i):
    for n, (x, z, l, h, q) in enumerate(zones(i, "b")):
        for u in range(max(1, round(l/2.2))):
            for v in range(max(1, round(h/2.2))):
                nx, nz = max(1, round(l/2.2)), max(1, round(h/2.2)); p = (x - l/2 + (u + .5)*l/nx, 0, z - h/2 + (v + .5)*h/nz); b, f, fl = cerisier(rng, rng.uniform(1.0, 1.12), ROSE if (n + u) % 3 else ROSE2); a = rng.random()*6; o.met("ps", b, p, a); o.met("vf", f, p, a); o.met("me", fl, p); o.met("col", rond(.94), p); o.sol.append((p[0], p[2], 1.5))
    for x, z, l, h, _ in zones(i, "r"): b, f, fl = barriere(rng, l - .1); o.met("ps", b, (x, 0, z)); o.met("mf", f, (x, 0, z)); o.met("me", fl, (x, 0, z)); o.met("col", rect(l - .1, .56), (x, 0, z))
    for x, z, l, h, _ in zones(i, "s"): m = ruche(rng); o.met("ps", m, (x, 0, z), rng.normal(0, .2), 1.05); o.met("col", rond(.56), (x, 0, z))
    for x, z, l, h in ponts(i): o.met("me", planches(rng, l + .9, h, C("d3b48e")), (x, 0, z))
def murs(o, rng, i, car="#"):
    for x, z, l, h, q in zones(i, car):
        if l >= h: a, f, me = muret(rng, l, h, q); t = lambda m: m
        else: a, f, me = muret(rng, l, h, q); t = lambda m: m
        for li, m in (("ps", a), ("fs", f), ("me", me)): o.met(li, m, (x, 0, z))
        for v, u in np.argwhere(q): o.met("col", rect(1.06, 1.06), (x - l/2 + u + .5, 0, z - h/2 + v + .5))
def pose_ruines(o, rng, i):
    murs(o, rng, i)
    for n, (x, z, l, h, _) in enumerate(zones(i, "k")): m, f = colonne(rng, rng.uniform(1.5, 2.1), n % 3 != 1); o.met("ps", m, (x, 0, z), 0, 1.08); o.met("fs", f, (x, 0, z), 0, 1.08); o.met("col", rond(.55), (x, 0, z))
    for x, z, l, h, _ in zones(i, "s"): m, f = gardien(rng); a = .25 if x < 0 else 0; o.met("ps", m, (x, 0, z), a, 1.0); o.met("fs", f, (x, 0, z), a); o.met("col", rond(.66), (x, 0, z))
    for x, z, l, h, _ in zones(i, "r"): m, f = colonne_couchee(rng, l*h - .1); a = 0 if l >= h else 1.571; o.met("ps", m, (x, 0, z), a); o.met("fs", f, (x, 0, z), a); o.met("col", rect(*( (l*h - .1, .84) if l >= h else (.84, l*h - .1))), (x, 0, z))
    for x, z, l, h, _ in zones(i, "b"):
        nx, nz = max(1, round(l/2)), max(1, round(h/2))
        for u in range(nx):
            for v in range(nz): p = (x - l/2 + (u + .5)*l/nx, 0, z - h/2 + (v + .5)*h/nz); o.met("fs", bananier(rng, 1.0), p); o.met("fs", touffes([(-.4, .32, .35), (.42, .3, .3), (0, .4, -.35)], [.46, .44, .5], rng, C("8ccb4e"), C("1f5d3a"), .32, 56, "losange", .85, 1, 0, .07), p); o.met("me", joint([fleur((np.cos(t)*.45, rng.uniform(.6, .8), np.sin(t)*.35 + .25), (0, 1, .5), .15, rng, C("ff8f4a"), C("fff0a0")) for t in rng.random(3)*6]), p); o.met("col", rond(.92), p)
def pose_canyon(o, rng, i):
    from construire import eroder
    import champ as ch
    from scipy.ndimage import distance_transform_edt as edt
    full = ch.masque(i, "#", .22); d = edt(np.pad(full, 40, mode="edge"))[40:-40, 40:-40]/8; g = full.copy(); g[:, 160:] = False; dec = int(rng.integers(6)); n = 0
    for pas, lo, hi in ((.86, .46, 9), (.92, .16, .34)):
        for px, pz in poisson(g & (d > lo) & (d < hi), 8, rng, pas):
            x, z = px - 20, pz - 11; e = d[min(175, int(pz*8)), min(319, int(px*8))]; gros = lo > .3; r = min(.86, e + .24) if gros else rng.uniform(.26, .4); h = np.interp(e, [.4, 1.3], [1.15, 1.95])*rng.uniform(.9, 1.12) if gros else rng.uniform(.35, .75); o.met("ps", strate(rng, r, h, dec, 13 if gros else 9), (x, -.05, z), rng.random()*6 if False else 0); n += 1
    for r, c in np.argwhere(np.array([list(l) for l in plans.complete(i)]) == "#"):
        if c < 20: o.met("col", rect(1.04, 1.04), (c - 19.5, 0, r - 10.5))
    for n, (x, z, l, h, _) in enumerate(zones(i, "k")): o.met("ps", saguaro(rng, rng.uniform(1.8, 2.3), 2 if n % 3 else 1), (x, 0, z), rng.uniform(-.4, .4), 1.12); o.met("ps", oursin(rng, .24), (x + .42, 0, z + .28)); o.met("col", rond(.55), (x + .1, 0, z + .05))
    for x, z, l, h, _ in zones(i, "s"): o.met("ps", oursin(rng, .46), (x - .08, 0, z)); o.met("ps", oursin(rng, .27), (x + .42, 0, z + .22)); o.met("col", rond(.55), (x + .05, 0, z))
    for x, z, l, h, _ in zones(i, "r"): o.met("ps", bois_mort(rng, max(l, h) + (.2 if l > 2 else 0)), (x, 0, z), 0 if l >= h else 1.571); [o.met("col", rect(1.0, .8), (x - l/2 + u + .5, 0, z - h/2 + v + .5)) for v, u in np.argwhere(_)]
    # arches : au-dessus des deux défilés de chaque côté
    for a, b, h in (((-10.6, -5.0), (-5.6, -5.4), 2.9), ((-14.0, 4.6), (-8.4, 5.2), 2.7)): o.met("vs", voute(rng, a, b, h))
def pose_cendres(o, rng, i):
    for x, z, l, h, q in zones(i, "#"): c = [(x - l/2 + u + .5, z - h/2 + v + .5) for v, u in np.argwhere(q)]; o.met("ps", orgues(rng, c)); [o.met("col", rect(1.04, 1.04), (a, 0, b)) for a, b in c]
    for x, z, l, h, _ in zones(i, "k"): o.met("ps", chicot(rng, rng.uniform(2.0, 2.5)), (x, 0, z), rng.random()*6, 1.1); o.met("col", rond(.52), (x, 0, z))
    for x, z, l, h, _ in zones(i, "s"): o.met("ps", souche_braise(rng, .5, .85), (x, 0, z)); o.met("col", rond(.62), (x, 0, z))
    for x, z, l, h, _ in zones(i, "b"):
        nx, nz = max(1, round(l/2)), max(1, round(h/2))
        for u in range(nx):
            for v in range(nz):
                p = (x - l/2 + (u + .5)*l/nx, 0, z - h/2 + (v + .5)*h/nz); t = noirci(bois_mort(rng, 1.5, C("c9b8a8"), 0), .40); t.W[:, 0] = .8; o.met("ps", t, p, rng.random()*6, .92); o.met("col", rond(.90), p)
                for a in range(4): o.met("fs", jeunes(rng, rng.uniform(.9, 1.2), 6), (p[0] + np.cos(a*1.571 + .5)*.46, 0, p[2] + np.sin(a*1.571 + .5)*.46))
def pose_lagon(o, rng, i):
    for n, (x, z, l, h, _) in enumerate(zones(i, "s")):
        if l*h >= 4: o.met("ps", benitier(rng, 1.02), (x, 0, z)); o.met("col", rond(.98), (x, 0, z))
        else: m = nautile(rng, .72) if n % 2 == 0 else conque(rng, .56); o.met("ps", m, (x, 0, z), rng.uniform(-.3, .3), 1.15); o.met("col", rond(.58), (x, 0, z))
    for n, (x, z, l, h, _) in enumerate(zones(i, "r")): o.met("ps", barque(rng, l + .1, 1.35), (x, 0, z), .12); o.met("col", rect(l - .2, 1.35), (x, 0, z)); 
    for x, z, l, h, _ in zones(i, "k"): b, f = palmier(rng, rng.uniform(2.5, 3.0)); o.met("vs", b, (x, 0, z)); o.met("vf", f, (x, 0, z)); o.met("col", rond(.42), (x, 0, z)); o.met("ps", joint([pierre(rng, (r, r*1.2, r*.9), C("cbb79a"), 1, 6, 10, .3).bouge((np.cos(a)*.36, -.05, np.sin(a)*.3)) for a, r in ((.5, .22), (2.4, .17), (4.2, .2))]), (x, 0, z))
    for x, z, l, h, _ in zones(i, "b"):
        cs = [(rng.uniform(-l/2 + .45, l/2 - .45), rng.uniform(.42, .72), rng.uniform(-h/2 + .45, h/2 - .45)) for _ in range(l*h + 1)]; rs = rng.uniform(.5, .66, len(cs)); o.met("fs", touffes(cs, rs, rng, C("a2d957"), C("20724f"), .36, 60, "losange", .9, 1, 0, .07), (x, 0, z)); o.met("col", rond(.95), (x, 0, z))
        for k in range(6): c = rng.integers(len(cs)); d = nrm(V(rng.normal(0, .5), 1, rng.uniform(.1, .9))); o.met("me", fleur(V(*cs[c]) + d*rs[c]*1.0, d, rng.uniform(.16, .22), rng, [C("ff5d7a"), C("ffb13d"), C("ff86c0")][k % 3], C("fff0a8")), (x, 0, z))
    for x, z, l, h in ponts(i):
        v = h > l; L = (h + (.5 if z < 5 else .3)) if v else l + .9; dx = 0 if v or x + l/2 < -.6 else .22; o.met("me", planches(rng, L if v else l + .45 , l if v else h, C("d9bd94"), v), (x - (0 if v else .22), 0, z + (0 if not v else -.05)))
# ---------------------------------------------------------------- bordure et arrière-plan
def bordure(i, o, rng, x, z, s, t):
    """Un élément du pourtour (s : 0 haut, 1 côtés, 2 bas ; t : bruit lisse -1..1)."""
    b = .72 if s == 2 else 1.0; j = lambda a=.08: rng.normal(0, a); p = (x + j(), 0, z + j())
    if i == "verger":
        if t > .35: o.ps.append(pierre(rng, (.7, rng.uniform(.9, 1.2)*b, .62), C("c9b6a6")*rng.uniform(.92, 1.05), 2, 8, 13).bouge((p[0], -.08, p[2]), rng.random()*6))
        else: h = [C("a7d65a"), C("4d9a45")] if t > -.3 else list(ROSE); o.fs.append(touffes([(p[0], rng.uniform(.42, .62)*b, p[2])], [rng.uniform(.68, .82)], rng, *h, .38, 44, "losange", .9, 1, 0, .06))
    elif i == "ruines":
        if t > -.25: h = rng.uniform(.8, 1.15)*b; o.ps.append(bloc(rng, 1.12, h, 1.0).bouge((p[0], -.06, p[2]), j(.06) + (1.571 if s == 1 else 0))); (o.ps.append(bloc(rng, .95, .6*b, .85, 1, PIERRE2).bouge((p[0] + j(), h - .14, p[2]), j(.15))) if t > .2 and s != 2 else None)
        else: o.fs.append(bananier(rng, .85*b, n=6).bouge((p[0], 0, p[2]))); o.fs.append(touffes([(p[0], .4*b, p[2])], [.72], rng, C("7fc24c"), C("1c5437"), .42, 40, "losange", .9, 1, 0, .06))
    elif i == "canyon":
        h = (1.5 + .8*max(t, -.6))*rng.uniform(.85, 1.15)*(.62 if s == 2 else 1); o.ps.append(strate(rng, rng.uniform(.74, .92), max(.7, h), 2, 11).bouge((p[0], -.05, p[2])))
    elif i == "cendres":
        if t > -.1: o.ps.append(orgues(rng, [(p[0], p[2])], .95*b))
        elif t > -.45: o.ps.append(pierre(rng, (.7, rng.uniform(.7, 1.0)*b, .66), NOIR*1.15, 2, 8, 13, .3).bouge((p[0], -.08, p[2]), rng.random()*6))
        else: o.fs.append(jeunes(rng, 1.35*b, 9).bouge((p[0], 0, p[2]))); o.ps.append(pierre(rng, (.55, .4, .5), NOIR, 1, 7, 11, .3).bouge((p[0], -.08, p[2])))
    else:
        if t > .15: o.ps.append(pierre(rng, (rng.uniform(.6, .85), rng.uniform(.7, 1.15)*b, .7), C("d9c4a8")*rng.uniform(.92, 1.06), 2, 8, 9, .35).bouge((p[0], -.1, p[2]), rng.random()*6))
        elif t > -.25: o.fs.append(touffes([(p[0], .42*b, p[2])], [rng.uniform(.6, .75)], rng, C("a9dc5c"), C("23774f"), .40, 42, "losange", .85, 1, 0, .06))
        else: o.ps.append(corail(rng, rng.uniform(.8, 1.05)*b).bouge(p)); o.ps.append(pierre(rng, (.5, .35, .5), C("d9c4a8"), 1, 7, 9, .2).bouge((p[0], -.08, p[2])))
def corail(rng, e=1.0):
    c = [C("ff7f6e"), C("ffb35c"), C("f58ab5")][rng.integers(3)]; o = []
    for k in range(6): a = k*1.05 + rng.random(); r = .28 + .12*rng.random(); q = V(np.cos(a)*r, rng.uniform(.6, 1.05), np.sin(a)*r); m = tube(courbe([(0, -.05, 0), q*V(.7, .45, .7), q], 5), [.13, .11, .10, .10, .075], 6, None, np.linspace(.62, 1.12, 5)[:, None]*c); o.append(m); f = q*V(.6, .5, .6); o.append(tube([f, f + V(np.cos(a + 1)*.2, .28, np.sin(a + 1)*.2)], [.085, .06], 5, None, c*1.05))
    return joint(o).bouge(e=e)
def lisiere(i, o, rng, x, z, s):
    """Second rang, juste derrière la bordure."""
    bas = s == 2; y = .45 if bas else .75; r = rng.uniform(.85, 1.1)
    if i == "verger": o.fs.append(touffes([(x, y, z)], [r], rng, C("b2dc62"), C("478f45"), .44, 40, "losange", .9, 1, 0, .06))
    elif i == "ruines": o.fs.append(touffes([(x, y, z)], [r], rng, C("74b84a"), C("184b35"), .46, 38, "losange", .9, 1, 0, .06)); (o.fs.append(bananier(rng, 1.15, n=6).bouge((x + .4, .5, z))) if rng.random() < .4 and not bas else None)
    elif i == "canyon": o.ps.append(strate(rng, r*1.05, (1.0 if bas else rng.uniform(1.6, 2.6)), 1, 10).bouge((x, -.05, z)))
    elif i == "cendres": o.ps.append(pierre(rng, (r, rng.uniform(.5, .9), r*.9), C("5b525c")*rng.uniform(.9, 1.1), 2, 8, 12, .5).bouge((x, -.1, z), rng.random()*6)); (o.ps.append(chicot(rng, 1.9).bouge((x, .2, z), 0, 1.0)) if rng.random() < .28 and not bas else None)
    elif rng.random() < .6: o.fs.append(touffes([(x, y*.7, z)], [r*.85], rng, C("a6d85a"), C("1f6f50"), .44, 38, "losange", .82, 1, 0, .06))
    else: o.ps.append(pierre(rng, (r*.8, .8, r*.75), C("dcc7aa"), 2, 8, 9, .3).bouge((x, -.1, z), rng.random()*6))
def fond(i, rng, v):
    """Trois modèles d'arrière-plan : (bois, feuillage)."""
    if i == "verger":
        h = rng.uniform(1.8, 2.4); t = tube(courbe([(0, -.05, 0), (.14, h*.5, .05), (0, h*1.3, 0)], 5), [.36, .27, .23, .19, .12], 7, bosses(v), C("8a5f54"), False, 0, 1); n = 5; a = rng.random()*6; R = rng.uniform(1.0, 1.2); cs = [(0, h + 1.1, 0)] + [(np.cos(a + k*1.2566)*R*.85, h + .4 + rng.uniform(-.2, .25), np.sin(a + k*1.2566)*R*.85) for k in range(n)]; rs = [R] + list(R*rng.uniform(.64, .82, n)); co = [ROSE, ROSE2, (C("bfe06a"), C("4a9447"))][v]; return t, touffes(cs, rs, rng, *co, .5, 24, "losange", .86, 1, .1, .07)
    if i == "ruines":
        if v == 2: c, l = colonne(rng, 3.2, False); return c.bouge(e=1.25), l.bouge(e=1.25)
        h = rng.uniform(3.0, 3.8); t = [tube(courbe([(0, -.05, 0), (.2, h*.5, .05), (0, h*1.1, 0)], 6), [.55, .4, .33, .3, .26, .18], 9, lambda t, a: 1 + (.1 + .5*np.exp(-t*7))*np.cos(5*a), C("7b6a50"), False, 0, 1)]; n = 6; a = rng.random()*6; cs = [(0, h + 1.0, 0)] + [(np.cos(a + k*1.047)*1.4, h + .35 + rng.uniform(-.2, .2), np.sin(a + k*1.047)*1.4) for k in range(n)]; f = touffes(cs, [1.15] + list(rng.uniform(.72, .95, n)), rng, *[(C("7cc04a"), C("174a35")), (C("4fa552"), C("123f38"))][v], .55, 20, "losange", .7, 1, .1, .07); li = [liane(rng, [(np.cos(b)*1.6, h + .2, np.sin(b)*1.6), (np.cos(b)*1.75, h - .9, np.sin(b)*1.75), (np.cos(b)*1.6, h - 1.9, np.sin(b)*1.6)], .3, .26) for b in (.9, 1.6, 2.5)]; return joint(t), joint([f] + li)
    if i == "canyon":
        if v == 0: return joint([strate(rng, 1.5, rng.uniform(3.4, 4.2), 0, 12), strate(rng, 1.1, 2.3, 3, 10).bouge((1.5, 0, .7))]), None
        if v == 1: return joint([strate(rng, 1.25, 2.6, 2, 11), strate(rng, .8, 1.5, 4, 9).bouge((-1.2, 0, .8)), saguaro(rng, 1.7, 1).bouge((.2, 2.55, .2))]), None
        return joint([strate(rng, 1.3, .8, 5, 10), saguaro(rng, 2.6, 2).bouge((0, .75, 0), .3, 1.25)]), None
    if i == "cendres":
        if v == 2: h = 2.4; t = noirci(tube(courbe([(0, -.05, 0), (.1, h*.5, 0), (0, h*1.2, 0)], 5), [.4, .3, .24, .2, .12], 7, bosses(2), C("c0a898"), False, 0, 1), .45); cs = [(0, h + .8, 0), (.8, h + .2, .3), (-.75, h + .3, .35), (.1, h + .1, -.8)]; return t, touffes(cs, [.85, .62, .64, .6], rng, C("c9ec62"), C("4c8f3a"), .46, 26, "losange", .86, 1, .1, .08)
        return joint([chicot(rng, rng.uniform(3.4, 4.2)).bouge(e=(1.25, 1, 1.25)), pierre(rng, (.9, .6, .8), NOIR, 1, 7, 11, .4).bouge((.4, -.1, .3))]), None
    b, f = palmier(rng, rng.uniform(3.2, 4.2), 9, 1.9, .9)
    if v == 2: b = joint([b, pierre(rng, (1.2, 1.3, 1.0), C("d3bd9f"), 2, 8, 9, .5).bouge((.8, -.1, .5))])
    return b, joint([f, touffes([(.3, .3, .2), (-.4, .25, .3)], [.6, .5], rng, C("9fd658"), C("1f6f50"), .42, 30, "losange", .85, 1, 0, .06)])
def repere(i, o, rng):
    """Le grand repère de chaque arène, au milieu du bord du haut."""
    z = -13.6
    if i == "ruines":      # façade du temple, porte lumineuse
        for k, (l, y) in enumerate(((8.2, 0), (7.4, .42), (6.6, .84))): [o.ps.append(bloc(rng, l/6*1.03, .5, 1.1, .9).bouge((-l/2 + (u + .5)*l/6, y - .06, z + 1.6 - k*.55), rng.normal(0, .02))) for u in range(6)]
        for s in (-1, 1):
            for u in (1.5, 2.8): c, l = colonne(rng, 2.5, False); o.ps.append(c.bouge((s*u, 1.2, z + .1), 0, 1.15)); o.fs.append(l.bouge((s*u, 1.2, z + .1), 0, 1.15))
            g, l = gardien(rng); o.ps.append(g.bouge((s*4.6, .3, z + 1.3), -s*.2, 1.25))
        for u in range(5): o.ps.append(bloc(rng, 1.5, .8, 1.5, 1).bouge((-2.9 + u*1.45, 4.35, z), rng.normal(0, .03)))
        for u in range(3): o.ps.append(bloc(rng, 1.5, .8, 1.3, 1, PIERRE2).bouge((-1.45 + u*1.45, 5.0, z - .1), rng.normal(0, .04)))
        o.me.append(spirale((0, 5.35, z + .72), .34, C("ffd36a"), .9)); p = rect(1.9, 2.9, 0); p = penche(p, np.pi/2, 0); p.C[:, :3] = C("ffe9a8"); p.N[:] = V(0, 0, 1); p.W[:, 0] = 1.6; o.me.append(p.bouge((0, 2.7, z - .15))); 
    elif i == "cendres":      # petit volcan
        a = np.linspace(0, 1, 9); m = tour(list(zip(np.interp(a, [0, .25, .6, 1], [4.6, 3.1, 1.9, 1.15]), a*4.4)), 22, np.linspace(.75, 1.25, 9)[:, None]*NOIR, lambda t, an: 1 + .08*np.cos(5*an + 2*t) + .05*np.cos(9*an - 5*t), bout=False); o.ps.append(facettes(m, .4).bouge((0, -.1, z - 3.2))); d = rond(1.12, 0); d.C[:, :3] = C("ffae3c"); d.W[:, 0] = 1.3; o.me.append(d.bouge((0, 4.05, z - 3.2)))
        for q in (-.5, .15, .7): t = np.linspace(0, 1, 8); R = np.interp(1 - t, [0, .25, .6, 1], [4.6, 3.1, 1.9, 1.15])*1.02; c = np.c_[np.sin(q + .12*np.sin(t*6))*R, 4.3*(1 - t) + .0, z - 3.2 + np.cos(q + .12*np.sin(t*6))*R]; m = tube(c, np.linspace(.17, .34, 8), 6, None, C("ff7a22"), False, 1.0, 0); o.me.append(m)
    elif i == "canyon": m = voute(rng, (-4.4, z - .3), (4.4, z - .6), 5.2, 1.05); o.ps.append(m); [o.ps.append(strate(rng, r, h, 1, 13).bouge((x, -.05, z - .2))) for x, r, h in ((-5.3, 1.35, 2.6), (5.2, 1.3, 2.9), (-3.9, .8, 1.3), (4.0, .75, 1.1))]
    elif i == "verger":      # cabane du verger
        mu = C("f1dfc4"); m = tour([(1.55, 0), (1.62, .7), (1.55, 1.5), (1.42, 1.9)], 16, [mu*.7, mu*.95, mu, mu*.9], lambda t, a: 1 + .03*np.cos(4*a), bout=False); o.ps.append(m.bouge((0, 0, z - .4))); pr = [(2.15, 1.75), (2.2, 1.86), (1.5, 2.6), (.85, 3.35), (.3, 4.0), (.06, 4.15)]; c = C("d9694f"); t = tour(pr, 18, [c*.6, c*.95, c, c*1.05, c*1.1, c*1.1], lambda t, a: 1 + .035*np.cos(9*a + 8*t)); o.ps.append(t.bouge((.1, 0, z - .4), 0, 1)); o.ps.append(tube([(.9, 3.0, z - .7), (.95, 3.9, z - .7)], [.24, .2], 8, None, C("b9a793"))); p = boule((0, .75, z + 1.12), (.46, .82, .14), C("8a5a3c"), 2); o.ps.append(p); o.ps.append(boule((.26, .75, z + 1.26), .05, C("ffd257"), 1, .3))
        for s in (-1, 1): o.me.append(boule((s*.98, 1.12, z + .87), (.25, .27, .12), C("ffe39a"), 1, .7)); b, f, fl = cerisier(rng, 1.7); o.ps.append(b.bouge((s*3.6, 0, z - .2))); o.fs.append(f.bouge((s*3.6, 0, z - .2))); o.me.append(fl.bouge((s*3.6, 0, z - .2)))
    else:      # voilier échoué au loin
        b = barque(rng, 7.2, 2.9, C("d5563f")); b = b.bouge((.4, .2, z - .8), -.12, (1, 1.5, 1)); o.ps.append(b); o.ps.append(tube([(-.2, .6, z - .8), (-.1, 3.2, z - .9), (.25, 6.0, z - 1.1)], [.16, .13, .08], 8, None, C("a9794f"), True, 0, 1)); q = np.linspace(0, 1, 7); P = []; 
        for u in q: P += [(.0 + .2*u, 1.6 + 4.1*u, z - .85 - .2*u), (.05 + 2.7*(1 - u)**.8 + .2*u, 1.75 + 4.0*u, z - .55 + .35*np.sin(u*3))]
        j = np.arange(6)*2; o.mf.append(M(P, np.tile(nrm(V(.1, .4, 1)), (14, 1)), np.c_[np.where((np.arange(14)//2 % 2)[:, None] == 0, C("fff2dc"), C("f59a7a")), np.full(14, .5)], np.r_[np.c_[j, j+1, j+2], np.c_[j+1, j+3, j+2]]))
def petit(i, rng):
    """Petite touche au pied des obstacles : (liste, maillage)."""
    k = rng.random()
    if i == "verger":
        if k < .55: return "mf", touffette(rng, C("a5d65a"), C("4d9a45"))
        return "me", joint([fleur((rng.normal(0, .2), rng.uniform(.10, .2), rng.normal(0, .2)), (0, 1, .3), rng.uniform(.06, .1), rng, [C("fff6e8"), C("ffd257"), C("ff9cc0")][rng.integers(3)]) for _ in range(4)])
    if i == "ruines":
        from construire import fougere, champi
        if k < .7: return "mf", fougere(rng, rng.uniform(.36, .52), C("a2d552"), C("2f7d42"), 6)
        c = joint([champi(rng, rng.uniform(.07, .13), C("ffd98a")).bouge((rng.normal(0, .15), 0, rng.normal(0, .15))) for _ in range(3)]); c.W[:, 0] = .45; return "me", c
    if i == "canyon":
        if k < .5: return "mf", touffette(rng, C("e9cd74"), C("a87a3a"), 9)
        if k < .75: return "me", oursin(rng, rng.uniform(.11, .17))
        return "me", joint([pierre(rng, (r, r, r), OCRE[rng.integers(6)], 1, 6, 10, 0).bouge((rng.normal(0, .2), -.03, rng.normal(0, .2))) for r in rng.uniform(.07, .15, 3)])
    if i == "cendres":
        if k < .62: return "mf", jeunes(rng, rng.uniform(.34, .5), 4)
        return "me", joint([boule((rng.normal(0, .18), .03, rng.normal(0, .18)), (.07, .04, .06), BRAISE, 0, .9) for _ in range(3)] + [pierre(rng, (.12, .13, .1), NOIR, 1, 6, 10, 0).bouge((rng.normal(0, .2), -.03, rng.normal(0, .2)))])
    if k < .4: return "mf", touffette(rng, C("cfe07a"), C("6d9a4a"), 8)
    if k < .75: return "me", etoile(rng, rng.uniform(.15, .24), [C("ff8a5c"), C("ff6b81"), C("ffc25a")][rng.integers(3)])
    return "me", pierre(rng, (.16, .15, .13), C("fff0e2"), 1, 7, 8, 0)
def touffette(rng, haut, bas, n=7):
    o = []
    for k in range(n): a = k*2.4 + rng.random(); d = V(np.cos(a), 0, np.sin(a)); s = V(-np.sin(a), 0, np.cos(a)); L = rng.uniform(.26, .44); P = [s*-.03, s*.03, d*L*.35 + V(0, L*.62, 0) - s*.022, d*L*.35 + V(0, L*.62, 0) + s*.022, d*L*.85 + V(0, L*.86, 0)]; o.append(M(P, np.tile(nrm(V(0, 1, 0) + d*.3), (5, 1)), np.c_[np.array([bas, bas, (bas + haut)/2, (bas + haut)/2, haut]), np.full(5, rng.random())], [(0, 1, 2), (1, 3, 2), (2, 3, 4)]))
    return joint(o)
