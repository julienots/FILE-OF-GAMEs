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
        mat.use_backface_culling = True  # every surface is closed -> glTF doubleSided = false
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


def render(co, pos, tgt, lens, path, w=1280, h=720, spp=48, roll=0.0):
    from mathutils import Quaternion
    scene = bpy.context.scene
    co.data.lens = lens
    co.location = Vector(g2b(pos))
    d = Vector(g2b(tgt)) - co.location
    q = d.to_track_quat("-Z", "Y") @ Quaternion((0.0, 0.0, 1.0), math.radians(roll))
    co.rotation_euler = q.to_euler()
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


# ============================================================================ GIANT SQUID
def build_squid():
    """Architeuthis-like giant squid "la Mere-Encre": mantle 5 m, ~16 m with the tentacles.

    Godot space.  Origin (and root bone) = centre between the eyes.  +Z = towards the mantle tip
    (the squid swims mantle first, so +Z is its travel direction); the arms trail towards -Z.
    +Y = dorsal.  The squid's own right side is +X (its head faces -Z).
    Bones: root -> mantle_0..mantle_2 (collar -> tip, local X = +X: pitch bend);
    root -> arm_<i>_0..7 (base -> tip); root -> tent_L_0..11 / tent_R_0..11; mantle_2 -> fin_L/fin_R;
    root -> eye_L/eye_R.  Arms / tentacles: local X = tangent around the arm crown, so a NEGATIVE
    rotation about local X curls the arm towards the mouth (oral side), positive flares it out.
    Arm i sits at angle 22.5 + 45 i degrees around the crown, measured from dorsal (+Y) towards +X
    (0/7 dorsal pair, 3/4 ventral pair).  tent_R between arms 2 and 3 (+X side), tent_L between 4 and 5.
    Fins: local X = +Z (along the mantle), rotating about X flaps them.
    """
    cr = Creature("Squid", 256 if QUICK else 2048)
    from scipy.interpolate import PchipInterpolator
    ZC, ML = 0.42, 5.0
    mt = np.array([0, .03, .1, .25, .45, .6, .72, .82, .9, .95, .98, 1.0])
    mr = np.array([.40, .415, .45, .49, .485, .44, .36, .26, .165, .095, .045, 0.0])
    fR = PchipInterpolator(mt, mr)
    YS = 0.94  # dorso-ventral flattening

    def Rm(z):
        return float(fR(np.clip((z - ZC) / ML, 0, 1)))

    # ------------------------------------------------------------------ mantle
    NC = 44
    phi = np.pi + 2 * np.pi * np.arange(NC) / NC  # column 0 = ventral midline
    cphi, sphi = np.cos(phi), np.sin(phi)
    zrim = ZC - 0.11 * np.clip(cphi, 0, 1) ** 3 + 0.03 * np.exp(-((phi - np.pi) / 0.35) ** 2)
    R0 = float(fR(0))
    ms = list(np.linspace(0.012, 0.1, 5)) + list(np.linspace(0.13, 0.8, 22)) + \
        list(0.8 + 0.2 * (1 - (1 - np.linspace(0.04, 1, 14)) ** 1.4))
    rows = []
    mpar = []
    # inner lip, rim, outer
    rows.append((R0 - 0.04, zrim + 0.14))
    mpar.append(-0.03)
    rows.append((R0 - 0.022, zrim - 0.004))
    mpar.append(-0.012)
    rows.append((R0 - 0.004, zrim + 0.012))
    mpar.append(0.0)
    for m in ms:
        z = ZC + ML * m
        blend = ss(0.0, 0.06, m)
        zz = lerp(zrim + 0.012 + ML * m, np.full(NC, z), blend)
        rows.append((float(fR(m)), zz))
        mpar.append(m)
    P = np.zeros((len(rows), NC, 3))
    for i, (r, z) in enumerate(rows):
        P[i, :, 0] = r * sphi
        P[i, :, 1] = r * cphi * YS
        P[i, :, 2] = z
    mpar = np.array(mpar)
    mantle = cr.add(Grid("mantle", P, wrap=True, pole1=True,
                         attrs=dict(m=np.repeat(mpar[:, None], NC, 1), dors=np.repeat(cphi[None], len(rows), 0))))
    mantle.chart("mantle_a", 0, 16).chart("mantle_b", 16, None)

    # ------------------------------------------------------------------ head
    EYE_R = 0.15
    eyes = {}
    for side in (1, -1):
        c = np.array([side * 0.305, 0.035, 0.0])
        ax = nrm(np.array([side * 1.0, 0.05, -0.12]))
        eyes[side] = (c, ax)
    hz = np.array([0.66, 0.45, 0.25, 0.08, -0.08, -0.22, -0.34, -0.43, -0.50, -0.555, -0.585])
    hr = np.array([0.335, 0.345, 0.35, 0.355, 0.345, 0.315, 0.28, 0.25, 0.20, 0.12, 0.0])
    fH = PchipInterpolator(hz[::-1], hr[::-1])
    NH = 48
    hphi = np.pi + 2 * np.pi * np.arange(NH) / NH
    zs = np.concatenate([np.linspace(0.66, -0.43, 22), [-0.47, -0.505, -0.535, -0.56, -0.585]])
    PH = np.zeros((len(zs), NH, 3))
    for i, z in enumerate(zs):
        r = float(fH(z))
        X = r * np.sin(hphi)
        Y = r * np.cos(hphi) * YS
        Pt = np.stack([X, Y, np.full(NH, z)], -1)
        for side, (c, ax) in eyes.items():
            v = Pt - c
            along = v @ ax
            rad = np.linalg.norm(v - along[:, None] * ax, axis=-1)
            facing = ss(-0.05, 0.08, along)
            # lid ring (skin rises around the eyeball) and a soft brow
            bump = 0.055 * np.exp(-((rad - 0.14) / 0.05) ** 2) + 0.03 * np.exp(-(rad / 0.3) ** 2)
            dirn = nrm(Pt - np.array([0, 0, z]))
            Pt = Pt + dirn * (bump * facing)[:, None]
        PH[i] = Pt
    head = cr.add(Grid("head", PH, wrap=True, pole1=True,
                       attrs=dict(z=np.repeat(zs[:, None], NH, 1), dors=np.repeat(np.cos(hphi)[None], len(zs), 0))))
    head.chart("head")

    eye_grids = []
    for side, (c, ax) in eyes.items():
        g = cr.add(lathe_sphere("eye%d" % side, c, ax, EYE_R, rows=13, cols=18))
        g.chart("eye")
        g.side = side
        eye_grids.append(g)
        # eyelid torus (skin)
        up = np.array([0, 1.0, 0])
        a = nrm(np.cross(up, ax))
        b = np.cross(ax, a)
        th = np.linspace(0, 2 * np.pi, 7)[:-1]
        ph = np.linspace(0, 2 * np.pi, 26, endpoint=False)
        R1, R2 = 0.128, 0.028
        Pt = np.zeros((7, 26, 3))
        for i, t in enumerate(list(th) + [th[0]]):
            rr = R1 + R2 * math.cos(t)
            hh = 0.06 + R2 * math.sin(t)
            Pt[i] = c + ax * hh + rr * (np.cos(ph)[:, None] * a + np.sin(ph)[:, None] * b)
        Pt[-1] = Pt[0]
        # rows = around the eye (closed by repeating the first row), columns = around the tube
        Pt2 = np.concatenate([Pt[:-1].transpose(1, 0, 2), Pt[:-1].transpose(1, 0, 2)[:1]], 0)
        g2 = cr.add(Grid("lid%d" % side, Pt2, wrap=True,
                         attrs=dict(tube=np.repeat(th[None], 27, 0))))
        g2.chart("lid")
        g2.eye = (c, ax)

    # ------------------------------------------------------------------ funnel
    fz = np.array([0.6, 0.4, 0.2, 0.05, -0.06, -0.12, -0.135, -0.10, -0.04])
    fr = np.array([0.13, 0.13, 0.115, 0.095, 0.078, 0.07, 0.062, 0.05, 0.045])
    fy = np.array([-0.22, -0.25, -0.275, -0.29, -0.30, -0.305, -0.305, -0.30, -0.295])
    NF = 16
    fphi = np.pi + 2 * np.pi * np.arange(NF) / NF
    PF = np.zeros((len(fz), NF, 3))
    for i in range(len(fz)):
        PF[i, :, 0] = fr[i] * 1.25 * np.sin(fphi)
        PF[i, :, 1] = fy[i] + fr[i] * 0.75 * np.cos(fphi)
        PF[i, :, 2] = fz[i]
    funnel = cr.add(Grid("funnel", PF, wrap=True, attrs=dict(fi=np.repeat(np.arange(len(fz))[:, None] / 8.0, NF, 1))))
    funnel.chart("funnel")

    # ------------------------------------------------------------------ buccal mass + beak
    buc = cr.add(lathe_sphere("buccal", np.array([0, 0, -0.56]), np.array([0, 0, -1.0]), 0.085, rows=7, cols=12,
                              squash=0.8))
    buc.chart("buccal")
    PB = np.zeros((3, 8, 3))
    bph = 2 * np.pi * np.arange(8) / 8
    for i, (z, r) in enumerate(((-0.6, 0.035), (-0.66, 0.022), (-0.70, 0.0))):
        PB[i, :, 0] = r * np.cos(bph)
        PB[i, :, 1] = r * np.sin(bph) * 1.3 - 0.01 * i
        PB[i, :, 2] = z
    beak = cr.add(Grid("beak", PB, wrap=True, pole1=True))
    beak.chart("beak")
    cr.chart_px.update({"beak": (16, 16), "buccal": (48, 48)})

    # ------------------------------------------------------------------ fins (custom planform hugging the tip)
    FZ0, FZ1 = ZC + ML * 0.66, ZC + ML * 0.985
    FSPAN = 0.62
    fins = {}
    cf, sidef = foil_columns(7)
    fts = [-0.12, 0.0, 0.15, 0.32, 0.5, 0.68, 0.84, 0.95, 1.0]
    for side in (1, -1):
        Pf = np.zeros((len(fts), len(cf), 3))
        for i, t in enumerate(fts):
            tt = max(t, 0.0)
            # planform in (z, lateral): rounded, widest a bit behind the middle -> heart-shaped pair
            zle = FZ0 + (FZ1 - FZ0) * (0.55 * tt ** 1.5)
            zte = FZ1 - (FZ1 - FZ0) * (0.42 * tt ** 2.2) - 0.0
            zle = lerp(zle, 0.5 * (zle + zte), ss(0.85, 1.0, tt) * 0.9)
            zte = lerp(zte, 0.5 * (zle + zte), ss(0.85, 1.0, tt) * 0.9)
            z = zle + (zte - zle) * cf
            rm = np.array([Rm(q) for q in z])
            lat = rm * 0.86 + FSPAN * t * (1 - 0.15 * np.abs(cf - 0.5))
            ch = abs(zte - zle)
            half = naca_half(cf, 0.07) * ch * (1 - 0.6 * tt) + 0.004
            y = 0.18 * rm + 0.05 * tt + sidef * half
            Pf[i, :, 0] = side * lat
            Pf[i, :, 1] = y
            Pf[i, :, 2] = z
        g = cr.add(Grid("fin%d" % side, Pf, wrap=True, pole1=True,
                        attrs=dict(span=np.repeat(np.array(fts)[:, None], len(cf), 1),
                                   chord=np.repeat(cf[None], len(fts), 0), side=np.repeat(sidef[None], len(fts), 0))))
        g.chart("fin")
        g.side = side
        fins[side] = g

    # ------------------------------------------------------------------ arms + tentacles
    RC, ZCR = 0.215, -0.40
    arm_len = {0: 3.2, 7: 3.2, 1: 3.5, 6: 3.5, 2: 3.6, 5: 3.6, 3: 3.4, 4: 3.4}
    NA_C, NA_R = 14, 44
    arms = []

    def crown_frame(ang, beta, rc, z0):
        rad = np.array([math.sin(ang), math.cos(ang), 0.0])
        base = rad * rc + np.array([0, 0, z0])
        d = nrm(np.array([rad[0] * math.sin(beta), rad[1] * math.sin(beta), -math.cos(beta)]))
        a = nrm(rad - d * np.dot(rad, d))  # aboral (outwards)
        b = np.cross(d, a)  # tangent: local X of the chain bones
        return base, d, a, b

    def arm_section(r, th, oral_depth=0.62, oral_w=1.04, keel=0.12):
        c, s_ = np.cos(th), np.sin(th)
        A = r * c * np.where(c > 0, 1.0, oral_depth)
        kk = np.exp(-((np.abs(np.angle(np.exp(1j * th))) - 0.66 * np.pi) / 0.13) ** 2)
        B = r * s_ * np.where(c > 0, 1.0, oral_w) * (1 + keel * kk)
        return A, B

    def arc_coord(A, B):
        """signed arc length from the oral midline (theta = pi), per ring, on the uv grid (closed)."""
        Ac = np.concatenate([A, A[:1]])
        Bc = np.concatenate([B, B[:1]])
        seg = np.hypot(np.diff(Ac), np.diff(Bc))
        cum = np.concatenate([[0], np.cumsum(seg)])
        mid = cum[len(A) // 2]
        return cum - mid

    def r_arm(t):
        t = np.clip(t, 0, 1)
        return 0.0045 + 0.088 * (1 - t) ** 1.25 * (1 - 0.12 * np.exp(-((t - 0.0) / 0.08) ** 2))

    ths = 2 * np.pi * np.arange(NA_C) / NA_C  # column 0 = aboral midline (seam)
    tA = np.concatenate([[-0.07, -0.03], np.linspace(0, 1, NA_R - 2) ** 1.08])
    for i in range(8):
        ang = math.radians(22.5 + 45 * i)
        La = arm_len[i]
        base, d, a, b = crown_frame(ang, math.radians(8), RC, ZCR)
        Pa = np.zeros((len(tA), NA_C, 3))
        wcoord = np.zeros((len(tA), NA_C + 1))
        rr = np.zeros((len(tA), NA_C + 1))
        for k, t in enumerate(tA):
            r = r_arm(t)
            A, B = arm_section(r, ths)
            Pa[k] = base + d * t * La + A[:, None] * a + B[:, None] * b
            wcoord[k] = arc_coord(A, B)
            rr[k] = r
        tt = np.repeat(tA[:, None], NA_C + 1, 1)
        g = cr.add(Grid("arm%d" % i, Pa, wrap=True, pole1=True,
                        attrs=dict(t=tt, w=wcoord, r=rr, oral=np.repeat(-np.cos(ths)[None], len(tA), 0))))
        g.chart("arm_a", 0, 20).chart("arm_b", 20, None)
        g.frame = (base, d, a, b, La)
        g.idx = i
        arms.append(g)

    # tentacles
    TL = 10.0
    NT_C = 12
    tsT = np.concatenate([[-0.05, -0.02], np.linspace(0, 0.875, 50), 0.875 + 0.125 * np.linspace(0, 1, 34)[1:] ** 0.9])
    tht = 2 * np.pi * np.arange(NT_C) / NT_C
    tents = {}
    for side, nm_ in ((1, "R"), (-1, "L")):
        ang = math.radians(135 if side == 1 else 225)
        base, d, a, b = crown_frame(ang, math.radians(5), 0.14, ZCR + 0.03)
        Pt = np.zeros((len(tsT), NT_C, 3))
        wcoord = np.zeros((len(tsT), NT_C + 1))
        rr = np.zeros((len(tsT), NT_C + 1))
        for k, t in enumerate(tsT):
            # stalk radius, club broadening
            r = 0.05 - 0.022 * ss(0.0, 0.12, t) - 0.004 * ss(0.1, 0.85, t)
            club = ss(0.865, 0.9, t) * (1 - ss(0.955, 1.0, t))
            r = r + 0.012 * club
            r = r * (1 - 0.75 * ss(0.96, 1.0, t))
            ow = 1.0 + 0.9 * club  # oral face (with membranes) broadens on the club
            od = 0.75 - 0.25 * club
            A, B = arm_section(r, tht, oral_depth=od, oral_w=ow, keel=0.1 + 0.35 * club)
            Pt[k] = base + d * t * TL + A[:, None] * a + B[:, None] * b
            wcoord[k] = arc_coord(A, B)
            rr[k] = r
        g = cr.add(Grid("tent%s" % nm_, Pt, wrap=True, pole1=True,
                        attrs=dict(t=np.repeat(tsT[:, None], NT_C + 1, 1), w=wcoord, r=rr,
                                   oral=np.repeat(-np.cos(tht)[None], len(tsT), 0))))
        nst = 52  # rows 0..51 stalk, 51.. club
        g.chart("stalk_a", 0, 14).chart("stalk_b", 14, 27).chart("stalk_c", 27, 39).chart("stalk_d", 39, 51) \
            .chart("club", 51, None)
        g.frame = (base, d, a, b, TL)
        tents[nm_] = g

    cr.chart_mult.update({"mantle_a": 0.62, "mantle_b": 0.62, "head": 0.95, "fin": 0.8, "funnel": 0.6,
                          "arm_a": 1.75, "arm_b": 1.9, "stalk_a": 1.0, "stalk_b": 1.0, "stalk_c": 1.0,
                          "stalk_d": 1.0, "club": 2.6, "lid": 1.2})
    cr.chart_px.update({"eye": (128, 160)})

    # ------------------------------------------------------------------ shaders
    DORS = np.array([0.27, 0.065, 0.105])
    RUST = np.array([0.38, 0.14, 0.075])
    PALE = np.array([0.70, 0.56, 0.52])
    CHROMA = np.array([0.20, 0.035, 0.05])

    def skin(P, dors, scale=1.0, seed=0, vent_pale=1.0):
        """squid skin colour: deep red-purple / rust with chromatophores, paler ventrally."""
        low = fbm(P * 0.7 + seed, 3, 101)
        mid = fbm(P * 3.0 + seed, 3, 111)
        base = lerp(DORS, RUST, ss(-0.4, 0.5, low)[..., None])
        base = base * (1 + 0.18 * mid)[..., None]
        ventral = ss(0.25, -0.55, dors) * vent_pale
        base = lerp(base, PALE * (1 + 0.05 * mid)[..., None], (ventral * 0.85)[..., None])
        # chromatophores: two populations of dots (expanded / contracted)
        F1, cid, _ = worley(P * (70 / scale), 201 + seed)
        size = 0.22 + 0.25 * cid
        dens = lerp(1.0, 0.35, ventral) * (0.55 + 0.6 * ss(-0.35, 0.45, fbm(P * 2.2 + seed, 3, 141)))
        dot = ss(size, size * 0.55, F1) * (cid < dens * 0.85)
        F2, cid2, _ = worley(P * (190 / scale), 301 + seed)
        dot2 = ss(0.3, 0.15, F2) * (cid2 < dens)
        base = lerp(base, CHROMA, (0.75 * dot)[..., None])
        base = lerp(base, base * 0.6, (0.5 * dot2)[..., None])
        # irregular darker blotches
        blot = ss(0.2, 0.55, fbm(P * 1.6 + seed, 3, 121)) * (1 - ventral)
        base = lerp(base, base * 0.7, (0.5 * blot)[..., None])
        hgt = 0.00035 * dot + 0.00012 * dot2 + 0.0004 * fbm(P * np.array([30, 30, 30]), 2, 131)
        rough = 0.3 + 0.08 * mid + 0.06 * ventral
        return base, hgt, rough, ventral

    def sh_mantle(sm):
        P, m, dors = sm["P"], sm["m"], sm["dors"]
        alb, hgt, rough, ven = skin(P, dors)
        # longitudinal muscle relief + fine wrinkles, faint gladius line on the dorsal midline
        ang = np.arctan2(P[..., 0], P[..., 1])
        hgt += 0.0006 * np.sin(ang * 46 + 2 * fbm(P * 2, 2, 7)) * ss(0.02, 0.15, m)
        hgt += 0.0012 * fbm(P * np.array([14, 14, 3]), 3, 9)
        glad = np.exp(-(ang / 0.035) ** 2) * ss(0.05, 0.15, m) * (1 - ss(0.8, 0.95, m))
        hgt += 0.0015 * glad
        alb = lerp(alb, alb * 0.75, (0.6 * glad)[..., None])
        # rim and inner lip
        inner = ss(-0.005, -0.025, m)
        alb = lerp(alb, np.array([0.5, 0.3, 0.28]), inner[..., None])
        ao = 1 - 0.55 * inner - 0.25 * ss(0.03, -0.01, m)
        # fin attachment shadow
        for side in (1, -1):
            ao *= 1 - 0.3 * ss(0.65, 0.7, m) * (1 - ss(0.97, 1.0, m)) * np.exp(-((ang - side * 1.3) / 0.35) ** 2)
        return dict(albedo=alb, rough=rough, height=hgt, ao=ao)

    def sh_head(sm):
        P, z, dors = sm["P"], sm["z"], sm["dors"]
        alb, hgt, rough, ven = skin(P, dors, scale=0.9, seed=3)
        ao = np.ones(P.shape[:-1])
        # nuchal folds behind the eyes, wrinkles in front, silvery sheen around the eyes
        hgt += 0.0011 * np.sin(z * 2 * np.pi / 0.05 + 5 * fbm(P * 3, 2, 5)) * ss(0.12, 0.25, z) * (1 - ss(0.38, 0.45, z)) \
            * ss(-0.3, 0.3, fbm(P * 5, 2, 6))
        hgt += 0.0015 * fbm(P * np.array([10, 10, 25]), 3, 15)
        for side, (c, ax) in eyes.items():
            v = P - c
            along = v @ ax
            rad = np.linalg.norm(v - along[..., None] * ax, axis=-1)
            near = np.exp(-((rad - 0.2) / 0.08) ** 2) * (along > 0)
            folds = np.sin(np.arctan2((v @ np.array([0, 1.0, 0])), (v @ np.array([0, 0, 1.0]))) * 22)
            hgt += 0.0012 * folds * near
            alb = lerp(alb, np.array([0.55, 0.5, 0.52]), (0.35 * near * (1 - ss(0.1, 0.5, fbm(P * 6, 2, 9))))[..., None])
            ao *= 1 - 0.5 * np.exp(-((rad - 0.13) / 0.03) ** 2) * (along > -0.05)
        # inside the mantle opening / crown
        ao *= 1 - 0.6 * ss(0.38, 0.55, z)
        ao *= 1 - 0.5 * ss(-0.36, -0.5, z)
        return dict(albedo=alb, rough=rough, height=hgt, ao=ao)

    def sh_lid(sm):
        P = sm["P"]
        g = sm["grid"]
        c, ax = g.eye
        alb, hgt, rough, ven = skin(P, P[..., 1] / 0.3, scale=0.9, seed=3)
        tube = sm["tube"]
        inner = ss(0.3, -0.6, np.cos(tube))  # inner rim faces the eye
        alb = lerp(alb, np.array([0.62, 0.58, 0.6]), (0.55 * inner)[..., None])
        hgt += 0.0008 * np.sin(sm["FI"] * 9)
        return dict(albedo=alb, rough=rough * 0.8, height=hgt, ao=1 - 0.35 * inner)

    def sh_eye(sm):
        pol = sm["polar"]
        P = sm["P"]
        g = sm["grid"]
        sh = np.zeros(pol.shape)
        pupil = ss(0.40, 0.30, pol)
        ring = ss(0.36, 0.46, pol) * ss(0.78, 0.6, pol)
        c_, ax_ = eyes[g.side]
        v_ = P - c_
        an_ = np.arctan2(v_[..., 1], v_[..., 2] + 1e-9)
        streak = fbm(np.stack([np.cos(an_) * 4, np.sin(an_) * 4, pol * 5 + g.side], -1), 3, 41)
        alb = np.zeros(P.shape) + np.array([0.03, 0.03, 0.04])
        alb = lerp(alb, np.array([0.005, 0.005, 0.008]), pupil[..., None])
        iris = np.array([0.42, 0.42, 0.40]) * (0.75 + 0.35 * streak)[..., None]
        alb = lerp(alb, iris, (ring * (0.65 + 0.3 * ss(0.45, 0.55, pol)))[..., None])
        alb = lerp(alb, np.array([0.08, 0.05, 0.05]), ss(0.9, 1.3, pol)[..., None])
        hgt = 0.0006 * ring * streak
        return dict(albedo=alb, rough=0.03 + sh + 0.25 * ss(0.95, 1.2, pol), height=hgt, ao=1 - 0.6 * ss(0.85, 1.2, pol))

    def sh_funnel(sm):
        P = sm["P"]
        alb, hgt, rough, ven = skin(P, -np.ones(P.shape[:-1]) * 0.6, seed=5)
        fi = sm["fi"]
        inner = ss(0.78, 0.9, fi)
        alb = lerp(alb, np.array([0.3, 0.12, 0.12]), inner[..., None])
        return dict(albedo=alb, rough=rough, height=hgt + 0.001 * np.sin(fi * 50), ao=(1 - 0.6 * inner) * (1 - 0.4 * ss(0.3, 0.0, fi)))

    def sh_buccal(sm):
        P = sm["P"]
        pol = sm["polar"]
        alb = np.zeros(P.shape) + np.array([0.6, 0.38, 0.36])
        alb = alb * (1 + 0.1 * fbm(P * 40, 2, 3))[..., None]
        hgt = 0.002 * np.sin(np.arctan2(P[..., 1], P[..., 0]) * 7) * ss(0.2, 0.8, pol)
        return dict(albedo=alb, rough=0.3 + 0 * pol, height=hgt, ao=0.55 + 0 * pol)

    def sh_beak(sm):
        P = sm["P"]
        return dict(albedo=np.zeros(P.shape) + np.array([0.08, 0.05, 0.035]), rough=0.25 + 0 * P[..., 0])

    def sh_fin(sm):
        P, span, chord, side = sm["P"], sm["span"], sm["chord"], sm["side"]
        dors = np.where(side >= 0, 0.8, -0.6)
        alb, hgt, rough, ven = skin(P, dors, scale=0.8, seed=7, vent_pale=0.8)
        # radial muscle striations + paler, thinner margin
        hgt += 0.0005 * np.sin(chord * 70) * ss(0.05, 0.3, span)
        edge = ss(0.8, 1.0, span) + ss(0.12, 0.0, np.minimum(chord, 1 - chord)) * ss(0.2, 0.5, span)
        alb = lerp(alb, alb * 1.35 + 0.05, (0.35 * np.clip(edge, 0, 1))[..., None])
        return dict(albedo=alb, rough=rough, height=hgt, ao=1 - 0.3 * ss(0.1, -0.05, span))

    def suckers(s, w, D, rows_w, spacing, phase_tab, s_tab, stagger=True):
        """height / albedo masks for rows of suckers. s, w in metres; D diameter (array)."""
        phi_ = np.interp(s, s_tab, phase_tab)
        hgt = np.zeros_like(s)
        rim = np.zeros_like(s)
        cup = np.zeros_like(s)
        ring = np.zeros_like(s)
        for k, wr in enumerate(rows_w):
            off = 0.5 * (k % 2) if stagger else 0.0
            f = phi_ + off
            da = (f - np.round(f)) * spacing
            dw = w - wr
            rho = np.sqrt(da ** 2 + dw ** 2) / (0.5 * D)
            hgt += D * (0.22 * ss(1.15, 0.8, rho) - 0.12 * ss(0.62, 0.2, rho))
            rim = np.maximum(rim, ss(1.05, 0.85, rho))
            cup = np.maximum(cup, ss(0.62, 0.35, rho))
            ring = np.maximum(ring, np.exp(-((rho - 0.62) / 0.08) ** 2))
        return hgt, rim, cup, ring

    SUCK = np.array([0.88, 0.80, 0.74])
    RINGC = np.array([0.62, 0.46, 0.30])
    CUPC = np.array([0.50, 0.30, 0.28])

    # arm sucker phase: spacing proportional to the local diameter
    tt_ = np.linspace(0, 1, 2000)
    LA_N = 3.5
    D_arm = lambda t: 0.5 * r_arm(t) * 1.0 + 0.003
    sp_arm = 1.1 * D_arm(tt_)
    s_tab_arm = tt_ * LA_N
    ph_arm = np.concatenate([[0], np.cumsum(np.diff(s_tab_arm) / sp_arm[1:])])

    def sh_arm(sm):
        P, t, w, r, oral = sm["P"], sm["t"], sm["w"], sm["r"], sm["oral"]
        s = np.clip(t, 0, 1) * LA_N
        dors = -oral  # aboral side = "dorsal" colouring, oral side pale
        alb, hgt, rough, ven = skin(P, dors * 0.9 + 0.1, scale=0.8, seed=11)
        D = D_arm(np.clip(t, 0, 1))
        spc = 1.1 * D
        hs, rim, cup, ring = suckers(s, w, D, [-0.5 * r * 1.0, 0.5 * r * 1.0], spc, ph_arm, s_tab_arm)
        oralm = ss(0.35, 0.6, oral) * ss(-0.02, 0.03, t)
        hgt = hgt + hs * oralm
        alb = lerp(alb, PALE * 1.05, (ss(0.1, 0.5, oral) * 0.8)[..., None])
        alb = lerp(alb, SUCK, (rim * oralm)[..., None])
        alb = lerp(alb, RINGC, (ring * oralm * 0.8)[..., None])
        alb = lerp(alb, CUPC, (cup * oralm * 0.9)[..., None])
        # aboral transverse wrinkles + protective membrane edge ridges with trabeculae
        hgt += 0.00028 * np.sin(s * 2 * np.pi / (0.7 * r + 0.006) + 4 * fbm(P * 6, 2, 8)) * ss(0.2, -0.5, oral) \
            * ss(0.0, 0.05, t) * ss(-0.4, 0.4, fbm(P * 4, 2, 9))
        memb = np.exp(-((np.abs(w) - 1.0 * r * 1.15) / (0.18 * r)) ** 2)
        hgt += r * 0.04 * memb * (0.6 + 0.4 * np.sin(s * 2 * np.pi / (1.1 * D)))
        ao = (1 - 0.45 * cup * oralm) * (1 - 0.5 * ss(0.03, -0.06, t))
        rough = lerp(rough, 0.42, rim * oralm)
        return dict(albedo=alb, rough=rough, height=hgt, ao=ao)

    # tentacle stalk: sparse small suckers / knobs on the distal stalk; club: 4 rows
    tt2 = np.linspace(0.85, 1.0, 3000)
    s2 = tt2 * TL

    def club_D(t):
        manus = ss(0.885, 0.91, t) * (1 - ss(0.95, 0.975, t))
        return 0.012 + 0.03 * manus + 0.006 * ss(0.875, 0.89, t) * (1 - manus)

    sp_club = 1.05 * club_D(tt2)
    ph_club = np.concatenate([[0], np.cumsum(np.diff(s2) / sp_club[1:])])

    def sh_tent(sm):
        P, t, w, r, oral = sm["P"], sm["t"], sm["w"], sm["r"], sm["oral"]
        s = np.clip(t, 0, 1) * TL
        alb, hgt, rough, ven = skin(P, -oral * 0.9 + 0.1, scale=0.7, seed=13)
        alb = lerp(alb, PALE * 1.03, (ss(0.1, 0.5, oral) * 0.75)[..., None])
        oralm = ss(0.3, 0.6, oral)
        club = ss(0.87, 0.885, t)
        # stalk: small paired suckers + knobs every ~9 cm on the distal half
        Ds = 0.011
        f = s / 0.09
        da = (f - np.round(f)) * 0.09
        stalk_m = ss(0.35, 0.45, t) * (1 - club)
        hst = np.zeros_like(s)
        rim_s = np.zeros_like(s)
        for k, wr in enumerate((-0.35 * r, 0.35 * r)):
            dd = np.sqrt((da + (0.045 if k else 0.0) - 0.045 * k) ** 2 + (w - wr) ** 2) / (0.5 * Ds)
            hst += Ds * (0.12 * np.exp(-((dd - 0.8) / 0.18) ** 2) - 0.15 * ss(0.7, 0.2, dd))
            rim_s = np.maximum(rim_s, ss(1.05, 0.8, dd))
        hgt = hgt + hst * stalk_m * oralm
        alb = lerp(alb, SUCK, (rim_s * stalk_m * oralm * 0.7)[..., None])
        # club
        D = club_D(np.clip(t, 0, 1))
        bw = 1.0 * r * (1 + 0.9 * club)
        rows_w = [-0.78 * bw, -0.27 * bw, 0.27 * bw, 0.78 * bw]
        hs = np.zeros_like(s)
        rim = np.zeros_like(s)
        cup = np.zeros_like(s)
        ring = np.zeros_like(s)
        for k, wr in enumerate(rows_w):
            scale = 1.0 if k in (1, 2) else 0.55
            h_, r_, c_, g_ = suckers(s, w, D * scale, [wr], 1.05 * D, ph_club + (0.5 if k % 2 else 0), s2,
                                     stagger=False)
            hs += h_
            rim = np.maximum(rim, r_)
            cup = np.maximum(cup, c_)
            ring = np.maximum(ring, g_)
        cm = club * oralm * ss(0.997, 0.985, t)
        hgt = hgt + hs * cm
        alb = lerp(alb, SUCK, (rim * cm)[..., None])
        alb = lerp(alb, RINGC, (ring * cm * 0.85)[..., None])
        alb = lerp(alb, CUPC, (cup * cm * 0.9)[..., None])
        # club protective membranes / keel
        memb = np.exp(-((np.abs(w) - 1.15 * bw) / (0.12 * bw + 1e-4)) ** 2) * club
        hgt += 0.002 * memb * np.sin(s * 2 * np.pi / 0.03)
        hgt += 0.0004 * np.sin(s * 2 * np.pi / 0.035) * ss(0.2, -0.5, oral) * (1 - club)
        ao = (1 - 0.45 * cup * cm) * (1 - 0.5 * ss(0.03, -0.04, t))
        rough = lerp(rough, 0.42, rim * cm)
        return dict(albedo=alb, rough=rough, height=hgt, ao=ao)

    mantle.shader = sh_mantle
    head.shader = sh_head
    funnel.shader = sh_funnel
    buc.shader = sh_buccal
    beak.shader = sh_beak
    for g in cr.grids:
        if g.name.startswith("eye"):
            g.shader = sh_eye
        elif g.name.startswith("lid"):
            g.shader = sh_lid
        elif g.name.startswith("fin"):
            g.shader = sh_fin
        elif g.name.startswith("arm"):
            g.shader = sh_arm
        elif g.name.startswith("tent"):
            g.shader = sh_tent

    cr.assemble()
    cr.pack()
    cr.write_textures()

    # ------------------------------------------------------------------ skeleton
    cr.bone("root", (0, 0, 0), (0, 0, 0.35), None, (1, 0, 0))
    mj = [ZC + 0.03, ZC + 0.03 + ML / 3, ZC + 0.03 + 2 * ML / 3, ZC + ML]
    for k in range(3):
        cr.bone("mantle_%d" % k, (0, 0, mj[k]), (0, 0, mj[k + 1]), "root" if k == 0 else "mantle_%d" % (k - 1),
                (1, 0, 0))

    def chain_joints(Ltot, n, ratio):
        ls = ratio ** np.arange(n)
        ls = ls / ls.sum() * Ltot
        return np.concatenate([[0], np.cumsum(ls)])

    arm_j = {}
    for g in arms:
        base, d, a, b, La = g.frame
        jn = chain_joints(La * 0.985, 8, 0.86)
        arm_j[g.idx] = jn
        for k in range(8):
            cr.bone("arm_%d_%d" % (g.idx, k), base + d * jn[k], base + d * jn[k + 1],
                    "root" if k == 0 else "arm_%d_%d" % (g.idx, k - 1), b)
    tent_j = {}
    for nm_, g in tents.items():
        base, d, a, b, TLL = g.frame
        jn = chain_joints(TLL * 0.99, 12, 0.93)
        tent_j[nm_] = jn
        for k in range(12):
            cr.bone("tent_%s_%d" % (nm_, k), base + d * jn[k], base + d * jn[k + 1],
                    "root" if k == 0 else "tent_%s_%d" % (nm_, k - 1), b)
    for side, nm_ in ((-1, "fin_L"), (1, "fin_R")):
        zm = 0.5 * (FZ0 + FZ1)
        h = np.array([side * Rm(zm) * 0.8, 0.18 * Rm(zm), zm])
        t = np.array([side * (Rm(zm) * 0.86 + FSPAN * 0.85), 0.18 * Rm(zm) + 0.05, zm + 0.05])
        cr.bone(nm_, h, t, "mantle_2", (0, 0, 1))
    for side, nm_ in ((-1, "eye_L"), (1, "eye_R")):
        c, ax = eyes[side]
        cr.bone(nm_, c, c + ax * 0.2, "root", (0, 1, 0))
    B = cr.bone_index
    nb = len(cr.bones)

    def mantle_w(z):
        u = chain_coord(z, mj)
        Wc = bspline_chain(u, 3)
        W = np.zeros((len(z), nb))
        for k in range(3):
            W[:, B["mantle_%d" % k]] = Wc[:, k]
        return W

    for g in cr.grids:
        V = g.V
        W = np.zeros((len(V), nb))
        if g.name == "mantle":
            W = mantle_w(V[:, 2])
        elif g.name in ("head", "funnel"):
            wm = ss(0.38, 0.62, V[:, 2])
            W = mantle_w(V[:, 2]) * wm[:, None]
            W[:, B["root"]] += 1 - wm
        elif g.name.startswith("fin"):
            sp_ = g.attrs["span"][g.vrow, g.vcol]
            wf = ss(0.0, 0.4, sp_)
            W = mantle_w(V[:, 2]) * (1 - wf)[:, None]
            W[:, B["fin_L" if g.side == -1 else "fin_R"]] += wf
        elif g.name.startswith("eye"):
            W[:, B["eye_L" if g.side == -1 else "eye_R"]] = 1
        elif g.name.startswith("arm") or g.name.startswith("tent"):
            base, d, a, b, Lc = g.frame
            s = (V - base) @ d
            if g.name.startswith("arm"):
                jn = arm_j[g.idx]
                pre = "arm_%d_" % g.idx
            else:
                nm_ = g.name[-1]
                jn = tent_j[nm_]
                pre = "tent_%s_" % nm_
            n = len(jn) - 1
            Wc = bspline_chain(chain_coord(s, jn), n)
            for k in range(n):
                W[:, B[pre + str(k)]] = Wc[:, k]
            wr = 1 - ss(-0.25, 0.08, s)
            W *= (1 - wr)[:, None]
            W[:, B["root"]] += wr
        else:
            W[:, B["root"]] = 1
        g.W = W
    return cr


SQUID_VIEWS = {
    "side": ((-15.5, 1.0, -2.6), (0, 0, -2.6), 35),
    "top": ((0.0, 19.0, -2.6), (0, 0, -2.6), 35, 90),
    "three_quarter": ((-6.5, 3.2, 6.0), (0, 0, 0.8), 38),
    "head": ((-2.2, 0.6, -1.0), (0, 0, -0.3), 40),
    "eye": ((-1.25, 0.2, -0.35), (-0.3, 0.03, 0.0), 50),
    "arms_oral": ((1.4, -0.4, -3.4), (0, 0, -2.0), 35),
    "club": ((0.3, -0.3, -9.35), (0.71, -0.71, -9.95), 42),
}


def _squid_curl(deg_arm, deg_tent, reach=False):
    r = {}
    for i in range(8):
        for k in range(8):
            r["arm_%d_%d" % (i, k)] = ("X", -deg_arm * (0.6 + 0.08 * k))
    for nm_ in ("L", "R"):
        for k in range(12):
            if reach:
                r["tent_%s_%d" % (nm_, k)] = ("X", (12 if k < 3 else -4) if k < 9 else -22)
            else:
                r["tent_%s_%d" % (nm_, k)] = ("X", -deg_tent)
    r["fin_L"] = ("X", 20)
    r["fin_R"] = ("X", -20)
    r["mantle_1"] = ("X", 6)
    r["mantle_2"] = ("X", 8)
    return r


SQUID_POSED = {
    "posed_curl": (_squid_curl(22.5, 15.0), ((-7.0, 2.5, -3.0), (0, 0, -1.2), 38)),
    "posed_reach": (_squid_curl(14.0, 0.0, reach=True), ((-11.0, 4.0, -1.5), (0, 0, -3.5), 38)),
    "posed_curl_close": (_squid_curl(22.5, 15.0), ((-2.5, -1.2, -2.5), (0, -0.2, -1.2), 35)),
}


# ============================================================================ main
def run(builder, views, posed):
    cr = builder()
    cr.to_blender()
    cr.export()
    if PREVIEW:
        os.makedirs(PREVIEW, exist_ok=True)
        co = setup_preview(1)
        only = os.environ.get("CREATURE_VIEWS", "")
        for nm, v in views.items():
            if only and nm not in only.split(","):
                continue
            render(co, v[0], v[1], v[2], os.path.join(PREVIEW, "%s_%s.png" % (cr.name.lower(), nm)),
                   spp=16 if QUICK else 48, roll=v[3] if len(v) > 3 else 0.0)
        for nm, (rots, (pos, tgt, lens)) in posed.items():
            if only and nm not in only.split(","):
                continue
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
