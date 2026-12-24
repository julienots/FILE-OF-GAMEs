"""Fabrique les cartes : python3 outils/cartes.py [monde racines vide sanctuaire]. Sortie data/cartes/<nom>.{json,bin} + _n.png (normale xz, ombre, herbe) + _s.png (matières)."""
import sys, json, math, struct, numpy as np
from scipy.ndimage import gaussian_filter, distance_transform_edt, zoom
from scipy.spatial import cKDTree
from PIL import Image
def sm(a,b,x): t=np.clip((x-a)/(b-a),0,1); return t*t*(3-2*t)
def grad(n,per,rng):
    a=rng.random((per,per))*2*np.pi; return np.stack([np.cos(a),np.sin(a)],-1)
def perlin(X,Y,rng,per=256):
    """Bruit de gradient et ses dérivées."""
    g=grad(0,per,rng); xi=np.floor(X).astype(int); yi=np.floor(Y).astype(int); fx=X-xi; fy=Y-yi
    def c(i,j): v=g[(yi+j)%per,(xi+i)%per]; return v[...,0]*(fx-i)+v[...,1]*(fy-j),v
    a,ga=c(0,0); b,gb=c(1,0); d,gd=c(0,1); e,ge=c(1,1); u=fx**3*(fx*(fx*6-15)+10); w=fy**3*(fy*(fy*6-15)+10); du=30*fx*fx*(fx*(fx-2)+1); dw=30*fy*fy*(fy*(fy-2)+1)
    n=a+u*(b-a)+w*(d-a)+u*w*(a-b-d+e)
    gx=ga[...,0]+u*(gb[...,0]-ga[...,0])+w*(gd[...,0]-ga[...,0])+u*w*(ga[...,0]-gb[...,0]-gd[...,0]+ge[...,0])+du*(w*(a-b-d+e)+b-a)
    gy=ga[...,1]+u*(gb[...,1]-ga[...,1])+w*(gd[...,1]-ga[...,1])+u*w*(ga[...,1]-gb[...,1]-gd[...,1]+ge[...,1])+dw*(u*(a-b-d+e)+d-a)
    return n,gx,gy
def fbm(X,Y,f,o,rng,erode=0.,gain=.5,ride=False):
    s=np.zeros_like(X); A=1.; dx=np.zeros_like(X); dy=np.zeros_like(X); c,sn=math.cos(.6),math.sin(.6); x,y=X*f+rng.random()*99,Y*f+rng.random()*99
    for k in range(o):
        n,gx,gy=perlin(x,y,rng); 
        if ride: n=(1-np.abs(n)*2)**2-.5
        dx+=gx*A; dy+=gy*A; s+=A*n/(1+erode*(dx*dx+dy*dy)); A*=gain; x,y=(x*c-y*sn)*2.03,(x*sn+y*c)*2.03
    return s
class Carte:
    def __init__(s,nom,N,cell,graine):
        s.nom,s.N,s.cell=nom,N,cell; s.rng=np.random.default_rng(graine); t=(np.arange(N)-N/2)*cell; s.X,s.Z=np.meshgrid(t,t); s.h=np.zeros((N,N)); s.sol=None; s.plafond=None; s.w=np.zeros((N,N,4)); s.herbe=np.zeros((N,N)); s.props=[]; s.pts={}; s.meta={}; s.pris=[]
    def d(s,x,z): return np.hypot(s.X-x,s.Z-z)
    def at(s,A,x,z):
        i=np.clip((np.asarray(z)/s.cell+s.N/2),0,s.N-1.001); j=np.clip((np.asarray(x)/s.cell+s.N/2),0,s.N-1.001); i0=np.floor(i).astype(int); j0=np.floor(j).astype(int); a=i-i0; b=j-j0
        return (A[i0,j0]*(1-b)+A[i0,j0+1]*b)*(1-a)+(A[i0+1,j0]*(1-b)+A[i0+1,j0+1]*b)*a
    def plat(s,x,z,r,h=None,bord=.45):
        if h is None: h=float(s.h[s.d(x,z)<r*.6].mean())
        k=1-sm(r,r*(1+bord),s.d(x,z)+perlin(s.X/(r*.55),s.Z/(r*.55),s.rng)[0]*r*.42+perlin(s.X/9,s.Z/9,s.rng)[0]*r*.12); s.h=s.h*(1-k)+(h+(s.h-h)*.04)*k; return h
    def chemin(s,P,larg=7.,lisse=16,peint=0,force=1.):
        P=np.array(P,float); L=np.r_[0,np.cumsum(np.hypot(*np.diff(P,axis=0).T))]; t=np.arange(0,L[-1],3.); 
        from scipy.interpolate import PchipInterpolator as PI
        x=PI(L,P[:,0])(t); z=PI(L,P[:,1])(t); w=1.4*larg; x+=np.sin(t/47)*w*.6*np.minimum(1,np.minimum(t,L[-1]-t)/40); z+=np.cos(t/39)*w*.6*np.minimum(1,np.minimum(t,L[-1]-t)/40)
        y=gaussian_filter(s.at(s.h,x,z),lisse,mode="nearest"); T=cKDTree(np.c_[x,z]); d,i=T.query(np.c_[s.X.ravel(),s.Z.ravel()],distance_upper_bound=larg*6); i=np.minimum(i,len(x)-1); d=np.minimum(d,larg*6).reshape(s.X.shape); yy=y[i].reshape(s.X.shape); k=(1-sm(larg*.8,larg*4.5,d))*force; s.h=s.h*(1-k)+yy*k
        s.w[...,peint]=np.maximum(s.w[...,peint],(1-sm(larg*.5,larg*1.25,d+perlin(s.X/9,s.Z/9,s.rng)[0]*larg*.7))*.95); s.route=np.minimum(getattr(s,"route",np.full(s.X.shape,1e9)),d); return np.c_[x,z]
    def p(s,nom,x,z,yaw=0.,e=1.,dy=0.,t=(0.,0.),y=None,sans=False):
        """Pose un objet : lacet en degrés, inclinaisons en degrés."""
        s.props.append([nom,x,(float(s.at(s.h,x,z)) if y is None else y)+dy,z,yaw,e,t[0],t[1]]); 
    def libre(s,x,z,r): return all((x-a)**2+(z-b)**2>(r+c)**2 for a,b,c in s.pris)
    def semer(s,noms,zone,pas,n=1e9,r=1.,ech=(.8,1.25),pente=.8,evite=True,incl=4.,dy=0.,par=None):
        """Tirage de Poisson approché sur une zone (tableau 0..1 de densité)."""
        R=s.N*s.cell/2; G={}; k=int((2*R/pas)**2*1.3); c=s.rng.random((k,2))*2*R-R; de=s.at(zone,c[:,0],c[:,1]); gy,gx=np.gradient(s.h,s.cell); pe=s.at(np.hypot(gx,gy),c[:,0],c[:,1]); ok=(s.rng.random(k)<de)&(pe<pente); m=0
        for x,z in c[ok]:
            q=(int(x//pas),int(z//pas)); 
            if any((x-a)**2+(z-b)**2<pas*pas for u in (-1,0,1) for v in (-1,0,1) for a,b in G.get((q[0]+u,q[1]+v),())): continue
            if evite and not s.libre(x,z,r): continue
            G.setdefault(q,[]).append((x,z)); e=s.rng.uniform(*ech); s.p(noms[int(s.rng.integers(len(noms)))],x,z,s.rng.uniform(0,360),e,dy*e,(s.rng.uniform(-incl,incl),s.rng.uniform(-incl,incl))); m+=1
            if m>=n: break
        return m
    def garde(s,x,z,r): s.pris.append((x,z,r))
    def pt(s,id,genre,x,z,**k): s.pts[id]=dict(genre=genre,p=[round(float(x),2),round(float(s.at(s.h,x,z)),2),round(float(z),2)],**k)
    def fin(s):
        N,c=s.N,s.cell; h=s.h.astype(np.float32); hr=np.where(h<-900,np.nan,h); hh=np.where(np.isnan(hr),np.nanmin(hr),hr); gy,gx=np.gradient(hh,c); n=np.stack([-gx,np.ones_like(gx),-gy],-1); n/=np.linalg.norm(n,axis=-1,keepdims=True)
        ao=1-np.clip((gaussian_filter(hh,8/c)-hh)/7+(gaussian_filter(hh,30/c)-hh)/40,0,.75)
        Image.fromarray((np.clip(np.stack([n[...,0]*.5+.5,n[...,2]*.5+.5,ao,s.herbe],-1),0,1)*255).astype(np.uint8)).save(f"data/cartes/{s.nom}_n.png"); Image.fromarray((np.clip(s.w,0,1)*255).astype(np.uint8)).save(f"data/cartes/{s.nom}_s.png")
        noms=sorted({p[0] for p in s.props}); idx={n:i for i,n in enumerate(noms)}; leaf=32; m=N//leaf
        def mm(A): 
            B=np.pad(A,((0,1),(0,1)),mode="edge"); V=np.lib.stride_tricks.sliding_window_view(B,(leaf+1,leaf+1))[::leaf,::leaf]; return np.stack([V.min((2,3)),V.max((2,3))],-1).astype(np.float32)
        with open(f"data/cartes/{s.nom}.bin","wb") as f:
            f.write(struct.pack("<4i",N,1 if s.plafond is not None else 0,len(s.props),m)); f.write(h.tobytes()); f.write(mm(np.maximum(hh,-200)).tobytes())
            if s.plafond is not None: f.write(s.plafond.astype(np.float32).tobytes()); f.write(mm(s.plafond).tobytes())
            f.write(np.array([[idx[p[0]],*p[1:]] for p in s.props],np.float32).tobytes())
        json.dump(dict(nom=s.nom,cell=c,noms=noms,points=s.pts,**s.meta),open(f"data/cartes/{s.nom}.json","w"),ensure_ascii=False,indent=0)
        from collections import Counter; print(s.nom,"objets",len(s.props),"points",len(s.pts),"h",round(float(hh.min())),round(float(hh.max())),Counter(p[0] for p in s.props).most_common(8))
        g=np.clip((hh-hh.min())/(np.ptp(hh)+1e-6),0,1); l=np.clip(n[...,0]*-.5+n[...,1]*.6+n[...,2]*-.4,0,1); im=np.stack([l*(.5+.5*g)]*3,-1); im[...,2]=np.where(hh<0,.5,im[...,2]); im+=s.w[...,:1]*np.array([.25,.2,.05])+s.w[...,1:2]*np.array([0,.12,0])
        for p in s.props: i,j=int(p[3]/c+N/2),int(p[1]/c+N/2); im[max(0,min(N-1,i)),max(0,min(N-1,j))]=(1,.4,.1)
        Image.fromarray((np.clip(im,0,1)*255).astype(np.uint8)).save(f"/tmp/claude-0/s/447737256512/scratchpad/carte_{s.nom}.png")
def rot(x,z,a): a=math.radians(a); return x*math.cos(a)+z*math.sin(a),-x*math.sin(a)+z*math.cos(a)

CAMPS_XZ=[(-150,490),(450,-420),(600,-620),(840,-430),(-700,-715),(-760,-600)]
LIEUX=[(-31,905),(225,745),(-215,640),(120,560),(-385,350),(-905,120),(-700,420),(-460,-20),(250,75),(335,372),(-150,-262),(120,-250),(560,-120),(860,-560),(500,-700),(900,-300),(-250,-420),(-745,-560),(-480,-800),(620,120),(700,300),(120,260),(-100,330),(380,-40)]
def monde():
    s=Carte("monde",1024,2.5,11); X,Z,r=s.X,s.Z,s.rng
    f=lambda *a,**k: fbm(X,Z,*a,rng=r,**k); wx,wz=f(1/260,3)*70,f(1/260,3)*70; Xw,Zw=X+wx,Z+wz; D=lambda x,z: np.hypot(Xw-x,Zw-z)
    ile=1-sm(960,1150,np.hypot(X,Z)+f(1/300,4)*160); base=16+(f(1/420,8,erode=1.1)*.9+.25)*62
    base=np.where(base<7,7-(7-base)*.25,base)
    # montagnes des géants
    M=1-sm(330,720,D(690,-430)); cr=fbm(X,Z,1/310,8,r,ride=True,erode=.25); base=base+M*(120+np.clip(cr+.35,0,2)**1.35*230+f(1/90,5)*16)
    # plateau d'Asgard, falaises nettes
    A=1-sm(330,392,D(0,715)); A2=1-sm(200,300,D(0,860)); base=base*(1-A)+(134+f(1/150,6)*9+A2*10)*A
    # forêt : creux, buttes
    F=1-sm(330,520,D(-620,210)); base=base*(1-F)+(17+f(1/120,6,erode=.6)*17)*F
    # rivage des morts : plage noire en pente, mer au nord
    H=1-sm(300,560,D(-560,-740)); pl=np.interp(Z,[-1000,-900,-800,-640,-480],[-24,-5,2.2,8,24])+f(1/70,5)*2.4; base=base*(1-H)+pl*H
    # Yggdrasil : tertre
    Y=1-sm(60,250,np.hypot(X+40,Z+60)); base=base*(1-Y)+(50+f(1/60,4)*5)*Y
    s.h=base*ile+(1-ile)*-45
    R=[[(0,900),(0,800),(6,690),(0,560),(-14,520)],[(-150,770),(-60,740),(6,690),(80,700),(150,690)],[(0,560),(-150,470),(-250,330),(-190,200),(-60,60),(-40,0)],[(-250,330),(-380,330),(-560,250),(-640,175)],[(-640,175),(-760,320)],[(-640,175),(-810,50)],[(-560,250),(-480,120),(-300,60),(-100,20)],
       [(-20,-10),(130,-90),(260,-170),(380,-200),(520,-300),(640,-440)],[(640,-440),(740,-600)],[(380,-200),(450,-420),(430,-620),(560,-560)],[(-60,-120),(-190,-300),(-330,-540),(-430,-700),(-600,-790),(-800,-660)]]
    # arènes
    hv=s.plat(0,505,52,136); s.plat(0,900,40,146); s.plat(-640,175,46); hh=s.plat(660,-470,92,226); s.plat(765,-640,34,262); s.plat(-600,-800,60,3.2); s.plat(-40,14,26,49)
    for P in R: s.chemin(P,6.5 if P[0]!=(0,900) else 9)
    for x,z,q in ((-150,770,16),(150,690,16),(10,620,18),(-760,325,16),(-480,120,16),(-815,45,16),(380,-200,16),(430,-620,16),(560,-300,14),(-430,-705,18),(-640,-745,16),(-800,-660,18),(-380,335,34),(-150,-250,26),(250,60,30),(330,360,26)): s.plat(x,z,q,max(1.4,float(s.h[s.d(x,z)<q*.6].mean())),bord=1.1)
    for x,z in CAMPS_XZ+LIEUX: # chaque lieu tient hors de l'eau, sur un replat
        m0=float(s.h[s.d(x,z)<6].mean()); s.plat(x,z,9,max(1.2,m0),bord=1.3)
    s.h+=f(1/16,3)*.35*(1-sm(0,3,-s.h))
    gy,gx=np.gradient(s.h,s.cell); pente=np.hypot(gx,gy); b1=f(1/40,4); 
    s.w[...,1]=np.clip(F*1.3+f(1/80,4)*.5,0,1)*(1-A)*(1-sm(.5,.9,pente)); s.w[...,2]=np.clip(sm(95,190,s.h+b1*40)*M*1.5,0,1)*(1-sm(.95,1.5,pente)); s.w[...,3]=np.clip(np.maximum(H*1.2,1-sm(2,7,s.h+b1*3)),0,1)
    s.w[...,0]=np.maximum(s.w[...,0],(1-sm(44,56,s.d(0,505)+b1*9))*.9); s.w[...,0]*=1-sm(.7,1.,pente); s.w[...,0]*=np.clip(1.15-f(1/22,3)*.9,.25,1)
    s.herbe=np.clip((1-s.w[...,0]*1.6)*(1-s.w[...,2])*(1-s.w[...,3])*(1-sm(.5,.9,pente))*(.45+f(1/30,3)*1.6),0,1)*(s.h>3)
    ry=lambda: r.uniform(0,360)
    def anneau(x,z,R_,noms,n,a0=0,saute=(),e=1.,dy=0,vers=0): 
        for k in range(n):
            if k in saute: continue
            a=a0+k*360/n; dx,dz=rot(0,R_,a); s.p(noms[k%len(noms)],x+dx,z+dz,a+180+vers,e*r.uniform(.95,1.05),dy)
    # --- Temple du réveil (0,900)
    s.garde(0,900,40)
    for i in range(-3,4):
        for j in range(-4,5): s.p("dalle_temple",i*8,900+j*8,90*int(r.integers(4)),1,-.35+r.uniform(-.12,.05),(r.uniform(-1.2,1.2),r.uniform(-1.2,1.2)))
    for j,z in enumerate(range(872,932,12)):
        for i,x in enumerate((-20,20)):
            k=(j,i); 
            if k in ((1,1),(3,0)): s.p("colonne_b",x,z,ry()); s.p("colonne_couchee",x*.55,z+3,r.uniform(20,60))
            else: s.p("colonne",x,z,ry(),1.15)
    for x in (-29,29):
        for z in range(870,940,8): 
            if r.random()<.75: s.p("mur_temple" if r.random()<.6 else "mur_temple_fenetre",x,z,90 if x<0 else -90,1.2)
    for x in range(-24,28,8): s.p("mur_temple",x,938,180,1.2)
    s.p("trone",0,932,180,1.2); s.p("statue_dieu",-13,930,180,.8); s.p("statue_dieu_b",13,930,180,.8); s.p("arche_monument",0,862,0,1.1)
    for x,z in ((-9,884),(10,908),(-11,914),(8,880)): s.p("brasero",x,z)
    for x,z,a in ((-24,846,40),(20,838,200),(46,872,300),(-44,905,80),(8,822,130)): s.p("geant_mort",x,z,a,r.uniform(1,1.3)); s.garde(x,z,9)
    s.p("epee_geante",31,850,30,1.1,-1,(14,6)); s.p("bouclier_geant",-34,862,-20,1.3,-.5,(-9,4))
    # --- Avenue
    for z in range(820,590,-26):
        for x in (-19,19):
            q=r.random(); s.p("colonne" if q<.45 else ("statue_dieu" if q<.62 else ("colonne_b" if q<.85 else "brasero")),x+r.uniform(-2,2),z+r.uniform(-3,3),90 if x<0 else -90,r.uniform(.85,1.15)); s.garde(x,z,6)
    s.p("dieu_mort",-52,700,60,1.25); s.garde(-52,700,12); s.p("dieu_mort",70,600,-70,1.4); s.garde(70,600,12); s.p("statue_tete",48,762,-40,1.5); s.garde(48,762,9); s.p("statue_tete",-110,640,70,1.2); s.garde(-110,640,8)
    for a in range(5): s.p("chaine_geante",-90+a*46+r.uniform(-9,9),660+r.uniform(-40,60),ry(),1.2)
    s.p("pont_bifrost",300,640,90,1.6,2); s.p("pont_bifrost",345,640,90,1.6,-8,(9,16)); s.garde(300,640,24)
    # --- Salle du Veilleur (0,505)
    s.garde(0,505,58); anneau(0,505,52,["colonne","colonne","mur_temple_fenetre","colonne","mur_temple"],30,6,(0,14,15,29),1.25)
    s.p("arche_monument",0,556,0,1.2); s.p("statue_dieu",-30,472,30,1.3); s.p("statue_dieu_b",30,472,-30,1.3); s.p("trone",0,462,0,1.8); s.p("epee_geante",-24,520,70,1.3,-1.5,(16,-9)); anneau(0,505,30,["brasero"],8,20)
    # --- Murs et ruines éparses du plateau
    z_as=A*(1-sm(.5,.8,pente))*(getattr(s,"route")>14)
    for x,z,a in ((-150,770,20),(150,690,-60),(10,620,100)):
        s.garde(x,z,15); anneau(x,z,13,["mur_temple","colonne","mur_temple_b","colonne_b","mur_temple_fenetre"],10,a,(0,1,5),1.0); s.p("autel",x,z,a)
    s.semer(["colonne","colonne_b","colonne_couchee","mur_temple_b","mur_temple","mur_temple_fenetre","mur_temple_fenetre_b"],z_as*.5,24,150,7,(.9,1.3)); s.semer(["rocher_a","rocher_c","rocher_c","colonne_couchee"],z_as*.6,14,230,4,(.5,1.3),dy=-.4); s.semer(["bouclier_geant","chaine_geante","pierre_runique","epee_geante","escalier","brasero"],z_as*.5,55,36,8,(.8,1.2),dy=-.3)
    # --- Forêt des pendus
    s.garde(-640,175,50); foret=F*(1-sm(.75,1.1,pente))*(getattr(s,"route")>9)*np.clip(.75+f(1/70,3)*1.4,.12,1)
    for x,z,q in ((-760,325,14),(-480,120,14),(-815,45,14)): s.garde(x,z,q); s.p("totem",x+7,z+4,ry()); s.p("arbre_pendu",x,z,ry(),1.6); anneau(x,z,11,["totem","pierre_runique","os_tas"],6,ry())
    anneau(-640,175,48,["arbre_pendu","arbre_mort_a","racines_sol","arbre_pendu"],26,0,(6,),1.35); anneau(-640,175,40,["os_tas","racines_sol"],9,12)
    vill=[(-380,335,34),(-150,-250,26),(250,60,30),(330,360,26)]
    for x,z,R_ in vill:
        s.garde(x,z,R_+4); n=5 if R_>28 else 4
        for k in range(n): a=k*360/n+r.uniform(-14,14); dx,dz=rot(0,R_*.66,a); s.p("maison_longue" if k%3!=2 else "cabane_brulee",x+dx,z+dz,a+90+r.uniform(-25,25),1,-.15)
        for k in range(20): 
            a=k*18; dx,dz=rot(0,R_+2,a)
            if r.random()<.62: s.p("palissade" if r.random()<.7 else "palissade_b",x+dx,z+dz,a)
        s.p("puits",x+3,z-2,ry()); s.p("charrette",x-6,z+5,ry()); s.p("charrette",x+9,z+6,ry()); s.p("os_tas",x-3,z-7,ry()); s.p("brasero",x-1,z+8)
    n=len(s.props); s.semer(["arbre_pendu","arbre_mort_a","arbre_mort_a","arbre_mort_b","arbre_mort_a"],foret*.95,8.5,1700,3,(.8,1.45)); pend=[p for p in s.props[n:] if p[0]=="arbre_pendu"]
    for p in pend[:240]:
        for k in range(int(r.integers(1,3))): a=ry(); dx,dz=rot(0,r.uniform(2.,3.4)*p[5],a); s.p("pendu",p[1]+dx,p[3]+dz,ry(),r.uniform(.9,1.15),y=p[2]+r.uniform(5.2,6.6)*p[5])
    s.semer(["souche","racines_sol","fougere_morte","fougere_morte","fougere_morte"],foret*.9,6.5,1300,1.5,(.8,1.5)); s.semer(["rocher_c","rocher_a","pierre_runique","os_tas"],foret*.35,17,200,3,(.6,1.2),dy=-.3)
    # --- Lande : arbres isolés, rochers
    lande=(1-A)*(1-F)*(1-H)*(1-M)*ile*(1-sm(.7,1.,pente))*(getattr(s,"route")>9)*(np.hypot(X+40,Z+60)>95); s.semer(["arbre_mort_a","arbre_mort_b","rocher_a","rocher_c","rocher_b","souche"],lande*.6,24,620,4,(.7,1.4),dy=-.3); s.semer(["stele","pierre_runique","os_tas","cage_thoracique","crane_geant","epee_geante","bouclier_geant"],lande*.4,75,70,8,(.8,1.3),dy=-.3)
    # --- Yggdrasil
    s.p("ygg_tronc",-40,-60,0,1.0,-3); s.garde(-40,-60,95)
    for a in (35,110,165,230,300): dx,dz=rot(0,70,a); s.p("racine_arc",-40+dx,-60+dz,a+r.uniform(60,120),r.uniform(1.6,2.4),-1.5)
    for a in (60,150,260): dx,dz=rot(0,20,a); s.p("ygg_branche",-40+dx,-60+dz,a,1.,y=50+r.uniform(95,125))
    for x in (-56,-24): s.p("statue_dieu",x,30,0,1.1); s.p("brasero",x+5*np.sign(-40-x)*-1,38)
    # --- Montagnes
    s.garde(660,-470,96); mt=M*(getattr(s,"route")>9)*(s.h>70); s.semer(["aiguille","rocher_b","rocher_b","aiguille","glace_pic"],mt*.5,38,250,8,(.7,1.7),1.6,incl=9,dy=-1.4); s.semer(["rocher_a","rocher_c","glace_pic","rocher_c"],mt*.6,17,480,4,(.6,1.4),1.1,dy=-.4); s.semer(["sapin_mort"],mt*(s.h<230)*.9,11,650,3,(.8,1.4),.9); s.semer(["cage_thoracique","crane_geant","epee_geante","geant_mort"],mt*.4,85,30,10,(.9,1.5),.6,dy=-.5)
    anneau(660,-470,94,["aiguille","rocher_b","glace_pic","rocher_b"],26,4,(9,10,20),1.5,-2); s.p("cage_thoracique",700,-510,70,1.6,-1); s.p("crane_geant",628,-420,200,1.5,-.6)
    for x,z in ((380,-200),(430,-620),(560,-300)): s.garde(x,z,12); s.p("corne_runique",x,z,ry(),1.3); anneau(x,z,10,["pierre_runique","rocher_c","brasero"],6,ry())
    s.garde(765,-640,26); s.p("arche_monument",752,-618,-32,1.1); s.p("dieu_mort",774,-657,-32,1.5); s.p("autel",767,-644,-32,1.4); anneau(765,-640,24,["pierre_runique","aiguille","brasero"],9,-32+180+20,(),1.0)
    # --- Rivage des morts
    s.garde(-600,-800,62); pg=H*(s.h>-1.5)*(s.h<16)
    for x,z,a in ((-430,-705,30),(-640,-745,100),(-800,-660,160)): s.garde(x,z,16); s.p("drakkar",x,z,a,1.1,-.5,(0,5)); s.p("brasero",x+9,z+6); s.p("brasero",x-8,z+7)
    s.semer(["drakkar_epave"],pg*.8,70,14,12,(.8,1.2),.5,dy=-.7,incl=10); s.semer(["main_geante","cage_thoracique","crane_geant"],pg*.6,65,20,9,(.9,1.8),.5,dy=-.8); s.semer(["os_tas","stele","rocher_c","rocher_a","stele"],pg*.8,15,330,3,(.7,1.4),.7,dy=-.2)
    eau=H*(s.h<-1.5)*(s.h>-12); s.semer(["drakkar_epave","main_geante","rocher_b","aiguille"],eau*.4,60,24,8,(1,1.8),9,incl=12)
    s.p("porte_hel",-335,-545,-35,1.2); s.garde(-335,-545,16)
    # --- Points
    s.pt("reveil","depart",0,902,yaw=180); s.pt("marteau","marteau",2,889)
    for i,(x,z) in enumerate(((-150,770),(150,690),(10,620))): s.pt(f"braise{i}","objectif",x,z,etape="braises")
    s.pt("boss_heimdall","boss",0,500,r=44,boss="heimdall"); 
    for i,(x,z) in enumerate(((-760,325),(-480,120),(-815,45))): s.pt(f"coeur{i}","objectif",x,z,etape="coeurs")
    s.pt("boss_mere","boss",-640,175,r=40,boss="mere")
    for i,(x,z) in enumerate(((380,-200),(430,-620),(560,-300))): s.pt(f"corne{i}","objectif",x,z,etape="cornes")
    s.pt("boss_hrungnir","boss",660,-470,r=86,boss="hrungnir"); s.pt("tombe_odin","tombe_odin",765,-640)
    for i,(x,z) in enumerate(((-430,-705),(-640,-745),(-800,-660))): s.pt(f"bateau{i}","objectif",x,z,etape="bateaux")
    s.pt("boss_serpent","boss",-600,-808,r=56,boss="serpent"); s.pt("ygg","passage",-40,16,vers="racines")
    camps=[(0,770,"asgard",3),(0,660,"asgard",4),(-90,752,"asgard",3),(90,702,"asgard",3),(-200,690,"asgard",4),(200,780,"asgard",4),(-150,490,"asgard",3),(-250,330,"foret",4),(-380,335,"foret",5),(-560,300,"foret",4),(-700,250,"foret",4),(-560,90,"foret",4),(-720,90,"foret",4),(-900,200,"foret",4),(-250,120,"foret",3),(250,60,"lande",5),(330,360,"lande",5),(-150,-250,"lande",4),(130,-90,"lande",3),(260,-170,"montagne",3),(450,-420,"montagne",3),(520,-250,"montagne",3),(430,-560,"montagne",3),(600,-620,"montagne",3),(840,-430,"montagne",3),(-190,-330,"mort",4),(-330,-600,"mort",4),(-520,-690,"mort",5),(-700,-715,"mort",5),(-760,-600,"mort",4)]
    for i,(x,z,q,n) in enumerate(camps): s.pt(f"camp{i}","camp",x,z,zone=q,n=n)
    for i,(x,z) in enumerate(((0,868),(0,575),(-300,300),(-590,215),(-60,40),(330,-190),(600,-390),(-300,-500),(-560,-740))): s.pt(f"autel{i}","autel",x,z); s.p("stele",x+4,z,ry(),1.1)
    lieux=LIEUX
    for i,(x,z) in enumerate(lieux):
        q=("coffre","corbeau","tombe","coffre","corbeau","forge","tombe","corbeau")[i%8]; s.pt(f"{q}{i}",q,x,z); s.p({"coffre":"coffre","corbeau":"totem","tombe":"stele","forge":"autel"}[q],x,z,ry(),1.1)
    s.meta=dict(eau=0.0,mat=[21,20,18,14,23,2],ciel="orage",zones=dict(asgard=[0,715,400],foret=[-620,210,470],montagnes=[690,-430,560],helheim=[-560,-760,420],yggdrasil=[-40,-60,150],lande=[200,180,320]))
    s.fin()

def relie(s):
    from scipy.ndimage import label,binary_erosion
    L,_=label(binary_erosion(s.plafond-s.h>5,iterations=3)); q={k:int(L[int(v["p"][2]/s.cell+s.N/2),int(v["p"][0]/s.cell+s.N/2)]) for k,v in s.pts.items()}; assert len(set(q.values()))==1 and 0 not in q.values(),q
def racines():
    s=Carte("racines",512,1.25,23); r=s.rng; X,Z=s.X,s.Z; f=lambda *a,**k: fbm(X,Z,*a,rng=r,**k); wx,wz=f(1/60,3)*22,f(1/60,3)*22; Xw,Zw=X+wx,Z+wz
    S=[(0,250,30,14),(-70,170,24,11),(-190,150,42,20),(-210,20,34,16),(-60,70,38,18),(80,130,30,13),(200,160,40,22),(210,20,32,15),(90,-10,46,24),(-90,-70,32,14),(-200,-130,40,20),(40,-120,30,14),(180,-130,36,18),(0,-225,64,42)]
    T=[(0,1),(1,2),(2,3),(1,4),(4,5),(5,6),(6,7),(7,8),(4,8),(3,9),(8,9),(9,10),(8,11),(7,12),(11,12),(10,13),(11,13),(12,13)]
    o=np.full(X.shape,-1e9); tun=o.copy(); ht=np.zeros(X.shape); fl=np.zeros(X.shape); W=np.zeros(X.shape); prof=[0,-4,-12,-18,-10,-8,-2,-14,-24,-26,-34,-30,-28,-46]
    for i,(x,z,R,h) in enumerate(S):
        d=R-np.hypot(Xw-x,Zw-z); o=np.maximum(o,d); w=np.exp(np.clip(d,-40,60)/9); ht+=w*h; fl+=w*prof[i]; W+=w
    for a,b in T:
        A,B=np.array(S[a][:2]),np.array(S[b][:2]); v=B-A; t=np.clip(((Xw-A[0])*v[0]+(Zw-A[1])*v[1])/(v@v),0,1); d=15+4*np.sin(t*17)-np.hypot(Xw-A[0]-t*v[0],Zw-A[1]-t*v[1]); o=np.maximum(o,d); tun=np.maximum(tun,d-4); w=np.exp(np.clip(d,-40,60)/9); ht+=w*13; fl+=w*(prof[a]*(1-t)+prof[b]*t); W+=w
    ht/=W; fl/=W; k=sm(-5,5,o); fl=gaussian_filter(fl,5); ht=gaussian_filter(ht,4)
    s.h=fl+f(1/24,5)*2.2*k+f(1/9,3)*.5+(1-k)*(ht+16); s.plafond=fl+ht*(.72+.45*sm(4,26,o))+f(1/20,5)*3.2-(1-k)*(ht*.35+4)+f(1/7,3)*.7-np.clip(f(1/11,3)-.25,0,1)*7*k
    s.plafond=np.maximum(s.plafond,s.h+11*sm(-1,7,tun)+f(1/9,3)*1.2*sm(0,4,tun)) # aucun tunnel ne se ferme
    pente=np.hypot(*np.gradient(s.h,s.cell)); ouv=(o>3)&(s.plafond-s.h>4); s.route=np.where(o>2,20,0)
    s.w[...,0]=np.clip(f(1/30,3)*1.6,0,1); s.w[...,1]=np.clip(f(1/18,3)*1.8+.1,0,1); s.w[...,2]=0; s.w[...,3]=np.clip(1-sm(-40,-34,s.h),0,1)*.9; s.herbe[:]=0
    for x,z,R,h in S[:-1]: s.garde(x,z,5)
    s.garde(0,-225,46); s.garde(0,250,12)
    m=ouv*1.; salle=np.max([R-np.hypot(Xw-x,Zw-z) for x,z,R,h in S],axis=0); mm=m; m=m*((tun<1)|(salle>10)); s.semer(["racine_pilier"],m*(o>9)*.8,19,70,4,(.9,1.3)); s.semer(["racine_arc","racine_murale","racines_sol","racine_arc"],m*(o<14)*.9,13,120,3,(.6,1.1),1.4); s.semer(["champignons","oeufs","os_tas","champignons","rocher_c"],m*.9,7.5,460,1.5,(.6,1.5),1.2); s.semer(["main_geante","cage_thoracique","crane_geant","dieu_mort"],m*(o>10)*.5,45,14,6,(.6,1.),.7)
    n=0
    for x,z in r.uniform(-300,300,(4000,2)):
        if s.at(o,x,z)>4 and n<260: n+=1; s.p("cocon" if n%3 else "stalactite",x,z,r.uniform(0,360),r.uniform(.7,1.5),y=float(s.at(s.plafond,x,z))+.5)
    s.pt("entree","depart",0,252,yaw=180); s.pt("sortie_monde","passage",0,262,vers="monde")
    for i,j in enumerate((2,6,10,12)): x,z=S[j][:2]; s.pt(f"rune{i}","objectif",x,z,etape="runes"); s.p("pierre_runique",x,z,r.uniform(0,360),1.4)
    s.pt("boss_nidhogg","boss",0,-225,r=48,boss="nidhogg")
    for i,j in enumerate((1,3,4,5,7,8,9,11)): x,z=S[j][:2]; s.pt(f"camp{i}","camp",x,z,zone="racines",n=3 if j!=8 else 5)
    for i,j in enumerate((0,4,8,11)): x,z=S[j][:2]; s.pt(f"autel{i}","autel",x+7,z); s.p("stele",x+9,z,0,1.)
    for i,(j,q) in enumerate(((3,"coffre"),(7,"tombe"),(9,"coffre"),(5,"corbeau"),(12,"forge"))): x,z=S[j][:2]; s.pt(f"{q}{50+i}",q,x-9,z+7); s.p({"coffre":"coffre","corbeau":"totem","tombe":"stele","forge":"autel"}[q],x-9,z+7,0,1.)
    s.meta=dict(eau=None,mat=[16,19,18,4,13,4],plafond_mat=4,ciel="noir",zones=dict(racines=[0,0,900])); relie(s); s.fin()

def vide():
    s=Carte("vide",512,1.75,31); r=s.rng; X,Z=s.X,s.Z; f=lambda *a,**k: fbm(X,Z,*a,rng=r,**k); wx,wz=f(1/50,4)*26,f(1/50,4)*26; Xw,Zw=X+wx,Z+wz
    I=[(0,360,52,0),(-90,265,34,9),(70,240,40,4),(-190,190,46,22),(170,170,44,-10),(-60,120,58,14),(110,60,38,6),(-230,40,42,34),(260,20,46,-22),(20,-30,48,24),(-130,-90,52,40),(150,-110,56,2),(-10,-160,38,34),(-240,-190,36,54),(260,-210,40,-8),(0,-300,88,46)]
    best=np.full(X.shape,-1e9); hh=np.zeros(X.shape); ep=np.zeros(X.shape)
    for x,z,R,h in I:
        d=R-np.hypot(Xw-x,Zw-z); m=d>best; hh=np.where(m,h,hh); ep=np.where(m,R*.75*sm(0,R*.9,d)+3*sm(0,5,d),ep); best=np.maximum(best,d)
    be=np.clip(best,-14,0); s.h=hh+f(1/26,5)*3.4*sm(0,12,best)-(1-sm(0,7,best))*1.6+be*1.1; s.plafond=hh-ep*(1+f(1/12,4)*.7)-1.6-be*.7
    s.route=np.where(best>4,20,0); s.w[...,0]=np.clip(f(1/25,3)*2,0,1); s.w[...,1]=np.clip(f(1/14,3)*1.6-.1,0,1); s.w[...,2]=np.clip(f(1/40,2)*1.8,0,1)
    m=(best>6)*1.; 
    for x,z,R,h in I: s.garde(x,z,7)
    s.garde(0,-300,58); s.semer(["cristal_noir","cristal_noir","rocher_a","rocher_c"],m*.8,12,330,2,(.5,1.5),1.2,incl=14,dy=-.4); s.semer(["fragment_temple","colonne","colonne_b","statue_tete","main_geante","arche_monument","pierre_runique"],m*(best>12)*.6,30,70,6,(.6,1.1),.7,incl=9,dy=-.4); s.semer(["dieu_mort","geant_mort","cage_thoracique"],m*.4,60,14,8,(.8,1.2),.6)
    for k in range(70): a,R=r.uniform(0,360),r.uniform(60,430); x,z=rot(0,R,a); s.p(["ile_roche","fragment_temple","anneau_runique","rocher_b","colonne","maison_longue"][k%6],x,z,r.uniform(0,360),r.uniform(.6,1.5),y=float(r.choice([-1,1])*r.uniform(70,170)),t=(r.uniform(-60,60),r.uniform(-60,60)))
    for (x1,z1,_,h1),(x2,z2,_,h2) in zip(I[:-1],I[1:]):
        L=math.hypot(x2-x1,z2-z1); 
        for t in np.arange(.2,.85,26/L): x,z=x1+(x2-x1)*t,z1+(z2-z1)*t; 
        # pierres de gué entre les îles
        for t in np.arange(0,1,17/L):
            x,z=x1+(x2-x1)*t,z1+(z2-z1)*t
            if s.at(best,x,z)<-3: s.p("ile_roche",x+r.uniform(-4,4),z+r.uniform(-4,4),r.uniform(0,360),.42,y=h1+(h2-h1)*t-.5)
    s.pt("entree","depart",0,372,yaw=180); s.pt("sortie_monde","passage",0,386,vers="monde")
    for i,j in enumerate((3,8,10)): x,z=I[j][:2]; s.pt(f"echo{i}","objectif",x,z,etape="echos"); s.p("oeil_pierre",x,z-6,0,1.)
    s.pt("boss_imitateur","boss",0,-300,r=60,boss="imitateur"); anneau=[s.p("pilier_lumiere",*[a+b for a,b in zip((0,-300),rot(0,66,k*30))],k*30,1.2) for k in range(12)]
    for i,j in enumerate((2,5,6,9,11,12)): x,z=I[j][:2]; s.pt(f"camp{i}","camp",x,z,zone="vide",n=4)
    for i,j in enumerate((0,5,9,12)): x,z=I[j][:2]; s.pt(f"autel{i}","autel",x+8,z); s.p("stele",x+10,z,0,1.)
    for i,(j,q) in enumerate(((7,"coffre"),(13,"tombe"),(14,"coffre"),(4,"corbeau"),(13,"forge"))): x,z=I[j][:2]; s.pt(f"{q}{60+i}",q,x-9+4*i,z+9); s.p({"coffre":"coffre","corbeau":"totem","tombe":"stele","forge":"autel"}[q],x-9+4*i,z+9,0,1.)
    s.meta=dict(eau=None,mat=[15,21,2,3,15,15],plafond_mat=15,dessous=True,ciel="vide",zones=dict(vide=[0,0,900])); s.fin()

def sanctuaire():
    s=Carte("sanctuaire",256,2.0,41); r=s.rng; X,Z=s.X,s.Z; R=np.hypot(X,Z); f=lambda *a,**k: fbm(X,Z,*a,rng=r,**k); b=f(1/40,5)*22
    e=196-R-b; s.h=4*sm(60,190,R)+np.round(np.clip((R-70)/22,0,5))*.55+f(1/60,4)*1.2*sm(70,140,R); s.plafond=s.h-np.maximum(e,0)*.55*(1+f(1/14,4)*.6)-2*sm(0,5,e)-np.clip(e,-14,0)*.7; s.h=s.h+np.clip(e,-14,0)*1.1; s.route=np.where(R<190,20,0)
    s.w[...,0]=1-sm(66,72,R+f(1/12,3)*3); s.w[...,1]=np.clip(f(1/20,3)*2,0,1); s.w[...,2]=np.clip(f(1/33,3)*2-.3,0,1)*sm(80,110,R)
    for k in range(12): x,z=rot(0,84,k*30+15); s.p("pilier_lumiere",x,z,k*30,1.5)
    for k in range(24): 
        x,z=rot(0,118+r.uniform(-6,6),k*15); s.p(["statue_dieu","colonne","anneau_runique","dieu_mort","pierre_runique","colonne_b"][k%6],x,z,k*15+180,r.uniform(1,1.5),0 if k%6!=2 else 4)
    for k in range(9): x,z=rot(0,r.uniform(150,178),k*40); s.p(["oeil_pierre","cristal_noir","crane_geant"][k%3],x,z,k*40+180,r.uniform(1.2,2.2),-.5)
    for k in range(5): s.p("anneau_runique",0,0,k*36,2.2+k*1.4,y=34+k*9,t=(70+k*9,k*24))
    for k in range(40): a,q=r.uniform(0,360),r.uniform(210,420); x,z=rot(0,q,a); s.p(["ile_roche","fragment_temple","cristal_noir","rocher_b"][k%4],x,z,r.uniform(0,360),r.uniform(.8,2.2),y=r.uniform(-60,110),t=(r.uniform(-40,40),r.uniform(-40,40)))
    s.pt("entree","depart",0,150,yaw=180); s.pt("sortie_monde","passage",0,166,vers="monde"); s.pt("etincelle","objectif",0,0,etape="etincelle"); s.pt("boss_regard","boss",0,0,r=64,boss="regard"); s.pt("autel0","autel",10,140); s.pt("camp0","camp",0,100,zone="sanctuaire",n=4); s.pt("coffre70","coffre",-120,60); s.p("coffre",-120,60)
    s.meta=dict(eau=None,mat=[3,0,20,14,11,2],plafond_mat=15,dessous=True,ciel="creation",zones=dict(sanctuaire=[0,0,900])); s.fin()
for n in (sys.argv[1:] or ["monde","racines","vide","sanctuaire"]): globals()[n]()
