"""Écrit thor.glb à partir des maillages cuits et des animations. usage : glb_thor.py"""
import pickle, sys, os; from atelier import *; from corps_thor import corps_thor
TMP = "/tmp/claude-0/s/447737256512/scratchpad/cuisson/"
def ecrire(chemin, H, maillages, anims=None, decal=None):
    """H : position de repos des os (rotations de repos nulles sauf decal[os] = matrice 3x3). maillages : [(nom, M, matière)]."""
    g = Glb(); R = {n: (decal or {}).get(n, np.eye(3)) for n in BONES}; nodes = []
    for n in BONES:
        p = PARENT[n]; t = H[n] if not p else R[p].T @ (H[n] - H[p]); q = quat(R[p].T @ R[n] if p else R[n]); d = dict(name=n, translation=[round(float(x), 6) for x in t])
        if abs(q[3]) < .9999999: d["rotation"] = [round(float(x), 7) for x in q]
        ch = [BI[c] for c in BONES if PARENT[c] == n]
        if ch: d["children"] = ch
        nodes.append(d)
    ib = []
    for n in BONES: M = np.eye(4); M[:3, :3] = R[n]; M[:3, 3] = H[n]; ib.append(np.linalg.inv(M).T)
    ib = g.add(np.stack(ib).astype("<f4").reshape(-1, 16), 5126, "MAT4"); ms = []; mats = []
    for nom, M, mat in maillages:
        if mat not in mats: mats.append(mat)
        ms.append(dict(name=nom, primitives=[g.maillage(M, mats.index(mat))])); nodes.append(dict(name=nom, mesh=len(ms) - 1, skin=0))
    nb_ = len(BONES); js = dict(scene=0, scenes=[dict(nodes=[0] + list(range(nb_, nb_ + len(ms))))], nodes=nodes, meshes=ms, materials=[dict(name=m, pbrMetallicRoughness=dict(roughnessFactor=.8, metallicFactor=0.), **(dict(alphaMode="MASK", alphaCutoff=.4, doubleSided=True) if m == "poils" else {})) for m in mats], skins=[dict(inverseBindMatrices=ib, joints=list(range(nb_)), skeleton=0)])
    if anims:
        js["animations"] = []; temps = {}
        for nom, a in anims.items():
            n = len(a["root"]); k = (n, a["fps"])
            if k not in temps: temps[k] = g.add((np.arange(n) / a["fps"]).astype("<f4"), 5126, "SCALAR", mm=True)
            sa, ch = [], []; sa.append(dict(input=temps[k], output=g.add(np.asarray(a["root"]).astype("<f4"), 5126, "VEC3"), interpolation="LINEAR")); ch.append(dict(sampler=0, target=dict(node=0, path="translation")))
            for i, b in enumerate(BONES):
                q = np.asarray(a["rot"])[:, i]
                if np.ptp(q, axis=0).max() < 1e-5: q = q[:1]; t = temps.setdefault((1, 30), None) or temps.__setitem__((1, 30), g.add(np.zeros(1, "<f4"), 5126, "SCALAR", mm=True)) or temps[(1, 30)]
                else: t = temps[k]
                ch.append(dict(sampler=len(sa), target=dict(node=i, path="rotation"))); sa.append(dict(input=t, output=g.add(q.astype("<f4"), 5126, "VEC4"), interpolation="LINEAR"))
            js["animations"].append(dict(name=nom, samplers=sa, channels=ch))
    g.ecrit(chemin, js)
if __name__ == "__main__":
    import tenue
    ma = []
    for f, nom, mat in (("corps", "corps", "corps"), ("poils", "poils", "poils"), ("f3", "f3_armure", "formes"), ("f4", "f4_runes", "formes"), ("f5", "f5_vide", "formes"), ("f6", "f6_origine", "formes")):
        if os.path.exists(TMP + f + ".pkl"): ma.append((nom, pickle.load(open(TMP + f + ".pkl", "rb"))[0], mat))
    an = pickle.load(open(TMP + "anims.pkl", "rb")) if os.path.exists(TMP + "anims.pkl") and "sans" not in sys.argv else None
    from os_repos import repos; H, D = repos(tenue.b.H, tenue.b); ecrire(sys.argv[1] if len(sys.argv) > 1 and sys.argv[1].endswith("glb") else TMP + "thor.glb", H, ma, an, D); print({n: len(m["T"]) for n, m, _ in ma}, "os", len(BONES), "anims", len(an or {}))
