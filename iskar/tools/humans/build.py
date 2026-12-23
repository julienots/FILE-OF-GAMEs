"""Assemblage d'un personnage : corps, tête, vêtements en haute définition, puis version de jeu, atlas et cuisson."""
import bpy, numpy as np, os, math
from .base import *; from .cloth import *; from . import hair as H, mats

def skin_high(b, hd, c):
    """Peau : tête, mains (le reste est retiré plus tard s'il est couvert), dents et yeux."""
    ob = new_obj("skin", *b.sub(b.body_faces)[:3]); idx = b.sub(b.body_faces)[3]
    m = np.zeros(len(b.V)); m[hd.idx] = hd.beard_mask(1, 1, 1); H.val_attr(ob, "stubble", m[idx])
    m[:] = 0; m[b.group["lips"]] = 1; H.val_attr(ob, "lip", m[idx])
    V = b.V; e = b.eye["l"]; bl = np.exp(-((np.abs(V[:, 0]) - e[0] - .012) ** 2 + (V[:, 2] - e[2] + .035) ** 2) / .02 ** 2) + 1.2 * np.exp(-(V[:, 0] ** 2 + (V[:, 2] - e[2] + .035) ** 2) / .013 ** 2)
    bl *= smooth(e[1] + .03, e[1], V[:, 1]); bl[b.group["ears"]] = .8; H.val_attr(ob, "blush", bl[idx])
    subdiv(ob, 1)
    # Subdivision supplémentaire du visage seulement (sourcils nets).
    active(ob); hz = b.head["neck_01"][2]
    import bmesh
    bm = bmesh.new(); bm.from_mesh(ob.data); ed = [x for x in bm.edges if all(v.co.z > e[2] - .03 and v.co.z < e[2] + .06 and v.co.y < e[1] + .04 for v in x.verts)]
    bmesh.ops.subdivide_edges(bm, edges=ed, cuts=1, use_grid_fill=True, smooth=.0); bm.to_mesh(ob.data); bm.free(); ob.data.polygons.foreach_set("use_smooth", [True] * len(ob.data.polygons))
    P = verts(ob); H.val_attr(ob, "brow", hd.paint(P, c.get("brow", 1.)))
    a = ob.data.attributes.new("mirror", "FLOAT_VECTOR", "POINT"); Q = P.copy(); Q[:, 0] = np.abs(Q[:, 0]); a.data.foreach_set("vector", Q.ravel())
    ob.data.materials.append(mats.skin(c["tone"], c["sat"], c["val"], c["hair"], c.get("stubble", 0), c.get("red", .2)))
    out = [ob] + H.eyes(b)
    em = mats.eye(c["eye"]); [o.data.materials.append(em) for o in out[1:]]
    for n in ("helper-upper-teeth", "helper-lower-teeth"):
        t = new_obj(n[7:], *b.sub(b.faces_of(n))[:3]); t.data.materials.append(mats.flat("b3a583", .35)); subdiv(t, 1); out.append(t)
    return out

def hair_high(hd, c):
    kind, kw = c["hs"]; o = getattr(hd, kind)(**kw); hm = mats.hair(c["hair"]); [x.data.materials.append(hm) for x in o]
    if c.get("beard"):
        for x in hd.beard(**c["beard"]): x.data.materials.append(hm); o.append(x)
    return o

def dressed(name, c, fast=False):
    from .wardrobe import Wardrobe, Piece
    import fer as outfits
    b = Body(c["macro"], c["face"], c["h"]); hd = H.Head(b)
    sk = skin_high(b, hd, c); hr = hair_high(hd, c); T = Tailor(b); T.collider.hide_render = True
    w = Wardrobe(T, hd, fast); w.hair_obs = hr; getattr(outfits, name)(w); group(w)
    return b, hd, sk, hr, w

def group(w):
    """Plaques de meme nom reunies : une seule cuisson au lieu d'une par plaque."""
    from .wardrobe import join
    by = {}; out = []
    for p in w.pieces:
        k = (p.ob.name.split(".")[0], p.weight)
        if k in by and not p.lining and not by[k].lining:
            q = by[k]; ex = getattr(q, "extra", []) + getattr(p, "extra", []); n = k[0]; q.ob = join([q.ob, p.ob]); q.ob.name = n; q.tris += p.tris
            if ex: q.extra = ex
        else: by[k] = p; out.append(p)
    w.pieces = out
