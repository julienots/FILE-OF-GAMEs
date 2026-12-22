#!/usr/bin/env python3
"""Bruitages, voix chuchotées et musique de Malnuit. Tout est calculé ici (voix : espeak-ng passé au vocodeur de bruit).
Usage : python3 tools/gen_audio.py [motif]"""
import sys, os, subprocess, tempfile, wave
from concurrent.futures import ProcessPoolExecutor
import numpy as np
from scipy.signal import fftconvolve, butter, sosfilt, stft, istft
SR = 44100
OUT = os.path.join(os.path.dirname(__file__), '..', 'son')
PI2 = 2*np.pi
def R(s): return np.random.default_rng(abs(hash(s)) % 2**32 if not isinstance(s, int) else s)
def T(d): return np.arange(int(d*SR))/SR
def filt(x, lo=None, hi=None, o=2):
    if lo and hi: s = butter(o, [lo, min(hi, 21000)], 'bandpass', fs=SR, output='sos')
    elif lo: s = butter(o, lo, 'highpass', fs=SR, output='sos')
    else: s = butter(o, hi, 'lowpass', fs=SR, output='sos')
    return sosfilt(s, x)
def ir(d, seed, sombre=3000):
    r = R(seed); t = T(d); x = r.standard_normal((2, len(t)))*np.exp(-6.2*t/d)
    x = np.array([filt(c, 60, sombre) for c in x]); x[:, :int(.012*SR)] *= .2
    return x/np.sqrt((x**2).sum(1, keepdims=True))
def salle(x, d=1.2, wet=.3, seed=1, sombre=3500):
    if x.ndim == 1: x = np.array([x, x])
    h = ir(d, seed, sombre); n = x.shape[1]+int(d*SR)
    w = np.array([fftconvolve(c, h[i])[:n] for i, c in enumerate(x)])
    o = np.zeros((2, n)); o[:, :x.shape[1]] = x
    o[:, :w.shape[1]] += w*wet
    return o
def modes(d, fs, decs, amps, r, jit=.0):
    t = T(d); o = np.zeros(len(t))
    for f, e, a in zip(fs, decs, amps): o += a*np.sin(PI2*f*(1+jit*r.standard_normal())*t+r.random()*6.28)*np.exp(-t/e)
    return o
def place(o, x, t, g=1.):
    i = int(t*SR)
    if i >= len(o): return
    n = min(len(x), len(o)-i); o[i:i+n] += x[:n]*g
def ecrit(nom, x, pic=.85, q=4, fin=.03, boucle=False):
    x = np.atleast_2d(x); x = x-x.mean(1, keepdims=True)
    if not boucle:
        k = int(fin*SR); x[:, -k:] *= np.linspace(1, 0, k)
        m = np.abs(x).max(0); j = np.nonzero(m > m.max()*.0015)[0]; x = x[:, :j[-1]+1 if len(j) else None]
    x = np.tanh(x/np.abs(x).max()*1.15)/np.tanh(1.15)*pic
    p = os.path.join(OUT, nom+'.ogg')
    raw = (x.T*32767).astype('<i2').tobytes()
    subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-f', 's16le', '-ar', str(SR), '-ac', str(x.shape[0]), '-i', '-', '-c:a', 'libvorbis', '-q:a', str(q), p], input=raw, check=True)
    print(nom, round(x.shape[1]/SR, 2))

def verre(i, faience=False):
    r = R(100+i+50*faience); o = np.zeros(int(1.5*SR)); base = 900 if faience else 2300
    imp = filt(r.standard_normal(int(.05*SR)), 700, 9000)*np.exp(-T(.05)/.008); place(o, imp, 0, 1.4)
    for k in range(34 if not faience else 20):
        f = base*np.exp(r.random()*1.5); dec = (.05+.16*r.random())*(.5 if faience else 1)
        g = modes(.6, f*np.array([1, 1.51, 2.32, 3.1]), dec/np.array([1, 1.4, 2, 3]), [1, .6, .4, .2], r, .01)
        place(o, g, .0 if k < 7 else r.exponential(.22), .5*np.exp(-r.random()*2.2))
    for k in range(45): place(o, filt(r.standard_normal(500), 3000, 12000)*np.exp(-np.arange(500)/60), r.exponential(.25), .25*r.random())
    ecrit(('faience' if faience else 'verre')+f'_{i+1}', salle(o, .7, .22, i))
def bois(i, f0=140, brise=False, nom='choc_bois'):
    r = R(200+i+10*brise); o = np.zeros(int(1.2*SR))
    def coup(f, g, t):
        x = modes(.4, f*np.array([1, 2.1, 3.4, 5.2, 7.9]), [.07, .045, .03, .02, .012], [1, .8, .55, .4, .25], r, .06)
        c = filt(r.standard_normal(int(.03*SR)), 300, 5000)*np.exp(-T(.03)/.006); place(x, c, 0, .7); place(o, x, t, g)
    coup(f0*(1+.3*r.random()), 1, 0)
    if brise:
        for k in range(16): coup(300+900*r.random(), .5*r.random(), r.exponential(.09))
        for k in range(60): place(o, filt(r.standard_normal(700), 900, 7000)*np.exp(-np.arange(700)/90), r.exponential(.12), .5*r.random())
    else: coup(f0*1.4, .35, .07+.05*r.random())
    ecrit(f'{nom}_{i+1}', salle(o, .6, .2, i))
def metal(i):
    r = R(300+i); f = 380+300*r.random(); o = np.zeros(int(2*SR))
    for t, g in [(0, 1), (.16, .5), (.27, .3), (.35, .2)]:
        x = modes(1.4, f*np.array([1, 1.48, 2.09, 2.9, 4.1, 5.43, 7.2]), [.5, .4, .3, .22, .15, .1, .06], [.7, .9, 1, .8, .7, .5, .4], r, .012); place(o, x, t, g)
    ecrit(f'metal_{i+1}', salle(o, .8, .2, i), .7)
def claque(i):
    r = R(400+i); o = np.zeros(int(1.6*SR))
    gr = np.zeros(int(.28*SR)); ph = np.cumsum(np.linspace(260, 620, len(gr))*(1+.05*filt(r.standard_normal(len(gr)), None, 40)))/SR
    place(o, filt(np.sign(np.sin(PI2*ph))*.3*np.linspace(0, 1, len(gr)), 300, 3000), 0, .35)
    b = modes(.8, np.array([62, 97, 150, 233, 410, 700]), [.16, .13, .09, .06, .04, .02], [1.4, 1.2, 1, .8, .6, .4], r, .05)
    b[:int(.06*SR)] += filt(r.standard_normal(int(.06*SR)), 200, 7000)*np.exp(-T(.06)/.011)*1.3
    place(o, b, .27, 1.3); place(o, modes(.2, [1900, 2700, 4100], [.03, .02, .01], [.4, .3, .2], r), .29, .5); place(o, b, .37, .18)
    ecrit(f'claque_{i+1}', salle(o, 1.4, .35, i), .95)
def chute(i):
    r = R(500+i); o = np.zeros(int(2*SR))
    b = modes(.9, np.array([45, 71, 118, 190, 330, 560, 900]), [.22, .18, .12, .08, .05, .03, .02], [1.6, 1.4, 1.1, .8, .6, .5, .3], r, .06)
    b[:int(.09*SR)] += filt(r.standard_normal(int(.09*SR)), 120, 5000)*np.exp(-T(.09)/.018)*1.6
    place(o, b, 0); place(o, b, .17, .4); place(o, b, .27, .2)
    for k in range(18): place(o, modes(.2, [500+1500*r.random()], [.03], [1], r), .05+r.exponential(.2), .25*r.random())
    ecrit(f'chute_{i+1}', salle(o, 1.3, .3, i), .95)
def grince(i):
    r = R(600+i); d = .7+.4*r.random(); t = T(d); f = 180+90*r.random()+160*np.sin(np.pi*t/d*r.uniform(.6, 1.4))+30*filt(r.standard_normal(len(t)), None, 9)*20
    x = np.maximum(0, np.sin(PI2*np.cumsum(f)/SR))**9*(r.random(len(t))*.4+.8)
    x = filt(x, 350, 900)+.7*filt(x, 1400, 2600)+.4*filt(x, 3000, 5000)
    ecrit(f'grince_bois_{i+1}', salle(x*np.sin(np.pi*t/d)**.6, .8, .25, i), .55)
def tremble(i):
    r = R(700+i); o = np.zeros(int(1.7*SR)); t = 0
    while t < 1.15:
        g = np.sin(np.pi*min(1, t/1.15)); x = modes(.15, np.array([110, 240, 420, 900])*r.uniform(.85, 1.15), [.04, .03, .02, .012], [1, .8, .7, .5], r, .05)
        place(o, x, t, g*r.uniform(.4, 1)); 
        if r.random() < .5: place(o, modes(.3, [2600*r.uniform(.8, 1.6), 4100], [.07, .04], [.4, .2], r), t, g*.35)
        t += r.uniform(.028, .06)
    ecrit(f'tremble_{i+1}', salle(o, .7, .25, i), .8)
def souffle_flamme(i):
    r = R(800+i); d = .55; t = T(d); x = filt(r.standard_normal(len(t)), 250, 2600)*np.sin(np.pi*(t/d)**.6)**2
    x += .8*filt(r.standard_normal(len(t)), 40, 200)*np.exp(-((t-.2)/.07)**2)*3
    ecrit(f'souffle_flamme_{i+1}', salle(x, .8, .3, i), .6)
def voix(txt, v='fr', p=20, s=95):
    with tempfile.NamedTemporaryFile(suffix='.wav') as f:
        subprocess.run(['espeak-ng', '-v', v, '-p', str(p), '-s', str(s), '-w', f.name, txt], check=True)
        w = wave.open(f.name); a = np.frombuffer(w.readframes(w.getnframes()), '<i2').astype(float)/32768; sr = w.getframerate()
    n = int(len(a)*SR/sr); return np.interp(np.arange(n)*sr/SR, np.arange(len(a)), a)
def chuchote_dsp(x, seed, bas=1., res=.06):
    """Vocodeur de bruit : on garde la bouche, on remplace les cordes vocales par du souffle."""
    r = R(seed); f, t, Z = stft(x, SR, nperseg=1024, noverlap=768); m = np.abs(Z)
    k = np.ones(9)/9; m = np.apply_along_axis(lambda c: np.convolve(c, k, 'same'), 0, m)
    if bas != 1.: m = np.array([np.interp(f/bas, f, m[:, j], right=0) for j in range(m.shape[1])]).T
    m *= (f[:, None]/900+.25)**.55
    _, y = istft(m*np.exp(1j*r.random(m.shape)*PI2)+res*Z, SR, nperseg=1024, noverlap=768)
    return filt(y, 120, 9000)
def chuchote(i):
    txt = ['Élie... Élie...', 'dors... dors...', 'je suis là...', 'tu nous avais promis...'][i]
    x = chuchote_dsp(voix(txt, 'fr', 15, 80), i, .92); y = np.zeros((2, len(x)+int(.4*SR)))
    y[0, :len(x)] += x; k = int(.13*SR); y[1, k:k+len(x)] += x*.8
    ecrit(f'chuchote_{i+1}', salle(y, 2.2, .5, i), .75)
def rituel():
    """Les sept voix qui lient le nom (film)."""
    r = R(77); o = np.zeros((2, int(12*SR)))
    for k in range(7):
        x = chuchote_dsp(voix('Élie Garance. Prends nos nuits. Prends nos nuits. Prends nos nuits. Prends nos nuits.', 'fr', 5+k*11, 82+k*5), k+30, .8+.09*k, .22)
        x = x/np.abs(x).max(); st = int((.2+k*.42)*SR); n = min(len(x), o.shape[1]-st); p = (k+.5)/7
        o[0, st:st+n] += x[:n]*np.sqrt(1-p); o[1, st:st+n] += x[:n]*np.sqrt(p)
    ecrit('rituel', salle(o, 3.2, .5, 5), .8, 5)
def apparition(i):
    r = R(900+i); d = 2.6; t = T(d); L = []
    for c in range(2):
        x = np.zeros(len(t))
        for k in range(16):
            f = (170+i*40)*2**(k*1.07/12+r.uniform(-.02, .02))*(1+.5*np.exp(-t*3.5))
            x += np.tanh(3*np.sin(PI2*np.cumsum(f*(1+.012*np.sin(PI2*(5+r.random()*3)*t)))/SR+r.random()*6))/16
        L.append(x*np.exp(-t*1.5)*np.minimum(1, t/.012))
    x = np.array(L); b = np.sin(PI2*np.cumsum(38+70*np.exp(-t*9))/SR)*np.exp(-t*2.2); x += 1.1*b
    c = chuchote_dsp(np.concatenate([voix('aaaaaaaa', 'fr', 2, 60), np.zeros(SR*3)])[:len(t)], i+60, .62, .5); c = np.pad(c, (0, len(t)))[:len(t)]; x += 1.6*c/np.abs(c).max()*np.exp(-t*1.2)
    ecrit(f'apparition_{i+1}', salle(x, 2.8, .4, i, 5000), .97)
def passe_mur(i):
    r = R(1000+i); d = .9; t = T(d); x = filt(r.standard_normal(len(t)), 90, 700)*np.sin(np.pi*t/d)**2; x += .5*np.sin(PI2*np.cumsum(70+40*np.sin(np.pi*t/d))/SR)*np.sin(np.pi*t/d)**2
    ecrit(f'passe_mur_{i+1}', salle(x, 1.2, .4, i), .5)
def cloche(f, d=3., r=None): r = r or R(1); return modes(d, f*np.array([.5, 1, 1.19, 1.5, 2, 2.74, 3.76]), np.array([1.6, 1.2, .9, .7, .6, .35, .2])*d/3, [.5, 1, .5, .4, .5, .25, .15], r)
def divers():
    r = R(5); t = T(.09); ecrit('bouton_1', salle(filt(r.standard_normal(len(t)), 400, 3000)*np.exp(-t/.012)+.8*np.sin(PI2*190*t)*np.exp(-t/.03), .5, .3), .4)
    t = T(1.8); o = np.zeros((2, len(t)))
    for k, f in enumerate([220, 261.6, 311.1, 369.9]): o += np.array([1-.1*k, .7+.1*k])[:, None]*(np.sin(PI2*f*2*t)*np.exp(-t/.5)*np.minimum(1, np.maximum(0, t-k*.05)/.01))*.4
    ecrit('effroi_1', salle(o, 2.5, .6, 3), .5)
    t = T(5); x = sum(np.array([np.sin(PI2*f*t*(1+d)), np.sin(PI2*f*t*(1-d))])*a for f, a, d in [(55, 1, .001), (82.4, .6, .002), (110, .5, .0015), (164.8, .4, .002), (220, .3, .003), (329.6, .2, .002)])*np.minimum(1, t/2.2)*np.exp(-np.maximum(0, t-2.4)/.9)
    x[:, :int(3*SR)] += cloche(220, 3)[:int(3*SR)]*.7; ecrit('noeud_1', salle(x, 4, .6, 4), .85)
    for nom, notes, g in [('aube_1', [146.8, 220, 293.7], 1), ('crepuscule_1', [138.6, 207.7, 146.8], -1)]:
        o = np.zeros(int(6*SR))
        for k, f in enumerate(notes): place(o, cloche(f, 4), k*1.0, .9)
        ecrit(nom, salle(o, 4.5, .6, 6), .6)
    t = T(.7); ecrit('allumette_1', salle(filt(r.standard_normal(len(t)), 1500, 9000)*(np.exp(-((t-.05)/.03)**2)+.35*np.exp(-np.maximum(0, t-.1)/.18)*(t > .1)), .4, .2), .4)
    t = T(3.2); x = np.sin(PI2*np.cumsum(90*np.exp(-t*.9)+28)/SR)*np.minimum(1, t/.4)*np.exp(-np.maximum(0, t-1.4)/.6); n = filt(r.standard_normal(len(t)), 100, 1600)*np.minimum(1, (t/1.5)**3)*(t < 1.5)
    ecrit('reve_entre_1', salle(np.array([x+n*.8, x+np.roll(n, 900)*.8]), 4, .7, 8), .9)
    for i, f in enumerate([523.3, 622.3, 784]): x = cloche(f, 1.8); x = x+.4*np.pad(x, (int(.12*SR), 0))[:len(x)]; ecrit(f'lueur_{i+1}', salle(x[::1], 2.5, .6, i), .55)
    t = T(1.4); ecrit('brule_1', salle(filt(r.standard_normal(len(t)), 1200, 8000)*np.exp(-t/.4)*(.6+.4*(r.random(len(t)) > .997).astype(float))+.5*np.tanh(4*np.sin(PI2*92*t))*np.exp(-t/.3), 1, .3), .65)
    t = T(1.1); x = sum(np.sin(PI2*np.cumsum(34+50*np.exp(-np.maximum(0, t-a)*30))/SR)*np.exp(-np.maximum(0, t-a)/.09)*(t > a)*g for a, g in [(.02, 1), (.27, .7)]); ecrit('coeur_noir_1', x, .9)
    t = T(6); x = np.zeros((2, len(t)))
    for k, f in enumerate([36.7, 55, 58.3, 73.4, 110, 116.5]):
        for c in range(2): x[c] += np.tanh(2*np.sin(PI2*f*t*(1+r.uniform(-.003, .003))))/(1+k*.4)
    x = np.array([filt(c, None, 900) for c in x])*np.minimum(1, (t/.05))*np.exp(-t/1.8); x[:, :int(4*SR)] += cloche(73.4, 4)*1.2; ecrit('titre_1', salle(x, 5, .5, 9), .95, 5)
    t = T(4); x = np.zeros(len(t))
    for k, f in enumerate([233, 220, 207.7, 174.6]): x += np.sin(PI2*np.cumsum(f*(1-.25*t/4))/SR+k)*np.exp(-t/1.5)*np.minimum(1, t/.02)
    place(x, np.sin(PI2*np.cumsum(30+60*np.exp(-t*8))/SR)*np.exp(-t/.8), 0, 1.8); ecrit('brisee_1', salle(x, 4, .6, 10), .85)

# ------------------------------------------------------------ musique
def corde(f, d, r, viol=1., brill=1800):
    t = T(d); o = np.zeros((2, len(t)))
    for v in range(4):
        vib = 1+.004*viol*np.sin(PI2*(4.6+r.random())*t+r.random()*6)*np.minimum(1, t/1.5)+r.uniform(-.004, .004)+.0015*filt(r.standard_normal(len(t)), None, 3)*30
        ph = np.cumsum(f*vib)/SR+r.random(); s = 2*(ph % 1)-1; s = filt(s, max(40, f*.7), max(min(brill, f*9), f*1.6)); s += .03*filt(r.standard_normal(len(t)), 1500, 5000)*(1+np.sin(PI2*7*t)*.3)
        p = r.random(); o[0] += s*np.sqrt(1-p); o[1] += s*np.sqrt(p)
    a = np.minimum(1, t/(d*.3))*np.minimum(1, (d-t)/(d*.35)); return o*a/4
def piano(f, d, r, v=.8):
    t = T(d); o = np.zeros(len(t))
    for k in range(1, 12):
        fk = f*k*np.sqrt(1+.0006*k*k)
        for det in (-.0012, .0014): o += np.sin(PI2*fk*(1+det)*t+r.random()*6)*np.exp(-t/(1.9/(1+.35*k)*(220/f)**.4))*(v**(k*.8))/k**.9
    n = filt(r.standard_normal(int(.03*SR)), 200, 2500)*np.exp(-T(.03)/.006); place(o, n, 0, .3); return o
def piste(d): return np.zeros((2, int(d*SR)))
def mets(o, x, t, g=1., pan=.5):
    n = o.shape[1]; i = int(t*SR) % n
    if x.ndim == 1: x = np.array([x*np.sqrt(1-pan), x*np.sqrt(pan)])*1.4
    j = 0
    while j < x.shape[1]:
        k = min(x.shape[1]-j, n-i); o[:, i:i+k] += x[:, j:j+k]*g; j += k; i = 0
def tourne(o, d, wet, seed, sombre=3000):
    n = o.shape[1]; h = ir(d, seed, sombre); w = np.array([np.fft.irfft(np.fft.rfft(o[c])*np.fft.rfft(np.pad(h[c], (0, n-h.shape[1]))), n) for c in range(2)]); return o+w*wet
N = lambda m: 440*2**((m-69)/12)
def nappe(D, notes, r, g=.5):
    n = int(D*SR); t = np.arange(n)/SR; o = np.zeros((2, n))
    for m, a in notes:
        for c in range(2):
            for v in range(3):
                f = round(N(m)*(1+r.uniform(-.004, .004))*D)/D; l = round(r.uniform(.03, .12)*D)/D
                o[c] += a*np.sin(PI2*f*t+r.random()*6+.6*np.sin(PI2*f*t))*(.6+.4*np.sin(PI2*l*t+r.random()*6))
    return o*g/3
def m_nuit():
    r = R(11); D = 84; o = nappe(D, [(26, 1), (33, .6), (38, .35), (39, .16)], r, .5)
    for t, m, d in [(4, 57, 12), (14, 58, 11), (26, 53, 13), (40, 57, 12), (51, 56, 12), (62, 50, 14), (72, 51, 10)]: mets(o, corde(N(m), d, r, 1, 1500), t, .55)
    for t, m, v in [(8, 74, .6), (9.4, 77, .55), (12, 73, .5), (30, 74, .6), (31.4, 77, .5), (34.2, 80, .5), (47, 69, .5), (48.4, 70, .55), (66, 74, .6), (67.5, 73, .5), (70, 65, .5)]: mets(o, piano(N(m), 5, r, v), t, .28, r.random())
    for k in range(9): mets(o, filt(r.standard_normal(int(5*SR)), 300, 1200)*np.sin(np.pi*T(5)/5)**2, r.random()*D, .10, r.random())
    ecrit('m_nuit', tourne(o, 5, 1.1, 1), .75, 3, boucle=True)
def m_jour():
    r = R(12); D = 72; o = nappe(D, [(38, .5), (45, .35), (53, .2)], r, .3)
    th = [(0, 62), (1.5, 65), (3, 69), (4.5, 68), (6, 65), (9, 64), (10.5, 62), (12, 61), (15, 62)]
    for b, tr in [(2, 0), (20, 3), (38, -2), (55, 0)]:
        for t, m in th: mets(o, piano(N(m+tr+(12 if b == 38 else 0)), 5, r, .62), b+t*1.02+r.normal(0, .02), .4, .35+.3*r.random())
        for t in (0, 6, 12): mets(o, corde(N(50+tr-(0 if t < 12 else 1)), 7, r, .7, 1100), b+t, .4)
    ecrit('m_jour', tourne(o, 3.2, .8, 2), .7, 3, boucle=True)
def m_reve():
    r = R(13); D = 64; n = int(D*SR); o = nappe(D, [(29, 1), (30, .4), (41, .4), (47, .3), (54, .15)], r, .55)
    for k in range(32): 
        t = k*2; x = np.sin(PI2*np.cumsum(33+60*np.exp(-T(.6)*14))/SR)*np.exp(-T(.6)/.16); mets(o, x, t, .9); mets(o, x, t+.31, .5)
    for t, m, d in [(0, 65, 9), (8, 66, 9), (16, 64, 10), (26, 71, 8), (33, 70, 9), (42, 65, 9), (50, 72, 12)]: mets(o, corde(N(m), d, r, 2.4, 3200), t, .5)
    for k in range(26): mets(o, cloche(N([77, 78, 84, 89, 90][r.integers(5)]), 2, r)[::-1].copy(), r.random()*D, .13, r.random())
    ecrit('m_reve', tourne(o, 4.5, 1., 3, 4500), .8, 3, boucle=True)
def m_peur():
    r = R(14); D = 24; o = nappe(D, [(26, .8), (27, .5)], r, .5)
    for k in range(48):
        for v in range(3): mets(o, corde(N([62, 63, 69][v]), .42, r, 3, 4000), k*.5+.02*v, .4 if k % 4 else .7)
    for k in range(24): mets(o, np.sin(PI2*np.cumsum(38+80*np.exp(-T(.4)*22))/SR)*np.exp(-T(.4)/.1), k, 1.1)
    ecrit('m_peur', tourne(o, 2, .6, 4, 5000), .8, 3, boucle=True)
def m_film():
    r = R(15); D = 100; o = nappe(D, [(26, .5), (38, .25)], r, .3)
    th = [(0, 62), (2, 65), (4, 69), (6, 68), (8, 65), (12, 64), (14, 62), (16, 61), (20, 62)]
    for t, m in th: mets(o, piano(N(m), 6, r, .65), 2+t, .5, .45)
    for t, m, d in [(24, 50, 14), (24, 57, 14), (36, 49, 14), (36, 56, 13), (46, 51, 12), (46, 58, 12), (55, 50, 10), (55, 62, 10), (55, 63, 10)]: mets(o, corde(N(m), d, r, 1.3, 1700), t, .7)
    for k in range(40): x = corde(N([62, 63, 68, 69][k % 4]+(12 if k > 24 else 0)), .5, r, 3, 4200); mets(o, x, 46+k*.45, .12+.018*k)
    for t, m in [(70, 74), (72, 77), (74, 73), (78, 62), (82, 50)]: mets(o, piano(N(m), 7, r, .55), t, .5, .6)
    x = tourne(o, 5, .9, 5)
    ecrit('m_film', x, .85, 4, 3)
def m_fin():
    r = R(16); D = 80; o = nappe(D, [(38, .5), (45, .35), (50, .2), (54, .12)], r, .4)
    ac = [(50, 57, 66), (47, 54, 62), (43, 55, 59), (45, 52, 61)]
    for b in range(8):
        for m in ac[b % 4]: mets(o, corde(N(m), 12, r, 1, 1900), b*10, .5)
    for t, m in [(2, 62), (4, 66), (6, 69), (9, 74), (12, 73), (15, 69), (19, 71), (22, 66), (25, 62), (32, 67), (35, 64), (42, 74), (45, 78), (48, 76), (52, 73), (56, 74), (62, 69), (66, 66), (70, 62)]: mets(o, piano(N(m), 6, r, .65), t, .45, .4+.2*r.random())
    ecrit('m_fin', tourne(o, 5, .9, 6), .75, 3, boucle=True)

J = [('verre', verre, (i,)) for i in range(3)]+[('faience', verre, (i, True)) for i in range(3)]+[('choc_bois', bois, (i,)) for i in range(4)]+[('bois_brise', bois, (i, 120, True, 'bois_brise')) for i in range(2)]
for n, f, k in [('metal', metal, 3), ('claque', claque, 3), ('chute', chute, 2), ('grince_bois', grince, 3), ('tremble', tremble, 2), ('souffle_flamme', souffle_flamme, 2), ('chuchote', chuchote, 4), ('apparition', apparition, 2), ('passe_mur', passe_mur, 3)]: J += [(n, f, (i,)) for i in range(k)]
J += [(f.__name__, f, ()) for f in (divers, rituel, m_nuit, m_jour, m_reve, m_peur, m_film, m_fin)]
if __name__ == '__main__':
    motif = sys.argv[1] if len(sys.argv) > 1 else ''
    with ProcessPoolExecutor(3) as ex:
        for f in [ex.submit(g, *a) for n, g, a in J if motif in n]: f.result()
