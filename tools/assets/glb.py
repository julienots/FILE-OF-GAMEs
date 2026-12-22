"""Écriture minimale de GLB : maillages nommés, une primitive par matière (position, normale, uv, couleur)."""
import json, struct
import numpy as np


def write(path, meshes):
    """meshes = {nom: [(matière, P, N, UV, C ou None, I)]}"""
    blob = bytearray(); views, accs, ms, nodes, mats = [], [], [], [], []
    def acc(a, typ, ct, target, mm=False):
        while len(blob) % 4: blob.append(0)
        views.append({"buffer": 0, "byteOffset": len(blob), "byteLength": a.nbytes, "target": target}); blob.extend(a.tobytes())
        d = {"bufferView": len(views) - 1, "componentType": ct, "count": len(a), "type": typ}
        if mm: d["min"], d["max"] = a.min(0).tolist(), a.max(0).tolist()
        accs.append(d); return len(accs) - 1
    for name, ps in meshes.items():
        pr = []
        for mat, P, N, U, C, I in ps:
            if mat not in mats: mats.append(mat)
            N = np.asarray(N, np.float32); N = N / np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-6)
            at = {"POSITION": acc(np.asarray(P, np.float32), "VEC3", 5126, 34962, True), "NORMAL": acc(N.astype(np.float32), "VEC3", 5126, 34962), "TEXCOORD_0": acc(np.asarray(U, np.float32), "VEC2", 5126, 34962)}
            if C is not None: at["COLOR_0"] = acc(np.asarray(np.clip(C, 0, 1), np.float32), "VEC4", 5126, 34962)
            pr.append({"attributes": at, "indices": acc(np.asarray(I, np.uint32).ravel(), "SCALAR", 5125, 34963), "material": mats.index(mat)})
        ms.append({"name": name, "primitives": pr}); nodes.append({"mesh": len(ms) - 1, "name": name})
    j = json.dumps({"asset": {"version": "2.0"}, "scene": 0, "scenes": [{"nodes": list(range(len(nodes)))}], "nodes": nodes, "meshes": ms, "materials": [{"name": m, "doubleSided": True} for m in mats],
                    "accessors": accs, "bufferViews": views, "buffers": [{"byteLength": len(blob)}]}).encode()
    j += b" " * (-len(j) % 4); blob += b"\0" * (-len(blob) % 4)
    open(path, "wb").write(struct.pack("<III", 0x46546C67, 2, 28 + len(j) + len(blob)) + struct.pack("<II", len(j), 0x4E4F534A) + j + struct.pack("<II", len(blob), 0x004E4942) + bytes(blob))
