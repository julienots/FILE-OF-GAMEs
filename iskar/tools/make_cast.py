"""python make_cast.py SORTIE nom ...   (BLENDER_USER_RESOURCES doit contenir l'extension MPFB)"""
import sys, os, json, time, traceback
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import fer
from humans import base, build, bake
out = sys.argv[1]; os.makedirs(out, exist_ok=True)
for n in sys.argv[2:]:
    t = time.time(); base.start(); import bpy; bpy.context.scene.render.threads = 1
    try:
        i = bake.game(*build.dressed(n, fer.CAST[n], os.environ.get("FAST")), out, n); i["sex"] = fer.CAST[n]["sex"]; json.dump(i, open(os.path.join(out, n + ".json"), "w"))
    except Exception: traceback.print_exc()
    print(n, round(time.time() - t), "s", flush=True)
