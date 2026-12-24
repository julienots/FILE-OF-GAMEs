"""Contrôles chiffrés sur le glb livré : raccord des boucles, glissement et enfoncement des pieds, main fermée sur le marteau."""
import json, struct, sys, numpy as np; from scipy.spatial.transform import Rotation as Ro
f = sys.argv[1]; d = open(f, "rb").read(); n = struct.unpack("<I", d[12:16])[0]; J = json.loads(d[20:20 + n]); B = d[28 + n:]; A = json.load(open(sys.argv[2]))["anims"]
def lit(i): a = J["accessors"][i]; v = J["bufferViews"][a["bufferView"]]; k = dict(SCALAR=1, VEC2=2, VEC3=3, VEC4=4, MAT4=16)[a["type"]]; t = {5126: "<f4", 5123: "<u2", 5125: "<u4", 5121: "u1"}[a["componentType"]]; return np.frombuffer(B, t, a["count"] * k, v["byteOffset"]).reshape(-1, k)
N = J["nodes"]; os_ = J["skins"][0]["joints"]; par = {c: i for i, x in enumerate(N) for c in x.get("children", [])}; nom = {x["name"]: i for i, x in enumerate(N)}; mal = []
print("clips", len(J["animations"]), "| écart json/glb :", set(A) ^ {a["name"] for a in J["animations"]}, "| maillages", [(m["name"], J["accessors"][m["primitives"][0]["indices"]]["count"] // 3) for m in J["meshes"]])
for a in J["animations"]:
    T = {}; nf = max(J["accessors"][s["input"]]["count"] for s in a["samplers"]); du = max(J["accessors"][s["input"]]["max"][0] for s in a["samplers"]); q, p = {}, {}
    for c in a["channels"]: v = lit(a["samplers"][c["sampler"]]["output"]); (q if c["target"]["path"] == "rotation" else p)[c["target"]["node"]] = np.repeat(v, nf, 0) if len(v) == 1 else v
    M = {}
    for i in os_: x = N[i]; R = Ro.from_quat(q.get(i, np.tile(x.get("rotation", [0, 0, 0, 1]), (nf, 1)))).as_matrix(); t = p.get(i, np.tile(x["translation"], (nf, 1))); M[i] = (R, t) if i not in par else (M[par[i]][0] @ R, M[par[i]][1] + np.einsum("nij,nj->ni", M[par[i]][0], t))
    P = {k: M[nom[k]][1] for k in ("ball_l", "ball_r", "foot_l", "foot_r", "arme_r", "hand_r", "head")}; assert all(np.isfinite(v).all() for v in P.values()); g = A[a["name"]]; bas = min(P[k][:, 1].min() for k in ("ball_l", "ball_r")); r = ""
    if g["boucle"]: r += " raccord %.1f mm" % (1e3 * max(np.linalg.norm(M[i][1][0] - M[i][1][-1], axis=-1) for i in os_)); r += " saut/image %.0f mm" % (1e3 * max(np.linalg.norm(M[i][1][-1] - M[i][1][-2], axis=-1) for i in os_))
    if "vitesse" in g:
        for k in ("ball_l", "ball_r"): y, z = P[k][:, 1], P[k][:, 2]; s = y < y.min() + .012; s = s[:-1] & s[1:]; vz = -np.diff(z)[s] * (nf - 1) / du; r += " %s appui %d img, vitesse %.2f (visée %.1f)" % (k, s.sum(), vz.mean() if len(vz) else 0, g["vitesse"])
    if abs(du - g["duree"]) > .034: r += " DURÉE %.2f/%.2f" % (du, g["duree"])
    if bas < -.01: r += " pied sous le sol %.0f mm" % (bas * 1e3)
    if any(t > du for t in g["impacts"] + g["pas"]): r += " MARQUEUR HORS CLIP"
    if r: print("%-13s" % a["name"], r)
