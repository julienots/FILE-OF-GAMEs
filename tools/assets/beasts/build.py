"""Chaîne commune : pièces sculptées -> maillage de jeu, atlas, cuisson, cartes alpha, glb."""
import numpy as np, time, os
from PIL import Image
from sculpt import *

class Part:
    def __init__(s, name, sc, res, tris, focus=None, disp=None, boost=1., place=None, cost=6., soft=None):
        """focus : [(centre, rayon, gain)] zones à garder fines ; disp(P,N,M,F,T,mats)->déplacement ; place : pose finale."""
        s.name, s.sc, s.res, s.tris, s.focus, s.disp, s.boost, s.place, s.cost, s.soft = name, sc, res, tris, focus or [], disp, boost, place, cost, soft

class Ctx: pass

def warp_of(focus):
    """Dilate l'espace autour des points d'intérêt pour y garder triangles et texels."""
    def w(v):
        q = v.copy()
        for c, r, g in focus:
            d = v - np.array(c); l = np.linalg.norm(d, axis=1, keepdims=True); q = q + d * (g - 1) * np.exp(-(l / r) ** 2)
        return q
    return w

def high(p, tm=.004, tb=.03):
    t = time.time(); v, f = mesh(p.sc, p.res); R = p.sc.arr()
    M, W, F, T = _attrs_all(R, v, len(p.sc.mats), len(p.sc.bones), tm, tb)
    if p.soft:                                   # fond les muscles sous le poil : (itérations, masque(P))
        m = p.soft[1](v)[:, None]; v = v + (smooth(v, f, p.soft[0], .7) - v) * m
    n = normals(v, f); F = smooth(v, f, 2, .5, F); F = F - n * (F * n).sum(1, keepdims=True); F /= np.linalg.norm(F, axis=1, keepdims=True) + 1e-9
    h = Ctx(); h.P0 = v.copy(); h.M = {m: M[:, i] for i, m in enumerate(p.sc.mats)}; h.W, h.F, h.T, h.f = W, F, T, f; h.hide = np.zeros(len(v)); h.v, h.n = v, n
    if hasattr(p.sc, 'hide'):
        from scipy.ndimage import map_coordinates
        O, lo, r = p.sc.hide; h.hide = smooth(v, f, 3, .6, ss(r * 1.6, r * .5, np.abs(map_coordinates(O, ((v - lo) / r).T, order=1, mode='nearest')))[:, None])[:, 0]
    if p.disp is not None:
        h.v, h.n = v, n; d = p.disp(h); v = v + n * d[:, None]; n = normals(v, f)
    # cavité : écart au lissé (>0 creux)
    s = smooth(v, f, 14, .6); h.cav = np.clip(((s - v) * n).sum(1) / (p.res * 1.2), -1, 1)
    s2 = smooth(v, f, 60, .7); h.cav2 = np.clip(((s2 - v) * n).sum(1) / (p.res * 4), -1, 1)
    h.v, h.n = v, n; print(f' {p.name}: dense {len(v)} pts, {len(f)} tris, {time.time()-t:.1f}s', flush=True); return h

from sculpt import _attrs
def _attrs_all(R, v, a, b, tm, tb): return _attrs(R, v, a, b, tm, tb)

def rot(ax, deg):
    a = np.radians(deg); c, s = np.cos(a), np.sin(a)
    return np.array({'x': [[1, 0, 0], [0, c, -s], [0, s, c]], 'y': [[c, 0, s], [0, 1, 0], [-s, 0, c]], 'z': [[c, -s, 0], [s, c, 0], [0, 0, 1]]}[ax])

class Place:
    """Pose finale (échelle, courbures) appliquée après la sculpture ; .n transforme les directions."""
    def __init__(s, fn): s.fn = fn
    def __call__(s, v): return s.fn(np.asarray(v, float))
    def n(s, v, d):
        q = s.fn(np.asarray(v, float) + np.asarray(d) * 1e-3) - s.fn(np.asarray(v, float)); return q / (np.linalg.norm(q, axis=1, keepdims=True) + 1e-12)

class Cards:
    """Cartes alpha : bandes de quads. uv en pixels de la zone cartes (0..1), poids d'os par rangée."""
    def __init__(s): s.v, s.n, s.uv, s.f, s.w, s.d, s.k = [], [], [], [], [], [], 0
    def strip(s, L, R, n, uv, w):
        """L,R : (m,3) bords gauche/droit ; n (m,3) ; uv=(u0,v0,u1,v1) v0 racine ; w (m, nb os) ou (nb os)"""
        L, R = np.array(L, float), np.array(R, float); m = len(L); n = np.broadcast_to(np.array(n, float), (m, 3)); w = np.broadcast_to(np.array(w, float), (m, np.shape(w)[-1]))
        t = np.linspace(0, 1, m); u0, v0, u1, v1 = uv; vv = v0 + (v1 - v0) * t
        s.v += [L, R]; s.n += [n, n]; s.uv += [np.c_[np.full(m, u0), vv], np.c_[np.full(m, u1), vv]]; s.w += [w, w]; c = (L + R) / 2; q = np.r_[0, np.cumsum(np.linalg.norm(np.diff(c, axis=0), axis=1))]; ph = (c[0].sum() * 7.3) % 1; s.d += [np.c_[q, np.full(m, ph)]] * 2
        for i in range(m - 1):
            a, b, c, d = s.k + i, s.k + i + 1, s.k + m + i, s.k + m + i + 1; s.f += [[a, c, b], [b, c, d]]
        s.k += 2 * m
    def done(s): return dict(v=np.vstack(s.v), n=np.vstack(s.n), uv=np.vstack(s.uv), w=np.vstack(s.w), uv2=np.vstack(s.d), f=np.array(s.f))

def assemble(name, parts, bones, shade, out, tex=1024, card_h=0., card_img=None, cards=None, aores=.02, aoreach=.3, ss_=2, tm=.004, tb=.03, far=None,
             nstrength=1., wmap=None, place=None, cost=6., soft=None):
    """card_h : hauteur (0..1) de l'atlas réservée aux cartes (bas). card_img(W,H) -> (rgba, nrm xy, rough). far : triangles du lointain."""
    t0 = time.time(); bi = {b[0]: i for i, b in enumerate(bones)}; low = []
    H = [high(p, tm, tb) for p in parts]; ao = AO([p.sc.vol for p in parts], aores); print(f' occlusion {time.time()-t0:.1f}s', flush=True)
    for p, h in zip(parts, H):
        h.part = p; w = warp_of(p.focus); t1 = time.time()
        vis = ao(h.P0, h.n, aoreach * 1.6) > .02; h.lf = h.f[vis[h.f].any(1)]; print(f'  faces cachées retirées : {1 - len(h.lf) / len(h.f):.0%}')
        v, f, i = simplify(h.v, h.lf, p.tris, w)
        # poids d'os dans l'ordre du squelette
        W = np.zeros((len(v), len(bones)))
        for j, b in enumerate(p.sc.bones):
            if b in bi: W[:, bi[b]] += h.W[i, j]
        if wmap is not None: W = wmap(p.name, v, W, bi)
        low.append([v, h.n[i], f, W, w(v) * p.boost])
        print(f' {p.name}: jeu {len(f)} tris {time.time()-t1:.1f}s', flush=True)
    def merge(low):
        k = 0; V, N, F, W, Q, I = [], [], [], [], [], []
        for q, (v, n, f, w, s) in enumerate(low): V.append(v); N.append(n); F.append(f + k); W.append(w); Q.append(s + np.array([3. * q, 0, 0])); I.append(np.full(len(v), q)); k += len(v)
        return map(np.concatenate, (V, N, F, W, Q, I))
    meshes = []; TW = tex * ss_; img = dict(a=np.zeros((TW, TW, 4)), n=np.zeros((TW, TW, 3)), o=np.zeros((TW, TW, 3))); img['n'][:] = (.5, .5, 1); img['o'][:] = (1, .7, 0)
    full = np.zeros((TW, TW), bool)
    fw = .25 if far else 0.
    def bake(low, rect, title):
        V, N, F, W, Q, I = merge(low); vm, ff, uv, nc = unwrap(V, F, Q, cost=cost, pad=4 if title == 'near' else 2, res=int(TW * (rect[2] - rect[0])))
        uv = np.c_[rect[0] + uv[:, 0] * (rect[2] - rect[0]), rect[1] + uv[:, 1] * (rect[3] - rect[1])]
        V, N, W, I = V[vm], N[vm], W[vm], I[vm]; T = tangents(V, N, uv, ff); fi = I[ff[:, 0]]
        print(f' {title}: {len(ff)} tris, {len(V)} pts, {nc} îlots', flush=True)
        for q, h in enumerate(H):
            s = Texels(V, N, T, uv, ff[fi == q], TW, TW)
            if not len(s.idx): continue
            s.link(h.v, h.n); c = Ctx(); c.s = s; c.name = h.part.name; c.P = s.get(h.v); c.P0 = s.get(h.P0); n = s.get(h.n); n /= np.linalg.norm(n, axis=1, keepdims=True) + 1e-9; c.N = n
            c.M = {m: s.get(x) for m, x in h.M.items()}; c.F = s.get(h.F); c.F /= np.linalg.norm(c.F, axis=1, keepdims=True) + 1e-9; c.T = s.get(h.T); c.cav, c.cav2, c.hide = s.get(h.cav), s.get(h.cav2), s.get(h.hide)
            c.bone = lambda b, h=h, s=s: s.get(h.W[:, h.part.sc.bones.index(b)]) if b in h.part.sc.bones else np.zeros(len(s.P))
            c.ao = ao(c.P0, n, aoreach); c.far = title == 'far'
            r = shade(c)   # dict rgb rough glow height(m) alpha
            nx, ny, nz = (n * s.T).sum(1), (n * s.B).sum(1), np.maximum((n * s.N).sum(1), .15)
            if r.get('height') is not None and title == 'near':
                dx, dy = s.grad_normal(r['height'], 1.); nx = nx + dx * nz; ny = ny + dy * nz
            nn = np.c_[nx * nstrength, ny * nstrength, nz]; nn /= np.linalg.norm(nn, axis=1, keepdims=True)
            sh = lambda k: img[k].reshape(-1, img[k].shape[2])
            sh('a')[s.idx] = np.c_[np.clip(r['rgb'], 0, 1), np.ones(len(s.idx))]; sh('n')[s.idx] = nn * .5 + .5
            sh('o')[s.idx] = np.c_[np.clip(c.ao * (1 - .35 * np.clip(c.cav, 0, 1)), 0, 1), np.clip(r['rough'], .04, 1), np.clip(r.get('glow', 0 * c.ao), 0, 1)]; full.ravel()[s.idx] = True
        P = V if place is None else place(V)
        return dict(v=P, n=N if place is None else place.n(V, N), t=T if place is None else np.c_[place.n(V, T[:, :3]), T[:, 3]], uv=uv, w=W, f=ff, v0=V)
    m = bake(low, (0, 0, 1, 1 - card_h), 'near')
    if far:
        fl = []
        tot = sum(len(l[2]) for l in low)
        for h, l in zip(H, low):
            v, f, i = simplify(h.v, h.lf, max(40, far * len(l[2]) / tot), warp_of([(c, r, 1 + (g - 1) * .6) for c, r, g in h.part.focus])); W = np.zeros((len(v), len(bones)))
            for j, b in enumerate(h.part.sc.bones):
                if b in bi: W[:, bi[b]] += h.W[i, j]
            if wmap is not None: W = wmap(h.part.name, v, W, bi)
            fl.append([v, h.n[i], f, W, v * h.part.boost])
        mf = bake(fl, (1 - fw, 1 - card_h, 1, 1), 'far')
    for k in ('a', 'n', 'o'): img[k] = dilate(img[k], full, 10)
    img['a'][:, :, 3] = 1
    if card_h:
        h = int(TW * card_h); w = int(TW * (1 - fw)); a, n, o = card_img(w, h); img['a'][TW - h:, :w] = a; img['n'][TW - h:, :w] = n; img['o'][TW - h:, :w] = o
    lo = lambda v: v.min(0); L = m['v0'].min(0) - .02; S = (m['v0'].max(0) + .02 - L)
    def pack(m, card=0.):
        j, w = top4(m['w']); c = np.c_[(m['v0'] - L) / S, np.full(len(m['v']), card)]; m.update(j=j, c=c); m['w'] = w; return m
    if cards is not None:
        cd = cards(H, bi).done(); uv = np.c_[cd['uv'][:, 0] * (1 - fw), 1 - card_h + cd['uv'][:, 1] * card_h]; T = tangents(cd['v'], cd['n'], uv, cd['f']); W = np.zeros((len(cd['v']), len(bones))); W[:, :cd['w'].shape[1]] = cd['w']
        P = cd['v'] if place is None else place(cd['v']); q = dict(v=P, n=cd['n'] if place is None else place.n(cd['v'], cd['n']), t=T, uv=uv, w=W, uv2=cd['uv2'], f=cd['f'], v0=np.clip(cd['v'], L, L + S)); q = pack(q, 1.); m = pack(m); m['uv2'] = np.zeros((len(m['v']), 2)); k = len(m['v'])
        m = {a: np.concatenate([m[a], q[a] + (k if a == 'f' else 0)]) for a in ('v', 'n', 't', 'uv', 'uv2', 'c', 'j', 'w', 'f')}; print(f' cartes: {len(q["f"])} tris')
    else: m = pack(m)
    ms = [(name, m)] + ([(name + '_far', pack(mf))] if far else [])
    if place is not None: bones = [(n, q, tuple(place(np.array([p], float))[0])) for n, q, p in bones]
    write_glb(f'{out}/{name}.glb', bones, ms)
    # réduction : moyenne ; l'alpha garde sa couverture
    def down(I): return I.reshape(tex, ss_, tex, ss_, -1).mean((1, 3))
    a = img['a']; al = a[:, :, 3:]; rgb = down(a[:, :, :3] * np.maximum(al, 1e-3)) / np.maximum(down(np.maximum(al, 1e-3)), 1e-4)
    save = lambda I, s: Image.fromarray((np.clip(I, 0, 1) * 255 + .5).astype(np.uint8)).save(f'{out}/{name}_{s}.png')
    if card_h: save(np.dstack([rgb, down(al)]), 'albedo')
    else: save(rgb, 'albedo')
    n = down(img['n']) * 2 - 1; n /= np.linalg.norm(n, axis=2, keepdims=True) + 1e-9; save(n * .5 + .5, 'normal'); save(down(img['o']), 'orm')
    print(f'{name}: {len(m["f"])} tris, {len(m["v"])} pts, lointain {len(mf["f"]) if far else 0}, {time.time()-t0:.0f}s', flush=True)
    return m
