"""Planche filaire/volume rapide d'une animation : corps allégé déformé, sans Godot. usage : vue_gestes.py nom [az] """
import sys, pickle, numpy as np; from apercu import planche, vue; from PIL import Image, ImageDraw; from base import *
TMP = "/tmp/claude-0/s/447737256512/scratchpad/"
class Vue:
    def __init__(s, rig):
        s.rig = rig; s.M = pickle.load(open(TMP + "cuisson/corps.pkl", "rb"))[0]; s.h = pickle.load(open(TMP + "cuisson/mjolnir.pkl", "rb")); s.p = pickle.load(open(TMP + "cuisson/poils.pkl", "rb"))[0]
    def peau(s, M, R, P):
        H = np.stack([s.rig.H[b] for b in BONES]); D = np.stack([np.eye(3)] * len(BONES)); [D.__setitem__(BI[k], v) for k, v in s.rig.D.items()]; A = np.einsum("nij,nkj->nik", R, D); X = np.einsum("nij,nvj->nvi", A, M["P"][None] - H[:, None]) + P[:, None]; return np.einsum("vn,nvi->vi", M["W"], X)
    def pieces(s, R, P, marteau=True, poils=True):
        L = [(s.peau(s.M, R, P), s.M["T"], (.62, .5, .42))]
        if poils: L.append((s.peau(s.p, R, P), s.p["T"], (.55, .25, .1)))
        if marteau: i = BI["arme_r"]; L.append((s.h["P"] @ R[i].T + P[i], s.h["T"], (.35, .37, .42)))
        return L
    def planche(s, an, f, az=(35,), n=8, h=3.0, c=(0, 1.1, 0), l=260, H_=300, marteau=True, instants=None):
        RR, PP, t = an["RR"], an["PP"], an["fps"]; N = len(RR); I = [min(N - 1, int(round(x * t))) for x in instants] if instants else np.unique(np.linspace(0, N - 1, n).astype(int)); O = []
        for a in az:
            G = []
            for i in I: im = Image.fromarray(vue(s.pieces(RR[i], PP[i], marteau), a, 6, c, h, l=l, h=H_)); ImageDraw.Draw(im).text((6, 4), "%s %.2f" % (an["nom"], i / t), fill=(255, 255, 0)); G.append(np.asarray(im))
            O.append(np.concatenate(G, 1))
        Image.fromarray(np.concatenate(O, 0)).save(f)
