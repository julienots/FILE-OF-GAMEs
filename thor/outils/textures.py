"""Force la compression carte graphique (ETC2) et les mipmaps sur les textures des personnages. À relancer après chaque livraison."""
import glob,re
n=0
for f in glob.glob("modeles/persos/*.webp.import"):
    t=open(f).read(); u=t; nor="_nor." in f
    for k,v in (("compress/mode","2"),("compress/high_quality","false"),("compress/normal_map","1" if nor else "2"),("mipmaps/generate","true"),("detect_3d/compress_to","0")): u=re.sub(re.escape(k)+r"=\S+",k+"="+v,u)
    if u!=t: open(f,"w").write(u); n+=1
print(n,"textures réglées")
