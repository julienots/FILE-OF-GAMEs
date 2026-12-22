"""Lecture minimale des BVH du CMU (version cgspeed 2010 : image 0 = pose en T, face à +Z).
Rend, pour chaque image, la rotation et la position monde de chaque articulation (numpy)."""
import numpy as np

def _rot(axis, deg):
    a = np.radians(deg); c, s = np.cos(a), np.sin(a); z, o = np.zeros_like(a), np.ones_like(a)
    if axis == "X": m = [[o, z, z], [z, c, -s], [z, s, c]]
    elif axis == "Y": m = [[c, z, s], [z, o, z], [-s, z, c]]
    else: m = [[c, -s, z], [s, c, z], [z, z, o]]
    return np.moveaxis(np.array(m), 2, 0)

class Bvh:
    def __init__(self, path):
        txt = open(path).read().split("MOTION")
        names, parents, offs, chans, stack, end = [], [], [], [], [], {}
        tok = txt[0].split(); i = 0
        while i < len(tok):
            t = tok[i]
            if t in ("ROOT", "JOINT"):
                names.append(tok[i + 1]); parents.append(stack[-1] if stack else -1); offs.append(None); chans.append([]); cur = len(names) - 1; i += 2
            elif t == "End": cur = -1; i += 2
            elif t == "{": stack.append(cur); i += 1
            elif t == "}": stack.pop(); i += 1
            elif t == "OFFSET":
                v = np.array([float(x) for x in tok[i + 1:i + 4]])
                if stack[-1] >= 0: offs[stack[-1]] = v
                else: end[stack[-2]] = v
                i += 4
            elif t == "CHANNELS":
                n = int(tok[i + 1]); chans[stack[-1]] = tok[i + 2:i + 2 + n]; i += 2 + n
            else: i += 1
        lines = txt[1].strip().split("\n")
        self.dt = float(lines[1].split(":")[1])
        d = np.array([[float(x) for x in l.split()] for l in lines[2:] if l.strip()])
        n = len(d); self.n = n; self.names = names; self.index = {k: j for j, k in enumerate(names)}
        self.R = np.zeros((n, len(names), 3, 3)); self.P = np.zeros((n, len(names), 3)); c = 0
        for j in range(len(names)):
            R = np.tile(np.eye(3), (n, 1, 1)); T = np.tile(offs[j], (n, 1)).astype(float)
            for ch in chans[j]:
                v = d[:, c]; c += 1
                if ch.endswith("position"): T[:, "XYZ".index(ch[0])] = v
                else: R = R @ _rot(ch[0], v)
            p = parents[j]
            if p < 0: self.R[:, j] = R; self.P[:, j] = T
            else:
                self.R[:, j] = self.R[:, p] @ R
                self.P[:, j] = self.P[:, p] + np.einsum("nij,nj->ni", self.R[:, p], T)
        self.parents = parents
