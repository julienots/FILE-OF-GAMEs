"""Lance les prises de vue Godot. usage : voir.py nom [gris] ; prises définies ici."""
import json, subprocess, sys
S = "/tmp/claude-0/s/447737256512/scratchpad/"
def tirer(prises, l=600, h=900, dossier=S + "cuisson/", t=90, **k): json.dump(dict(dossier=dossier, prises=prises, **k), open(S + "voir/prises.json", "w")); r = subprocess.run(["gd", str(t), S + "thor_essai", "%dx%d" % (l, h), "res://vue.tscn", S + "voir/prises.json"], capture_output=True, text=True); print(r.stdout[-3000:], r.stderr[-500:])
if __name__ == "__main__":
    q = sys.argv[1]; c = [0, 1.05, 0]
    if q == "corps": tirer([dict(sortie=S + "voir/g1.png", vues=[dict(az=a, c=c, h=2.4, marteau=False) for a in (0, 40, 90, 180)])], 450, 860)
    if q == "tete": tirer([dict(sortie=S + "voir/g2.png", vues=[dict(az=a, c=[0, 1.92, .03], h=.50, el=0, marteau=False) for a in (0, 35, 90)])], 620, 760)
    if q == "buste": tirer([dict(sortie=S + "voir/g3.png", vues=[dict(az=a, c=[0, 1.52, 0], h=1.0, el=3, marteau=False, lueur=l) for a, l in ((15, 0), (-50, .0))])], 800, 860)
    if q == "bas": tirer([dict(sortie=S + "voir/g4.png", vues=[dict(az=a, c=[0, .62, 0], h=1.35, el=3, marteau=False) for a in (20, 100)])], 800, 860)
    if q == "marteau": tirer([dict(sortie=S + "voir/g5.png", vues=[dict(az=a, el=e, c=[0, 0, 0], h=.86, seul="marteau") for a, e in ((0, 5), (180, 5), (45, 25))])], 600, 800)
