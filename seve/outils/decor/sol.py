"""Sol peint : 4096×2560 px pour 48×30 m, plus une petite carte de masques (R herbe, V distance à l'eau, B chemin)."""
import os, tempfile
import numpy as np, skia, heapq
from scipy.ndimage import gaussian_filter as flou, zoom, distance_transform_edt as edt, map_coordinates
from scipy.spatial import Delaunay
from PIL import Image
import plans, champ as ch
from formes import M, bruit, ciel, nrm, V
from biomes import B
L, H, W_, H_ = 48, 30, 4096, 2560; K = W_ / L
def maillage(eau):
    """Grand sol plat, creusé sous l'eau, triangulé fin seulement sur les rives."""
    r = np.random.default_rng(1); p = [(x, z) for x in np.linspace(-36, 36, 19) for z in np.linspace(-25, 25, 13)]
    from skimage.measure import find_contours
    e = np.pad(flou(eau, 1.0), 12, mode="edge")
    for d, pas in ((.16, .34), (-.02, .24), (-.16, .24), (-.42, .4), (-.62, .7)):      # points alignés sur la rive : bord lisse
        for c in find_contours(e, d):
            q = np.c_[(c[:, 1] - 12 + .5)/8 - 20, (c[:, 0] - 12 + .5)/8 - 11]; l = np.r_[0, np.cumsum(np.hypot(*np.diff(q, axis=0).T))]
            if l[-1] < .8: continue
            t = np.arange(0, l[-1], pas); p += list(zip(np.interp(t, l, q[:, 0]), np.interp(t, l, q[:, 1])))
    y, x = np.nonzero(eau < -.8); p += [((a)/8 - 20, (b)/8 - 11) for a, b in zip(x[::37], y[::37])]; eau = flou(eau, 1.0)
    p = np.array(p); T = Delaunay(p).simplices; X = (p[:, 0] + 20)*8 - .5; Z = (p[:, 1] + 11)*8 - .5; f = lambda dx, dz: np.where((np.abs(p[:, 0]) < 21.6) & (np.abs(p[:, 1]) < 12.6), map_coordinates(eau, [Z + dz*8, X + dx*8], order=1, mode="nearest"), 9)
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
def peindre(i):
    b = B[i]; z = np.load(os.path.join(tempfile.gettempdir(), f"seve_{i}.npz")); rng = np.random.default_rng(3); q = 4; w, h = W_//q, H_//q; k = K/q
    y, x = np.mgrid[0:h, 0:w]; mx = (x + .5)/k - L/2; mz = (y + .5)/k - H/2; pt = np.stack([mx, mz], -1)
    lit = lambda a, pas, ex, ez, f=9.0: np.where((np.abs(mx) < ex) & (np.abs(mz) < ez), map_coordinates(a, [(mz + ez)*pas - .5, (mx + ex)*pas - .5], order=1, mode="nearest"), f)
    mur, eau = lit(z["mur"], 8, 20, 11, -1.0), lit(z["eau"], 8, 20, 11); c0 = chemins(i, z["mur"], z["eau"]); chm = lit(c0, 2, 28, 19, 0)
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
    if neige:
        for X, Z in semis(900, lambda X, Z: (val(eau, X, Z) > .3)): r = rng.uniform(.12, .4); tache(X + .03, Z + .05, r, (.70, .77, .90), .32, 10, .55); tache(X, Z, r, (.965, .975, 1), .6, 10, .55)
        for X, Z in semis(1600, hb): X0, Y0 = px(X, Z); cv.drawCircle(X0, Y0, rng.uniform(1.2, 2.2), P((1, 1, 1), .95))
    im = rgba[..., :3].astype(np.float32)/255
    # occlusion douce au pied des formes réelles
    a = ciel(z["H"], 72, 50, 16, np.c_[mx.ravel(), np.zeros(mx.size), mz.ravel()], dirs=16, portee=2.6, pts=7).reshape(h, w); a = flou(a, 1.6); a = np.clip(.40 + .66*a, 0, 1); a = np.asarray(Image.fromarray(a.astype(np.float32)).resize((W_, H_), Image.BICUBIC))[..., None]; te = np.array([.30, .26, .42]) if i != "givre" else np.array([.45, .52, .75]); im = im*a + im*te*(1 - a)*.55; im = im*b.get("fond_sol", .88)
    im = im*(1 + rng.normal(0, .011, (H_, W_, 1))); im = (np.clip(im, 0, 1)*255).astype(np.uint8); Image.fromarray(im).save(f"{plans.RACINE}/decor/{i}_sol.webp", quality=92, method=4)
    e = np.asarray(Image.fromarray(np.clip(eau, -4, 4).astype(np.float32)).resize((1024, 640))); t = np.asarray(Image.fromarray((terre).astype(np.float32)).resize((1024, 640))); hh = (1 - t)*(e > .5); mm = np.dstack([hh, np.clip(e/4 + .5, 0, 1), t]); Image.fromarray((mm*255).astype(np.uint8)).save(f"{plans.RACINE}/decor/{i}_masque.png")
