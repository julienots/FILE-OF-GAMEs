"""Petites textures d'effets, dessinées en champ de distance (aucune image externe)."""
import numpy as np
from PIL import Image
N=128; y,x=np.mgrid[0:N,0:N]; u=(x+.5)/N*2-1; v=(y+.5)/N*2-1; r=np.hypot(u,v); a=np.arctan2(v,u)
S=lambda e0,e1,t:(lambda k:k*k*(3-2*k))(np.clip((t-e0)/(e1-e0),0,1))
def ecrit(nom,l,alpha):
    l=np.broadcast_to(l,alpha.shape); im=np.stack([l,l,l,alpha],-1); Image.fromarray((np.clip(im,0,1)*255).astype('uint8')).save(f'../../ui/fx/{nom}.png')
ecrit('doux',np.ones_like(r),np.clip(1-r,0,1)**2)
ecrit('rond',np.ones_like(r),1-S(.86,.94,r))
# bouffée : nuage de dessin animé, ombré en bas
c=[(-.35,.15,.5),(.3,.2,.52),(0,-.25,.55),(-.1,.35,.45),(.42,-.15,.4),(-.45,-.2,.38)]
d=np.min([np.hypot(u-p,v-q)-s for p,q,s in c],0); lum=.8+.2*np.max([np.clip(1-np.hypot(u-p+.12,v-q+.16)/s,0,1) for p,q,s in c],0)*1.6
ecrit('bouffee',np.clip(lum,0,1),1-S(-.03,.03,d))
# feuille : deux arcs, nervure
w=.42*np.sin(np.clip((v+.92)/1.84,0,1)*np.pi)**.8*(1-.25*v); d=np.abs(u)-w
ner=(np.abs(u)<.035)|(np.abs((np.abs(u)*.9+v*1.0)%.34-.17)<.022)
ecrit('feuille',np.where(ner,.78,1-.12*(u>0)),(1-S(-.03,.02,d))*(np.abs(v)<.94))
p=.5*np.sin(np.clip((v+.9)/1.8,0,1)**.7*np.pi)**.7; ecrit('petale',.86+.14*S(-.6,.8,v),(1-S(-.03,.03,np.abs(u)-p))*(np.abs(v)<.92))
k=np.abs(np.cos(2*a))**1.0; ecrit('etoile',np.ones_like(r),np.clip(1-r/(.16+.82*np.abs(np.cos(2*a))**7),0,1)**.8)
q=np.hypot(u,(v-.28)); g=np.where(v<.28,np.abs(u)-.5*np.clip((v+.92)/1.2,0,1)**.8,q-.5)
ecrit('goutte',np.clip(.82+.5*(1-S(0,.22,np.hypot(u+.18,v-.15))),0,1),1-S(-.03,.03,g))
ecrit('trait',np.ones_like(r),np.clip(1-np.abs(u)*1.0/(.02+.5*S(-1,.7,v)*(1-S(.7,1,v))),0,1)**.7*(1-S(.9,1,np.abs(v))))
ecrit('caillou',.75+.25*S(.4,-.6,u*.6+v),1-S(.66,.72,r*(1+.16*np.cos(3*a+.6)+.07*np.cos(5*a))))
ecrit('bulle',np.ones_like(r),np.clip(S(.5,.92,r)*(1-S(.93,.98,r))*.9+(1-S(.0,.2,np.hypot(u+.42,v+.42)))*.95+.12*(r<.94),0,1))
ecrit('fissure',np.ones_like(r),np.clip(1-np.abs(np.sin(a*3.5+np.sin(r*9)*.35))*r*7+.2*(1-r),0,1)*(1-S(.7,1,r)))
# flamme peinte : trois langues qui se tordent, cœur clair, bord rouge (sa couleur est dans l'image)
def langue(cx,h,l,tord):
    k=np.clip((.92-v)/h,0,1.0); ax=cx+tord*np.sin(k*3.9)*k**.8+cx*.5*k
    w=l*np.where(k<.28,np.sqrt(np.clip(1-((k-.28)/.28)**2,0,1)),np.clip(1-(k-.28)/.72,0,1)**1.25)
    return np.where((k>0)&(k<1),1-np.abs(u-ax)/np.maximum(w,.004),-9.)
f=np.maximum.reduce([langue(-.02,1.84,.46,.2),langue(-.36,1.15,.3,-.17),langue(.36,1.35,.3,.15)])
al=S(0,.13,f); f=np.clip(f,0,1)*(1.15-.75*np.clip((.92-v)/1.84,0,1))
P=np.array([[.88,.12,.02],[1,.36,.03],[1,.68,.10],[1,.95,.60]]); q=np.clip(f*1.5,0,1)*3; i=np.minimum(q.astype(int),2); t=(q-i)[...,None]
Image.fromarray((np.clip(np.concatenate([P[i]*(1-t)+P[i+1]*t,al[...,None]],-1),0,1)*255).astype('uint8')).save('../../ui/fx/flamme.png')
