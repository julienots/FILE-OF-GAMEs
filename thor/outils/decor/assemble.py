"""Écrit modeles/decor/decor.glb + data/decor.json depuis le cache, relit le glb et vérifie ; option --blend : decor.blend compressé."""
from noyau import *
import struct, glob
RACINE = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "../.."))
ORDRE = "colonne colonne_b colonne_couchee mur_temple mur_temple_b mur_temple_fenetre mur_temple_fenetre_b arche_monument dalle_temple escalier statue_dieu statue_dieu_b statue_tete trone brasero coffre pierre_runique pierre_runique_b bouclier_geant epee_geante chaine_geante dieu_mort geant_mort pont_bifrost arbre_pendu arbre_pendu_b arbre_mort_a arbre_mort_a_b arbre_mort_b arbre_mort_b_b pendu souche racines_sol maison_longue maison_longue_b cabane_brulee cabane_brulee_b palissade palissade_b charrette puits totem rocher_a rocher_a_b rocher_b rocher_b_b rocher_c rocher_c_b aiguille glace_pic glace_pic_b stalactite crane_geant cage_thoracique sapin_mort corne_runique autel drakkar_epave drakkar os_tas main_geante porte_hel stele stele_b racine_arc racine_pilier racine_murale cocon oeufs champignons ile_roche fragment_temple anneau_runique cristal_noir pilier_lumiere oeil_pierre ygg_tronc ygg_branche eclat_a eclat_b eclat_c planche_eclat os_eclat herbe_seche fougere_morte".split()
LOD = ""
def charge(n): d = np.load(f"{CACHE}/{n}{LOD}.npz"); return {k: d[k] for k in d.files}
def coins(d):
    F = d["F"]; f = F.reshape(-1); P = d["V"][f]; P = np.stack([P[:, 0], P[:, 2], -P[:, 1]], 1); N = d["N"].reshape(-1, 3); N = np.stack([N[:, 0], N[:, 2], -N[:, 1]], 1); U = d["UV"].reshape(-1, 2); U = np.stack([U[:, 0], 1 - U[:, 1]], 1)
    C = np.stack([np.round(d["R"][f] * 255), np.repeat(d["C"].astype(int) * 8, 3), np.round(d["B"][f] * 255), np.full(len(f), 255)], 1).astype(np.uint8)
    # décale chaque îlot d'UV d'un nombre entier pour garder la précision
    k = np.concatenate([np.round(P, 4), np.round(N, 2), np.round(U, 4), C], 1); _, i, inv = np.unique(k, axis=0, return_index=True, return_inverse=True); o = np.argsort(np.argsort(i)); return P[np.sort(i)].astype(F32), N[np.sort(i)].astype(F32), U[np.sort(i)].astype(F32), C[np.sort(i)], o[inv.reshape(-1)].astype(np.uint32)
def ecrit(noms, dest):
    B = bytearray(); bv, ac, ms, nd = [], [], [], []
    def met(a, comp, typ, cible, norm=False, bornes=False):
        while len(B) % 4: B.append(0)
        bv.append(dict(buffer=0, byteOffset=len(B), byteLength=a.nbytes, target=cible)); B.extend(a.tobytes()); q = dict(bufferView=len(bv) - 1, componentType=comp, count=len(a), type=typ)
        if norm: q["normalized"] = True
        if bornes: q["min"] = a.min(0).tolist(); q["max"] = a.max(0).tolist()
        ac.append(q); return len(ac) - 1
    for n in noms:
        P, N, U, C, I = coins(charge(n)); at = dict(POSITION=met(P, 5126, "VEC3", 34962, bornes=True), NORMAL=met(N, 5126, "VEC3", 34962), TEXCOORD_0=met(U, 5126, "VEC2", 34962), COLOR_0=met(C, 5121, "VEC4", 34962, True)); I = I.astype(np.uint16) if len(P) < 65535 else I; idx = met(I, 5123 if I.dtype == np.uint16 else 5125, "SCALAR", 34963); ms.append(dict(name=n, primitives=[dict(attributes=at, indices=idx, material=0)])); nd.append(dict(name=n, mesh=len(ms) - 1))
    j = dict(asset=dict(version="2.0", generator="thor/outils/decor"), scene=0, scenes=[dict(nodes=list(range(len(nd))))], nodes=nd, meshes=ms, accessors=ac, bufferViews=bv, buffers=[dict(byteLength=len(B))], materials=[dict(name="decor", pbrMetallicRoughness=dict(metallicFactor=0, roughnessFactor=.9))])
    s = json.dumps(j, separators=(",", ":")).encode(); s += b" " * (-len(s) % 4); B.extend(b"\0" * (-len(B) % 4)); t = dest + ".tmp"
    with open(t, "wb") as f: f.write(struct.pack("<4sII", b"glTF", 2, 28 + len(s) + len(B)) + struct.pack("<I4s", len(s), b"JSON") + s + struct.pack("<I4s", len(B), b"BIN\0") + B)
    os.replace(t, dest)
def verifie(dest, noms):
    b = open(dest, "rb").read(); n = struct.unpack("<I", b[12:16])[0]; j = json.loads(b[20:20 + n]); D = b[28 + n:]; T = {5126: F32, 5121: np.uint8, 5123: np.uint16, 5125: np.uint32}; K = dict(VEC4=4, VEC3=3, VEC2=2, SCALAR=1)
    def lit(i): a = j["accessors"][i]; v = j["bufferViews"][a["bufferView"]]; return np.frombuffer(D, T[a["componentType"]], a["count"] * K[a["type"]], v["byteOffset"]).reshape(a["count"], -1)
    tot = 0
    for m in j["meshes"]:
        p = m["primitives"][0]; P, N, C, U = (lit(p["attributes"][k]) for k in ("POSITION", "NORMAL", "COLOR_0", "TEXCOORD_0")); I = lit(p["indices"]).reshape(-1, 3); src = charge(m["name"])["C"]; assert (C[:, 1] % 8 == 0).all(), m["name"]; assert (C[I[:, 0], 1] == C[I[:, 1], 1]).all() and np.array_equal(C[I[:, 0], 1] // 8, src), "couche " + m["name"]; assert np.isfinite(P).all() and np.isfinite(U).all() and np.allclose(np.linalg.norm(N, axis=1), 1, atol=.02), "normales " + m["name"]; tot += len(I)
    print("glb relu :", len(j["meshes"]), "éléments,", tot, "triangles,", len(b) // 1024, "ko, couches exactes"); return tot
def blend(noms, dest):
    bpy.ops.wm.read_factory_settings(use_empty=True); mat = bpy.data.materials.new("decor"); x = y = h = 0.0; W = 260
    for n in noms:
        d = charge(n); V, F = d["V"], d["F"]; me = bpy.data.meshes.new(n); me.from_pydata(V.tolist(), [], F.tolist()); me.uv_layers.new(name="UVMap").data.foreach_set("uv", d["UV"].reshape(-1)); c = me.color_attributes.new("Col", "FLOAT_COLOR", "CORNER"); q = np.ones((len(F) * 3, 4), F32); f = F.reshape(-1); q[:, 0] = d["R"][f]; q[:, 1] = np.repeat(d["C"], 3) * 8 / 255; q[:, 2] = d["B"][f]; c.data.foreach_set("color", q.reshape(-1)); me.polygons.foreach_set("use_smooth", [True] * len(F)); me.normals_split_custom_set(d["N"].reshape(-1, 3).tolist()); me.materials.append(mat); o = bpy.data.objects.new(n, me); bpy.context.scene.collection.objects.link(o)
        e = np.ptp(V, 0); x += e[0] / 2 + 2; o.location = (x, y, 0); x += e[0] / 2 + 2; h = max(h, e[1])
        if x > W: x = 0; y -= h + 8; h = 0
    bpy.context.preferences.filepaths.save_version = 0; bpy.ops.wm.save_as_mainfile(filepath=dest, compress=True); print("blend", os.path.getsize(dest) // 1024, "ko")
if __name__ == "__main__":
    noms = [n for n in ORDRE if os.path.exists(f"{CACHE}/{n}.npz")]; manque = [n for n in ORDRE if n not in noms]; print("manquants :", " ".join(manque) or "aucun")
    assert noms, "cache vide : " + CACHE
    dest = os.path.join(RACINE, "modeles/decor/decor.glb") if "--essai" not in sys.argv else f"{CACHE}/essai.glb"; ecrit(noms, dest); tot = verifie(dest, noms)
    if "--sans-lod" not in sys.argv:
        import lods; [lods.fait(n) for n in noms]
        for i in (1, 2, 3): LOD = f".lod{i}"; q = dest.replace(".glb", f"_lod{i}.glb"); ecrit(noms, q); verifie(q, noms)
        LOD = ""
    J = {n: json.load(open(f"{CACHE}/{n}.json")) for n in noms}
    for n, q in J.items():
        if q["brise"] and q["brise"] not in J: print("  brise absente", n, q["brise"]); q["brise"] = ""
    t = os.path.join(RACINE, "data/decor.json") if "--essai" not in sys.argv else f"{CACHE}/essai.json"; open(t + ".tmp", "w").write("{\n" + ",\n".join(f'"{n}": ' + json.dumps(q, separators=(",", ":")) for n, q in J.items()) + "\n}\n"); os.replace(t + ".tmp", t)
    if "--blend" in sys.argv: blend(noms, os.path.join(RACINE, "outils/decor/decor.blend"))
