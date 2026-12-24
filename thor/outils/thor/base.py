"""Corps de Thor : données MakeHuman CC0 (paquet npm ara3d-data), lues directement, sans extension Blender.
Repère de travail = celui du glb et de Godot : x vers la gauche du personnage, y en haut, z devant. Mètres."""
import os, json, gzip, numpy as np
NPM = os.environ.get("ISKAR_NPM", "/opt/npm"); MH = NPM + "/ara3d-data/package/assets/"
CAT = json.load(open(MH + "catalog.json"))
DOIGTS = ("thumb", "index", "middle", "ring", "pinky")
BONES = ["pelvis", "spine_01", "spine_02", "spine_03", "neck_01", "head", "jaw", "lids"]
PARENT = dict(pelvis="", spine_01="pelvis", spine_02="spine_01", spine_03="spine_02", neck_01="spine_03", head="neck_01", jaw="head", lids="head")
def _os(n, p): BONES.append(n); PARENT[n] = p
for s in "lr":
    for a, b in (("clavicle", "spine_03"), ("upperarm", "clavicle_"), ("upperarm_twist", "upperarm_"), ("lowerarm", "upperarm_"), ("lowerarm_twist", "lowerarm_"), ("hand", "lowerarm_")): _os(a + "_" + s, b + s if b.endswith("_") else b)
    for d in DOIGTS:
        for i in (1, 2, 3): _os("%s_0%d_%s" % (d, i, s), "hand_" + s if i == 1 else "%s_0%d_%s" % (d, i - 1, s))
    for a, b in (("thigh", "pelvis"), ("calf", "thigh_"), ("foot", "calf_"), ("ball", "foot_")): _os(a + "_" + s, b + s if b.endswith("_") else b)
for n, p in (("barbe_01", "jaw"), ("barbe_02", "barbe_01"), ("barbe_03", "barbe_02"), ("natte_01", "head"), ("natte_02", "natte_01"), ("natte_03", "natte_02"),
             ("jupe_av", "pelvis"), ("jupe_ar", "pelvis"), ("jupe_l", "pelvis"), ("jupe_r", "pelvis"), ("arme_r", "hand_r"), ("arme_l", "hand_l"), ("cape_l", "spine_03"), ("cape_r", "spine_03")): _os(n, p)
BI = {b: i for i, b in enumerate(BONES)}
def paquet(f):
    b = gzip.open(MH + f).read(); n = int.from_bytes(b[4:8], "little"); d = json.loads(b[8:8 + n].decode().rstrip("\0 ")); o = 8 + n; T = dict(Uint32Array="<u4", Float32Array="<f4", Uint8Array="u1", Uint16Array="<u2", Int32Array="<i4", Int16Array="<i2")
    return d["meta"], {a["name"]: np.frombuffer(b, T[a["type"]], a["length"], o + a["offset"]) for a in d["arrays"]}
_cib = None
def cible(n):
    """Déplacement d'une cible MakeHuman : (indices, vecteurs)."""
    global _cib
    if _cib is None: _cib = paquet("targets.pack")
    m, a = _cib; o, k, e = m["targets"][n]; f = lambda c: ((a[c + "hi"][o:o + k].astype(np.uint16) << 8) | a[c + "lo"][o:o + k]).astype(np.uint16).cumsum(dtype=np.uint16).view(np.int16).astype(float) * e
    return np.cumsum(a["idx"][o:o + k].astype(np.int64)), np.stack([f("x"), f("y"), f("z")], 1)
def _os_mh(n):
    """Os du squelette MakeHuman -> (os du jeu)."""
    s = {".L": "_l", ".R": "_r"}.get(n[-2:], ""); k = n[:-2] if s else n
    D = {"root": "pelvis", "pelvis": "pelvis", "spine05": "pelvis", "spine04": "spine_01", "spine03": "spine_02", "spine02": "spine_03", "spine01": "spine_03", "breast": "spine_03", "neck01": "neck_01", "neck02": "neck_01", "neck03": "head", "head": "head", "jaw": "jaw",
         "clavicle": "clavicle", "shoulder01": "clavicle", "upperarm01": "upperarm", "upperarm02": "upperarm_twist", "lowerarm01": "lowerarm", "lowerarm02": "lowerarm_twist", "wrist": "hand", "upperleg01": "thigh", "upperleg02": "thigh", "lowerleg01": "calf", "lowerleg02": "calf", "foot": "foot", "orbicularis03": "lids"}
    if k in D: r = D[k]
    elif k.startswith("metacarpal"): r = "hand"
    elif k.startswith("finger"): r = "%s_0%s" % (DOIGTS[int(k[6]) - 1], k[8])
    elif k.startswith("toe"): r = "ball"
    elif k.startswith("tongue") or k in ("special04", "oris01", "oris02", "oris06", "oris07"): r = "jaw"
    else: r = "head"
    return r + s if (r + s) in BI else r
class Corps:
    def __init__(b, macro, cibles, taille):
        m, a = paquet("base.pack"); V = a["positions"].reshape(-1, 3).astype(float).copy(); b.regions = a["regions"]
        for n, w in {**macro, **cibles}.items():
            if abs(w) > 1e-6: i, d = cible(n); np.add.at(V, i, d * w)
        nb = 13380; V[:, 1] -= V[:nb, 1].min(); k = taille / V[:nb, 1].max(); V *= k; b.k = k; b.V = V; b.nb = nb
        b.F = a["faceVerts"].reshape(-1, 4).astype(int); b.FU = a["faceUVs"].reshape(-1, 4).astype(int); b.uv = a["uvs"].reshape(-1, 2).astype(float); b.corps = (b.F < nb).all(1)
        W = np.zeros((len(V), len(BONES))); o, wb, wv = a["wOff"].astype(int), a["wBone"].astype(int), a["wVal"]; vi = np.repeat(np.arange(len(V)), np.diff(o)); np.add.at(W, (vi, np.array([BI[_os_mh(x["name"])] for x in m["bones"]])[wb]), wv)
        J = lambda n: V[m["joints"][n]].mean(0); b.J = J; H = {}
        for s, S in (("l", "L"), ("r", "R")):
            for n, q in (("clavicle", "clavicle"), ("upperarm", "upperarm01"), ("upperarm_twist", "upperarm02"), ("lowerarm", "lowerarm01"), ("lowerarm_twist", "lowerarm02"), ("hand", "wrist"), ("thigh", "upperleg01"), ("calf", "lowerleg01"), ("foot", "foot")): H[n + "_" + s] = J("%s.%s____head" % (q, S))
            for i, d in enumerate(DOIGTS):
                for j in (1, 2, 3): H["%s_0%d_%s" % (d, j, s)] = J("finger%d-%d.%s____head" % (i + 1, j, S))
                H["%s_bout_%s" % (d, s)] = J("finger%d-3.%s____tail" % (i + 1, S))
            H["ball_" + s] = np.mean([J("toe%d-1.%s____head" % (i, S)) for i in (1, 2, 3)], 0); H["orteil_" + s] = J("toe2-3.%s____tail" % S); H["oeil_" + s] = J("eye.%s____head" % S)
        H["pelvis"] = np.array([0, H["thigh_l"][1] + .015, H["thigh_l"][2] - .01])
        H["spine_01"] = J("spine04____head"); H["spine_02"] = J("spine03____head"); H["spine_03"] = J("spine02____head"); H["neck_01"] = J("neck01____head"); H["head"] = J("neck03____head"); H["jaw"] = J("jaw____head"); H["machoire"] = J("jaw____tail"); H["sommet"] = np.array([0, V[:nb, 1].max(), H["head"][2]])
        H["lids"] = (H["oeil_l"] + H["oeil_r"]) / 2
        for n in H: # tout ce qui est au milieu l'est exactement
            if n[-2:] not in ("_l", "_r"): H[n][0] = 0
        b.H = H; s = W.sum(1); W[s < 1e-6, 0] = 1; b.W = W / W.sum(1, keepdims=True)
    def tris(b, faces=None, garde=None):
        """Triangles et uv par coin, pour les faces choisies (corps par défaut)."""
        f = np.nonzero(b.corps if faces is None else faces)[0]
        if garde is not None: f = f[garde[b.F[f]].all(1)]
        F, U = b.F[f], b.uv[b.FU[f]]; return np.concatenate([F[:, [0, 1, 2]], F[:, [0, 2, 3]]]), np.concatenate([U[:, [0, 1, 2]], U[:, [0, 2, 3]]])
def ref(sorte, i): return next(x for x in CAT[sorte] if x["id"] == i)
def ajuste(b, f):
    """Accessoire MakeHuman posé sur le corps -> V, T, UV par coin, W, sommets du corps à cacher."""
    m, a = paquet(f); R = a["refs"].reshape(-1, 3).astype(int); w = a["weights"].reshape(-1, 3); o = a["offsets"].reshape(-1, 3); s = [abs(b.V[q[0]][i] - b.V[q[1]][i]) / q[2] for i, q in enumerate(m["scale"])]
    P = (b.V[R] * w[..., None]).sum(1) + o * np.array(s); W = (b.W[R] * np.abs(w)[..., None]).sum(1); W /= W.sum(1, keepdims=True); T, U = [], []; i = 0; fv, fu, uv = a["faceVerts"].astype(int), a["faceUVs"].astype(int), a["uvs"].reshape(-1, 2)
    for n in a["faceSizes"].astype(int).tolist():
        for q in range(1, n - 1): T.append((fv[i], fv[i + q], fv[i + q + 1])); U.append((uv[fu[i]], uv[fu[i + q]], uv[fu[i + q + 1]]))
        i += n
    return P, np.array(T), np.array(U, float), W, a.get("deleteVerts", np.zeros(0, int)).astype(int)
