"""Assemble les tableaux de matières du jeu. python3 -I outils/matieres.py <kit malnuit/tex> <iskar/tex> <avant-loeuf/matieres>
Sortie : tex/mat_col.webp (couleur + rugosité), tex/mat_nor.webp (normale xy + occlusion). 24 couches de 1024, grille 4 x 6."""
import sys, numpy as np
from PIL import Image, ImageFilter
Image.MAX_IMAGE_PIXELS=None
K,I,A=sys.argv[1:4]; T=1024
kc=Image.open(K+"/couleur.jpg").convert("RGB"); kr=Image.open(K+"/relief.png").convert("RGB")
ic=Image.open(I+"/matieres.webp").convert("RGB"); ir=Image.open(I+"/reliefs.webp").convert("RGB")
ac=Image.open(A+"/sol_col.jpg").convert("RGB")
rng=np.random.default_rng(7)
def k(n): x,y=n%8,n//8; return np.asarray(kc.crop((x*T,y*T,x*T+T,y*T+T)),np.float32)/255
def i(n): return np.asarray(ic.crop((0,n*T,T,n*T+T)),np.float32)/255
def a(n): x,y=n%4,n//4; return np.asarray(ac.crop((x*1024,y*1024,x*1024+1024,y*1024+1024)),np.float32)/255
def lum(c): return c@np.array([.3,.59,.11],np.float32)
def flou(h,s):  # flou périodique par FFT
    f=np.fft.fftfreq(T)[:,None]**2+np.fft.fftfreq(T)[None]**2; return np.fft.ifft2(np.fft.fft2(h)*np.exp(-2*(np.pi*s)**2*f)).real.astype(np.float32)
def bruit(b=2.0,lo=0):
    f=np.sqrt(np.fft.fftfreq(T)[:,None]**2+np.fft.fftfreq(T)[None]**2)*T; f[0,0]=1; s=np.where(f<lo,0,f**(-b/2)); s[0,0]=0
    h=np.fft.ifft2(np.fft.fft2(rng.standard_normal((T,T)))*s).real; h=(h-h.mean())/h.std(); return h.astype(np.float32)
def tord(h,f=26):
    a,b=bruit(2.8,2)*f+bruit(1.8,14)*f*.18,bruit(2.8,2)*f+bruit(1.8,14)*f*.18; y,x=np.meshgrid(np.arange(T),np.arange(T),indexing="ij"); from scipy.ndimage import map_coordinates; return map_coordinates(h,[y+a,x+b],order=1,mode="wrap").astype(np.float32)
def vor(n,ex=(1,1)):  # cellules périodiques : d2-d1
    P=rng.random((n,2))*T; g=np.stack(np.meshgrid(np.arange(T),np.arange(T),indexing="ij"),-1).astype(np.float32); d1=np.full((T,T),1e9,np.float32); d2=d1.copy()
    for p in P:
        d=np.abs(g-p); d=np.minimum(d,T-d)*np.array(ex); r=np.hypot(d[...,0],d[...,1]); m=r<d1; d2=np.where(m,d1,np.minimum(d2,r)); d1=np.where(m,r,d1)
    return tord(d2-d1),d1
def grade(c,sat=1.0,mul=1.0,teinte=(1,1,1),con=1.0):
    l=lum(c)[...,None]; c=l+(c-l)*sat; m=c.mean((0,1)); return np.clip(((c-m)*con+m)*mul*np.array(teinte),0,1)
def nor(h,f):
    gx=(np.roll(h,-1,1)-np.roll(h,1,1))*f; gy=(np.roll(h,-1,0)-np.roll(h,1,0))*f; n=np.sqrt(gx*gx+gy*gy+1); return np.stack([-gx/n*.5+.5,gy/n*.5+.5],-1)
def photo(c,f=5.0,r0=.95,r1=.7):
    l=lum(c); h=flou(l,.8)*.6+flou(l,3)*.9+flou(l,9)*.8; h=(h-h.mean())/h.std(); ao=np.clip(1+(h-flou(h,14))*.28,0.25,1); return c,np.clip(r0+(r1-r0)*(l-l.min())/(np.ptp(l)+1e-5),0,1),nor(h,f*.5),ao
def calc(c,h,f,r): h=(h-h.mean())/h.std(); return np.clip(c,0,1),r if isinstance(r,np.ndarray) else np.full((T,T),r,np.float32),nor(h,f),np.clip(1+(h-flou(h,14))*.3,.25,1)
def lerp(a,b,t): t=np.clip(t,0,1)[...,None]; return np.array(a)*(1-t)+np.array(b)*t
L=[]
L.append(photo(grade(k(19),.35,.62,(.95,1,1.06),1.1),6))              #0 dalle
L.append(photo(grade(k(7),.35,.55,(.95,1,1.08),1.15),6))              #1 mur
L.append(photo(grade(k(9),.35,.62,(.98,1,1.05),1.1),6))               #2 roche
L.append(photo(grade(k(31),.4,.62,(.96,1,1.04),1.1),4))               #3 pierre lisse
L.append(photo(grade(k(11),.35,1.15,(1,1,1.05),1.2),6))               #4 écorce
L.append(photo(grade(k(13),.4,.55,(1,.98,.98),1.2),4))                #5 bois
L.append(photo(grade(k(0),.5,.55,(1,1,1.03),1.2),4))                  #6 planches
L.append(photo(grade(k(5),.4,.5,(1,1,1.05),1.2),5))                   #7 bardeaux
c=grade(k(16),.6,.42,(1,.95,.95),1.2); q=photo(c,3); L.append((q[0],np.clip(.35+lum(c)*1.1,.3,.85),q[2],q[3])) #8 fer
L.append(photo(grade(k(29),.5,.55,(1,.97,.95),1.2),6))                #9 brûlé
L.append(photo(grade(k(27),.4,.9,(1.1,1.02,.9),1.2),5))               #10 fibre
h=bruit(2.2); v,_=vor(70); L.append(calc(lerp((.42,.26,.07),(.95,.68,.27),.5+h*.22)*np.clip(.45+v[...,None]/26,0,1),h*.4+np.clip(v/20,0,1)*2,3,np.clip(.32+h*.06,.15,.6)))  #11 or
h=bruit(2.4)+.5*bruit(1.4,20); v,_=vor(160,(1,.35)); L.append(calc(lerp((.30,.25,.18),(.62,.57,.46),.5+h*.25)*np.clip(.6+v[...,None]/14,0,1),h+np.clip(v/8,0,1),2.5,.62)) #12 os
h=bruit(2.6); v,d=vor(120,(1,.3)); L.append(calc(lerp((.10,.025,.025),(.34,.13,.11),.45+h*.25)*np.clip(.5+v[...,None]/20,0,1),h+np.clip(v/14,0,1)*2.2,4,np.clip(.3+h*.05,.15,.5))) #13 chair
h=bruit(3.0,2)+.25*bruit(1.2,40); L.append(calc(lerp((.70,.77,.86),(.93,.96,1.0),.5+h*.2),h,1.6,np.clip(.72+.1*bruit(.5),.4,.95))) #14 neige
v,d=vor(46); h=bruit(2.8); L.append(calc(lerp((.012,.012,.02),(.07,.065,.10),.4+h*.2),np.clip(v/40,0,1)*2+h*.5,5,np.clip(.16+h*.06,.05,.4))) #15 obsidienne
L.append(photo(grade(k(26),.45,.72,(1,.98,.98),1.2),6))               #16 boue
L.append(photo(grade(k(25),.35,.52,(.96,1,1.06),1.15),7))             #17 gravier
L.append(photo(grade(k(21),.45,.95,(1,.97,.95),1.1),7))               #18 feuilles
L.append(photo(grade(k(23),.45,.8,(.95,1,.95),1.1),6))                #19 mousse
L.append(photo(grade(k(8),.3,.45,(.95,1,1.08),1.15),7))               #20 pavés
L.append(photo(grade(a(2),.25,.8,(.97,1,1.06),1.1),7))                #21 cendre rocheuse
v,d=vor(26); h=bruit(3); L.append(calc(lerp((.10,.20,.28),(.55,.72,.82),.45+h*.18)+np.exp(-v/3)[...,None]*.35,h*.6-np.exp(-v/3),2.2,np.clip(.12+h*.05,.04,.4))) #22 glace
h=bruit(1.6,6)+np.sin(np.arange(T)[:,None]/T*2*np.pi*22+bruit(3)*1.4)*.5; L.append(calc(lerp((.045,.045,.05),(.13,.125,.13),.5+h*.2),h,1.6,.6)) #23 sable noir
C=np.zeros((6*T,4*T,4),np.uint8); N=np.zeros((6*T,4*T,3),np.uint8)
for j,(c,r,n,ao) in enumerate(L):
    y,x=j//4*T,j%4*T; C[y:y+T,x:x+T,:3]=c*255; C[y:y+T,x:x+T,3]=np.clip(r,0.02,1)*255; N[y:y+T,x:x+T,:2]=n*255; N[y:y+T,x:x+T,2]=ao*255
Image.fromarray(C).save("tex/mat_col.webp",quality=90,method=4,exact=True); Image.fromarray(N).save("tex/mat_nor.webp",quality=92,method=4)
# bruit d'usage général : r nuages, g grain, b veines, a cellules
def n01(h): h=h-h.min(); return h/h.max()
v,_=vor(60); b=np.stack([np.clip(.5+bruit(2.6,1)*.2,0,1),np.clip(.5+bruit(1.2,8)*.2,0,1),np.clip(1-np.abs(bruit(2.6,3))*1.6,0,1),n01(v)],-1)
Image.fromarray((b*255).astype(np.uint8)).resize((512,512)).save("tex/bruit.png")
Image.fromarray(C[...,:3]).resize((1000,1500)).save("/tmp/claude-0/s/447737256512/scratchpad/mats.jpg")
