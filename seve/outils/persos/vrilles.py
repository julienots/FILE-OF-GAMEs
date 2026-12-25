"""Cherche les membres qui se vrillent : rotation d'un os de plus de 100 degrés entre deux images. vrilles.py fichier.glb ..."""
import sys, json, struct, numpy as np
def lire(f):
    b = open(f, "rb").read(); n = struct.unpack("<I", b[12:16])[0]; j = json.loads(b[20:20 + n]); return j, b[28 + n:]
def acc(j, d, i):
    a = j["accessors"][i]; v = j["bufferViews"][a["bufferView"]]; o = v.get("byteOffset", 0) + a.get("byteOffset", 0); k = {"SCALAR": 1, "VEC3": 3, "VEC4": 4}[a["type"]]
    return np.frombuffer(d, "<f4", a["count"] * k, o).reshape(-1, k)
for f in sys.argv[1:]:
    j, d = lire(f); r = {}
    for an in j["animations"]:
        for c in an["channels"]:
            os_ = j["nodes"][c["target"]["node"]]["name"]
            if c["target"]["path"] != "rotation" or not os_.startswith(("cuisse", "jambe", "bras", "avant_bras")): continue
            q = acc(j, d, an["samplers"][c["sampler"]]["output"]); t = acc(j, d, an["samplers"][c["sampler"]]["input"])[:, 0]
            a = np.degrees(2 * np.arccos(np.clip(np.abs((q[1:] * q[:-1]).sum(1)), 0, 1)))
            for i in np.where(a > 100)[0]: r.setdefault(an["name"], []).append(f"{os_}@{t[i]:.2f}:{a[i]:.0f}")
    print(f.split("/")[-1], sum(map(len, r.values())), {k: v[:4] for k, v in r.items()})
