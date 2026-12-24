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
    if q == "poses":
        P = [("idle", 1.0, 30), ("marche", .1, 60), ("course", .2, 60), ("sprint", .13, 70), ("leg1", .20, 20), ("leg3", .13, 60), ("leg4", .30, 30), ("lourd1", .40, 60), ("lourd1", .57, 50), ("lourd2", .40, 0), ("transfo", 1.1, 25), ("ultime", 1.6, 20), ("rappel", .4, 40), ("parade", .4, 25), ("esquive_g", .2, 15), ("vol_statique", 1., 25), ("vol_avant", .4, 60), ("vol_rapide", .3, 60), ("saut", .3, 50), ("genoux", 1., 40), ("reveil", .5, 50), ("reveil", 3.2, 40), ("mort", 1.2, 40), ("tenir", .3, 40)]
        for k in range(0, 24, 12): tirer([dict(sortie=S + "voir/ps%d.png" % (k // 12), col=6, vues=[dict(anim=a, t=t, az=z, c=[0, 1.15, 0], h=2.9, el=6, marteau=a != "rappel" and a != "reveil") for a, t, z in P[k:k + 12]])], 330, 430)
    if q == "vues": # voir.py vues sortie anim:t:az:cx,cy,cz:h ...
        tirer([dict(sortie=S + "voir/%s.png" % sys.argv[2], vues=[(lambda a: dict(anim=a[0], t=float(a[1]), az=float(a[2]), c=[float(x) for x in a[3].split(",")], h=float(a[4])))(x.split(":")) for x in sys.argv[3:]])], 520, 680)
    if q == "formes":
        F = ["f3_armure", "f4_runes", "f5_vide", "f6_origine"]
        tirer([dict(sortie=S + "voir/fo.png", col=4, vues=[dict(anim="idle", t=0, az=a, c=[0, 1.2, 0], h=2.7, el=4, formes=[f], lueur=.6, fiss=.5 if f == "f5_vide" else 0) for a in (20, 160) for f in F])], 480, 620)
    if q == "formes2":
        tirer([dict(sortie=S + "voir/fd.png", col=4, vues=[dict(anim="idle", t=0, az=a, c=c, h=h, el=e, formes=[f], lueur=l, fiss=fi, marteau=False) for a, c, h, e, f, l, fi in ((12, [0, 1.75, 0], 1.0, 3, "f3_armure", .15, 0), (62, [0, 1.95, 0], .62, 3, "f3_armure", .15, 0), (30, [0, 1.75, 0], 1.0, 3, "f5_vide", .1, .3), (25, [0, 1.75, 0], 1.0, 3, "f6_origine", .5, 0))] + [dict(anim=an, t=t, az=a, c=c, h=2.6, el=6, formes=[f], lueur=.3) for an, t, a, c, f in (("ultime", 1.6, 30, [0, 1.4, 0], "f3_armure"), ("sprint", .13, 70, [0, 1.1, 0], "f5_vide"), ("transfo", 1.1, 20, [0, 1.2, 0], "f6_origine"), ("vol_rapide", .3, 120, [0, 1.1, 0], "f4_runes"))])], 480, 560)
    if q == "impacts":
        tirer([dict(sortie=S + "voir/im.png", col=5, vues=[dict(anim=a, t=t, az=z, c=[0, .85, .2], h=2.6, el=8) for a, t, z in (("lourd1", .57, 60), ("lourd1", .63, 0), ("air_slam", .43, 60), ("air_slam", .5, 60), ("ultime", 3.03, 60), ("ultime", 3.1, 20), ("execution2", 1.4, 60), ("mort", 2.1, 60), ("atterrit_lourd", .2, 50), ("esquive_av", .25, 60))])], 380, 420)
