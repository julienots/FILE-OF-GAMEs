"""Habitants du jeu, de bout en bout (rejouable).
Usage :
  export BLENDER_USER_RESOURCES=DOSSIER   # extension MPFB installée dans DOSSIER/extensions/user_default/mpfb
  python make_humans.py corps SORTIE PEAUX ETOFFES [nom ...]     (python avec le module bpy)
  python make_human_anims.py DEPOT_CMU SORTIE/anims.json
  python make_humans.py ranger SORTIE JEU/kit/human              (copie, fichiers .import, data.gd)
  godot --headless --path JEU -s res://tools/assets/build_human_anims.gd -- SORTIE/anims.json
PEAUX : dossier skins du paquet makehuman_system_assets (CC0) ; ETOFFES : matières Poly Haven (CC0), un dossier par nom."""
import sys, os, json, time, traceback, shutil
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

def corps(out, skins, fab, names):
    from humans import base, mats, cast, build, bake
    mats.A.update(skins=os.path.abspath(skins), fab=os.path.abspath(fab)); os.makedirs(out, exist_ok=True)
    for n in names or cast.CAST:
        t = time.time(); base.start()
        try:
            i = bake.game(*build.dressed(n, cast.CAST[n]), out, n); i["sex"] = cast.CAST[n]["sex"]; json.dump(i, open(os.path.join(out, n + ".json"), "w"))
        except Exception: traceback.print_exc()
        print(n, round(time.time() - t), "s", flush=True)

TEX = """[remap]

importer="texture"
type="CompressedTexture2D"

[params]

compress/mode=2
compress/high_quality=false
compress/normal_map=%d
mipmaps/generate=true
detect_3d/compress_to=0
"""
GLB = """[remap]

importer="scene"
importer_version=1
type="PackedScene"

[params]

meshes/ensure_tangents=true
meshes/generate_lods=false
meshes/create_shadow_meshes=true
meshes/light_baking=0
meshes/force_disable_compression=false
skins/use_named_skins=false
animation/import=false
"""
def ranger(src, dst):
    os.makedirs(dst, exist_ok=True); D = {}
    for f in sorted(os.listdir(src)):
        if not f.endswith(".json") or f == "anims.json": continue
        n = f[:-5]; D[n] = json.load(open(os.path.join(src, f))); D[n].pop("pieces", None)
        for e in (".glb", "_a.webp", "_n.jpg", "_o.webp"):
            shutil.copy(os.path.join(src, n + e), os.path.join(dst, n + e)); p = os.path.join(dst, n + e + ".import")
            if not os.path.exists(p): open(p, "w").write(GLB if e == ".glb" else TEX % (1 if e == "_n.jpg" else 2))
    a = json.load(open(os.path.join(src, "anims.json")))
    v = lambda x: "Vector3(%s)" % ", ".join("%g" % q for q in x)
    s = "extends RefCounted\n## Fichier produit par tools/assets/make_humans.py : ne pas modifier à la main.\nconst BODIES := {\n"
    for n, i in D.items(): s += '\t"%s": {"sex": "%s", "scale": %g, "lift": %g, "height": %g, "eye": %s, "tris": %d, "far": %d},\n' % (n, i["sex"], i["scale"], i["lift"], i["height"], v(i["eye"]), i["tris"], i["far"])
    s += "}\n## Accessoires : position dans la main (repère de repos des os, commun à tous les corps).\nconst GRIPS := {\n"
    for n, g in a["grips"].items(): B = list(zip(*g["basis"])); s += '\t"%s": {"bone": "hand_%s", "xf": Transform3D(%s, %s)},\n' % (n, g["hand"], ", ".join(v(c) for c in B), v(g["origin"]))
    s += "}\n## Vitesse naturelle des allures (m/s).\nconst GAITS := {" + ", ".join('"%s": %g' % (k, c["speed"]) for k, c in a["clips"].items() if c["speed"]) + "}\nconst HIP := %g\n" % a["hip"][1]
    open(os.path.join(dst, "data.gd"), "w").write(s); print(len(D), "corps rangés dans", dst)

if __name__ == "__main__":
    if sys.argv[1] == "corps": corps(*sys.argv[2:5], sys.argv[5:])
    else: ranger(*sys.argv[2:4])
