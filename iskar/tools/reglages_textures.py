"""Règle l'import des textures : compression GPU et mipmaps (sans elles, tout scintille au loin). À relancer après ajout d'images."""
import glob,re,os
R=os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
def regle(f,**k):
    s=open(f).read()
    for a,b in k.items(): s=re.sub(r"(?m)^(%s)=.*$"%a.replace("__","/"),lambda m:m[1]+"="+b,s)
    open(f,"w").write(s)
for f in glob.glob(R+"/models/human/*.import"):
    if f.endswith(".glb.import"): continue
    regle(f,compress__mode="2",mipmaps__generate="true",process__fix_alpha_border="false",compress__normal_map="1" if "_n.jpg" in f else "2",detect_3d__compress_to="0")
for n in ("clouds","fumee","halo","feuillage","imposteurs","enseignes"):
    if not os.path.exists(R+"/tex/%s.png.import"%n): continue
    regle(R+"/tex/%s.png.import"%n,mipmaps__generate="true",compress__mode="0" if n in("fumee","halo","clouds") else "2",compress__normal_map="2",process__fix_alpha_border="false",detect_3d__compress_to="0")
