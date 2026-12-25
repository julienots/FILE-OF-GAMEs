"""Sol peint : dessiné en 4096×2560 px pour 48×30 m, livré en 2784×1600 px pour les 43×26 m utiles, plus une petite carte de masques (R herbe, V distance à l'eau, B chemin)."""
import os, tempfile
import numpy as np, skia, heapq
from scipy.ndimage import gaussian_filter as flou, zoom, distance_transform_edt as edt, map_coordinates
from scipy.spatial import Delaunay
from PIL import Image
import plans, champ as ch
from formes import M, bruit, ciel, nrm, V
from biomes import B
L, H, W_, H_ = 48, 30, 4096, 2560; K = W_ / L
UTILE = (43, 26); LIVRE = (2784, 1600)      # étendue livrée (m), même valeur dans arene.gd ; 65 px/m, 2,97 Mo en ETC2 avec mipmaps
def large(e, i):
    """Distance à l'eau étendue à 72×50 m (8 px/m). Autour du lagon, la mer."""
    q = np.pad(e, ((112, 112), (128, 128)), mode="edge"); y, x = np.mgrid[0:400, 0:576]; X = (x + .5)/8 - 36; Z = (y + .5)/8 - 25; d = np.maximum(np.abs(X) - 20, np.abs(Z) - 11)
    if B[i].get("mer"): return np.minimum(np.where(d > 0, np.minimum(q, 2.1 + .55*bruit(np.stack([X, Z], -1), .5, 31) - d), q), 9)
    return np.where(d > 1.5, 9, q)
def maillage(E):
    """Grand sol plat, creusé sous l'eau, triangulé fin seulement sur les rives. E : champ large()."""
    p = [(x, z) for x in np.linspace(-36, 36, 19) for z in np.linspace(-25, 25, 13)]; mer = (E < -1).mean() > .25
    from skimage.measure import find_contours
    e = flou(E, 1.0)
    for d, pas in ((.16, .50), (-.02, .32), (-.20, .40), (-.60, .9)):      # points alignés sur la rive : bord lisse
        for c in find_contours(e, d):
            q = np.c_[(c[:, 1] + .5)/8 - 36, (c[:, 0] + .5)/8 - 25]; l = np.r_[0, np.cumsum(np.hypot(*np.diff(q, axis=0).T))]
            if l[-1] < .8: continue
            t = np.arange(0, l[-1], pas*(1.5 if mer else 1)); p += list(zip(np.interp(t, l, q[:, 0]), np.interp(t, l, q[:, 1])))
    y, x = np.nonzero(E < -.8); k = 900 if mer else 37; p += [(a/8 - 36, b/8 - 25) for a, b in zip(x[::k], y[::k])]
    p = np.array(p); T = Delaunay(p).simplices; X = (p[:, 0] + 36)*8 - .5; Z = (p[:, 1] + 25)*8 - .5; f = lambda dx, dz: map_coordinates(e, [Z + dz*8, X + dx*8], order=1, mode="nearest")
    h = lambda d: -.62*np.clip((-d + .08)/.55, 0, 1)**.8; y = h(f(0, 0)); gx = (h(f(.12, 0)) - h(f(-.12, 0)))/.24; gz = (h(f(0, .12)) - h(f(0, -.12)))/.24
    return M(np.c_[p[:, 0], y, p[:, 1]], np.c_[-gx, np.ones(len(p)), -gz], (1, 1, 1), T, p)
def chemins(i, mur, eau):
    """Sentiers : plus courts chemins qui évitent les bords, entre bases, source et cosses."""
    g = ch.groupes(i); d = np.minimum(mur, eau)[2::4, 2::4]; h, w = d.shape; cout = 1 + 5*np.clip(1.5 - d, 0, 2)**2 + 1.6*(bruit(np.stack(np.mgrid[0:h, 0:w], -1)/2., .5, 3) + 1); cout[d < .15] = 60
    m = np.zeros((h, w)); s = lambda p: (int(np.clip((p[1] + 11)*2, 0, h-1)), int(np.clip((p[0] + 20)*2, 0, w-1)))
    A, S = g["arbres"][0], g["source"]; paires = [(A, S)] + [(A, c) for c in g["cosses"] if c[0] < 0] + [(c, S) for c in g["cosses"] if c[0] < 0] + [(A, e) for e in g["entrees"] if e[0] <= 0]
    for a, b in paires:
        a, b = s(a), s(b); D = np.full((h, w), 1e9); D[a] = 0; P = {}; q = [(0, a)]
        while q:
            c, u = heapq.heappop(q)
            if u == b: break
            if c > D[u]: continue
            for dy in (-1, 0, 1):
                for dx in (-1, 0, 1):
                    v = (u[0]+dy, u[1]+dx)
                    if (dy or dx) and 0 <= v[0] < h and 0 <= v[1] < w and (k := c + cout[v]*(1.41 if dy and dx else 1)) < D[v]: D[v] = k; P[v] = u; heapq.heappush(q, (k, v))
        u = b
        while u in P: m[u] = 1; u = P[u]
    m = np.maximum(m, m[:, ::-1]); m = np.pad(m, 16); return flou(np.minimum(1, flou(m, 1.15)*3.2), .8)       # 2 px/m, marge 8 m
def trait(c, pts, p):
    q = skia.Path(); q.moveTo(*c["px"](*pts[0]))
    for a, b in zip(pts[1:], pts[2:] + [pts[-1]]): m = ((a[0]+b[0])/2, (a[1]+b[1])/2); q.quadTo(*c["px"](*a), *c["px"](*m))
    c["cv"].drawPath(q, p)
def peint_petales(c):
    """Pétales roses, en nappes au pied des arbres."""
    r, P, cv, val = c["rng"], c["P"], c["cv"], c["val"]; f = c["b"]["fleurs"]
    for X, Z in c["semis"](900, lambda X, Z: c["hb"](X, Z) & (bruit(np.c_[X, Z], .9, 9) > .2)):
        q = r.uniform(.03, .05)*K; X0, Y0 = c["px"](X, Z)
        for u in range(5): cv.drawCircle(X0 + np.cos(u*1.2566)*q*.62, Y0 + np.sin(u*1.2566)*q*.5, q*.46, P((1, .98, .94), .95))
        cv.drawCircle(X0, Y0, q*.3, P((.97, .76, .3)))
    d = lambda X, Z: (val(c["eau"], X, Z) > .1) & (r.random(len(X)) < .12 + .75*np.exp(-((val(c["mur"], X, Z) - .5)/1.0)**2)*(val(c["mur"], X, Z) > -.4) + .35*(bruit(np.c_[X, Z], .6, 14) > .45))
    for X, Z in c["semis"](15000, d):
        q = r.uniform(.035, .07)*K; X0, Y0 = c["px"](X, Z); a = r.random()*360; k = np.array(f[r.integers(3)])*r.uniform(.94, 1.02); cv.save(); cv.translate(X0, Y0); cv.rotate(a); cv.scale(1, .62); cv.drawCircle(1.6, 2.4, q, P((.35, .2, .25), .20)); cv.drawCircle(0, 0, q, P(k, .95)); cv.restore()
def peint_dalles(c):
    """Pavage du temple : dalles usées, fissures, mousse dans les joints, taches de soleil."""
    r, P, cv, val = c["rng"], c["P"], c["cv"], c["val"]; te = c["terre"]; D = np.array(c["b"]["terre"]); mo = np.array(c["b"]["sol"][1])*.92
    for v, z in enumerate(np.arange(-11, 11, .94)):
        x = -20.4 + (v % 2)*.55
        while x < 20:
            w = r.choice([.95, 1.2, 1.55]); cx, cz = x + w/2, z + .47; x += w; k = val(te, np.array([cx, cx - w*.42, cx + w*.42, cx, cx]), np.array([cz, cz, cz, cz - .4, cz + .4])); e = val(c["eau"], np.array([cx]), np.array([cz]))[0]
            if e < .75 or not (k[0] > .5 and k.min() > .25 or (r.random() < .10 and val(c["mur"], np.array([cx]), np.array([cz]))[0] > .4)): continue
            j = lambda: r.normal(0, .028); g = .045; q = [(cx - w/2 + g + j(), cz - .47 + g + j()), (cx + w/2 - g + j(), cz - .47 + g + j()), (cx + w/2 - g + j(), cz + .47 - g + j()), (cx - w/2 + g + j(), cz + .47 - g + j())]; co = D[r.integers(3)]*r.uniform(.94, 1.09)
            def forme(dx=0, dz=0, s=1.0):
                p = skia.Path(); n = 4; Q = [((a - cx)*s + cx + dx, (b - cz)*s + cz + dz) for a, b in q]
                for u in range(n):
                    A, B_, C_ = Q[u-1], Q[u], Q[(u+1) % n]; h = lambda M_, N_, t: (N_[0] + (M_[0]-N_[0])*t, N_[1] + (M_[1]-N_[1])*t); a = h(A, B_, .16); b = h(C_, B_, .16)
                    (p.moveTo if u == 0 else p.lineTo)(*c["px"](*a)); p.quadTo(*c["px"](*B_), *c["px"](*b))
                p.close(); return p
            cv.drawPath(forme(.0, .035), P(D[0]*.42, .62)); cv.drawPath(forme(), P(co)); cv.drawPath(forme(-.012, -.016, .965), P(np.minimum(co*1.09, 1), .55)); cv.drawPath(forme(.008, .012, .945), P(co*.985))
            if r.random() < .34:
                a = r.uniform(0, 6.28); L0 = [(cx + np.cos(a)*w*.46, cz + np.sin(a)*.4)]
                for _ in range(4): L0.append((L0[-1][0] - np.cos(a + r.normal(0, .7))*w*.23, L0[-1][1] - np.sin(a + r.normal(0, .7))*.2))
                trait(c, [(u + .012, w_ + .016) for u, w_ in L0], P(np.minimum(co*1.2, 1), .5, 2.0)); trait(c, L0, P(co*.52, .85, 2.8))
            for _ in range(r.integers(0, 5)): u = r.integers(4); s = r.random(); X = q[u][0] + (q[(u+1) % 4][0] - q[u][0])*s; Z = q[u][1] + (q[(u+1) % 4][1] - q[u][1])*s; c["tache"](X, Z, r.uniform(.03, .10), mo*r.uniform(.92, 1.15), .8, 7, .8)
    for X, Z in c["semis"](150, lambda X, Z: (val(c["mur"], X, Z) > .3) & (val(c["eau"], X, Z) > .6) & (bruit(np.c_[X, Z], .5, 44) > .0)):
        c["tache"](X, Z, r.uniform(.25, .8), (1, .95, .62), .10, 11, .8); c["tache"](X, Z, r.uniform(.15, .45), (1, .96, .7), .10, 10, .8)
    for X, Z in c["semis"](1300, c["hb"]): c["tache"](X, Z, r.uniform(.05, .11), np.array(c["b"]["brin"][r.integers(2)])*r.uniform(.9, 1.1), .7, 5, .6)
def rides(c, n, cond, clair, sombre, l=(.5, 1.3)):
    r = c["rng"]
    for X, Z in c["semis"](n, cond):
        L_ = r.uniform(*l); a = r.normal(.12, .16); k = [(X + (u - .5)*L_, Z + (u - .5)*L_*a + .045*np.sin(u*6.28 + X)) for u in np.linspace(0, 1, 6)]; trait(c, [(x, z + .028) for x, z in k], c["P"](sombre, .30, 3.4)); trait(c, k, c["P"](clair, .42, 3.4))
def peint_craquelures(c):
    """Sable ridé par le vent, plaques d'argile craquelée, cailloux."""
    from scipy.spatial import Voronoi
    r, P, val = c["rng"], c["P"], c["val"]; S = np.array(c["b"]["sol"]); hors = lambda X, Z: (val(c["terre"], X, Z) < .4) & (val(c["mur"], X, Z) > .1) & (bruit(np.c_[X, Z], .35, 21) < .35)
    rides(c, 2300, hors, S[2]*1.07, S[1]*.84)
    p = r.uniform((-23, -14), (23, 14), (2600, 2)); v = Voronoi(p); f = lambda q: bruit(np.array([q]), .35, 21)[0] > .30
    for a, b in v.ridge_vertices:
        if a < 0 or b < 0: continue
        A, B_ = v.vertices[a], v.vertices[b]; m = (A + B_)/2
        if abs(m[0]) > 21 or abs(m[1]) > 12 or np.hypot(*(A - B_)) > 1.2 or not f(m) or val(c["mur"], m[:1], m[1:])[0] < .05: continue
        w = r.uniform(2.2, 4.4); q = [tuple(A), tuple(m + r.normal(0, .03, 2)), tuple(B_)]; trait(c, [(x + .018, z + .026) for x, z in q], P(S[2]*1.08, .6, w)); trait(c, q, P(S[1]*.60, .75, w))
    for X, Z in c["semis"](1500, lambda X, Z: val(c["mur"], X, Z) > .0): q = r.uniform(.025, .09); k = np.array([(.77, .47, .35), (.92, .74, .55), (.70, .42, .33)])[r.integers(3)]; c["tache"](X + .016, Z + .024, q*1.1, S[1]*.45, .45, 7, .8); c["tache"](X, Z, q, k*r.uniform(.95, 1.15), 1, 7, .8)
def peint_braises(c):
    """Cendre en traînées, charbons, fentes rougeoyantes près de la lave, premières pousses."""
    r, P, val, px, cv = c["rng"], c["P"], c["val"], c["px"], c["cv"]
    for X, Z in c["semis"](650, lambda X, Z: val(c["eau"], X, Z) > .5): c["tache"](X, Z, r.uniform(.15, .55), (.86, .82, .82), .16, 10, .5)
    for X, Z in c["semis"](2600, lambda X, Z: (val(c["eau"], X, Z) > .3) & (val(c["mur"], X, Z) > 0)): q = r.uniform(.02, .07); c["tache"](X, Z, q, np.array((.20, .17, .21))*r.uniform(.8, 1.5), .9, 6, .8)
    g = lambda x, z: val(c["eau"], np.array([x]), np.array([z]))[0]
    def fente(X, Z, a, n, w):
        k = [(X, Z)]
        for _ in range(n): a += r.normal(0, .55); q = r.uniform(.10, .24); k.append((k[-1][0] + np.cos(a)*q, k[-1][1] + np.sin(a)*q))
        for co, al, la in (((.20, .12, .14), .8, 7), ((.92, .28, .07), .95, 3.6), ((1, .72, .24), 1, 1.5)):
            for u in range(n): cv.drawLine(*px(*k[u]), *px(*k[u+1]), P(co, al, la*w*(1 - .75*u/n)))
        if n > 5: u = n//2; fente(*k[u], a + r.choice([-1, 1])*.9, n//2, w*.7)
    for X, Z in c["semis"](2400, lambda X, Z: (val(c["eau"], X, Z) > .02) & (val(c["eau"], X, Z) < .16)):
        if r.random() > .5: continue
        t = np.linspace(0, 6.28, 13); a = t[np.argmax([g(X + np.cos(q)*.4, Z + np.sin(q)*.4) for q in t])]; fente(X, Z, a, r.integers(4, 10), r.uniform(.8, 1.5))
    for X, Z in c["semis"](1500, lambda X, Z: c["hb"](X, Z) & (val(c["eau"], X, Z) > 1.2) & (bruit(np.c_[X, Z], .8, 17) > .1)):
        X0, Y0 = px(X, Z); q = r.uniform(5, 10); g_ = np.array((.60, .82, .30))*r.uniform(.85, 1.12)
        for s in (-1, 1): p = skia.Path(); p.moveTo(X0, Y0); p.quadTo(X0 + s*q*.3, Y0 - q*1.1, X0 + s*q, Y0 - q*.9); p.quadTo(X0 + s*q*.9, Y0 - q*.1, X0, Y0); cv.drawPath(p, P(g_ if s > 0 else g_*.82))
def peint_coquillages(c):
    """Sable ridé, sable mouillé, petits coquillages et étoiles de mer."""
    r, P, val, px, cv = c["rng"], c["P"], c["val"], c["px"], c["cv"]; S = np.array(c["b"]["sol"])
    rides(c, 2600, lambda X, Z: (val(c["eau"], X, Z) > .75) & (val(c["terre"], X, Z) < .5) & (val(c["mur"], X, Z) > 0), S[2]*1.03, S[1]*.86)
    for X, Z in c["semis"](520, lambda X, Z: (val(c["eau"], X, Z) > .22) & (val(c["mur"], X, Z) > .1)):
        X0, Y0 = px(X, Z); q = r.uniform(5, 11); k = np.array([(1, .95, .88), (1, .72, .62), (.98, .82, .60), (.93, .70, .80)][r.integers(4)]); cv.save(); cv.translate(X0, Y0); cv.rotate(r.random()*360)
        for dx, co, al in ((2, (.45, .32, .2), .35), (0, k, 1)):
            p = skia.Path(); p.moveTo(dx, q*.8 + dx); p.lineTo(-q + dx, -q*.1 + dx)
            for u in range(5): x0 = -q + 2*q*u/5; p.quadTo(x0 + q*.2 + dx, -q*(1.1 + .25*np.sin((u + .5)*.628)) + dx, x0 + q*.4 + dx, -q*(.1 + .55*np.sin((u + 1)*.628)) + dx)
            p.close(); cv.drawPath(p, P(co, al))
        for u in (-.5, 0, .5): cv.drawLine(0, q*.7, u*q*1.1, -q*.5, P(k*.72, .8, 1.3))
        cv.restore()
    for X, Z in c["semis"](70, lambda X, Z: (val(c["eau"], X, Z) > .3) & (val(c["mur"], X, Z) > .3)):
        X0, Y0 = px(X, Z); q = r.uniform(12, 20); a0 = r.random()*6; k = np.array([(1, .55, .36), (1, .45, .50), (1, .76, .38)][r.integers(3)])
        for d, co, al in ((3, (.4, .28, .2), .35), (0, k, 1), (0, np.minimum(k*1.16, 1), .8)):
            s = .6 if al == .8 else 1; p = skia.Path(); Q = [(X0 + d + np.cos(a0 + u*.6283)*q*s*(1 if u % 2 == 0 else .42), Y0 + d + np.sin(a0 + u*.6283)*q*s*(1 if u % 2 == 0 else .42)) for u in range(10)]; m = [((Q[u][0] + Q[u-1][0])/2, (Q[u][1] + Q[u-1][1])/2) for u in range(10)]; p.moveTo(*m[0])
            for u in range(10): p.quadTo(*Q[u], *m[(u + 1) % 10])
            p.close(); cv.drawPath(p, P(co, al))
def peindre(i):
    b = B[i]; z = np.load(os.path.join(tempfile.gettempdir(), f"seve_{i}.npz")); rng = np.random.default_rng(3); q = 4; w, h = W_//q, H_//q; k = K/q
    y, x = np.mgrid[0:h, 0:w]; mx = (x + .5)/k - L/2; mz = (y + .5)/k - H/2; pt = np.stack([mx, mz], -1)
    lit = lambda a, pas, ex, ez, f=9.0: np.where((np.abs(mx) < ex) & (np.abs(mz) < ez), map_coordinates(a, [(mz + ez)*pas - .5, (mx + ex)*pas - .5], order=1, mode="nearest"), f)
    mur, eau = lit(z["mur"], 8, 20, 11, -1.0), map_coordinates(z["vue"], [(mz + 25)*8 - .5, (mx + 36)*8 - .5], order=1, mode="nearest"); c0 = chemins(i, z["mur"], z["eau"]); chm = lit(c0, 2, 28, 19, 0)
    dehors = np.maximum(np.abs(mx) - 20, np.abs(mz) - 11); n1, n2, n3 = bruit(pt, .55, 1), bruit(pt, 1.6, 2), bruit(pt, 4.5, 4); g = ch.groupes(i)
    for a in g["arbres"] + [g["source"]]: r = np.hypot(mx - a[0], mz - a[1]); chm = np.maximum(chm, np.clip((3.1 - r)*.9, 0, 1)*.9)
    t = chm + .16*n2 + .10*n3 - .12*(mur < .15); terre = np.clip((t - .46)/.045, 0, 1); terre[dehors > -.1] = 0; s = lambda e, a, l=.12: np.clip((e - a)/l, 0, 1)[..., None]
    A, C, D = (np.array(v) for v in b["sol"]); herbe = A + (C - A)*s(n1 + .35*n2, .12) + (D - A)*s(-n1 + .35*n3, .3) ; tA, tC, tD = (np.array(v) for v in b["terre"]); ter = tA + (tC - tA)*s(n2 + .3*n3, .2) + (tD - tA)*s(-n2 + .3*n1, .35)
    bordt = np.exp(-((t - .52)/.05)**2)*(t > .46); ter = ter*(1 - .14*np.exp(-np.maximum(t - .46, 0)/.05))[..., None]; herbe = herbe*(1 + .07*np.exp(-np.maximum(.46 - t, 0)/.05))[..., None]; im = herbe*(1 - terre[..., None]) + ter*terre[..., None]
    r = np.clip((.55 + .16*n2 - eau)/.12, 0, 1)[..., None]; im = im*(1 - r) + np.array(b["rive"])*(1 + .06*n3[..., None])*r; r = np.clip((.02 - eau)/.2, 0, 1)[..., None]; im = im*(1 - .45*r)
    sb = np.clip((dehors + .55 + .3*n2)/.6, 0, 1)[..., None]; im = im*(1 - sb) + np.array(b["sousbois"])*(1 + .12*n2[..., None])*sb
    im = np.clip(im, 0, 1); im = np.asarray(Image.fromarray((im*255).astype(np.uint8)).resize((W_, H_), Image.BICUBIC)); rgba = np.dstack([im, np.full((H_, W_), 255, np.uint8)]).copy()
    su = skia.Surface(rgba); cv = su.getCanvas(); px = lambda X, Z: ((X + L/2)*K, (Z + H/2)*K); P = lambda c, a=1.0, sw=0: skia.Paint(Color4f=skia.Color4f(*[float(np.clip(v, 0, 1)) for v in c], a), AntiAlias=True, **({"Style": skia.Paint.kStroke_Style, "StrokeWidth": sw, "StrokeCap": skia.Paint.kRound_Cap} if sw else {}))
    val = lambda a, X, Z: a[np.clip(((Z + H/2)*k).astype(int), 0, h-1), np.clip(((X + L/2)*k).astype(int), 0, w-1)]
    def semis(n, cond): X = rng.uniform(-L/2, L/2, n); Z = rng.uniform(-H/2, H/2, n); o = cond(X, Z); return np.c_[X, Z][o]
    hb = lambda X, Z: (val(terre, X, Z) < .5) & (val(eau, X, Z) > .62) & (val(dehors, X, Z) < .4); bh, bb = map(np.array, b["brin"])
    neige = b.get("neige", 0)
    # brins peints, par petites touffes
    for X, Z in semis(9000 if not neige else 2500, hb):
        c = bh if rng.random() < .55 else bb; X0, Y0 = px(X, Z); a = .5 if not neige else .4
        for u in range(rng.integers(3, 6)): d = (u - 2)*.32 + rng.normal(0, .12); l = rng.uniform(9, 19); p = skia.Path(); xx = X0 + (u - 2)*3.6; p.moveTo(xx - 2, Y0); p.quadTo(xx - 1 + d*l*.4, Y0 - l*.6, xx + d*l, Y0 - l); p.quadTo(xx + 2.4 + d*l*.4, Y0 - l*.5, xx + 2.2, Y0); p.close(); cv.drawPath(p, P(c*rng.uniform(.94, 1.06), a))
    def tache(X, Z, r, c, a=1, n=9, e=1.0):
        p = skia.Path(); X0, Y0 = px(X, Z); an = np.linspace(0, 2*np.pi, n, endpoint=False) + rng.random(); R = r*K*rng.uniform(.8, 1.12, n); Q = np.c_[X0 + np.cos(an)*R, Y0 + np.sin(an)*R*e]; m = (Q + np.roll(Q, -1, 0))/2; p.moveTo(*map(float, m[-1]))
        for u in range(n): p.quadTo(float(Q[u, 0]), float(Q[u, 1]), float(m[u, 0]), float(m[u, 1]))
        p.close(); cv.drawPath(p, P(c, a))
    # cailloux des chemins
    for X, Z in semis(5200, lambda X, Z: (val(terre, X, Z) > .6) & (val(eau, X, Z) > .3)):
        r = rng.uniform(.018, .06)**1; c = np.array(b["terre"][rng.integers(3)]); tache(X + .012, Z + .018, r*1.08, c*.68, .55, 7, .8); tache(X, Z, r, c*rng.uniform(.98, 1.16), 1, 7, .78)
    if i in ("clairiere", "chene"):
        for X, Z in semis(1500, lambda X, Z: hb(X, Z) & (bruit(np.c_[X, Z], .9, 9) > .25)):
            r = rng.uniform(.032, .055); c = np.array(b["fleurs"][rng.integers(3)]); X0, Y0 = px(X, Z)
            for u in range(5): cv.drawCircle(X0 + np.cos(u*1.2566)*r*K*.62, Y0 + np.sin(u*1.2566)*r*K*.5, r*K*.46, P(c*.96, .92))
            cv.drawCircle(X0, Y0, r*K*.3, P((.96, .74, .28)))
    if i == "automne":
        for X, Z in semis(4200, lambda X, Z: (val(eau, X, Z) > .2) & (val(dehors, X, Z) < 3)):
            r = rng.uniform(.06, .12)*K; an = rng.random()*360; X0, Y0 = px(X, Z); c = np.array(b["fleurs"][rng.integers(3)])*rng.uniform(.8, 1.02); p = skia.Path(); p.moveTo(-r, 0); p.quadTo(-r*.2, -r*.75, r, 0); p.quadTo(-r*.2, r*.75, -r, 0); cv.save(); cv.translate(X0 + 2, Y0 + 3); cv.rotate(an); cv.drawPath(p, P((.25, .12, .08), .28)); cv.restore(); cv.save(); cv.translate(X0, Y0); cv.rotate(an); cv.drawPath(p, P(c, .95)); cv.drawLine(-r*1.2, 0, r*.7, 0, P(c*.68, .8, 1.6)); cv.restore()
    if i == "marais":
        for X, Z in semis(420, lambda X, Z: hb(X, Z)): c = np.array(b["fleurs"][rng.integers(3)]); X0, Y0 = px(X, Z); cv.drawCircle(X0, Y0, 13, P(c, .16)); cv.drawCircle(X0, Y0, 6, P(c, .3)); cv.drawCircle(X0, Y0, 2.6, P(c*.5 + .5, 1))
        for X, Z in semis(260, lambda X, Z: (val(terre, X, Z) > .6) & (val(mur, X, Z) > .5)): tache(X, Z, rng.uniform(.12, .3), np.array(b["rive"])*.72, .5, 9, .6)
    peint = globals().get("peint_" + b["semis"])
    if peint: peint(dict(cv=cv, px=px, P=P, val=val, semis=semis, tache=tache, hb=hb, rng=rng, b=b, terre=terre, eau=eau, mur=mur, dehors=dehors, i=i))
    import json      # marque discrète là où retombent les champignons-ressorts : terre tassée et cercle de cailloux
    for r_ in json.load(open(f"{plans.RACINE}/data/arenes/{i}.json")).get("ressorts", []):
        X, Z = r_["vers"]; c = np.array(b["terre"][2]); tache(X, Z, .62, c*.95, .34, 12, .9); tache(X, Z, .44, c*1.05, .34, 12, .9)
        for a in np.arange(11)*.5712 + rng.random(): q = .60 + rng.normal(0, .03); r = rng.uniform(.045, .075); tache(X + np.cos(a)*q + .014, Z + np.sin(a)*q*.94 + .02, r*1.1, c*.55, .5, 7, .8); tache(X + np.cos(a)*q, Z + np.sin(a)*q*.94, r, np.clip(c*rng.uniform(1.0, 1.14), 0, 1), 1, 7, .8)
    if neige:
        for X, Z in semis(900, lambda X, Z: (val(eau, X, Z) > .3)): r = rng.uniform(.12, .4); tache(X + .03, Z + .05, r, (.70, .77, .90), .32, 10, .55); tache(X, Z, r, (.965, .975, 1), .6, 10, .55)
        for X, Z in semis(1600, hb): X0, Y0 = px(X, Z); cv.drawCircle(X0, Y0, rng.uniform(1.2, 2.2), P((1, 1, 1), .95))
    im = rgba[..., :3].astype(np.float32)/255
    # occlusion douce au pied des formes réelles
    a = ciel(z["H"], 72, 50, 16, np.c_[mx.ravel(), np.zeros(mx.size), mz.ravel()], dirs=16, portee=2.6, pts=7).reshape(h, w); a = flou(a, 1.6); a = np.clip(.40 + .66*a, 0, 1); a = np.asarray(Image.fromarray(a.astype(np.float32)).resize((W_, H_), Image.BICUBIC))[..., None]; te = np.array([.30, .26, .42]) if i != "givre" else np.array([.45, .52, .75]); im = im*a + im*te*(1 - a)*.55; im = im*b.get("fond_sol", .88)
    im = im*(1 + rng.normal(0, .011, (H_, W_, 1))); im = (np.clip(im, 0, 1)*255).astype(np.uint8); u, v = round((L - UTILE[0])/2*K), round((H - UTILE[1])/2*K); Image.fromarray(im[v:H_-v, u:W_-u]).resize(LIVRE, Image.LANCZOS).save(f"{plans.RACINE}/decor/{i}_sol.webp", quality=92, method=4)
    e = np.asarray(Image.fromarray(np.clip(eau, -4, 4).astype(np.float32)).resize((1024, 640))); t = np.asarray(Image.fromarray((terre).astype(np.float32)).resize((1024, 640))); hh = (1 - t)*(e > .5); mm = np.dstack([hh, np.clip(e/4 + .5, 0, 1), t]); Image.fromarray((mm*255).astype(np.uint8)).save(f"{plans.RACINE}/decor/{i}_masque.png")
