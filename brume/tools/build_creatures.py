"""Procedural rigged sea creatures for BRUME: the shark and the giant squid ("la Mere-Encre").

    /path/to/python-with-bpy tools/build_creatures.py                       # both, full textures
    CREATURE=shark .../python tools/build_creatures.py                      # one of them
    CREATURE_QUICK=1 ...                                                    # textures / 4, fast check
    CREATURE_PREVIEW=/some/dir ...                                          # also render Cycles previews

Everything is generated from nothing: no scans, no external assets.

Pipeline
  * Geometry is authored in Godot space (+Y up, creature faces +Z) as a set of "grids":
    lofted surfaces (rows x columns of points, optionally wrapped around, with collapsed
    pole rows).  Body, fins, jaw, eyes, arms, tentacles, teeth are all grids.
  * Every grid row band is mapped to a rectangle of a single texture atlas ("chart"): u runs
    along the rows, v around the columns.  Charts can be shared (the 8 squid arms use one).
  * Textures are rasterised in numpy straight from the grids: every texel knows its 3D
    position, normal and loft parameters, so colour, roughness, analytic occlusion and a
    height field (gill slits, suckers, scars, wrinkles...) are plain functions.  The height
    field is turned into a tangent-space normal map (OpenGL / glTF convention, +G = +v)
    using the true texel footprint dP/du, dP/dv.
  * Skinning weights are computed analytically along the bone chains (quadratic B-spline
    blend: smooth, <= 3 bones per vertex on chains, <= 4 everywhere).
  * Blender (bpy as a module) assembles mesh + armature + material and exports .glb with the
    textures embedded as WEBP (Godot extracts them next to the .glb on import).  The PNG
    sources are also written to CREATURE_WORK.

Coordinates: geometry in Godot space, converted to Blender with (x, y, z) -> (x, -z, y);
the glTF exporter converts back.  Bones: local Y along the bone (head -> tail), local X is the
documented bend axis (see each builder).
"""
import bpy
import math
import os
import sys
import time

import numpy as np
from mathutils import Vector
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
OUTDIR = os.environ.get("CREATURE_OUT", os.path.join(ROOT, "models", "creatures"))
WHICH = os.environ.get("CREATURE", "shark,squid").split(",")
QUICK = os.environ.get("CREATURE_QUICK", "") != ""
PREVIEW = os.environ.get("CREATURE_PREVIEW", "")
WORK = os.environ.get("CREATURE_WORK", os.path.join("/tmp", "creature_build"))
os.makedirs(WORK, exist_ok=True)
os.makedirs(OUTDIR, exist_ok=True)
T0 = time.time()


def log(*a):
    print("[creatures %6.1fs]" % (time.time() - T0), *a, flush=True)


# ============================================================================ small math
def ss(a, b, x):
    t = np.clip((np.asarray(x, float) - a) / (b - a), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def lerp(a, b, t):
    return a + (b - a) * t


def nrm(v):
    v = np.asarray(v, float)
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-12)


def g2b(p):
    p = np.asarray(p, float)
    return np.stack([p[..., 0], -p[..., 2], p[..., 1]], -1)


def srgb2lin(c):
    c = np.clip(c, 0, 1)
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


def lin2srgb(c):
    c = np.clip(c, 0, 1)
    return np.where(c <= 0.0031308, c * 12.92, 1.055 * np.power(c, 1 / 2.4) - 0.055)


# ============================================================================ noise (numpy)
M32 = 0xFFFFFFFF


def _hash(ix, iy, iz, seed):
    h = (ix.astype(np.int64) * 374761393 + iy.astype(np.int64) * 668265263
         + iz.astype(np.int64) * 1440662683 + seed * 1274126177) & M32
    h = ((h ^ (h >> 13)) * 1274126177) & M32
    h = ((h ^ (h >> 16)) * 0x45D9F3B) & M32
    return h ^ (h >> 15)


def _rnd(h, k):
    x = ((h ^ ((k * 0x9E3779B1) & M32)) * 0x2C1B3C6D) & M32
    x = ((x ^ (x >> 12)) * 0x297A2D39) & M32
    x = x ^ (x >> 15)
    return (x & 0xFFFFFF) / 16777216.0


def vnoise(p, seed=0):
    """Smooth value noise in [-1, 1], p (..., 3)."""
    p = np.asarray(p, float)
    i = np.floor(p).astype(np.int64)
    f = p - i
    u = f * f * f * (f * (f * 6 - 15) + 10)
    out = 0.0
    for dx in (0, 1):
        wx = u[..., 0] if dx else 1 - u[..., 0]
        for dy in (0, 1):
            wy = u[..., 1] if dy else 1 - u[..., 1]
            for dz in (0, 1):
                wz = u[..., 2] if dz else 1 - u[..., 2]
                h = _hash(i[..., 0] + dx, i[..., 1] + dy, i[..., 2] + dz, seed)
                out = out + wx * wy * wz * (_rnd(h, 1) * 2 - 1)
    return out


def fbm(p, octaves=4, seed=0, lac=2.03, gain=0.5):
    p = np.asarray(p, float)
    amp, tot, norm = 1.0, 0.0, 0.0
    for o in range(octaves):
        tot = tot + amp * vnoise(p * (lac ** o), seed + 17 * o)
        norm += amp
        amp *= gain
    return tot / norm


def worley(p, seed=0, jitter=0.85):
    """F1 distance (cell units), id in [0,1) and the vector to the nearest feature point."""
    p = np.asarray(p, float)
    c = np.floor(p).astype(np.int64)
    best = np.full(p.shape[:-1], 9.0)
    bid = np.zeros(p.shape[:-1])
    bvec = np.zeros(p.shape)
    for dx in (-1, 0, 1):
        for dy in (-1, 0, 1):
            for dz in (-1, 0, 1):
                cx, cy, cz = c[..., 0] + dx, c[..., 1] + dy, c[..., 2] + dz
                h = _hash(cx, cy, cz, seed)
                fp = np.stack([cx + 0.5 + jitter * (_rnd(h, 1) - 0.5),
                               cy + 0.5 + jitter * (_rnd(h, 2) - 0.5),
                               cz + 0.5 + jitter * (_rnd(h, 3) - 0.5)], -1)
                d = fp - p
                dd = np.sqrt((d * d).sum(-1))
                m = dd < best
                best = np.where(m, dd, best)
                bid = np.where(m, _rnd(h, 4), bid)
                bvec = np.where(m[..., None], d, bvec)
    return best, bid, bvec


# ============================================================================ grids
class Grid:
    """A lofted surface: P (ni, nc, 3) Godot-space points; wrap = columns close around.

    The "uv grid" has ncu = nc + 1 columns when wrapped (last = copy of the first) and that is
    where per-node attributes live (so they may be discontinuous across the seam).
    """

    def __init__(self, name, P, wrap=True, pole0=False, pole1=False, attrs=None, shader=None):
        self.name = name
        self.P = np.asarray(P, float)
        self.ni, self.nc = self.P.shape[:2]
        self.wrap = wrap
        self.pole0, self.pole1 = pole0, pole1
        self.ncu = self.nc + 1 if wrap else self.nc
        self.attrs = {}
        for k, v in (attrs or {}).items():
            self.set_attr(k, v)
        self.charts = []  # (r0, r1, key)
        self.shader = shader
        self.W = None  # dense weights (nv, nbones) filled by the builder
        self.flip = False

    def set_attr(self, k, v):
        v = np.asarray(v, float)
        if v.shape[1] == self.nc and self.wrap:
            v = np.concatenate([v, v[:, :1]], 1)
        assert v.shape[:2] == (self.ni, self.ncu), (self.name, k, v.shape)
        self.attrs[k] = v

    def chart(self, key, r0=0, r1=None):
        self.charts.append((r0, self.ni - 1 if r1 is None else r1, key))
        return self

    # unique vertices ---------------------------------------------------------------
    def build_vertices(self):
        vid = np.zeros((self.ni, self.ncu), int)
        V, rows, cols = [], [], []
        n = 0
        for i in range(self.ni):
            pole = (i == 0 and self.pole0) or (i == self.ni - 1 and self.pole1)
            if pole:
                V.append(self.P[i].mean(0))
                rows.append(i)
                cols.append(0)
                vid[i, :] = n
                n += 1
            else:
                for j in range(self.nc):
                    V.append(self.P[i, j])
                    rows.append(i)
                    cols.append(j)
                vid[i, :self.nc] = np.arange(n, n + self.nc)
                if self.wrap:
                    vid[i, self.nc] = n
                n += self.nc
        self.V = np.array(V)
        self.vrow = np.array(rows)
        self.vcol = np.array(cols)
        self.vid = vid
        return self.V

    def faces(self):
        """[(vertex ids, uv-grid (i, j) per corner)]"""
        out = []
        for i in range(self.ni - 1):
            p0 = i == 0 and self.pole0
            p1 = i + 1 == self.ni - 1 and self.pole1
            for j in range(self.ncu - 1):
                a, b = (i, j), (i, j + 1)
                c, d = (i + 1, j + 1), (i + 1, j)
                if p0 and p1:
                    continue
                if p0:
                    corners = [(i, j + 0.5), c, d]
                    ids = [self.vid[i, j], self.vid[c], self.vid[d]]
                elif p1:
                    corners = [a, b, (i + 1, j + 0.5)]
                    ids = [self.vid[a], self.vid[b], self.vid[i + 1, j]]
                else:
                    corners = [a, b, c, d]
                    ids = [self.vid[a], self.vid[b], self.vid[c], self.vid[d]]
                out.append((ids, corners, i))
        return out


def loft_rings(centers, frames, sections):
    """centers (ni,3); frames (ni, 2, 3) = (a, b) unit axes; sections (ni, nc, 2) local coords."""
    c = np.asarray(centers)[:, None, :]
    f = np.asarray(frames)
    s = np.asarray(sections)
    return c + s[..., 0:1] * f[:, None, 0, :] + s[..., 1:2] * f[:, None, 1, :]


def naca_half(c, tmax):
    c = np.clip(c, 0, 1)
    return 5 * tmax * (0.2969 * np.sqrt(c) - 0.126 * c - 0.3516 * c ** 2 + 0.2843 * c ** 3 - 0.1036 * c ** 4)


def foil_columns(m):
    """chord fractions and side (+1/-1) for a wrapped airfoil: TE -> LE on side +1, back on -1."""
    k = np.linspace(0, 1, m)
    cu = 0.5 * (1 + np.cos(np.pi * k))  # 1 -> 0
    cl = cu[::-1][1:-1]  # 0 -> 1 exclusive
    c = np.concatenate([cu, cl])
    side = np.concatenate([np.ones(m), -np.ones(m - 2)])
    side[0] = 0.0
    side[m - 1] = 0.0
    return c, side


def make_fin(name, ts, LE, TE, NRM, tmax, m=8, pole0=False, pole1=True, camber=None):
    """Airfoil fin. LE(t), TE(t), NRM(t) -> 3-vectors; tmax(t) thickness ratio."""
    c, side = foil_columns(m)
    P = np.zeros((len(ts), len(c), 3))
    for i, t in enumerate(ts):
        le, te, n = np.asarray(LE(t)), np.asarray(TE(t)), nrm(NRM(t))
        ch = np.linalg.norm(te - le)
        half = naca_half(c, tmax(t)) * ch
        off = side * half
        if camber is not None:
            off = off + camber(t) * ch * 4 * c * (1 - c)
        P[i] = le[None] + (te - le)[None] * c[:, None] + off[:, None] * n[None]
    tt = np.repeat(np.asarray(ts, float)[:, None], len(c), 1)
    cc = np.repeat(c[None], len(ts), 0)
    sd = np.repeat(side[None], len(ts), 0)
    return Grid(name, P, wrap=True, pole0=pole0, pole1=pole1, attrs=dict(span=tt, chord=cc, side=sd))


def lathe_sphere(name, center, axis, radius, rows=9, cols=10, squash=1.0):
    """Sphere around `axis` (front pole = center + axis * r)."""
    ax = nrm(axis)
    up = np.array([0, 1.0, 0]) if abs(ax[1]) < 0.9 else np.array([1.0, 0, 0])
    a = nrm(np.cross(up, ax))
    b = np.cross(ax, a)
    th = np.linspace(0, np.pi, rows)
    ph = np.linspace(0, 2 * np.pi, cols, endpoint=False)
    P = np.zeros((rows, cols, 3))
    for i, t in enumerate(th):
        r = radius * math.sin(t)
        P[i] = center + ax * radius * math.cos(t) * squash + r * (np.cos(ph)[:, None] * a + np.sin(ph)[:, None] * b)
    polar = np.repeat(th[:, None], cols, 1)
    return Grid(name, P, wrap=True, pole0=True, pole1=True, attrs=dict(polar=polar))


# ============================================================================ chain weights
def bspline_chain(u, nb):
    """u: continuous bone coordinate (bone k spans [k, k+1]); returns (n, nb) weights."""
    u = np.asarray(u, float)
    W = np.zeros((len(u), nb))
    for k in range(-2, nb + 2):
        d = np.abs(u - (k + 0.5))
        w = np.where(d < 0.5, 0.75 - d * d, np.where(d < 1.5, 0.5 * (1.5 - d) ** 2, 0.0))
        W[:, min(max(k, 0), nb - 1)] += w
    return W


def chain_coord(s, joints):
    """distance along chain -> continuous bone coordinate for joint distances `joints`."""
    j = np.asarray(joints, float)
    return np.interp(s, j, np.arange(len(j)), left=None, right=None) + \
        np.where(s > j[-1], (s - j[-1]) / (j[-1] - j[-2]), 0) + np.where(s < j[0], (s - j[0]) / (j[1] - j[0]), 0)


# ============================================================================ assembly
class Creature:
    def __init__(self, name, tex_size):
        self.name = name
        self.S = tex_size
        self.grids = []
        self.bones = []  # (name, head, tail, parent, xaxis)
        self.bone_index = {}
        self.chart_px = {}  # key -> fixed (w, h) or None
        self.chart_mult = {}

    def add(self, g):
        self.grids.append(g)
        return g

    def bone(self, name, head, tail, parent, xaxis):
        head, tail = np.asarray(head, float), np.asarray(tail, float)
        y = nrm(tail - head)
        x = np.asarray(xaxis, float)
        x = nrm(x - y * np.dot(x, y))
        self.bone_index[name] = len(self.bones)
        self.bones.append((name, head, tail, parent, x))

    # ------------------------------------------------------------------------- mesh
    def assemble(self):
        V, F, UVc, FG = [], [], [], []
        off = 0
        for gi, g in enumerate(self.grids):
            g.build_vertices()
            fl = g.faces()
            # orientation: signed volume about the grid centroid
            cen = g.V.mean(0)
            vol = 0.0
            for ids, _, _ in fl:
                p = g.V[ids] - cen
                for k in range(1, len(ids) - 1):
                    vol += np.dot(p[0], np.cross(p[k], p[k + 1]))
            g.flip = vol < 0
            for ids, corners, row in fl:
                if g.flip:
                    ids = ids[::-1]
                    corners = corners[::-1]
                F.append([off + k for k in ids])
                UVc.append((gi, corners, row))
            g.voff = off
            V.append(g.V)
            off += len(g.V)
        self.V = np.concatenate(V)
        self.F = F
        self.UVc = UVc
        # vertex normals (area weighted)
        N = np.zeros_like(self.V)
        for f in F:
            p = self.V[f]
            n = np.zeros(3)
            for k in range(len(f)):
                n += np.cross(p[k], p[(k + 1) % len(f)])
            N[f] += n
        self.N = nrm(N)
        for g in self.grids:
            g.Nuv = self.N[g.voff + g.vid]
            g.Puv = self.V[g.voff + g.vid].copy()
            # non-pole rows: use the real per-column points (pole rows collapse)
        ntri = sum(len(f) - 2 for f in F)
        log(self.name, "verts", len(self.V), "tris", ntri)
        self.ntri = ntri
        return ntri

    # ------------------------------------------------------------------------- atlas
    def pack(self, gap=6):
        charts = {}
        for g in self.grids:
            for (r0, r1, key) in g.charts:
                if key in charts:
                    continue
                P = g.P[r0:r1 + 1]
                if g.wrap:
                    Pc = np.concatenate([P, P[:, :1]], 1)
                else:
                    Pc = P
                around = np.linalg.norm(np.diff(Pc, axis=1), axis=-1).sum(1)
                along = np.linalg.norm(np.diff(P, axis=0), axis=-1).mean(1).sum() if len(P) > 1 else 0.01
                charts[key] = dict(grid=g, r0=r0, r1=r1, around=max(np.percentile(around, 90), 1e-3),
                                   along=max(along, 1e-3))
        S = self.S
        area = sum(c["around"] * c["along"] * self.chart_mult.get(k, 1.0) ** 2 for k, c in charts.items()
                   if k not in self.chart_px)
        dens = S / math.sqrt(area) * 0.95
        for attempt in range(200):
            rects = {}
            for k, c in charts.items():
                if k in self.chart_px:
                    w, h = self.chart_px[k]
                else:
                    m = self.chart_mult.get(k, 1.0)
                    w = max(8, int(c["along"] * dens * m))
                    h = max(8, int(c["around"] * dens * m))
                rects[k] = [w, h]
            order = sorted(rects, key=lambda k: -rects[k][1])
            x = y = gap
            shelf = 0
            ok = True
            for k in order:
                w, h = rects[k]
                if x + w + gap > S:
                    x = gap
                    y += shelf + gap
                    shelf = 0
                if x + w + gap > S or y + h + gap > S:
                    ok = False
                    break
                rects[k] = [x, y, w, h]
                x += w + gap
                shelf = max(shelf, h)
            if ok:
                break
            dens *= 0.97
        assert ok, "atlas packing failed"
        log(self.name, "atlas density %.0f px/m (%.1f mm/px)" % (dens, 1000.0 / dens))
        for k, r in rects.items():
            charts[k]["rect"] = r
        self.charts = charts
        # per-corner UVs
        uvs = []
        for gi, corners, row in self.UVc:
            g = self.grids[gi]
            key = None
            for (r0, r1, k) in g.charts:
                if r0 <= row < r1:
                    key = k
                    break
            assert key is not None, (g.name, row)
            c = charts[key]
            x0, y0, w, h = c["rect"]
            for (ci, cj) in corners:
                u = x0 + (ci - c["r0"]) / (c["r1"] - c["r0"]) * w
                v = y0 + cj / (g.ncu - 1) * h
                uvs.append((u / S, v / S))
        self.loop_uv = uvs

    # ------------------------------------------------------------------------- textures
    def rasterize(self, margin=3):
        S = self.S
        alb = np.zeros((S, S, 3))
        alb[:] = 0.3
        rough = np.full((S, S), 0.6)
        ao = np.ones((S, S))
        nmap = np.zeros((S, S, 3))
        nmap[..., 2] = 1.0
        for key, c in self.charts.items():
            g = c["grid"]
            x0, y0, w, h = c["rect"]
            xs = np.arange(int(math.floor(x0)) - margin, int(math.ceil(x0 + w)) + margin)
            ys = np.arange(int(math.floor(y0)) - margin, int(math.ceil(y0 + h)) + margin)
            xs = xs[(xs >= 0) & (xs < S)]
            ys = ys[(ys >= 0) & (ys < S)]
            FI = c["r0"] + np.clip((xs + 0.5 - x0) / w, 0, 1) * (c["r1"] - c["r0"])
            FJ = np.clip((ys + 0.5 - y0) / h, 0, 1) * (g.ncu - 1)
            FJ2, FI2 = np.meshgrid(FJ, FI, indexing="ij")  # (ny, nx)
            i0 = np.clip(np.floor(FI2).astype(int), 0, g.ni - 2)
            j0 = np.clip(np.floor(FJ2).astype(int), 0, g.ncu - 2)
            a = (FI2 - i0)[..., None]
            b = (FJ2 - j0)[..., None]

            def samp(G):
                G = G if G.ndim == 3 else G[..., None]
                return ((1 - a) * (1 - b) * G[i0, j0] + a * (1 - b) * G[i0 + 1, j0]
                        + (1 - a) * b * G[i0, j0 + 1] + a * b * G[i0 + 1, j0 + 1])

            Puv = np.concatenate([g.P, g.P[:, :1]], 1) if g.wrap else g.P
            smp = dict(P=samp(Puv), N=nrm(samp(g.Nuv)), FI=FI2, FJ=FJ2, key=key, grid=g)
            for k, v in g.attrs.items():
                smp[k] = samp(v)[..., 0]
            res = g.shader(smp)
            P = smp["P"]
            hgt = res.get("height")
            if hgt is not None:
                dPx = np.gradient(P, axis=1)
                dPy = np.gradient(P, axis=0)
                lx = np.maximum(np.linalg.norm(dPx, axis=-1), 1e-5)
                ly = np.maximum(np.linalg.norm(dPy, axis=-1), 1e-5)
                gx = np.gradient(hgt, axis=1) / lx
                gy = np.gradient(hgt, axis=0) / ly
                n = nrm(np.stack([-gx, -gy, np.ones_like(gx)], -1))
            else:
                n = np.zeros(P.shape)
                n[..., 2] = 1
            sl = (slice(ys[0], ys[-1] + 1), slice(xs[0], xs[-1] + 1))
            alb[sl] = res["albedo"]
            rough[sl] = res.get("rough", 0.6)
            ao[sl] = res.get("ao", 1.0)
            nmap[sl] = n
        return alb, rough, ao, nmap

    def write_textures(self):
        alb, rough, ao, nmap = self.rasterize()
        # bake a soft share of the occlusion into the albedo (Godot uses AO for ambient only)
        lin = srgb2lin(alb) * (0.35 + 0.65 * ao)[..., None]
        base = lin2srgb(lin)
        orm = np.stack([ao, rough, np.zeros_like(ao)], -1)
        nm = nmap * 0.5 + 0.5
        paths = {}
        for nm_, arr in (("base", base), ("orm", orm), ("normal", nm)):
            img = Image.fromarray((np.clip(np.flipud(arr), 0, 1) * 255 + 0.5).astype(np.uint8), "RGB")
            p = os.path.join(WORK, "%s_%s.png" % (self.name, nm_))
            img.save(p)
            paths[nm_] = p
        self.tex = paths
        log(self.name, "textures written", WORK)
        return paths

    # ------------------------------------------------------------------------- weights
    def gather_weights(self, maxinf=4):
        nb = len(self.bones)
        W = np.zeros((len(self.V), nb))
        for g in self.grids:
            assert g.W is not None and g.W.shape == (len(g.V), nb), g.name
            W[g.voff:g.voff + len(g.V)] = g.W
        W = np.maximum(W, 0)
        # keep the 4 strongest, renormalise
        idx = np.argsort(-W, axis=1)[:, :maxinf]
        keep = np.zeros_like(W)
        rows = np.arange(len(W))[:, None]
        keep[rows, idx] = W[rows, idx]
        keep[keep < 0.004] = 0
        s = keep.sum(1, keepdims=True)
        assert (s > 0).all(), "vertex without weight"
        self.Wfinal = keep / s
        return self.Wfinal

    # ------------------------------------------------------------------------- blender
    def to_blender(self):
        bpy.ops.wm.read_factory_settings(use_empty=True)
        scene = bpy.context.scene
        me = bpy.data.meshes.new(self.name)
        me.from_pydata([tuple(p) for p in g2b(self.V)], [], self.F)
        me.update()
        assert len(me.polygons) == len(self.F)
        uvl = me.uv_layers.new(name="UVMap")
        uvl.data.foreach_set("uv", np.array(self.loop_uv, np.float32).ravel())
        me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))
        ob = bpy.data.objects.new(self.name, me)
        scene.collection.objects.link(ob)
        # material
        mat = bpy.data.materials.new(self.name + "Skin")
        mat.use_nodes = True
        nt = mat.node_tree
        for nd in list(nt.nodes):
            nt.nodes.remove(nd)
        p = nt.nodes.new("ShaderNodeBsdfPrincipled")
        out = nt.nodes.new("ShaderNodeOutputMaterial")
        nt.links.new(p.outputs[0], out.inputs["Surface"])

        def img(path, noncolor):
            im = bpy.data.images.load(path)
            im.colorspace_settings.name = "Non-Color" if noncolor else "sRGB"
            n = nt.nodes.new("ShaderNodeTexImage")
            n.image = im
            return n

        tb = img(self.tex["base"], False)
        nt.links.new(tb.outputs["Color"], p.inputs["Base Color"])
        to = img(self.tex["orm"], True)
        sep = nt.nodes.new("ShaderNodeSeparateColor")
        nt.links.new(to.outputs["Color"], sep.inputs[0])
        nt.links.new(sep.outputs[1], p.inputs["Roughness"])
        nt.links.new(sep.outputs[2], p.inputs["Metallic"])
        tn = img(self.tex["normal"], True)
        nmn = nt.nodes.new("ShaderNodeNormalMap")
        nt.links.new(tn.outputs["Color"], nmn.inputs["Color"])
        nt.links.new(nmn.outputs[0], p.inputs["Normal"])
        grp = bpy.data.node_groups.get("glTF Material Output")
        if grp is None:
            grp = bpy.data.node_groups.new("glTF Material Output", "ShaderNodeTree")
            grp.interface.new_socket("Occlusion", in_out="INPUT", socket_type="NodeSocketFloat")
        gn = nt.nodes.new("ShaderNodeGroup")
        gn.node_tree = grp
        nt.links.new(sep.outputs[0], gn.inputs["Occlusion"])
        p.inputs["Specular IOR Level"].default_value = 0.5
        me.materials.append(mat)
        # armature
        arm = bpy.data.armatures.new(self.name + "Rig")
        aob = bpy.data.objects.new(self.name + "Rig", arm)
        scene.collection.objects.link(aob)
        bpy.context.view_layer.objects.active = aob
        aob.select_set(True)
        bpy.ops.object.mode_set(mode="EDIT")
        ebs = {}
        for (name, head, tail, parent, x) in self.bones:
            eb = arm.edit_bones.new(name)
            eb.head = Vector(g2b(head))
            eb.tail = Vector(g2b(tail))
            y = nrm(tail - head)
            z = np.cross(x, y)
            eb.align_roll(Vector(g2b(z)))
            eb.use_deform = True
            if parent:
                eb.parent = ebs[parent]
            ebs[name] = eb
        bpy.ops.object.mode_set(mode="OBJECT")
        # check the roll
        for (name, head, tail, parent, x) in self.bones:
            bx = np.array(arm.bones[name].matrix_local.to_3x3().col[0])
            assert np.dot(bx, g2b(x)) > 0.999, (name, bx, g2b(x))
        # weights
        W = self.gather_weights()
        for bi, (name, *_r) in enumerate(self.bones):
            vg = ob.vertex_groups.new(name=name)
            nz = np.nonzero(W[:, bi])[0]
            for v in nz:
                vg.add([int(v)], float(W[v, bi]), "REPLACE")
        mod = ob.modifiers.new("Armature", "ARMATURE")
        mod.object = aob
        ob.parent = aob
        self.ob, self.aob, self.scene = ob, aob, scene
        return ob, aob

    def export(self):
        path = os.path.join(OUTDIR, self.name.lower() + ".glb")
        for o in bpy.context.view_layer.objects:
            o.select_set(False)
        self.ob.select_set(True)
        self.aob.select_set(True)
        bpy.context.view_layer.objects.active = self.aob
        bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_apply=False,
                                  export_tangents=True, export_image_format="WEBP", export_image_quality=92,
                                  export_yup=True, export_animations=False, export_skins=True,
                                  export_influence_nb=4, export_extras=False, export_attributes=False,
                                  export_vertex_color="NONE", export_def_bones=False, export_leaf_bone=False,
                                  export_rest_position_armature=True)
        log("exported", path, "%.2f MB" % (os.path.getsize(path) / 1e6))
        self.glb = path
        return path


# ============================================================================ preview (Cycles)
def setup_preview(target_size):
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    try:
        scene.cycles.use_denoising = True
    except Exception:
        pass
    world = bpy.data.worlds.new("w")
    scene.world = world
    world.use_nodes = True
    nt = world.node_tree
    for nd in list(nt.nodes):
        nt.nodes.remove(nd)
    bg = nt.nodes.new("ShaderNodeBackground")
    bg.inputs["Color"].default_value = (0.30, 0.36, 0.40, 1)
    bg.inputs["Strength"].default_value = 0.55
    wo = nt.nodes.new("ShaderNodeOutputWorld")
    nt.links.new(bg.outputs[0], wo.inputs[0])
    sun = bpy.data.lights.new("sun", "SUN")
    sun.energy = 3.0
    sun.angle = math.radians(4)
    so = bpy.data.objects.new("sun", sun)
    scene.collection.objects.link(so)
    so.rotation_euler = (math.radians(40), math.radians(-15), math.radians(35))
    cam = bpy.data.cameras.new("cam")
    co = bpy.data.objects.new("cam", cam)
    scene.collection.objects.link(co)
    scene.camera = co
    cam.clip_end = 500
    scene.view_settings.view_transform = "AgX"
    return co


def render(co, pos, tgt, lens, path, w=1280, h=720, spp=48):
    scene = bpy.context.scene
    co.data.lens = lens
    co.location = Vector(g2b(pos))
    d = Vector(g2b(tgt)) - co.location
    co.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()
    scene.render.resolution_x, scene.render.resolution_y = w, h
    scene.render.resolution_percentage = 100
    scene.cycles.samples = spp
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
    log("rendered", path)


def pose(aob, rots):
    """rots: bone -> (axis 'X'|'Y'|'Z', degrees) in bone-local space; {} resets."""
    for pb in aob.pose.bones:
        pb.rotation_mode = "XYZ"
        pb.rotation_euler = (0, 0, 0)
    for name, (ax, deg) in rots.items():
        pb = aob.pose.bones[name]
        e = [0.0, 0.0, 0.0]
        e["XYZ".index(ax)] = math.radians(deg)
        pb.rotation_euler = e
    bpy.context.view_layer.update()


# ============================================================================ SHARK
def build_shark():
    """Northern porbeagle / great-white-like lamnid shark, 3.6 m.

    Godot space, faces +Z, origin = centre of mass.  Bones: root (at the origin) ->
    spine_0 (snout) ... spine_7 (ends at the tail-fin base) -> caudal; jaw (child of spine_0, lower
    jaw, head at the jaw hinge, points forward); pec_L / pec_R (children of spine_2, point out
    along the fin).  Spine/caudal local X = up (+Y): rotating about local X = the lateral
    swimming bend.  Jaw local X = +X (lateral): rotating about X opens/closes the jaw.
    Pec local X ~ forward: rotating about X raises/lowers the fin.
    """
    L = 3.6
    cr = Creature("Shark", 256 if QUICK else 1024)

    # --- body profile (fractions of total length, measured from the snout)
    tx = np.array([0, .004, .012, .025, .045, .07, .10, .15, .20, .28, .38, .48, .58, .66, .72, .77, .81, .845])
    ttop = np.array([0, .007, .014, .022, .033, .045, .058, .073, .085, .094, .096, .088, .071, .050, .035,
                     .025, .021, .016])
    tbot = -np.array([0, .006, .011, .017, .025, .035, .046, .060, .072, .082, .085, .078, .061, .042, .029,
                      .021, .018, .014])
    twid = np.array([0, .007, .013, .021, .031, .042, .053, .064, .071, .076, .075, .067, .052, .035, .024,
                     .018, .015, .011])
    from scipy.interpolate import PchipInterpolator
    f_top, f_bot, f_wid = PchipInterpolator(tx, ttop), PchipInterpolator(tx, tbot), PchipInterpolator(tx, twid)
    X_END = tx[-1]

    def keel(x):
        return 0.011 * ss(0.68, 0.74, x) * (1 - ss(0.79, 0.835, x))

    def section(x, psi):
        """psi = 0 at the belly, increasing over the right side (+X)... returns X, Y (metres)."""
        lat = np.sin(psi)
        ver = -np.cos(psi)
        nt = 2.0 - 0.15 * ss(0.15, 0.4, x)
        nb = 2.1 + 0.35 * ss(0.08, 0.35, x) - 0.3 * ss(0.62, 0.75, x)
        nl = np.where(ver >= 0, nt, nb)
        H = np.where(ver >= 0, f_top(x), -f_bot(x))
        X = f_wid(x) * np.sign(lat) * np.abs(lat) ** (2 / nl)
        Y = H * np.sign(ver) * np.abs(ver) ** (2 / nl)
        X = X + np.sign(lat) * keel(x) * np.exp(-(ver / 0.2) ** 2)
        return X * L, Y * L

    # --- mouth / jaw layout
    XM0, XMC, XT = 0.032, 0.088, 0.112      # mouth front, mouth corners (hinge), end of throat flap
    WM = 0.83 * float(f_wid(XMC)) * L      # half width at the corners (m)

    def x_edge(x):
        """lateral half-width of the lower-jaw footprint at x."""
        x = np.asarray(x, float)
        front = WM * np.sqrt(np.clip((x - XM0) / (XMC - XM0), 0, 1))
        throat = WM * (1 - 0.35 * np.clip((x - XMC) / (XT - XMC), 0, 1))
        return np.where(x <= XMC, front, throat) * (x >= XM0) * (x <= XT)

    def lower_surface_at(x, xe, n=400):
        """psi in [0, pi/2] where the lower-half section reaches lateral offset xe (right side)."""
        ps = np.linspace(0, np.pi / 2, n)
        X, Y = section(x, ps)
        return float(np.interp(xe, X, ps))

    # --- rings
    xr = [0.0, 0.0012, 0.004, 0.008]
    while xr[-1] < X_END - 1e-4:
        x = xr[-1]
        sp = 0.0085 + 0.0105 * ss(0.10, 0.16, x) - 0.0045 * ss(0.62, 0.72, x)
        xr.append(min(x + sp, X_END))
    xr = np.array(xr)
    NJ = 40
    psis = np.pi * 0 + 2 * np.pi * np.arange(NJ) / NJ
    ni = len(xr)
    P = np.zeros((ni, NJ, 3))
    recess = np.zeros((ni, NJ))
    for i, x in enumerate(xr):
        X, Y = section(x, psis)
        ver = -np.cos(psis)
        if XM0 - 0.004 < x < XT + 0.004:
            xe = x_edge(min(max(x, XM0), XT))
            inside = np.clip(xe - np.abs(X), 0, None) * (ver < 0.15)
            depth = 0.085 * ss(XM0, XM0 + 0.012, x) * (1 - ss(XMC - 0.004, XMC + 0.008, x))
            f = ss(0.0, 0.03, inside)
            Y = Y + depth * f
            X = X * (1 - 0.18 * f * ss(XM0, XM0 + 0.02, x))
            recess[i] = f * min(depth / 0.06, 1.0)
        P[i, :, 0] = X
        P[i, :, 1] = Y
        P[i, :, 2] = -x * L
    xx = np.repeat(xr[:, None], NJ, 1)
    body = cr.add(Grid("body", P, wrap=True, pole0=True, pole1=True,
                       attrs=dict(x=xx, ver=np.repeat((-np.cos(psis))[None], ni, 0),
                                  lat=np.repeat(np.sin(psis)[None], ni, 0), recess=recess)))
    body.chart("body")

    # --- lower jaw (scoop shell)
    rows = list(XM0 + (XMC - XM0) * (np.arange(10) / 9.0) ** 1.7) + list(np.linspace(XMC, XT, 5)[1:])
    rows = np.array(rows)
    NO, NI = 13, 9
    J = np.zeros((len(rows), NO + NI, 3))
    jside = np.zeros((len(rows), NO + NI))
    lip_pts = []
    for i, x in enumerate(rows):
        xe = float(x_edge(x))
        z = -x * L
        if xe < 1e-4:
            Xb, Yb = section(x, np.array([0.0]))
            J[i, :] = (0, Yb[0], z)
            lip_pts.append(((0, Yb[0], z), (0, Yb[0], z)))
            continue
        pe = lower_surface_at(x, xe)
        ps = np.linspace(pe, -pe, NO)
        X, Y = section(x, ps)
        # outward push (3 mm) so the jaw skin always covers the recessed body
        Xn, Yn = section(x, ps + 1e-3)
        tg = np.stack([Xn - X, Yn - Y], -1)
        nn = nrm(np.stack([tg[:, 1], -tg[:, 0]], -1))
        if np.mean(nn[:, 1]) > 0:
            nn = -nn
        inward = 0.03 * ss(XMC - 0.002, XMC + 0.01, x)
        push = 0.003 - inward
        X = X + nn[:, 0] * push
        Y = Y + nn[:, 1] * push
        J[i, :NO, 0], J[i, :NO, 1], J[i, :NO, 2] = X, Y, z
        lipY = Y[0]
        ybot = Y[NO // 2]
        thick = 0.05 * ss(XM0, XM0 + 0.03, x)
        q = np.linspace(-1, 1, NI + 2)[1:-1]
        yin = lipY + (ybot + thick - lipY) * (1 - q ** 2) ** 0.7 - 0.004
        yin = np.maximum(yin, ybot + 0.25 * thick)
        J[i, NO:, 0] = q * xe * 0.9
        J[i, NO:, 1] = yin
        J[i, NO:, 2] = z
        jside[i, NO:] = 1.0
        lip_pts.append(((X[0], Y[0], z), (X[-1], Y[-1], z)))
    J[-1, :] = (0, float(section(XT, np.array([0.0]))[1][0]) + 0.035, -XT * L)
    jaw = cr.add(Grid("jaw", J, wrap=True, pole0=True, pole1=True,
                      attrs=dict(jside=jside, x=np.repeat(rows[:, None], NO + NI, 1))))
    jaw.chart("jaw")
    hinge = np.array([0.0, lip_pts[9][0][1] + 0.01, -XMC * L])

    # --- teeth
    teeth = []

    def tooth(name, base, tang, inward, down, w, hgt, thick, upper):
        b0 = base - tang * w * 0.5
        b1 = base + tang * w * 0.5
        b2 = base + inward * thick
        tip = base + down * hgt + inward * thick * 0.4
        Pt = np.array([[b0, b1, b2], [tip, tip, tip]])
        g = Grid(name, Pt, wrap=True, pole1=True, attrs=dict(up=np.full((2, 3), 1.0 if upper else 0.0)))
        g.chart("teeth")
        teeth.append(g)
        return cr.add(g)

    def lip_curve(x):
        xe = float(x_edge(x))
        pe = lower_surface_at(x, xe)
        X, Y = section(x, np.array([pe]))
        return np.array([X[0], Y[0], -x * L])

    for side in (1, -1):
        for kind in ("up", "low"):
            n = 13 if kind == "up" else 12
            # parameter along the lip by arc length
            xs_ = np.linspace(XM0 + 0.0005, XMC - 0.003, 200)
            pts = np.array([lip_curve(x) * np.array([side, 1, 1]) for x in xs_])
            arc = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(pts, axis=0), axis=1))])
            # start at the symmetric front: mirror tooth spacing from the midline
            targets = (np.arange(n) + 0.5) / n * arc[-1]
            for k, a_ in enumerate(targets):
                p = np.array([np.interp(a_, arc, pts[:, d]) for d in range(3)])
                p2 = np.array([np.interp(min(a_ + 0.01, arc[-1]), arc, pts[:, d]) for d in range(3)])
                p1 = np.array([np.interp(max(a_ - 0.01, 0), arc, pts[:, d]) for d in range(3)])
                tang = nrm(p2 - p1)
                inward = nrm(np.array([-p[0], 0.0, 0.0]) - tang * np.dot(np.array([-p[0], 0, 0]), tang)) \
                    if abs(p[0]) > 0.01 else nrm(np.array([0, 0, -1.0]) - tang * np.dot([0, 0, -1.0], tang))
                fr = k / (n - 1)
                if kind == "up":
                    base = p + inward * 0.012 + np.array([0, 0.016, 0])
                    tooth("tu%d_%d" % (side, k), base, tang, inward, nrm(np.array([0, -1, 0]) + 0.25 * inward),
                          0.026 - 0.008 * fr, 0.037 - 0.012 * fr, 0.006, True)
                else:
                    base = p + inward * 0.013 + np.array([0, -0.012, 0])
                    tooth("tl%d_%d" % (side, k), base, tang, inward, nrm(np.array([0, 1, 0]) + 0.3 * inward),
                          0.016 - 0.004 * fr, 0.032 - 0.01 * fr, 0.006, False)
    cr.chart_px["teeth"] = (12, 12)

    # --- eyes
    XE = 0.055
    pe_ang = np.pi * 0.5 + 0.62  # above the lateral line of the section
    eyes = []
    for side in (1, -1):
        X, Y = section(XE, np.array([pe_ang]))
        Xn, Yn = section(XE, np.array([pe_ang + 0.01]))
        tg = np.array([Xn[0] - X[0], Yn[0] - Y[0]])
        n2 = nrm(np.array([tg[1], -tg[0]]))
        if n2[0] < 0:
            n2 = -n2
        surf = np.array([X[0] * side, Y[0], -XE * L])
        nrm3 = nrm(np.array([n2[0] * side, n2[1], 0.12]))
        r = 0.021
        c = surf - nrm3 * r * 0.45
        g = cr.add(lathe_sphere("eye%d" % side, c, nrm3, r, rows=8, cols=10))
        g.chart("eye")
        g.eye_center = c
        eyes.append((c, nrm3))
    cr.chart_px["eye"] = (24, 24)

    # --- fins
    def on_body(x, psi, side=1):
        X, Y = section(x, np.array([psi]))
        return np.array([X[0] * side, Y[0], -x * L])

    fins = []
    # first dorsal
    s0, C, Hd = 0.335, 0.125, 0.105
    yb = float(f_top(s0 + 0.06)) * L

    def d1_le(t):
        tt = max(t, 0)
        s = s0 + C * (0.56 * tt ** 1.35 - 0.05 * math.sin(math.pi * tt))
        return np.array([0, yb + t * Hd * L, -s * L])

    def d1_te(t):
        tt = max(t, 0)
        s = s0 + C * (1.06 * (1 - tt) + 0.56 * tt - 0.09 * math.sin(math.pi * tt ** 0.8)) + 0.0 * t
        y = yb + t * Hd * L
        if t < 0.1:  # free rear tip
            s += C * 0.06 * math.sin(math.pi * max(t, 0) / 0.1)
        return np.array([0, y, -s * L])

    ts = [-0.12, 0.0, 0.06, 0.16, 0.3, 0.45, 0.6, 0.74, 0.86, 0.95, 1.0]
    d1 = cr.add(make_fin("dorsal", ts, d1_le, d1_te, lambda t: (1, 0, 0), lambda t: 0.105 - 0.03 * t, m=8))
    d1.chart("dorsal")
    d1.fin = ("dorsal", s0)
    fins.append(d1)

    # second dorsal + anal (small)
    def small_fin(name, s0, C, H, up, psi_c, tmax=0.11):
        yb_ = (float(f_top(s0)) if up else float(f_bot(s0))) * L
        sgn = 1 if up else -1

        def le(t):
            tt = max(t, 0)
            return np.array([0, yb_ + sgn * t * H * L, -(s0 + C * 0.55 * tt ** 1.2) * L])

        def te(t):
            tt = max(t, 0)
            s = s0 + C * (1.25 * (1 - tt) + 0.55 * tt)
            return np.array([0, yb_ + sgn * t * H * L * (0.35 if t < 0.15 else 1.0), -s * L])

        g = cr.add(make_fin(name, [-0.15, 0.0, 0.3, 0.6, 0.85, 1.0], le, te, lambda t: (1, 0, 0),
                            lambda t: tmax, m=6))
        g.chart(name)
        g.fin = (name, s0)
        fins.append(g)
        return g

    small_fin("dorsal2", 0.655, 0.03, 0.022, True, 0)
    small_fin("anal", 0.675, 0.028, 0.02, False, 0)

    # pectorals and pelvics
    def paired_fin(name, side, s_root, psi_root, C, span, dih, sweep_le, sweep_tip, droop, tmax, m=8,
                   ts=(-0.1, 0.0, 0.12, 0.26, 0.42, 0.58, 0.72, 0.84, 0.93, 1.0), te_concave=0.18, aoa=0.08):
        root = on_body(s_root, psi_root, side)
        span_dir = nrm(np.array([side * math.cos(dih), -math.sin(dih), 0.0]))
        chord_dir = nrm(np.array([0.0, -aoa, -1.0]))
        nvec = nrm(np.cross(chord_dir, span_dir)) * side
        if nvec[1] < 0:
            nvec = -nvec
        Cm, Sm = C * L, span * L

        def base(t):
            return root + span_dir * t * Sm + np.array([0, -droop * L * max(t, 0) ** 2, 0])

        def le(t):
            tt = max(t, 0)
            return base(t) + chord_dir * Cm * (sweep_le * tt ** 1.6)

        def te(t):
            tt = max(t, 0)
            c = (1.0 * (1 - tt) + sweep_tip * tt) - te_concave * math.sin(math.pi * tt) ** 1.2
            c = max(c, sweep_le * tt ** 1.6 + 0.0)
            return base(t) + chord_dir * Cm * c

        g = cr.add(make_fin("%s%d" % (name, side), list(ts), le, te, lambda t: nvec, lambda t: tmax - 0.03 * t,
                            m=m, camber=lambda t: 0.025 * side * 0))
        g.chart(name, 0, None)
        g.fin = (name, s_root)
        g.side = side
        g.root = root
        g.span_dir = span_dir
        g.chord_dir = chord_dir
        g.Cm, g.Sm = Cm, Sm
        fins.append(g)
        return g

    pecs = {}
    for side in (1, -1):
        # same chart for both sides would mirror the scars; keep separate charts
        g = paired_fin("pec", side, 0.236, np.pi * 0.5 - 0.62, 0.125, 0.19, math.radians(26), 0.72, 0.84,
                       0.012, 0.11, te_concave=0.12)
        g.charts = [(0, g.ni - 1, "pec%d" % side)]
        pecs[side] = g
        g2 = paired_fin("pelvic", side, 0.515, 0.42, 0.052, 0.05, math.radians(50), 0.7, 0.75, 0.0, 0.1, m=6,
                        ts=(-0.15, 0.0, 0.3, 0.6, 0.85, 1.0), te_concave=0.1)
        g2.charts = [(0, g2.ni - 1, "pelvic")]

    # caudal (lunate, slightly heterocercal): span t in [-1, 1], lower tip -> upper tip
    def cau_pts(t):
        if t >= 0:
            a = (0.795, 0.016)
            tip = (0.995, 0.172)
            te0 = (0.872, 0.004)
            le = lerp(np.array(a), np.array(tip), t ** 1.05)
            bul = 0.012 * math.sin(math.pi * t)
            le = le + np.array([-0.62, 0.78]) * bul
            te = lerp(np.array(te0), np.array(tip), t ** 0.95) + np.array([-0.012, 0.0]) * math.sin(math.pi * t)
        else:
            u = -t
            a = (0.80, -0.012)
            tip = (0.965, -0.138)
            te0 = (0.872, 0.004)
            le = lerp(np.array(a), np.array(tip), u ** 1.05)
            le = le + np.array([-0.6, -0.8]) * 0.010 * math.sin(math.pi * u)
            te = lerp(np.array(te0), np.array(tip), u ** 0.95) + np.array([-0.012, 0.0]) * math.sin(math.pi * u)
        return le, te

    cts = list(-np.array([1.0, 0.95, 0.86, 0.73, 0.57, 0.4, 0.24, 0.1])) + [0.0] + \
        [0.1, 0.24, 0.4, 0.57, 0.73, 0.86, 0.95, 1.0]
    cau = cr.add(make_fin(
        "caudal", cts,
        lambda t: np.array([0, cau_pts(t)[0][1] * L, -cau_pts(t)[0][0] * L]),
        lambda t: np.array([0, cau_pts(t)[1][1] * L, -cau_pts(t)[1][0] * L]),
        lambda t: (1, 0, 0), lambda t: 0.16 - 0.08 * abs(t), m=8, pole0=True, pole1=True))
    cau.chart("caudal")
    cau.fin = ("caudal", 0.8)
    fins.append(cau)

    # ------------------------------------------------------------------ centre of mass
    # (solid body volume; fins are thin)
    body.build_vertices()
    tris = []
    for ids, _, _ in body.faces():
        for k in range(1, len(ids) - 1):
            tris.append((ids[0], ids[k], ids[k + 1]))
    tris = np.array(tris)
    a, b, c = body.V[tris[:, 0]], body.V[tris[:, 1]], body.V[tris[:, 2]]
    vol = np.einsum("ij,ij->i", a, np.cross(b, c)) / 6
    com = ((a + b + c) / 4 * vol[:, None]).sum(0) / vol.sum()
    com[0] = 0.0
    log("shark COM (design space)", com, "body volume %.3f m3" % abs(vol.sum()))

    # ------------------------------------------------------------------ shaders (design space)
    rng = np.random.RandomState(11)
    scars = []
    for k in range(9):
        side = rng.choice([-1, 1])
        x = rng.uniform(0.06, 0.6)
        ver = rng.uniform(-0.3, 0.75)
        ang = rng.uniform(-0.9, 0.9) + (np.pi / 2 if rng.rand() < 0.35 else 0)
        ln = rng.uniform(0.06, 0.28)
        cnt = rng.choice([1, 2, 3, 4], p=[0.35, 0.25, 0.25, 0.15])
        fresh = rng.rand() < 0.2
        scars.append((side, x * L, ver, ang, ln, cnt, rng.uniform(0.012, 0.022), fresh))
    # a bite crescent on the left flank behind the gills
    gill_s = [(0.183 + 0.021 * k) * L for k in range(5)]

    def skin_common(P, x, ver, lat):
        X, Y, Z = P[..., 0], P[..., 1], P[..., 2]
        s = -Z  # metres from the snout
        side = np.sign(X + 1e-9)
        hgt = np.zeros_like(X)
        ao = np.ones_like(X)
        mark = np.zeros_like(X)  # pale scar mask
        # countershading boundary (in the section's vertical parameter)
        vb = (-0.18 - 0.17 * ss(0.05, 0.16, x) - 0.12 * np.exp(-((x - 0.25) / 0.05) ** 2)
              + 0.16 * ss(0.55, 0.74, x) + 0.25 * ss(0.74, 0.8, x))
        jag = 0.09 * fbm(P * np.array([4, 4, 2.2]), 3, 5) + 0.05 * fbm(P * 14, 2, 9) + 0.025 * fbm(P * 40, 2, 3)
        dark = ss(-0.025, 0.025, ver - vb + jag)
        # gill slits: vertical grooves with the rear flap raised
        gl = np.zeros_like(X)
        for k, sg in enumerate(gill_s):
            top_v = 0.52 - 0.04 * k
            bot_v = -0.62 + 0.06 * k
            curve = sg - 0.025 * (ver - 0.0) ** 2 * L * 0.25 + 0.01 * ver
            d = s - curve
            along = ss(bot_v - 0.06, bot_v + 0.06, ver) * (1 - ss(top_v - 0.06, top_v + 0.06, ver))
            groove = np.exp(-(d / 0.0045) ** 2)
            flap = ss(-0.002, 0.006, d) * np.exp(-np.clip(d, 0, None) / 0.03) * (d > -0.002)
            hgt += along * (-0.0035 * groove + 0.0012 * flap)
            gl = np.maximum(gl, along * groove)
            ao *= 1 - 0.55 * along * np.exp(-(d / 0.007) ** 2)
        # lateral line
        ll = np.exp(-((ver - 0.12 - 0.05 * ss(0.3, 0.75, x)) / 0.012) ** 2) * ss(0.2, 0.26, x) * (1 - ss(0.74, 0.8, x))
        hgt += 0.0003 * ll
        # scars
        for (sd, xs0, v0, ang, ln, cnt, sp, fresh) in scars:
            m = side == sd
            if not m.any():
                continue
            hy = (f_top(np.clip(x, 0, X_END)) - f_bot(np.clip(x, 0, X_END))) * 0.5 * L
            yv = ver * hy
            du = s - xs0
            dv = yv - v0 * hy
            ca, sa = math.cos(ang), math.sin(ang)
            a_ = du * ca + dv * sa
            b_ = -du * sa + dv * ca
            for q in range(cnt):
                rq = np.random.RandomState(int(xs0 * 1000) + q)
                off = (q - (cnt - 1) / 2) * sp * rq.uniform(0.7, 1.3)
                curv = rq.uniform(-2.5, 2.5)
                bb = b_ - off - curv * a_ ** 2
                lnq = ln * rq.uniform(0.55, 1.0)
                a0 = a_ - rq.uniform(-0.2, 0.2) * ln
                t = np.clip(a0 / lnq + 0.5, 0, 1)
                inside = ss(0.5, 0.42, np.abs(a0) / lnq)
                wob = 0.0012 * fbm(np.stack([a0 * 40, bb * 0, a0 * 0 + q], -1), 2, 3)
                w = (0.0022 + 0.0012 * rq.rand()) * (1 - (2 * t - 1) ** 2) ** 0.5 + 0.0005
                v = np.exp(-((bb + wob) / w) ** 2) * inside * m
                hgt -= 0.0012 * v
                hgt += 0.0004 * np.exp(-((np.abs(bb + wob) - w * 1.7) / (w * 0.9)) ** 2) * inside * m
                mark = np.maximum(mark, v * (1.3 if fresh else 0.75) * rq.uniform(0.6, 1.0))
        # snout pores (ampullae of Lorenzini) and nostrils
        snout = 1 - ss(0.06, 0.1, x)
        F1, _, _ = worley(P * 90, 21)
        pore = np.exp(-(F1 / 0.18) ** 2) * snout * (np.abs(ver) < 0.9)
        hgt -= 0.0007 * pore
        for sd in (1, -1):
            d = np.sqrt(((s - 0.028 * L) / 0.018) ** 2 + ((X - sd * 0.032 * L) / 0.006) ** 2)
            nos = np.exp(-d ** 2) * (Y < 0)
            hgt -= 0.004 * nos
            ao *= 1 - 0.6 * nos
        # eye sockets
        for (ec, en) in eyes:
            d = np.linalg.norm(P - ec, axis=-1)
            hgt += 0.0035 * np.exp(-((d - 0.028) / 0.008) ** 2) - 0.002 * np.exp(-((d - 0.022) / 0.003) ** 2)
            ao *= 1 - 0.4 * np.exp(-((d - 0.022) / 0.004) ** 2)
        # skin: dermal denticle sheen and broad muscle relief
        micro = fbm(P * np.array([260, 260, 140]), 2, 31)
        hgt += 0.00018 * micro
        hgt += 0.0008 * fbm(P * np.array([9, 9, 4]), 3, 41)
        # flank creases behind the gills / pec base (myomere hints)
        crease = np.sin((s - 0.9) * 2 * np.pi / 0.05 + ver * 3.0) * ss(0.28, 0.36, x) * (1 - ss(0.62, 0.7, x))
        hgt += 0.00025 * crease * (np.abs(ver) < 0.6)
        return dict(dark=dark, hgt=hgt, ao=ao, gill=gl, mark=mark, ll=ll, pore=pore)

    SLATE = np.array([0.205, 0.235, 0.255])
    SLATE2 = np.array([0.14, 0.16, 0.175])
    BELLY = np.array([0.82, 0.81, 0.77])
    FLESH = np.array([0.42, 0.22, 0.22])

    def shade_skin(P, x, ver, lat, extra_dark=0.0):
        c = skin_common(P, x, ver, lat)
        dark = np.clip(c["dark"] + extra_dark, 0, 1)
        var = fbm(P * 1.6, 3, 51)
        var2 = fbm(P * 7, 3, 61)
        top = SLATE * (1 + 0.10 * var + 0.05 * var2)[..., None]
        ridge = ss(0.6, 1.0, ver)
        top = lerp(top, SLATE2, (0.6 * ridge)[..., None])
        top = top + np.array([0.02, 0.01, -0.005]) * ss(0.2, 0.7, fbm(P * 0.9, 2, 71))[..., None]
        bel = BELLY * (1 + 0.04 * var2)[..., None] - 0.06 * ss(0.3, 0.9, fbm(P * 3, 3, 81))[..., None]
        # a soft dusky band just above the boundary (typical white-shark look)
        alb = lerp(bel, top, dark[..., None])
        alb = lerp(alb, alb * 0.55 + np.array([0.12, 0.04, 0.04]), (c["gill"] * 0.8)[..., None])
        alb = lerp(alb, np.array([0.66, 0.63, 0.6]), (np.clip(c["mark"], 0, 1) * 0.55)[..., None])
        alb = alb * (1 - 0.35 * c["pore"])[..., None]
        alb = lerp(alb, alb * 0.82, (c["ll"] * 0.6)[..., None])
        rough = 0.36 + 0.08 * (1 - dark) + 0.05 * var2 + 0.15 * np.clip(c["mark"], 0, 1)
        return alb, rough, c["hgt"], c["ao"]

    def sh_body(sm):
        P, x, ver, lat = sm["P"], sm["x"], sm["ver"], sm["lat"]
        alb, rough, hgt, ao = shade_skin(P, x, ver, lat)
        rc = np.clip(sm["recess"], 0, 1)
        inner = ss(0.35, 0.8, rc)
        fl = FLESH * (1 + 0.15 * fbm(P * 30, 2, 5))[..., None]
        alb = lerp(alb, fl, inner[..., None])
        rough = lerp(rough, 0.25, inner)
        ao = ao * (1 - 0.65 * inner)
        hgt = hgt * (1 - inner) + inner * 0.001 * np.sin(-P[..., 2] * 260)
        # fin roots
        for g in fins:
            pass
        # occlusion around the pectoral roots and the dorsal base
        for side in (1, -1):
            r = pecs[side].root
            d = np.linalg.norm((P - r) * np.array([1, 1, 0.6]), axis=-1)
            ao *= 1 - 0.35 * np.exp(-(d / 0.07) ** 2)
        dz = -P[..., 2] / L
        ao *= 1 - 0.3 * np.exp(-((ver - 1.0) / 0.12) ** 2) * ss(0.33, 0.35, dz) * (1 - ss(0.45, 0.47, dz))
        return dict(albedo=alb, rough=rough, height=hgt, ao=ao)

    def sh_jaw(sm):
        P = sm["P"]
        x = sm["x"]
        js = np.clip(sm["jside"], 0, 1)
        X, Y = P[..., 0], P[..., 1]
        ver = np.full_like(X, -0.9)
        alb, rough, hgt, ao = shade_skin(P, x, ver, np.sign(X))
        fl = FLESH * (1 + 0.15 * fbm(P * 30, 2, 5))[..., None]
        gum = ss(0.2, 0.7, js)
        alb = lerp(alb, fl, gum[..., None])
        rough = lerp(rough, 0.22, gum)
        hgt = hgt * (1 - gum) + gum * 0.0008 * np.sin(-P[..., 2] * 300)
        ao = ao * (1 - 0.6 * gum)
        return dict(albedo=alb, rough=rough, height=hgt, ao=ao)

    def sh_teeth(sm):
        P = sm["P"]
        sh = P[..., 0] * 0
        return dict(albedo=np.zeros(P.shape) + np.array([0.86, 0.84, 0.76]), rough=sh + 0.25, ao=sh + 1.0)

    def sh_eye(sm):
        pol = sm["polar"]
        P = sm["P"]
        base = np.zeros(P.shape) + np.array([0.012, 0.013, 0.016])
        iris = np.exp(-((pol - 0.42) / 0.12) ** 2)
        base = base + np.array([0.03, 0.05, 0.06]) * iris[..., None]
        return dict(albedo=base, rough=0.04 + 0 * pol, ao=1 - 0.5 * ss(1.0, 1.6, pol))

    def sh_fin(sm):
        P, span, chord, side = sm["P"], sm["span"], sm["chord"], sm["side"]
        g = sm["grid"]
        name = g.fin[0]
        s_frac = -P[..., 2] / L
        if name in ("pec", "pelvic"):
            under = ss(0.15, -0.15, side)  # lower face
            tip = ss(0.62, 0.86, span) if name == "pec" else ss(0.7, 0.95, span)
            margin = ss(0.85, 0.98, chord)
            topc = SLATE * (1 + 0.08 * fbm(P * 6, 3, 3))[..., None]
            botc = BELLY * (1 + 0.03 * fbm(P * 9, 2, 4))[..., None]
            botc = lerp(botc, np.array([0.08, 0.085, 0.09]), (np.maximum(tip, 0.7 * margin))[..., None])
            # root of the underside keeps the body tone near the axil
            botc = lerp(botc, SLATE * 1.2, (ss(0.1, -0.05, span) * 0.6)[..., None])
            alb = lerp(topc, botc, under[..., None])
        else:
            dark = np.ones_like(span)
            alb = SLATE * (1 + 0.08 * fbm(P * 6, 3, 3))[..., None]
            if name == "caudal":
                alb = lerp(alb, alb * 0.75, ss(0.6, 1.0, np.abs(span))[..., None])
                alb = lerp(alb, alb * 0.8, ss(0.7, 0.98, chord)[..., None])
            else:
                alb = lerp(alb, alb * 0.72, ss(0.55, 1.0, span)[..., None])
                alb = lerp(alb, alb * 0.8, ss(0.8, 0.98, chord)[..., None])
                if name == "dorsal":
                    # pale nick scars on the trailing edge (individual ID marks)
                    for (sp_, w_) in ((0.38, 0.03), (0.63, 0.02)):
                        nick = np.exp(-((span - sp_) / w_) ** 2) * ss(0.86, 0.97, chord)
                        alb = lerp(alb, np.array([0.55, 0.52, 0.5]), (nick * 0.8)[..., None])
        # fin rays (ceratotrichia) and edge wear
        rays = np.sin(chord * 95 + span * 6) * ss(0.05, 0.3, span) * ss(0.98, 0.6, chord)
        hgt = 0.00022 * rays + 0.00015 * fbm(P * 200, 2, 13)
        fray = ss(0.9, 1.0, chord) * fbm(P * np.array([80, 80, 80]), 2, 7)
        alb = alb * (1 + 0.12 * fray)[..., None]
        ao = 1 - 0.35 * ss(0.12, -0.05, span) * (np.abs(span) < 0.5)
        rough = 0.38 + 0.05 * fbm(P * 20, 2, 17)
        return dict(albedo=alb, rough=rough, height=hgt, ao=ao)

    body.shader = sh_body
    jaw.shader = sh_jaw
    for g in teeth:
        g.shader = sh_teeth
    for g in cr.grids:
        if g.name.startswith("eye"):
            g.shader = sh_eye
        elif hasattr(g, "fin"):
            g.shader = sh_fin

    cr.chart_mult.update({"body": 1.0, "jaw": 0.8, "dorsal": 1.1, "caudal": 0.9, "pec1": 0.9, "pec-1": 0.9,
                          "pelvic": 0.8, "dorsal2": 0.7, "anal": 0.7})

    # ------------------------------------------------------------------ assemble + textures (design space)
    cr.assemble()
    cr.pack()
    cr.write_textures()

    # ------------------------------------------------------------------ move to the centre of mass
    shift = -com
    cr.V = cr.V + shift
    for g in cr.grids:
        g.V = g.V + shift
    hinge = hinge + shift

    # ------------------------------------------------------------------ skeleton
    Jx = np.array([0.0, 0.12, 0.24, 0.35, 0.46, 0.56, 0.65, 0.73, 0.795])
    up = np.array([0, 1.0, 0])
    cr.bone("root", (0, 0, 0), (0, 0, 0.35), None, (1, 0, 0))
    jpts = [np.array([0, 0.0, -x * L]) + shift * np.array([0, 0, 1]) for x in Jx]
    # the spine runs along the body axis (y = 0 in design space)
    jpts = [np.array([0.0, shift[1] + 0.0, -x * L + shift[2]]) for x in Jx]
    for k in range(8):
        cr.bone("spine_%d" % k, jpts[k], jpts[k + 1], "root" if k == 0 else "spine_%d" % (k - 1), up)
    cr.bone("caudal", jpts[8], np.array([0, shift[1] + 0.02, -0.975 * L + shift[2]]), "spine_7", up)
    front = np.array([0, hinge[1] - 0.04, -XM0 * L + shift[2]])
    cr.bone("jaw", hinge, front, "spine_0", (1, 0, 0))
    for side, nm_ in ((1, "pec_L"), (-1, "pec_R")):
        # Godot: facing +Z the shark's left side is +X
        g = pecs[side]
        h = g.root + shift + g.chord_dir * g.Cm * 0.3
        t = g.root + shift + g.span_dir * g.Sm * 0.85 + g.chord_dir * g.Cm * 0.75
        cr.bone(nm_, h, t, "spine_2", (0, 0, 1))
    B = cr.bone_index
    nb = len(cr.bones)

    def spine_w(sfrac):
        u = chain_coord(sfrac, list(Jx) + [0.975])
        Wc = bspline_chain(u, 9)
        W = np.zeros((len(sfrac), nb))
        for k in range(8):
            W[:, B["spine_%d" % k]] = Wc[:, k]
        W[:, B["caudal"]] = Wc[:, 8]
        # rigid head
        rig = 1 - ss(0.085, 0.13, sfrac)
        W *= (1 - rig)[:, None]
        W[:, B["spine_0"]] += rig
        return W

    for g in cr.grids:
        sfr = -(g.V[:, 2] - shift[2]) / L
        W = spine_w(sfr)
        if g.name == "jaw" or g.name.startswith("tl"):
            W[:] = 0
            W[:, B["jaw"]] = 1
        elif g.name.startswith("tu") or g.name.startswith("eye"):
            W[:] = 0
            W[:, B["spine_0"]] = 1
        elif g.name == "body":
            # throat skin behind the jaw follows it partly
            Pd = g.V - shift
            xe = WM * 1.15
            lowr = ss(0.1, -0.35, g.attrs["ver"][g.vrow, g.vcol])
            near = ss(xe, xe * 0.6, np.abs(Pd[:, 0]))
            fz = ss(XMC - 0.005, XMC + 0.012, sfr) * (1 - ss(XT, XT + 0.05, sfr))
            notrec = 1 - ss(0.2, 0.6, g.attrs["recess"][g.vrow, g.vcol])
            wj = 0.65 * lowr * near * fz * notrec
            W *= (1 - wj)[:, None]
            W[:, B["jaw"]] += wj
        elif g.name.startswith("pec") and not g.name.startswith("pelvic"):
            side = g.side
            wp = ss(0.0, 0.3, g.attrs["span"][g.vrow, g.vcol])
            W *= (1 - wp)[:, None]
            W[:, B["pec_L" if side == 1 else "pec_R"]] += wp
        g.W = W
    return cr


# ============================================================================ main
def run(builder, views, posed):
    cr = builder()
    cr.to_blender()
    cr.export()
    if PREVIEW:
        os.makedirs(PREVIEW, exist_ok=True)
        co = setup_preview(1)
        for nm, (pos, tgt, lens) in views.items():
            render(co, pos, tgt, lens, os.path.join(PREVIEW, "%s_%s.png" % (cr.name.lower(), nm)),
                   spp=16 if QUICK else 48)
        for nm, (rots, (pos, tgt, lens)) in posed.items():
            pose(cr.aob, rots)
            render(co, pos, tgt, lens, os.path.join(PREVIEW, "%s_%s.png" % (cr.name.lower(), nm)),
                   spp=16 if QUICK else 48)
        pose(cr.aob, {})
    return cr


SHARK_VIEWS = {
    "side": ((-6.5, 0.3, 0.0), (0, 0, 0), 40),
    "top": ((0.0, 7.0, 0.01), (0, 0, 0), 40),
    "three_quarter": ((-3.6, 1.6, 3.6), (0, 0, 0.2), 40),
    "front_low": ((-1.3, -0.6, 3.2), (0, -0.05, 1.3), 40),
    "head": ((-1.1, 0.25, 2.3), (0, 0.0, 1.35), 50),
    "under": ((0.5, -4.5, 0.4), (0, 0, 0.1), 40),
}
SHARK_POSED = {
    "posed_flex": ({"spine_2": ("X", 10), "spine_3": ("X", 12), "spine_4": ("X", 14), "spine_5": ("X", 14),
                    "spine_6": ("X", 14), "spine_7": ("X", 12), "caudal": ("X", 14), "jaw": ("X", 30),
                    "pec_L": ("X", 15), "pec_R": ("X", -15)},
                   ((-2.4, 0.6, 3.4), (0, 0, 0.7), 42)),
    "posed_flex_top": ({"spine_2": ("X", 10), "spine_3": ("X", 12), "spine_4": ("X", 14), "spine_5": ("X", 14),
                        "spine_6": ("X", 14), "spine_7": ("X", 12), "caudal": ("X", 14)},
                       ((0.0, 7.0, 0.01), (0, 0, 0), 40)),
    "posed_jaw": ({"jaw": ("X", 32), "spine_1": ("X", -6)},
                  ((-0.95, -0.25, 2.4), (0, -0.05, 1.35), 50)),
}

if __name__ == "__main__":
    if "shark" in WHICH:
        run(build_shark, SHARK_VIEWS, SHARK_POSED)
    if "squid" in WHICH and "build_squid" in globals():
        run(globals()["build_squid"], SQUID_VIEWS, SQUID_POSED)
    log("done")
