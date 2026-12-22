# Assombrit des objets précis dans une planche de textures : uv.py props.glb planche.jpg nom:R,V,B:contraste ...
import sys, json, struct, numpy as np
from PIL import Image, ImageDraw, ImageFilter
b=open(sys.argv[1],'rb').read(); n=struct.unpack('<I',b[12:16])[0]; J=json.loads(b[20:20+n]); B=b[28+n:]
def acc(i):
    a=J['accessors'][i]; v=J['bufferViews'][a['bufferView']]; o=v.get('byteOffset',0)+a.get('byteOffset',0)
    t={5126:'f4',5123:'u2',5125:'u4',5121:'u1'}[a['componentType']]; k={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4}[a['type']]; w=np.dtype(t).itemsize*k; st=v.get('byteStride') or w
    r=np.frombuffer(B,'u1',count=st*(a['count']-1)+w,offset=o); r=np.concatenate([r,np.zeros(st-w,'u1')]).reshape(a['count'],st)[:,:w].copy().view(t).reshape(-1,k)
    return r/ {'u2':65535.,'u1':255.}[t] if a.get('normalized') else r
im=Image.open(sys.argv[2]).convert('RGB'); A=np.asarray(im).astype(float)/255; W,H=im.size
for spec in sys.argv[3:]:
    nom,f,c=spec.split(':'); f=np.array([float(x) for x in f.split(',')]); m=Image.new('L',(W,H)); d=ImageDraw.Draw(m)
    for q in J['meshes']:
        if q['name'].split('.')[0]!=nom: continue
        for p in q['primitives']:
            u=acc(p['attributes']['TEXCOORD_0']); 
            for t in acc(p['indices']).reshape(-1,3): d.polygon([(u[k][0]*W,u[k][1]*H) for k in t],fill=255)
    m=np.asarray(m.filter(ImageFilter.MaxFilter(9)))[...,None]/255.; print(nom, 'couvre', round(m.mean()*100,2),'%  moyenne', (A*m).sum((0,1))/m.sum())
    A=A*(1-m)+m*np.clip(A**float(c)*f,0,1)
if '--sec' not in sys.argv: Image.fromarray((A*255+.5).astype('uint8')).save(sys.argv[2],quality=90)
