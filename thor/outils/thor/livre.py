"""Écrit thor.glb, son json et copie les textures dans le jeu."""
import json, shutil, os, sys, pickle, numpy as np; from PIL import Image; from base import *; from glb_thor import ecrire, TMP; from corps_thor import corps_thor; from os_repos import repos
D = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))) + "/"; ma = []
for f, nom, mat in (("corps", "corps", "corps"), ("poils", "poils", "poils"), ("f3", "f3_armure", "formes"), ("f4", "f4_runes", "formes"), ("f5", "f5_vide", "formes"), ("f6", "f6_origine", "formes")):
    if os.path.exists(TMP + f + ".pkl"): ma.append((nom, pickle.load(open(TMP + f + ".pkl", "rb"))[0], mat))
b = corps_thor(); H, R = repos(b.H, b); an = pickle.load(open(TMP + "anims.pkl", "rb")); ecrire(TMP + "thor.glb", H, ma, an, R); "essai" in sys.argv and sys.exit(); shutil.copy(TMP + "thor.glb", D + "modeles/persos/thor.glb")
o = np.zeros((32, 32, 3), np.uint8); o[..., 0], o[..., 1] = 255, 150; Image.fromarray(o).save(TMP + "thor_poils_orm.webp", lossless=True)
for q in ("col", "nor", "orm", "mas"):
    for p in ("thor", "thor_poils", "thor_f"):
        f = TMP + p + "_" + q + ".webp"
        if not os.path.exists(f): continue
        if p == "thor_f": Image.open(f).convert("RGB").resize((1024, 1024), Image.LANCZOS).save(D + "modeles/persos/thor_f_" + q + ".webp", quality=94, method=6)
        else: shutil.copy(f, D + "modeles/persos/")
c = {k: [round(float(x), 4) for x in H["cape_" + k] - H["spine_03"]] for k in "lr"}
json.dump(dict(taille=2.10, tris=int(sum(len(m["T"]) for n, m, _ in ma if n in ("corps", "poils"))), mailles={n: len(m["T"]) for n, m, _ in ma}, os=dict(main_d="arme_r", main_g="arme_l", tete="head", dos="spine_03", fingers_b_l="middle_02_l", fingers_b_r="middle_02_r"), cape=dict(os="spine_03", gauche=c["l"], droite=c["r"]), anims=json.load(open(TMP + "anims.json"))), open(D + "data/persos/thor.json", "w"), indent=1, ensure_ascii=False)
print({n: (len(m["T"]), len(m["P"])) for n, m, _ in ma}, len(an), "anims", os.path.getsize(TMP + "thor.glb") // 1024, "Ko")
