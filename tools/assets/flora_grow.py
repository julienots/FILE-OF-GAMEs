"""Arbres nus générés (chêne, bouleau, arbres morts tordus) : squelette de branches puis tubes texturés d'écorce scannée."""
import math
import numpy as np


def rot(v, ax, a):
    ax = ax / np.linalg.norm(ax); return v * math.cos(a) + np.cross(ax, v) * math.sin(a) + ax * (ax @ v) * (1 - math.cos(a))


def perp(v):
    p = np.cross(v, [0, 1, 0] if abs(v[1]) < .9 else [1, 0, 0]); return p / np.linalg.norm(p)


def limb(g, p, d, ln, r0, r1, n, wander, up, kink=0.0, curl=0.0):
    """Branche : points et rayons. wander = déviation par segment (rad), up = attirance vers le ciel (ou le sol si négatif)."""
    d = np.array(d, float); d /= np.linalg.norm(d); P = [np.array(p, float)]; axr = perp(d)
    for i in range(n):
        ax = rot(perp(d), d, g.uniform(0, 2 * math.pi)); d = rot(d, ax, g.normal(0, wander))
        if curl: d = rot(d, axr, curl)
        if kink and g.random() < kink: d = rot(d, rot(perp(d), d, g.uniform(0, 6.28)), g.uniform(.5, 1.0))
        d = d + np.array([0, up, 0]); d /= np.linalg.norm(d); P.append(P[-1] + d * ln / n)
    t = np.linspace(0, 1, n + 1); return np.array(P), r0 + (r1 - r0) * t ** .8


def at(P, R, t):
    x = t * (len(P) - 1); i = min(int(x), len(P) - 2); f = x - i
    d = P[i + 1] - P[i]; return P[i] * (1 - f) + P[i + 1] * f, d / np.linalg.norm(d), R[i] * (1 - f) + R[i + 1] * f


def sprout(g, out, P, R, lvl, spec, parent_len):
    """spec[lvl] = (nombre, t0, t1, longueur relative, angle, wander, up, kink, segments)."""
    if lvl >= len(spec): return
    cnt, t0, t1, rl, ang, wd, up, kk, seg = spec[lvl]; phi = g.uniform(0, 6.28)
    cnt = max(1, int(round(cnt * g.uniform(.8, 1.2))))
    for k in range(cnt):
        t = t0 + (t1 - t0) * (k + g.uniform(.1, .9)) / cnt; p, d, r = at(P, R, t); phi += 2.4 + g.normal(0, .5)
        nd = rot(d, rot(perp(d), d, phi), ang * g.uniform(.7, 1.25)); ln = parent_len * rl * (1.15 - .6 * t) * g.uniform(.7, 1.25)
        r0 = max(min(r * .72, ln * .035 + .004), .003); Q, S = limb(g, p, nd, ln, r0, max(r0 * .22, .0016), seg, wd, up, kk)
        out.append((lvl, Q, S, ln, len(out))); sprout(g, out, Q, S, lvl + 1, spec, ln)


def dead_tree(seed, kind=0):
    """Arbre mort tordu. kind 0 : crochu à branches griffues ; 1 : chandelle brisée ; 2 : fourchu et penché."""
    g = np.random.default_rng(seed); out = []; H = [9.0, 7.0, 8.0][kind]
    lean = [np.array([.12, 1, .05]), np.array([.04, 1, -.03]), np.array([.3, 1, .1])][kind]
    P, R = limb(g, [0, -.15, 0], lean, H, .34, [.07, .2, .1][kind], 14, [.17, .08, .16][kind], .05, .06)
    out.append((0, P, R, H, 0))
    if kind == 2:
        p, d, r = at(P, R, .34); Q, S = limb(g, p, rot(d, perp(d), .75), 5.2, r * .8, .06, 10, .2, .07, .08); out.append((0, Q, S, 5.2, 1))
        sprout(g, out, Q, S, 1, [None, (7, .25, .98, .42, 1.0, .26, .03, .16, 6), (5, .2, 1, .45, .9, .28, .02, .14, 4), (4, .2, 1, .45, .8, .25, 0, .1, 3), (3, .3, 1, .5, .7, .2, 0, 0, 2)], 5.2)
    n1 = [11, 5, 8][kind]
    sprout(g, out, P, R, 1, [None, (n1, [.28, .35, .4][kind], .98, [.34, .2, .36][kind], 1.15, .27, [.02, .03, .03][kind], .18, 7), (5, .2, 1, .46, .9, .28, .02, .15, 4), (4, .2, 1, .45, .8, .25, 0, .1, 3), (3, .3, 1, .5, .7, .2, 0, 0, 2)], H)
    return out, H


def oak(seed):
    g = np.random.default_rng(seed); out = []; P, R = limb(g, [0, -.15, 0], [.05, 1, 0], 5.6, .46, .3, 7, .09, .06); out.append((0, P, R, 5.6, 0))
    for k in range(5):
        t = [.62, .74, .84, .94, 1.0][k]; p, d, r = at(P, R, min(t, .999)); a = k * 2.4 + g.uniform(-.3, .3); el = [.35, .45, .6, .8, 1.25][k]
        nd = np.array([math.cos(a) * math.cos(el), math.sin(el), math.sin(a) * math.cos(el)]); ln = [5.8, 6.2, 6.4, 6.4, 7.0][k]
        Q, S = limb(g, p, nd, ln, .24 - .012 * k, .035, 9, .2, .05, .08); out.append((1, Q, S, ln, len(out)))
        sprout(g, out, Q, S, 2, [None, None, (8, .18, 1, .42, .95, .22, .05, .08, 5), (6, .15, 1, .42, .8, .2, .03, .05, 4), (6, .15, 1, .42, .75, .18, .02, 0, 3), (4, .3, 1, .5, .7, .15, 0, 0, 2)], ln)
    return out, max(q[1][:, 1].max() for q in out)


def birch(seed):
    g = np.random.default_rng(seed); out = []; H = 13.0; P, R = limb(g, [0, -.1, 0], [.05, 1, .03], H, .16, .012, 14, .045, .05); out.append((0, P, R, H, 0))
    sprout(g, out, P, R, 1, [None, (24, .28, .97, .24, .72, .12, .05, .02, 6), (6, .2, 1, .42, .7, .14, -.05, 0, 4), (6, .15, 1, .5, .7, .14, -.16, 0, 4), (4, .2, 1, .5, .6, .12, -.2, 0, 3)], H)
    return out, H


def spray(seed, kind):
    """Rameau nu isolé, presque plat, pour les cartes : axe +Y dans le plan XY."""
    g = np.random.default_rng(seed); out = []
    if kind == "mort": P, R = limb(g, [0, 0, 0], [0, 1, 0], 1.7, .022, .004, 9, .17, 0, .12); sp = [None, (8, .12, .97, .42, .85, .24, 0, .12, 5), (5, .15, 1, .42, .8, .22, 0, .1, 3), (4, .2, 1, .45, .7, .2, 0, 0, 2)]
    elif kind == "chene": P, R = limb(g, [0, 0, 0], [0, 1, 0], 1.7, .02, .004, 9, .12, 0, .04); sp = [None, (12, .1, .98, .44, .85, .18, 0, .05, 5), (7, .12, 1, .42, .8, .16, 0, 0, 3), (5, .2, 1, .45, .7, .15, 0, 0, 2)]
    else: P, R = limb(g, [0, 0, 0], [0, 1, 0], 1.7, .012, .002, 9, .07, 0); sp = [None, (13, .08, .98, .5, .55, .08, 0, 0, 6), (7, .12, 1, .45, .5, .08, 0, 0, 4), (4, .2, 1, .45, .5, .08, 0, 0, 2)]
    out.append((0, P, R, 1.7, 0)); sprout(g, out, P, R, 1, sp, 1.7)
    return [(l, Q * [1, 1, .4], S, ln, i) for l, Q, S, ln, i in out]


def tube(P, R, k, vscale=1.0, wrap=1.0, flare=None, cap=False):
    """Tube à k côtés. Rend sommets, normales, uv, triangles. wrap : nombre de tours de texture."""
    n = len(P); T = np.gradient(P, axis=0); T /= np.linalg.norm(T, axis=1)[:, None]; u = perp(T[0]); V, N, U = [], [], []
    L = np.r_[0, np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]
    for i in range(n):
        u = u - T[i] * (u @ T[i]); u /= np.linalg.norm(u); w = np.cross(T[i], u)
        for j in range(k + 1):
            a = 2 * math.pi * j / k; q = u * math.cos(a) + w * math.sin(a); r = R[i] * (flare(i, a) if flare else 1.0)
            V.append(P[i] + q * r); N.append(q); U.append((j / k * wrap, -L[i] * vscale))
    F = [t for i in range(n - 1) for j in range(k) for t in ((i * (k + 1) + j, i * (k + 1) + j + 1, (i + 1) * (k + 1) + j), (i * (k + 1) + j + 1, (i + 1) * (k + 1) + j + 1, (i + 1) * (k + 1) + j))]
    if cap:
        c = len(V); V.append(P[-1] + T[-1] * R[-1] * .3); N.append(T[-1]); U.append((.5, -L[-1] * vscale)); b = (n - 1) * (k + 1); F += [(b + j, b + j + 1, c) for j in range(k)]
    return np.array(V, np.float32), np.array(N, np.float32), np.array(U, np.float32), np.array(F, np.int64)


def tubes(sk, sides=(10, 6, 5, 4, 3, 3), vscale=1.0):
    Vs, Us, Fs, n = [], [], [], 0
    for l, P, R, ln, i in sk:
        v, _, u, f = tube(P, R, sides[min(l, 5)], vscale, max(1, round(R[0] * 6.28 * vscale))); Vs.append(v); Us.append(u); Fs.append(f + n); n += len(v)
    return np.vstack(Vs), np.vstack(Fs).ravel(), np.vstack(Us)
