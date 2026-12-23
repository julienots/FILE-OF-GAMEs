#!/bin/bash
# Photographie les arbres puis étend la couleur sous la transparence (pas de liseré).
cd "$(dirname "$0")/.."; timeout 100 xvfb-run -a godot --audio-driver Dummy --path . res://tools/imposteurs.tscn 2>&1 | grep -iE "error|ok" | head -4
python3 - "$1" <<'P'
import cv2,sys,numpy as np
a=cv2.imread("tex/imposteurs_brut.png",-1).astype(np.float32)/255; al=a[...,3:]; c=a[...,:3]
ok=(al>.5).astype(np.float32); f=c*ok; w=ok.copy()
for r in (3,9,31,121):
    b=cv2.blur(f*w,(r,r)); bw=cv2.blur(w,(r,r))[...,None]; v=w<.5; f=np.where(v&(bw>1e-3),b/np.maximum(bw,1e-4),f); w=np.where(v,(bw>1e-3).astype(np.float32),w)
o=np.concatenate([f,al],-1); cv2.imwrite("tex/imposteurs.png",(np.clip(o,0,1)*255).astype(np.uint8))
if sys.argv[1]: q=f*al+(1-al)*np.array([.85,.75,.7]); cv2.imwrite(sys.argv[1],(q*255).astype(np.uint8))
P
rm -f tex/imposteurs_brut.png*
