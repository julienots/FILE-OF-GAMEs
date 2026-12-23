"""Copie les personnages cuits vers models/human et fabrique data/corps.json. usage : installer_cast.py DOSSIER [DOSSIER2 prioritaire]"""
import sys,glob,os,json,shutil
R=os.path.dirname(os.path.dirname(os.path.abspath(__file__)));D=R+"/models/human/";J=R+"/data/corps.json"
c=json.load(open(J)) if os.path.exists(J) else {}
for d in sys.argv[1:]:
    for j in sorted(glob.glob(d+"/*.json")):
        n=os.path.basename(j)[:-5]
        if not os.path.exists(d+"/%s_o.webp"%n): continue
        for s in (".glb","_a.webp","_n.jpg","_o.webp","_h.webp"):
            if os.path.exists(d+"/"+n+s): shutil.copy(d+"/"+n+s,D+n+s)
        c[n]=json.load(open(j)); print(n,d[-6:],c[n]["tris"],c[n]["height"])
json.dump(c,open(J,"w"),indent=0)
