"""Petit écrivain GLB : maillages avec peau, squelette dont tous les os au repos ont l'axe du modèle (rotations simples à animer en code)."""
import json, struct, numpy as np

def ecrit(chemin, os_, maillages):
    """os_ : [(nom, parent ou -1, position monde)] ; maillages : [(nom, [(matiere, dict pos,nor,uv,col,joints,poids,idx)])], repère Godot."""
    tampon = bytearray(); vues = []; acces = []
    def ajoute(a, cible, comp, typ, bornes=False, norm=False):
        while len(tampon) % 4: tampon.append(0)
        vues.append({"buffer": 0, "byteOffset": len(tampon), "byteLength": a.nbytes, **({"target": cible} if cible else {})})
        tampon.extend(a.tobytes())
        d = {"bufferView": len(vues) - 1, "componentType": comp, "count": len(a) if a.ndim > 1 or typ == "SCALAR" else 1, "type": typ}
        if norm: d["normalized"] = True
        if bornes: d["min"] = a.min(0).tolist(); d["max"] = a.max(0).tolist()
        acces.append(d); return len(acces) - 1
    noeuds = []; n = len(os_)
    pos = np.array([o[2] for o in os_], float)
    for i, (nom, par, p) in enumerate(os_):
        t = pos[i] - (pos[par] if par >= 0 else 0)
        noeuds.append({"name": nom, "translation": [float(v) for v in t], "children": [j for j, o in enumerate(os_) if o[1] == i]})
        if not noeuds[-1]["children"]: del noeuds[-1]["children"]
    ibm = np.tile(np.eye(4, dtype=np.float32), (n, 1, 1)); ibm[:, 3, :3] = -pos
    ib = ajoute(ibm.reshape(n, 16).astype(np.float32), None, 5126, "MAT4")
    mats = []; meshes = []; racines = [i for i, o in enumerate(os_) if o[1] < 0]
    for nom, prims in maillages:
        pr = []
        for mat, d in prims:
            if mat not in mats: mats.append(mat)
            at = {"POSITION": ajoute(d["pos"].astype(np.float32), 34962, 5126, "VEC3", True),
                  "NORMAL": ajoute((d["nor"] / np.maximum(np.linalg.norm(d["nor"], axis=1, keepdims=True), 1e-9)).astype(np.float32), 34962, 5126, "VEC3"),
                  "TEXCOORD_0": ajoute(d["uv"].astype(np.float32), 34962, 5126, "VEC2"),
                  "COLOR_0": ajoute((np.clip(d["col"], 0, 1) * 255 + .5).astype(np.uint8), 34962, 5121, "VEC4", norm=True)}
            j = d["joints"].astype(np.uint8); w = d["poids"] / np.maximum(d["poids"].sum(1, keepdims=True), 1e-9)
            at["JOINTS_0"] = ajoute(j, 34962, 5121, "VEC4"); at["WEIGHTS_0"] = ajoute(w.astype(np.float32), 34962, 5126, "VEC4")
            pr.append({"attributes": at, "indices": ajoute(d["idx"].reshape(-1).astype(np.uint32), 34963, 5125, "SCALAR"), "material": mats.index(mat)})
        meshes.append({"name": nom, "primitives": pr})
        noeuds.append({"name": nom, "mesh": len(meshes) - 1, "skin": 0}); racines.append(len(noeuds) - 1)
    g = {"asset": {"version": "2.0", "generator": "Avant l'oeuf"}, "scene": 0, "scenes": [{"nodes": racines}], "nodes": noeuds, "meshes": meshes,
         "materials": [{"name": m, "doubleSided": True} for m in mats], "skins": [{"joints": list(range(n)), "inverseBindMatrices": ib, "skeleton": 0}],
         "accessors": acces, "bufferViews": vues, "buffers": [{"byteLength": len(tampon)}]}
    j = json.dumps(g, separators=(",", ":")).encode(); j += b" " * (-len(j) % 4); tampon.extend(b"\0" * (-len(tampon) % 4))
    with open(chemin, "wb") as f:
        f.write(struct.pack("<4sII", b"glTF", 2, 28 + len(j) + len(tampon))); f.write(struct.pack("<I4s", len(j), b"JSON") + j); f.write(struct.pack("<I4s", len(tampon), b"BIN\0") + tampon)

class Tas:
    """Accumule des morceaux de maillage."""
    def __init__(s): s.l = []; s.n = 0
    def met(s, pos, nor, uv, col, joints, poids, idx):
        s.l.append((pos, nor, uv, col, joints, poids, np.asarray(idx).reshape(-1, 3) + s.n)); s.n += len(pos)
    def sort(s):
        k = ["pos", "nor", "uv", "col", "joints", "poids", "idx"]
        return {n: np.concatenate([x[i] for x in s.l]) for i, n in enumerate(k)}
