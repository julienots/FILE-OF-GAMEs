#!/usr/bin/env python3
"""Fabrique tous les sons d'« Avant l'œuf » : enregistrements libres coupés, nettoyés, fondus, et musique jouée par un échantillonneur maison.
Usage : python3 outils/gen_sons.py DOSSIER_CACHE [motif]   (cache rempli par outils/sources_sons.py, plus les clones vsco-2-ce et vcsl)
Dépendances : numpy, scipy, soundfile, ffmpeg ; fluidsynth et FluidR3_GM.sf2 (licence MIT) pour chœur, accordéon, célesta et boîte à musique."""
import sys, os, re, glob, subprocess, struct, functools, zlib
from concurrent.futures import ProcessPoolExecutor
import numpy as np, soundfile as sf
from scipy.signal import fftconvolve, butter, sosfilt, sosfiltfilt, stft, istft, resample_poly, lfilter
from scipy.ndimage import maximum_filter1d, minimum_filter1d, uniform_filter1d, gaussian_filter1d, gaussian_filter
SR = 44100
ICI = os.path.dirname(os.path.abspath(__file__)); SORTIE = os.environ.get('SORTIE', os.path.join(ICI, '..', 'son'))
CACHE = os.path.abspath(sys.argv[1]) if len(sys.argv) > 1 else '.'
PI2 = 2*np.pi

# ---------------------------------------------------------------- boîte à outils
def H(s): return np.random.default_rng(zlib.crc32(str(s).encode()))
def T(d): return np.arange(int(d*SR))/SR
def db(v): return 10**(v/20)
def filt(x, bas=None, haut=None, o=2):
    if bas and haut: s = butter(o, [bas, min(haut, 21000)], 'bandpass', fs=SR, output='sos')
    elif bas: s = butter(o, bas, 'highpass', fs=SR, output='sos')
    else: s = butter(o, min(haut, 21000), 'lowpass', fs=SR, output='sos')
    return sosfilt(s, x, axis=-1)
def cloche(x, f, g, q=1.):
    """Égaliseur en cloche (gain g en dB)."""
    A = 10**(g/40); w = PI2*f/SR; a = np.sin(w)/2/q; c = np.cos(w)
    return lfilter(np.array([1+a*A, -2*c, 1-a*A])/(1+a/A), np.array([1+a/A, -2*c, 1-a/A])/(1+a/A), x, axis=-1)
def lit(k, t0=0., t1=None, stereo=False):
    f = os.path.join(CACHE, 'dl', k+'.wav') if not k.endswith('.wav') else k
    i = sf.info(f); x, sr = sf.read(f, start=int(t0*i.samplerate), frames=int((t1-t0)*i.samplerate) if t1 else -1, always_2d=True)
    x = x.T
    if sr != SR: x = resample_poly(x, SR, sr, axis=1)
    if stereo: return np.vstack([x, x])[:2] if x.shape[0] == 1 else x[:2]
    return x.mean(0)
def env(x, ms=10): return np.sqrt(uniform_filter1d(x**2, max(1, int(ms*SR/1000)))+1e-14)
def fondu(x, a=.004, b=.03):
    x = np.array(x, float); n, m = int(a*SR), min(int(b*SR), x.shape[-1])
    if n: x[..., :n] *= np.sin(np.linspace(0, np.pi/2, n))**2
    if m: x[..., -m:] *= np.cos(np.linspace(0, np.pi/2, m))**2
    return x
def fane(x, tau): return x*np.exp(-np.arange(len(x))/SR/tau)
def debruite(x, fort=1.6, plancher=.06, q=20, n=1024, profil=None):
    """Porte spectrale douce : le bruit de fond est le q-ième centile de chaque bande."""
    f, t, Z = stft(x, SR, nperseg=n, noverlap=n*3//4); M = np.abs(Z)
    P = np.abs(stft(profil, SR, nperseg=n, noverlap=n*3//4)[2]) if profil is not None else M
    N = gaussian_filter1d(np.percentile(P, q, axis=1), 2)[:, None]*1.25
    G = np.clip(1-(fort*N/(M+1e-9))**2, plancher**2, 1)**.5
    G = np.maximum(gaussian_filter(G, (1, 1)), plancher)
    return istft(Z*G, SR, nperseg=n, noverlap=n*3//4)[1][:len(x)]
def serre(x, seuil=-34, avant=.008, apres=.05):
    e = env(x, 6); k = np.nonzero(e > e.max()*db(seuil))[0]
    return x[max(0, k[0]-int(avant*SR)):k[-1]+int(apres*SR)]
def extrait(k, t0, t1, ph=180, pb=None, net=1.6, ton=1., seuil=-34, marge=2., plancher=.05, q=20):
    """Coupe un passage, retire le fond en se calant sur ce qui l'entoure, resserre sur l'événement."""
    d = sf.info(os.path.join(CACHE, 'dl', k+'.wav')).duration; a, b = max(0, t0-marge), min(d, t1+marge)
    x = filt(lit(k, a, b), ph, None, 3)
    if net: x = debruite(x, net, plancher, q)
    x = x[int((t0-a)*SR):int((t1-a)*SR)]
    if pb: x = filt(x, None, pb, 3)
    if ton != 1: x = tord(x, ton)
    if seuil: x = serre(x, seuil)
    return fondu(x)/(np.abs(x).max()+1e-9)
def tord(x, r):
    """Relecture à vitesse r : hauteur et durée changent ensemble."""
    p = np.arange(0, len(x)-2, r)
    if r > 1: x = filt(x, None, 20000/r, 4)
    return np.interp(p, np.arange(len(x)), x)
def glisse(x, r0, r1, courbe=1.):
    """Relecture dont la vitesse passe de r0 à r1."""
    u = np.linspace(0, 1, len(x)); r = r0*(r1/r0)**(u**courbe); t = np.concatenate([[0], np.cumsum(1/r)]); n = int(t[-1])
    return np.interp(np.interp(np.arange(n), t[:-1], np.arange(len(x))), np.arange(len(x)), x)
def etire(x, k, n=2048):
    """Allonge sans changer la hauteur (vocodeur de phase)."""
    h = n//4; w = np.hanning(n); x = np.concatenate([np.zeros(n), x, np.zeros(n)]); m = int((len(x)-n-h)/(h/k)); o = np.zeros(m*h+n); ph = None
    for i in range(m):
        p = int(i*h/k); A, B = np.fft.rfft(w*x[p:p+n]), np.fft.rfft(w*x[p+h:p+h+n])
        ph = np.angle(B) if ph is None else ph+np.angle(B)-np.angle(A)
        o[i*h:i*h+n] += w*np.fft.irfft(np.abs(B)*np.exp(1j*ph))
    return o[int(n*k*.8):]/1.5
def hauteur(x, r): return tord(etire(x, r), r)
def pose(o, x, t, g=1.):
    i = int(t*SR)
    if i < 0: x = x[..., -i:]; i = 0
    n = min(x.shape[-1], o.shape[-1]-i)
    if n > 0: o[..., i:i+n] += x[..., :n]*g
    return o
def modes(d, fs, ds, gs, r, jeu=.02):
    t = T(d); return sum(g*np.sin(PI2*f*(1+jeu*r.standard_normal())*t+r.random()*6)*np.exp(-t/e) for f, e, g in zip(fs, ds, gs))
def sale(x, k): return np.tanh(x*k)/np.tanh(k)
def lent(n, f, r): 
    """Bruit lent, centré, d'écart 1."""
    m = max(8, int(n/SR*f*4)+4); return np.interp(np.linspace(0, m-1, n), np.arange(m), gaussian_filter1d(r.standard_normal(m), 1.))*1.7
@functools.lru_cache(64)
def salle_ri(d, haut, graine, avance=.0, bas=120):
    r = H(('ri', graine)); t = T(d); x = r.standard_normal((2, len(t)))*np.exp(-6.9*t/d)
    b = [filt(x, None, haut)*1, filt(x, haut*.35, None)*np.exp(-6*t/d)*.0]; x = filt(b[0]+b[1], bas); x += filt(x, None, haut*.35)*np.exp(3*t/d)*.12
    k = int((.012+avance)*SR); x[:, :k] *= np.linspace(0, 1, k)**2*.6
    for _ in range(9): p = int(r.uniform(.006, .06)*SR); x[int(r.integers(2)), p] += r.choice([-1, 1])*r.uniform(1, 3)
    return x/np.sqrt((x**2).sum(1, keepdims=True))
def reverb(x, d=1.2, mouille=.25, haut=4500, graine=1, sec=1., avance=0., bas=120):
    x = np.vstack([x, x]) if x.ndim == 1 else x; h = salle_ri(d, haut, graine, avance, bas); n = x.shape[1]+h.shape[1]-1
    w = np.array([fftconvolve(c, h[i]) for i, c in enumerate(x)]); o = w*mouille; o[:, :x.shape[1]] += x*sec; return o
def dehors(x, d=.9, m=.12, haut=3500, g=3): return reverb(x, d, m, haut, g).mean(0)

# ---------------------------------------------------------------- mesure et finition
def pondere(x):
    y = resample_poly(np.atleast_2d(x), 160, 147, axis=1)
    y = lfilter([1.53512485958697, -2.69169618940638, 1.19839281085285], [1, -1.69065929318241, .73248077421585], y, axis=1)
    return lfilter([1, -2, 1], [1, -1.99004745483398, .99007225036621], y, axis=1)
def blocs(x, d=.4, pas=.1):
    y = pondere(x); n = int(d*48000)
    if y.shape[1] < n: y = np.pad(y, ((0, 0), (0, n-y.shape[1])))
    p = np.arange(0, y.shape[1]-n+1, int(pas*48000)); c = np.concatenate([np.zeros((y.shape[0], 1)), np.cumsum(y**2, 1)], 1)
    return ((c[:, p+n]-c[:, p])/n).sum(0)+1e-12
def lufs(x):
    e = blocs(x); L = -.691+10*np.log10(e); e = e[L > -70]
    if not len(e): return -99.
    s = -.691+10*np.log10(e.mean())-10; e = e[-.691+10*np.log10(e) > s]; return -.691+10*np.log10(e.mean())
def lufs_max(x): return -.691+10*np.log10(blocs(x, .4, .02).max())
def crete(x): return np.abs(resample_poly(np.atleast_2d(x), 4, 1, axis=1)).max()
def limite(x, plafond=-1.6, ms=3.):
    x = np.atleast_2d(x); c = db(plafond); p = np.abs(resample_poly(x, 4, 1, axis=1)).max(0); p = maximum_filter1d(p, 5)[::4][:x.shape[1]]
    if p.max() <= c: return x
    n = int(ms*SR/1000)|1; g = np.minimum(1, c/np.maximum(p, 1e-9)); g = minimum_filter1d(g, n*2+1); g = uniform_filter1d(uniform_filter1d(g, n), n); return x*g
def boucle(x, fond=1.5):
    """Raccord sans couture : la queue se fond (à puissance égale) dans le début."""
    x = np.atleast_2d(x); n = int(fond*SR); u = np.sin(np.linspace(0, np.pi/2, n)); o = x[:, :-n].copy(); o[:, :n] = x[:, :n]*u+x[:, -n:]*u[::-1]; return o
def ecrit(nom, x, cible=-18., q=4, sorte='bref', plafond=-2.3, serrage=5.):
    """sorte : bref (plus fort instant de 0,4 s), long (mesure intégrée). Le limiteur n'écrase jamais plus de « serrage » dB."""
    x = np.atleast_2d(np.asarray(x, float)); x = x-x.mean(1, keepdims=True) if sorte == 'bref' else x
    if sorte == 'bref':
        e = env(np.abs(x).max(0), 20); k = np.nonzero(e > e.max()*db(-56))[0][-1]; x = fondu(x[:, :k+int(.05*SR)], 0, .06); x = np.concatenate([x, np.zeros((x.shape[0], 64))], 1)
    m = lufs_max if sorte == 'bref' else lufs; g = db(cible-m(x)); g = min(g, db(plafond+serrage)/(crete(x)+1e-9)); x = limite(x*g, plafond)
    p = os.path.join(SORTIE, nom+'.ogg'); os.makedirs(SORTIE, exist_ok=True)
    subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-f', 'f32le', '-ar', str(SR), '-ac', str(x.shape[0]), '-i', '-', '-map_metadata', '-1', '-c:a', 'libvorbis', '-q:a', str(q), p], input=x.T.astype('<f4').tobytes(), check=True)
RECETTES = {}
def recette(f): RECETTES[f.__name__] = f; return f
def serie(nom, l, cible=-18., q=4, **k):
    for i, x in enumerate(l): ecrit(f'{nom}_{i+1}', x, cible, q, **k)

# ---------------------------------------------------------------- la poule (enregistrements réels)
def suite(l, r, trou=(.12, .25), queue=.05):
    o = np.zeros(int((sum(len(x) for x in l)/SR+len(l)*trou[1]+.3)*SR)); t = 0
    for x in l: pose(o, x, t, r.uniform(.8, 1)); t += len(x)/SR+r.uniform(*trou)
    return serre(o, -45, 0, queue)
@recette
def poule_voix():
    e = extrait
    serie('gloussement', [e('p_glousse', .26, .98), e('p_glousse', 2.36, 2.95), e('p_glousse', 6.42, 6.96), e('p_garage', 18.9, 19.72), e('p_glousse', 16.03, 16.62), e('p_garage', 49.3, 50.3)], -19)
    serie('caquet', [e('g_1750637', 1.72, 4.0, 300), e('g_1632233', .35, 4.0, 300, seuil=-30), e('p_peur', 40.45, 43.6, 300)], -17)
    serie('alerte_sol', [e('p_garage', 47.93, 50.75), e('p_cris', 18.78, 20.5, 300), e('p_cris', 23.8, 25.45, 300), e('p_poulailler', 6.45, 7.42, 300)], -17)
    serie('alerte_ciel', [e('p_cris', 17.52, 18.55, 400, ton=1.06), fondu(e('g_1096233', .05, 1.42, 400, ton=1.1), .004, .12)], -16)
    serie('panique', [e('p_agitees', .42, 3.05, 300), e('p_cris', 6.95, 8.45, 350), e('p_poulailler', 10.55, 12.1, 300), e('p_peur', 88.5, 90.8, 300)], -15.5)
    serie('contente', [e('p_mkh', 11.55, 13.9, 280, 5000, 2.2), e('p_glousse', 8.55, 9.32, 280, 6000, 2.), e('p_enclos', 465.3, 467.9, 380, 5000, 2.)], -20)
    serie('couve', [e('p_brahma', 23.6, 25.5, 200, 4500, 1.8, .86), e('p_pres', 2.95, 3.65, 200, 4000, 2., .8)], -20)
    serie('roucoule_nuit', [e('p_enclos', 77.6, 81.2, 380, 2600, 2.2, .95), e('p_enclos', 240.35, 243.45, 380, 2600, 2.2, .97)], -23)
@recette
def poule_corps():
    # Coup de bec : le toc sec de la corne, puis la terre qui cède.
    toc = [extrait('bois_bloc', a, a+.09, 500, None, 0, 1.9) for a in (1.28, 2.42, 3.47, 4.53, 5.71)]; terre = [extrait('pas_herbe', a, a+.12, 150, 3500, 1.2) for a in (1.08, 1.6, 2.1, 3.15, 3.66)]
    l = []
    for i in range(5):
        r = H(('bec', i)); o = np.zeros(int(.2*SR)); pose(o, filt(fondu(toc[i][:int(.03*SR)], .0005, .015), 700, 5200), .004, .55); pose(o, fondu(tord(terre[i], 1.5+.2*r.random()), .001, .04), .006, .8)
        n = extrait('terre_tombe', 6+i, 6.12+i, 900, None, 1.); pose(o, fondu(n, .01, .05), .03, .16); l.append(o)
    serie('picore', l, -18.5)
    # Grattage : deux ou trois traits de griffes, de la terre et de la paille qui volent.
    traits = [(.05, .22), (1.28, 1.48), (2.87, 3.02), (3.2, 3.36), (4.0, 4.12), (4.45, 4.62)]; l = []
    for i in range(4):
        r = H(('gratte', i)); o = np.zeros(int(1.3*SR)); t = .01
        for k in range(2+i % 2):
            a, b = traits[(i*2+k) % 6]; g = extrait('terre_pelle', a, b, 250, 7500, 1.); g = tord(g, r.uniform(.72, .9)); n = len(g); w = np.sin(np.pi*np.linspace(0, 1, n)**.6)
            pose(o, g*w, t); a = r.uniform(1, 9); p = extrait('paille', a, a+.35, 500, 7000, 1., seuil=None); pose(o, fane(p, .09), t+.05, .35)
            a = r.uniform(8, 20); pose(o, fane(extrait('terre_tombe', a, a+.3, 700, None, 1., seuil=None), .08), t+.12, .22); t += r.uniform(.24, .32)
        l.append(serre(o, -40))
    serie('gratte', l, -18.5)
    l = []
    for i, a in enumerate((1.08, 1.6, 2.1, 2.62, 3.15, 4.2)):
        r = H(('pp', i)); o = np.zeros(int(.22*SR)); pose(o, fondu(tord(extrait('pas_herbe', a, a+.17, 260, 4200, 1.3), 1.55), .002, .05), .003); b = r.uniform(1, 9)
        for k in range(3): pose(o, fondu(extrait('paille', b+k*.3, b+k*.3+.03, 1200, 7000, 0, seuil=None), .002, .02), .006+k*.013, .2)
        l.append(o)
    serie('pas_poule', l, -20)
    l = [fondu(extrait('aile_4', a, b, 110, 7500, 1.2, .82, seuil=None), .02, .2) for a, b in ((.45, 1.3), (5.85, 6.9), (8.3, 9.2), (3.25, 3.95))]
    serie('aile', l, -18)
    l = []
    for i in range(2):
        x = filt(lit('aile_6', .15+i*.35, 1.1+i*.35), 300, 9000); n = len(x); t = np.arange(n)/SR; f = 17+3*np.sin(np.pi*t/t[-1]); w = np.maximum(.12, np.sin(np.pi*np.cumsum(f)/SR)**2)*np.sin(np.pi*(t/t[-1])**.7)**.8
        p = lit('paille', 3+i, 3+i+t[-1]+.01)[:n]; l.append(fondu(x/np.abs(x).max()*w+.35*filt(p, 1500, 8000)/np.abs(p).max()*w))
    serie('secoue', l, -19)
    l = []
    for i in range(2):
        o = np.zeros(int(.6*SR)); g = tord(extrait('avale', .1, .5, 120, 5000, 1., seuil=None), 1.35-.2*i); pose(o, fondu(toc[i][:int(.02*SR)], .0005, .01), .0, .16); pose(o, g, .05); pose(o, filt(tord(g, 1.7), 300, 3000), .17, .35)
        m = extrait('mache', 4.95+i*.62, 5.12+i*.62, 400, 5000, 1.5); pose(o, tord(m, 1.4), .02, .25); l.append(o)
    serie('avale', l, -19)
    # Ponte : la paille se tasse, un petit cot, l'œuf glisse et roule dans le nid.
    r = H('pond'); o = np.zeros(int(3.2*SR)); p = extrait('paille', 12, 14, 400, 6500, 1., seuil=None); w = np.interp(np.arange(len(p))/SR, [0, .3, .7, 1.1, 1.5, 2], [0, .5, .1, .45, .15, 0]); pose(o, p*w, .0, .5)
    pose(o, extrait('p_glousse', 7.05, 7.68, 280, 6000, 2.), .35, .5); m = tord(extrait('avale', .1, .5, 100, 4000, 1., seuil=None), .8); pose(o, m, 1.25, .5)
    for k, (t, g) in enumerate(((1.52, .9), (1.66, .35), (1.78, .18))): pose(o, modes(.12, [310, 760, 1450, 2350], [.02, .014, .009, .005], [1, .7, .4, .2], r)*g, t, .7)
    pose(o, fondu(extrait('paille', 20, 20.5, 600, 7000, 1., seuil=None), .05, .3), 1.55, .35); pose(o, extrait('p_garage', 18.98, 19.4), 2.2, .75); ecrit('pond_1', o, -19)
    l = [extrait('bois_table', a, b, 160, 6500, 1.2, 1.25, seuil=-16) for a, b in ((3.95, 4.2), (6.35, 6.65), (7.68, 7.95))]; serie('bec_bois', [fondu(x[:int(.22*SR)], .001, .12) for x in l], -20)
@recette
def poussins():
    p = lambda a, b, **k: extrait('p_musee', a, b, 2000, 9500, 2.4, plancher=.02, seuil=-20, **k)
    serie('pepie', [p(165.9, 166.25), p(168.1, 168.45), p(175.6, 175.98), p(176.62, 177.02), p(132.15, 132.55), p(172.3, 172.62)], -20)
    c = [p(a, b) for a, b in ((30.3, 30.72), (31.2, 31.72), (37.05, 37.72), (43.7, 44.25), (45.15, 45.65), (46.75, 47.25), (49.0, 49.42), (50.5, 50.95), (51.85, 52.28))]
    serie('pepie_peur', [suite([c[k]*g for k, g in v], H(('peur', i)), (.07, .18)) for i, v in enumerate((((0, .8), (2, 1), (5, .9)), ((3, 1), (6, .9), (1, 1)), ((4, .9), (7, .8), (2, 1), (8, .8))))], -18)
    serie('pepie_content', [p(172.65, 174.2), p(189.1, 190.35), p(206.8, 207.95)], -20)
@recette
def coq(): serie('chant_coq', [dehors(extrait('coq_1', .42, 2.6, 300, seuil=-38), 1.4, .16), dehors(extrait('coq_2', 7.65, 10.25, 300, None, 1.5, seuil=-38), 1.4, .16)], -17)

# ---------------------------------------------------------------- le renard
@recette
def renard():
    e = extrait
    serie('renard_cri', [e('r_1726931', 2.0, 3.1, 250, seuil=-28), e('r_402730', 13.0, 15.1, 300, seuil=-32), e('r_85380', 16.9, 18.3, 300, seuil=-36)], -16)
    serie('renard_grogne', [e('r_1793764', 2.75, 4.05, 250), e('r_1793764', 4.05, 5.75, 250, ton=.94), e('renard_chasse', 25.2, 27.9, 350, net=2.2)], -17)
    serie('renard_gemit', [e('r_1323421', 17.5, 19.1, 300, 7000), e('r_1323421', 8.5, 10.4, 300, 7000)], -19)
    l = []
    for i in range(2):
        x = e('homme_souffle', (12.2, 17.8)[i], (13.4, 18.9)[i], 500, 7000, 1.4); o = np.zeros(int(1.6*SR)); r = H(('souf', i)); t = 0
        for k in range(4): y = tord(x, r.uniform(1.75, 2.1)); y = y[:int(.17*SR)]; pose(o, fondu(filt(y, 900 if k % 2 else 500, 6500), .02, .08), t, .9 if k % 2 else .6); t += r.uniform(.2, .27)
        l.append(serre(o, -40))
    serie('renard_souffle', l, -20)
    l = [fondu(e('pas_herbe', a, a+.2, 90, 1700, 1.2, 1.12), .004, .08) for a in (1.6, 2.1, 3.15, 4.75)]
    for i, x in enumerate(l): b = 2+i; q = e('paille', b, b+.12, 900, 6000, 0, seuil=None); l[i] = x+np.pad(fondu(q, .02, .08)*.14, (0, max(0, len(x)-len(q))))[:len(x)]
    serie('pas_renard', l, -20)

# ---------------------------------------------------------------- la ferme et l'homme
def lointain(x, haut=1800, d=2.4, m=.5, g=5): return serre(cloche(filt(reverb(filt(x, 120, haut), d, m, haut*.9, g, .75, .02).mean(0), 200), 800, 7, .7), -46, .01, .3)
def marmonne(i):
    """Syllabes françaises coupées puis battues comme des cartes : la musique de la langue, sans un seul mot."""
    r = H(('marm', i)); x = filt(lit('homme_lit', 30+i*62, 85+i*62), 70, None); e = env(x, 25); s = np.percentile(e, 60); b = np.nonzero(np.diff((e > s*.75).astype(int)))[0]; l = []
    for a, c in zip(b[:-1], b[1:]):
        if e[(a+c)//2] > s*.75 and .09 < (c-a)/SR < .5: l.append(x[max(0, a-600):c+600])
    r.shuffle(l); o = np.zeros(int(3.4*SR)); t = .05
    for k in range(r.integers(7, 10)):
        y = l[k]; y = y if k % 3 else y[::-1]*.7; y = glisse(y, .86, .72 if k % 4 == 3 else .8); pose(o, fondu(y/np.abs(y).max(), .015, .04), t, r.uniform(.55, 1)); t += len(y)/SR*r.uniform(.8, .95)+(.25 if k % 4 == 3 else 0)
        if t > 2.8: break
    f, u, Z = stft(o, SR, nperseg=1024, noverlap=768); M = gaussian_filter(np.abs(Z), (3, 3)); y = istft(M*np.exp(1j*np.angle(Z)), SR, nperseg=1024, noverlap=768)[1]
    return serre(cloche(filt(y, 90, 1500, 2), 240, 4), -40)
@recette
def ferme():
    e = extrait
    serie('chien_loin', [lointain(e('chien_loin', 7.2, 10.4, 200, net=1.2, seuil=-30), 2200), lointain(e('chien_loin', 28.2, 31.1, 200, net=1.2, seuil=-30), 2200)], -22)
    serie('vache_loin', [lointain(e('vache_2', 6.6, 8.6, 130, seuil=-30), 1500), lointain(e('vache_2', 27.4, 32.9, 130, seuil=-30)[:int(4*SR)], 1500)], -22)
    c = lit('cloche_1', 7.3, 24.5); c = filt(c, 180, 2600); ecrit('cloche_loin_1', reverb(fondu(c, .01, 5), 3, .35, 2000, 7), -23, sorte='long')
    serie('porte_bois', [dehors(e('porte_3', .55, 4.1, 90, seuil=-40), .7, .1), dehors(e('porte_1', 19.4, 24.2, 90, seuil=-40), .7, .1)], -18)
    serie('verrou', [cloche(e('verrou_2', 0, .66, 200, net=0), 2800, -3), e('verrou_3', 12.6, 14.1, 200)], -19)
    pas = [(.75, 1.25), (1.45, 2.05), (2.55, 3.1), (3.6, 4.2), (5.75, 6.3)]; l = []
    for i, (a, b) in enumerate(pas): x = e('pas_terre', a, b, 55, 6500, 1.2, .9, seuil=-28); l.append(fondu(cloche(x, 110, 4), .004, .1))
    serie('pas_homme', l, -20)
    l = []
    for i in range(2):  # poignée de grain : une gerbe serrée, puis les rebonds qui s'espacent
        r = H(('grain', i)); o = np.zeros(int(1.5*SR)); s = [filt(lit('grain_2', a, a+.03), 900, 8000) for a in np.concatenate([np.linspace(.1, .9, 14), np.linspace(2.8, 3.4, 10), np.linspace(5.1, 5.6, 10)])]
        for k in range(230):
            y = tord(s[r.integers(len(s))], r.uniform(.5, 1.1)); t = .05+abs(r.normal(.16, .12))+(r.exponential(.16) if k % 3 == 0 else 0); pose(o, fondu(y/np.abs(y).max(), .0005, .012), t, r.uniform(.1, 1)**2)
        a = e('aile_5', 4.15, 4.5, 500, 6000, 1.); pose(o, a, 0, .12); l.append(o)
    serie('grain_jete', l, -20)
    l = []
    for i in range(2):  # une planche du poulailler cède sous les pattes du renard
        r = H(('planche', i)); o = np.zeros(int(1.6*SR)); pose(o, e('bois_branche', (1.1, 4.8)[i], (1.4, 5.1)[i], 90, None, 1., .7), .0, 1.); pose(o, e('bois_craque', (3.0, 14.0)[i], (3.7, 14.7)[i], 150, 6000, 1., .8), .06, .5); pose(o, e('bois_batons', 2.0+3*i, 2.5+3*i, 150, None, 1., .8), .22, .5); pose(o, e('bois_table', 6.3, 6.65, 90, None, 1., .7), .34, .55); pose(o, modes(.3, [140, 233, 410], [.06, .04, .03], [1, .7, .5], r), .0, .5); l.append(dehors(o, .6, .12))
    serie('bois_brise', l, -16)
    serie('seau', [e('seau_2', 3.1, 4.4, 150, net=1.2), e('seau_1', 6.5, 8.0, 150, net=1.2)], -20)
    effroi1 = np.zeros(int(2.2*SR)); pose(effroi1, e('homme_halete', 3.35, 3.8, 200, 8000), 0, .7); pose(effroi1, e('homme_cri_2', 5.0, 6.15, 150), .5)
    serie('homme_effroi', [serre(effroi1), e('homme_cri_3', 5.4, 7.95, 150)], -16)
    serie('homme_marmonne', [marmonne(i) for i in range(3)], -19)
    l = []
    for i in range(2):  # lanterne : l'anse qui grince, le verre et la tôle qui tintent au balancement
        r = H(('lant', i)); o = np.zeros(int(1.5*SR)); x = e('lanterne_2', 1.9+i*1.05, 2.9+i*1.05, 350, None, 1., 1.7, seuil=None); pose(o, x, .02, .8); pose(o, e('lanterne_2', 4.9+i*.4, 5.4+i*.4, 500, None, 1., 2.1, seuil=None), .62, .5)
        for t in (.12, .66, .7): pose(o, modes(.35, [2150, 3380, 5020, 7100], [.07, .05, .03, .02], [1, .6, .5, .25], r), t, .16)
        l.append(fondu(o, .005, .2))
    serie('lanterne', l, -20)
    x = lit('fusil_4', 8.62, 12.2); x = filt(x, 45); x = x/np.abs(x).max(); x = x[np.argmax(np.abs(x) > .1)-80:]; t = np.arange(len(x))/SR; x = x+.5*np.exp(-t/.07)*np.sin(PI2*(62*t+4*np.exp(-t/.03)))
    ecrit('fusil_1', reverb(fondu(sale(x, 1.8), .0005, .5), 2.6, .3, 2600, 9).mean(0), -13, serrage=8)
def sifflement(notes, seed, tempo=.36):
    """Bouche en rond : une note presque pure, du souffle autour, les notes liées par un glissé."""
    r = H(seed); d = sum(n[1] for n in notes)*tempo+.3; t = T(d); f = np.zeros(len(t)); a = np.zeros(len(t)); u = .05
    for m, l in notes:
        i, j = int(u*SR), int((u+l*tempo)*SR); f[i:j] = 440*2**((m-69)/12) if m else 0
        if m: k = j-i; a[i:j] = np.minimum(1, np.minimum(np.arange(k)/900, (k-np.arange(k))/2600))*r.uniform(.75, 1)
        u += l*tempo
    p = np.maximum.accumulate(np.where(f > 0, np.arange(len(f)), 0)); f = f[p]; f[f == 0] = f[f > 0][0]; f = np.exp(gaussian_filter1d(np.log(f), .013*SR)); vib = 1+.006*np.sin(PI2*np.cumsum(5.3+.5*lent(len(t), 2, r))/SR)*np.clip(gaussian_filter1d(a, 3000)*1.4-.4, 0, 1)+.0025*lent(len(t), 14, r)
    ph = PI2*np.cumsum(f*vib)/SR; n = r.standard_normal(len(t)); b = filt(n, 900, 2600); bl = lfilter([1], [1], n)
    s = np.sin(ph)+.045*np.sin(2*ph+.5)+.02*np.sin(3*ph); an = filt(n, None, 260)*2.4; s = s*(1+.35*an)+.035*b*(1+np.sin(ph)*.6)
    return dehors(s*gaussian_filter1d(a, 500), 1.1, .16, 5000)
@recette
def siffle():
    A = [(76, .5), (76, .5), (84, 2), (83, 1), (81, 2), (76, .5), (76, .5), (86, 2), (84, 1), (83, 2.6)]
    ecrit('siffle_1', dehors(fondu(extrait('siffle_1', 0, 3.15, 500, None, 1.2, .97, seuil=None), .02, .1), 1.1, .16, 5000), -21); ecrit('siffle_2', sifflement(A, 'sif2'), -21)

# ---------------------------------------------------------------- l'œuf
def cavite(x, r, g=1.):
    """La chambre de l'œuf vue du dedans : petites résonances rondes, aigus mangés par le liquide."""
    y = x.copy()*.35
    for f, q, a in ((430, 9, 1.), (980, 11, .8), (1650, 10, .45), (2600, 9, .25)): y += a*g*filt(x, f*(1-1/q)*r.uniform(.96, 1.04), f*(1+1/q), 1)
    return y
def battement(r, fort=1.):
    t = T(.42); a = np.zeros(int(.95*SR))
    def coup(f0, f1, tau, g, at):
        f = f1+(f0-f1)*np.exp(-t/.03); s = np.sin(PI2*np.cumsum(f)/SR)*np.exp(-t/tau)*(1-np.exp(-t/.004)); s = sale(s*1.4, 1.6); c = filt(r.standard_normal(len(t)), 160, 700)*np.exp(-t/.03)*.16; pose(a, s+c, at, g)
    coup(150*r.uniform(.97, 1.03), 62, .085, fort, .02); coup(190*r.uniform(.97, 1.03), 82, .055, .62*fort, .3); return cloche(cloche(sale(a, 2.2), 430, 13, .8), 60, -4, .8)  # les harmoniques portent le battement sur un haut-parleur de téléphone
@recette
def oeuf():
    o = np.zeros(int(8*.86*SR)+SR)
    for k in range(8): r = H(('coeur', k)); pose(o, battement(r, r.uniform(.88, 1)), k*.86)
    n = int(8*.86*SR); o[:SR] += o[n:n+SR]; o = o[:n]; o = np.concatenate([o, o, o]); o = reverb(o, .35, .3, 700, 11, bas=50)[:, n:2*n]; fl = filt(H('sang').standard_normal(3*n), 180, 900); w = np.tile(np.convolve(np.abs(o[0]), np.ones(4000)/4000, 'same'), 3)
    fl = (fl*w)[n:2*n]; fl[:2000] = fl[:2000]*np.linspace(0, 1, 2000); ecrit('coeur', o+fl*.9, -22, sorte='long')
    ecrit('coeur_1', reverb(battement(H('coeur1')), .35, .3, 700, 11, bas=50).mean(0), -18)
    # Le dedans de l'œuf : la basse-cour à travers la coquille, le liquide qui bouge, le duvet de la mère contre la paroi.
    d = 27.5; a = lit('p_mkh', 30, 30+d, True); a = filt(filt(a, 110, 620, 3), None, 900); b = lit('bulles', 3, 8.4); b = np.concatenate([fondu(b, .5, .5)]*6)[:int(d*SR)]; r = H('dedans')
    b = tord(np.pad(b, (0, 9)), .42)[:int(d*SR)]; b = np.pad(b, (0, int(d*SR)-len(b))); b = filt(b, 120, 850)*(.5+.5*np.clip(lent(int(d*SR), .3, r), -.8, 1)); n = np.array([filt(r.standard_normal(int(d*SR)), 60, 260) for _ in range(2)])*(1+.4*lent(int(d*SR), .25, r))
    s = lambda x: x/np.sqrt((x**2).mean()); dv = filt(lit('terre_lutte', 9.5, 13.5), 200, 1100); dv = np.concatenate([fondu(dv, .8, .8)]*8)[:int(d*SR)]; res = sum(filt(n, f, f*1.03, 1)*g for f, g in ((196, .9), (294, .6), (392, .35)))
    m = s(a[:, :int(d*SR)])*.8+s(n)*.5+np.array([b, np.roll(b, 700)])/b.std()*.32+dv/dv.std()*.12*(.6+.4*np.clip(lent(len(dv), .2, r), -1, 1))+s(res)*.5; ecrit('dans_oeuf', boucle(m, 2.5), -27, 3, sorte='long')
    l = []
    for i in range(5):
        r = H(('bc', i)); o = np.zeros(int(.4*SR)); x = extrait('bois_bloc', (1.28, 3.47, 4.53, 7.0, 8.15)[i], (1.28, 3.47, 4.53, 7.0, 8.15)[i]+.1, 200, 6000, 0, 1.25+.12*r.random()); pose(o, fondu(x[:int(.05*SR)], .0005, .03), .005)
        y = extrait('bois_brindille', 3.35, 3.45, 900, None, 1., 1.5+.2*r.random()); pose(o, fondu(y[:int(.02*SR)], .0005, .012), .006, .25); pose(o, modes(.2, [118, 205], [.045, .03], [1, .5], r), .005, .5); l.append(cavite(o, r))
    serie('bec_coquille', l, -19)
    def craquelure(r, n, etal, aigu=1.4):
        o = np.zeros(int((etal*4+.5)*SR)); src = [('os_celeri', 2.2, 2.7), ('os_celeri', 9.75, 10.05), ('bois_brindille', 3.33, 3.5), ('bois_brindille', 6.75, 6.95), ('os_crepite', 4.4, 4.9), ('os_crepite', 9.0, 9.12), ('os_batons', 2.05, 2.3)]
        for k in range(n):
            s = src[r.integers(len(src))]; x = extrait(s[0], s[1], s[2], 700, None, 1.); a = r.integers(max(1, len(x)-3000)); x = tord(x[a:a+int(r.uniform(.02, .09)*SR)], aigu*r.uniform(.8, 1.5)); t = .01 if k == 0 else .01+r.exponential(etal); pose(o, fondu(x/(np.abs(x).max()+1e-9), .0005, .02), t, 1 if k == 0 else r.uniform(.08, .6))
            if k < 4: pose(o, modes(.05, np.array([2300, 3900, 6100])*r.uniform(.85, 1.2), [.008, .006, .004], [1, .7, .4], r), t, .35)
        return serre(o, -42)
    serie('coquille_craque', [cavite(craquelure(H(('cc', i)), 9+4*i, .05+.03*i), H(i), .35)+0 for i in range(4)], -18)
    r = H('cede'); o = np.zeros(int(3.2*SR)); pose(o, craquelure(r, 60, .17, 1.05), .0); pose(o, extrait('bois_branche', 1.1, 1.4, 150, None, 1., .8), 0, 1.); pose(o, extrait('os_batons', 4.95, 5.35, 200, None, 1.), .09, .8); pose(o, craquelure(r, 30, .1, 1.7), .5, .5)
    v = filt(r.standard_normal(int(1.7*SR)), 300, 6500); t = np.arange(len(v))/SR; pose(o, v*np.minimum(1, t/.25)*np.exp(-np.maximum(0, t-.25)/.4), .1, .10); pose(o, modes(.6, [68, 112, 190], [.14, .1, .06], [1, .7, .4], r), .0, .5)
    for k in range(9): pose(o, modes(.06, np.array([1900, 3100, 4700])*r.uniform(.8, 1.3), [.012, .008, .005], [1, .6, .4], r), .55+r.exponential(.4), .2*r.random())
    ecrit('coquille_cede_1', reverb(o, 1.6, .22, 6000, 12), -15)

# ---------------------------------------------------------------- la graine noire et le monstre
def murmures(d, seed, haut=1.):
    """Chuchotement sans mots : la bouche du lecteur, son souffle à la place de la voix, à l'envers."""
    r = H(seed); x = filt(lit('homme_lit', 100, 100+d+1), 200)[::-1]; f, t, Z = stft(x, SR, nperseg=1024, noverlap=768); M = gaussian_filter(np.abs(Z), (4, 2)); g = np.arange(len(f)); M = np.array([np.interp(g/haut, g, c) for c in M.T]).T*(f[:, None]/1200+.15)**.7
    return filt(istft(M*np.exp(1j*r.random(M.shape)*PI2), SR, nperseg=1024, noverlap=768)[1], 700, 8000)[:int(d*SR)]
def gueule(d, r, ton=.6):
    """Souffle de gorge énorme : bête réelle ralentie."""
    x = lit('elephant', 5.0, 8.6); x = tord(filt(x, 60), ton); return x[:int(d*SR)]
@recette
def graine():
    per = 1.5; k = 12; n = int(per*k*SR); r = H('gp'); o = np.zeros((2, n+2*SR)); t = T(1.4)
    for i in range(k):
        g = r.uniform(.85, 1); e = (1-np.exp(-t/.05))*np.exp(-t/.3); f = 48+14*np.exp(-t/.09); ph = PI2*np.cumsum(f)/SR
        s = np.sin(ph)+.55*np.sin(2*ph+.3)+sum(np.sin(q*ph*(1+.002*q)+q)*.42/q**.55 for q in (3, 4, 5, 7, 9, 12)); s = sale(s*.8, 1.7)*e; s = cloche(filt(s, 40, 1900), 420, 11, .7); pose(o, np.array([s, np.roll(s, 40)]), i*per, g); pose(o, np.array([s, np.roll(s, 60)]), i*per+.36, g*.42)
    o[:, :2*SR] += o[:, n:]; o = o[:, :n]; tt = np.arange(n)/SR; m = np.array([murmures(n/SR+3, 'm%d' % c, 1.12-.2*c) for c in (0, 1)]); m = boucle(m, 3)[:, :n]; m = m/m.std()*.055*(.35+.65*(.5+.5*np.cos(PI2*(tt/per-.22)))**2)
    h = sum(np.sin(PI2*round(f*n/SR)/n*SR*tt+p)*g*(.5+.5*np.sin(PI2*tt*j/(n/SR)+p)) for f, p, g, j in ((622, 0, .05, 3), (659, 1, .05, 4), (933, 2, .03, 5), (1318, 3, .02, 7))); ecrit('graine_pulse', reverb(np.concatenate([o+m+h*.5]*2, 1), 1.8, .25, 2600, 15, bas=60)[:, n:2*n], -22, sorte='long')
    o = np.zeros(int(4.2*SR)); r = H('gm'); u = murmures(1.2, 'av')[::1]; u = u/np.abs(u).max()*np.linspace(0, 1, len(u))**3; pose(o, u, 0, .4)
    pose(o, extrait('os_batons', 2.05, 2.4, 200, None, 1.), 1.15, .9); pose(o, extrait('os_celeri', 6.35, 6.8, 400, None, 1.2), 1.3, .5); pose(o, extrait('mache', 5.5, 6.7, 200, 6000, 1.4), 1.45, .35); pose(o, tord(extrait('avale', .1, .5, 90, 5000, 1., seuil=None), .85), 2.05, .9)
    t = T(2.); s = np.sin(PI2*np.cumsum(95*np.exp(-t/.7)+34)/SR); s = sale(s+.4*np.sin(2*PI2*np.cumsum(95*np.exp(-t/.7)+34)/SR), 2.2)*np.minimum(1, t/.04)*np.exp(-t/.75); pose(o, s, 2.18, .85); m = murmures(1.9, 'ap', .8); pose(o, m/np.abs(m).max()*np.sin(np.pi*np.linspace(0, 1, len(m)))**2, 2.2, .4)
    pose(o, glisse(extrait('p_enclos', 71.75, 73.1, 300, 4500), .8, .33), 2.3, .22); ecrit('graine_mange_1', reverb(o, 2., .25, 3000, 16, bas=60), -17)
@recette
def monstre():
    e = extrait
    def os(r, d, n, ton=.8, w=None):
        o = np.zeros(int((d+.6)*SR)); s = [('os_celeri', 2.2, 2.7), ('os_celeri', 6.3, 6.9), ('os_celeri', 9.7, 10.1), ('os_batons', 2.0, 2.4), ('os_batons', 4.95, 5.4), ('bois_branche', 1.1, 1.4), ('bois_branche', 4.8, 5.1), ('os_crac', 7.9, 8.6), ('os_cou', 0, .3)]
        for k in range(n):
            a = s[r.integers(len(s))]; x = e(*a, 120, None, 1., ton*r.uniform(.75, 1.25)); t = d*k/n+r.uniform(0, d/n); pose(o, x, t, r.uniform(.3, 1)*(np.interp(t/d, *w) if w else 1))
        return o
    r = H('mue'); o = np.zeros(int(5.4*SR)); pose(o, os(r, 4., 26, .8, ([0, .3, .8, 1], [.3, .6, 1, .7])), .1); p = np.concatenate([e('aile_2', 12.95, 16.5, 200, None, 1., seuil=None)]); pose(o, p*np.linspace(.1, 1, len(p)), .9, .22)
    for t, g in ((.7, .5), (2.1, .7), (3.3, .9)): pose(o, hauteur(e('velcro', 2.35, 3.2, 100, None, 1.), .7), t, .4*g); pose(o, tord(e('sang', 2.05, 2.8, 100, None, 1.), .7), t+.15, .4*g)
    g = glisse(e('p_brahma', 23.6, 26.1, 200, 4500), .85, .32); pose(o, g, .4, .5); x = e('alligator', 15.2, 17.8, 60, 3500, 1.2); pose(o, x, 2.6, .75); ecrit('mue_1', reverb(o, 1.3, .2, 3500, 17, bas=60), -16)
    # Mâchoire qui s'ouvre : rien n'annonce le premier claquement ; la chair cède, la gorge aspire.
    l = []
    for i in range(2):
        r = H(('mo', i)); o = np.zeros(int(1.9*SR)); pose(o, e('os_cou', 0, .3, 100, None, 0, .55), 0, 1.); pose(o, e('bois_branche', 1.1, 1.4, 90, None, 1., .62), .0, .9); d = tord(e('dechire', .02, .6, 100, None, 0, seuil=None), .62-.08*i); pose(o, d*np.linspace(.5, 1, len(d))**1.5, .05, .75)
        v = hauteur(e('velcro', 1.65, 2.6, 90, None, 1., seuil=None), .55); pose(o, v, .12, .5); pose(o, tord(e('sang', 4.05, 5.1, 90, 7000, 1.), .6), .3, .55); g = e('tigre', (25.9, 27.6)[i], (29.4, 29.5)[i], 60, 5000, 1.2, seuil=None)[::-1]; g = tord(g, .72)[:int(1.1*SR)]; pose(o, fondu(g*np.linspace(.15, 1, len(g))**1.4, .01, .06), .1, .85)
        pose(o, os(r, .7, 7, .7), .15, .45); t = T(1.2); pose(o, np.sin(PI2*np.cumsum(38+50*t)/SR)*np.sin(np.pi*t/1.2)**.5, .05, .28); l.append(reverb(sale(o, 1.3), .9, .16, 3800, 18+i, bas=70).mean(0))
    serie('machoire_ouvre', l, -14, serrage=7)
    l = []
    for i in range(3):
        r = H(('mc', i)); o = np.zeros(int(1.6*SR)); t = T(.6); pose(o, modes(.4, np.array([176, 341, 590, 1130, 1980, 3150])*(1+.06*i), [.07, .055, .04, .025, .014, .008], [1, 1, .9, .7, .5, .35], r), .0, .8); pose(o, e('os_crac', .02, .3, 100, None, 0, .7), 0, .8); pose(o, e('bois_branche', 4.8, 5.05, 80, None, 1., .55+.05*i), .0, 1.)
        pose(o, e('bois_table', 6.3, 6.65, 60, None, 1., .5), .0, .9); pose(o, np.sin(PI2*(46*t+3.2*(1-np.exp(-t/.05))))*np.exp(-t/.14), 0, .9); pose(o, tord(e('sang', 2.05, 2.5, 200, None, 1.), .8), .03, .35); b = e('os_batons', 4.95, 5.35, 150, None, 1., .8); pose(o, b, .045+.02*i, .5); l.append(reverb(fondu(sale(o, 1.8), .0005, .1), 1.5, .28, 3000, 21+i, bas=60).mean(0))
    serie('machoire_claque', l, -12.5, serrage=8)
    l = []
    for i in range(3):
        r = H(('dv', i)); o = np.zeros(int(3.3*SR)); t = 0
        for k in range(4):
            a = r.uniform(1, 26); x = e('os_chair', a, a+.4, 90, None, 0, .72, seuil=None); w = np.exp(-((np.arange(len(x))/len(x)-.3)/.22)**2); pose(o, x*w, t, .75); s = [('os_celeri', 2.2, 2.7), ('os_celeri', 9.7, 10.1), ('os_batons', 2.0, 2.4), ('os_batons', 4.95, 5.4)][(k+i) % 4]; pose(o, e(*s, 110, None, 1., .68), t+.08, .8); pose(o, modes(.2, [92, 160, 330], [.05, .04, .03], [1, .8, .5], r), t+.1, .7)
            a = (2.05, 4.05, .05)[(k+i) % 3]; pose(o, tord(e('sang', a, a+.5, 120, 6500, 1.), .7), t+.16, .4); t += r.uniform(.4, .52)
        a = 30+i*4; pose(o, e('lion_mange', a, a+2.4, 90, 4000, 1., .8, seuil=None), 0, .3); v = tord(e('avale', .1, .5, 60, 4000, 1., seuil=None), .5); pose(o, v, t+.12, 1.1); pose(o, modes(.5, [58, 97, 178], [.12, .09, .05], [1, .8, .5], r), t+.3, .8); l.append(reverb(sale(o, 1.4), .8, .14, 3200, 25+i, bas=60).mean(0))
    serie('devore', l, -15, serrage=6)
    # Rugissement : un vrai caquet dont la bande ralentit, tandis que les fauves prennent la gorge de la poule.
    app = [('g_1096233', .05, 1.42), ('p_peur', 58.95, 59.9), ('g_1750637', 2.98, 3.82)]; bete = [('demon', .3, 4.6), ('ours', .3, 2.0), ('demon', 37.2, 40.5)]; cot = [('p_garage', 19.2, 19.62), ('p_glousse', 2.36, 2.7), ('g_1750637', 2.15, 2.72)]; l = []
    for i in range(3):
        r = H(('rug', i)); o = np.zeros(int(5.2*SR)); c = e(*cot[i], 280); pose(o, c, 0, .5); d = len(c)/SR*.9+.05; h = e(*app[i], 280, seuil=-30); g1 = glisse(h, 1., .30, .75); g2 = glisse(h, .84, .19, .6); pose(o, g1, d, .75); pose(o, g2, d+.02, .6)
        n = max(len(g1), len(g2)); b = e(*bete[i], 50, 6000, 1., seuil=-34); b = tord(b, (.86, .7, .8)[i]); f, u, Z = stft(b, SR, nperseg=2048, noverlap=1536); G = np.zeros(max(len(b), n)); G[:len(g1)] = g1; M = np.abs(stft(G, SR, nperseg=2048, noverlap=1536)[2])[:, :Z.shape[1]]; M = gaussian_filter1d(M/(M.max(0)+1e-6), 3, axis=0)
        Z = Z*(.45+1.8*M); b2 = istft(Z, SR, nperseg=2048, noverlap=1536)[1]; b2 = b2/np.abs(b2).max(); a = np.minimum(1, np.arange(len(b2))/SR/.45)**1.5; pose(o, b2*a, d+.18, 1.); t = np.arange(len(b2))/SR; sub = np.sin(PI2*np.cumsum(41+4*lent(len(t), 7, r))/SR)*gaussian_filter1d(np.abs(b2), 1500)*2; pose(o, sub*a, d+.18, .8)
        y = sale(o, 2.2); y = cloche(filt(y, 45), 1400, 3, .7); l.append(reverb(serre(y, -36, .005, .25), 2.4, .24, 3200, 31+i, bas=70).mean(0))
    serie('rugit', l, -13, serrage=7)
    r = H('sm'); o = np.zeros((2, int(15.6*SR)))
    for k in range(4):
        x = e('homme_souffle', (12.2, 19.95, 22.3, 24.85)[k], (13.5, 21.1, 23.3, 26.2)[k], 120, None, 1.1, .42, seuil=None); y = e('alligator', (8.2, 15.0, 23.0, 32.2)[k], (10.9, 17.7, 25.5, 35.0)[k], 60, 2500, 1.2, .9, seuil=None); a = x*np.sin(np.pi*np.linspace(0, 1, len(x))**.6)**.8; pose(o, np.array([a, np.roll(a, 500)]), k*3.7+.1, .7)
        b = y*np.sin(np.pi*np.linspace(0, 1, len(y)))**.7; pose(o, np.array([b, np.roll(b, -400)]), k*3.7+1.5, .6); m = tord(e('mache', 5.5+k*.6, 6.1+k*.6, 200, 4000, 1.4), .6); pose(o, m, k*3.7+1.3, .12)
    ecrit('souffle_monstre', boucle(reverb(o, 1.4, .22, 2600, 35, bas=60)[:, :int(15.4*SR)], .7), -23, sorte='long')

# ---------------------------------------------------------------- ambiances (prises de son stéréo réelles)
def nappe(k, t0, d, bas=80, haut=None, net=0.):
    """Un fond stéréo ramené à niveau commun."""
    x = filt(lit(k, t0, t0+d, True), bas, haut, 2)
    if net: x = np.array([debruite(c, net, .12, 15, 2048) for c in x])
    return x/np.sqrt((x**2).mean()+1e-12)
def place(o, x, t, pan=0., g=1., loin=0.):
    """Pose un son mono dans l'image ; « loin » le voile et le noie dans l'air."""
    x = x/(np.sqrt((x**2).max())+1e-9)
    if loin: x = filt(x, 200, 5200-3600*loin)
    y = np.array([x*np.cos((pan+1)*np.pi/4), x*np.sin((pan+1)*np.pi/4)])
    if loin: y = reverb(y, 1.4+2*loin, .25+.45*loin, 2600, 40, 1-.45*loin, .03)
    return pose(o, y, t, g*3.6)  # le fond est à 1 efficace : l'événement doit en sortir
def ambiance(nom, m, fond=3., cible=-30.): ecrit(nom, boucle(m, fond), cible, 2, sorte='long', plafond=-2)
@recette
def ambiances():
    D = 33.; n = int(D*SR); e = extrait; vent = lambda t, h, d=D: nappe('vent_epi', t, d, 170, h)[:, :n]
    houle = lambda s, f=.12, c=.5: 1+c*np.clip(lent(n, f, H(s)), -1.6, 1.6)/1.6
    m = nappe('aube_1', 206, D, 350, 9500)[:, :n]*.8+vent(70, 700)*.35*houle('a1'); place(m, e('coq_3', 6.4, 9.0, 350, 4500), 7.5, -.6, .9, .7); place(m, e('coq_3', 28.5, 30.9, 350, 4500), 22.3, .5, .6, .9); place(m, e('p_glousse', 16.0, 16.6), 14.6, .35, .3, .3); ambiance('a_aube', m)
    m = nappe('cour_ploezal', 6, D, 350, 9000, .8)[:, :n]*.55+vent(20, 900)*.5*houle('j1')+nappe('mouches', 2, D, 2500, 7000)[:, :n]*.08*houle('j2', .1, .9)
    s = nappe('cour_sauveterre', 52, D, 450, 6000, 1.2)[:, :n]; m += s*.4*houle('j3', .1, .8)
    for t, p, k in ((4.2, -.5, ('p_glousse', .26, .98)), (12.6, .6, ('p_garage', 18.9, 19.7)), (19.4, -.2, ('p_enclos', 465.3, 467.9)), (26.7, .35, ('p_glousse', 6.42, 6.96))): place(m, e(*k), t, p, .5, .25)
    ambiance('a_jour', m)
    m = nappe('nuit_2', 6, D, 300, 9000)[:, :n]*.26+vent(40, 800)*.45*houle('s1')+nappe('nuit_3', 30, D, 3000, 8000)[:, :n]*.12; hi = e('hirondelles', 1.5, 10.8, 1500, None, 1.4, seuil=None)
    for t, p, g in ((1., -.7, .55), (15., .6, .7), (24.5, -.1, .4)): u = np.linspace(-1, 1, len(hi)); w = np.exp(-(u/.45)**2); y = np.array([hi*w*np.cos((np.clip(p+u*.8, -1, 1)+1)*np.pi/4), hi*w*np.sin((np.clip(p+u*.8, -1, 1)+1)*np.pi/4)]); pose(m, reverb(y, 1.6, .25, 5000, 41), t-3, g*4.5)
    place(m, e('cloche_1', 7.4, 12.5, 200, 2500, 1.), 9., .4, .28, .8); ambiance('a_soir', m)
    m = nappe('nuit_1', 70, D, 600, 9000)[:, :n]*.42+nappe('nuit_3', 60, D, 3000, 9000)[:, :n]*.15+vent(60, 420)*.5*houle('n1', .1, .7); h1 = e('hulotte_1', 4.0, 6.6, 500, 2600, 2.6); h2 = e('hulotte_2', 136.9, 138.9, 450, 1900, 2.6); h3 = e('hulotte_2', 171.8, 174., 450, 1900, 2.6)
    place(m, h2, 5., .5, 1., .7); place(m, h1, 13.8, -.6, .7, .75); place(m, h3, 22.5, .55, .9, .8); ambiance('a_nuit', m)
    m = nappe('p_mkh', 62, D, 200, 3800, 1.4)[:, :n]; m = np.array([c*np.minimum(1, .16/np.maximum(env(c, 40)*.35, .16)) for c in m])*.32+vent(10, 700)*.22*houle('p1', .15, .7); r = H('pou')
    for t, a, b, p in ((3.1, 3.2, 4.6, -.5), (13.4, 5.3, 7.0, .6), (24.8, 7.8, 9.0, -.1)): place(m, e('plancher', a, b, 120, 4500, 1., .8), t, p, .5, .12)
    for t in (6.5, 10.2, 17.7, 21.3, 28.4): a = r.uniform(2, 20); place(m, e('paille', a, a+1.1, 300, 6000, 1., .8, seuil=None)*np.sin(np.pi*np.linspace(0, 1, len(e('paille', a, a+1.1, 300, 6000, 1., .8, seuil=None)))), t, r.uniform(-.8, .8), .3, .05)
    for t, k in ((8.8, ('p_enclos', 77.6, 81.2, 380, 2600, 2.2)), (19.2, ('p_brahma', 23.6, 25.5, 200, 3000, 1.8)), (26.3, ('p_enclos', 240.35, 243.45, 380, 2600, 2.2))): place(m, e(*k), t, r.uniform(-.7, .7), .4, .1)
    ambiance('a_poulailler', reverb(m, .45, .22, 2600, 42)[:, :n])
    m = nappe('aube_1', 330, D, 400, 9000)[:, :n]*.42+vent(50, 1500)*.6*houle('f1', .13, .7)+nappe('vent_mais', 60, D, 1500, 7000)[:, :n]*.12*houle('f2', .13, .9)
    for t, a, p in ((5.5, 3.0, -.6), (17.2, 14.0, .5), (27.4, 28.0, -.2)): place(m, e('bois_craque', a, a+1.4, 200, 3500, 1., .75), t, p, .28, .5)
    ambiance('a_foret', m)
    m = vent(0, 5200)*.75*houle('b1', .16, .8)+nappe('vent_mais', 90, D, 900, 8000)[:, :n]*.3*houle('b2', .16, .9)+nappe('vent_ble', 29, D, 1800, 9000)[:, :n]*.2; ambiance('a_vent_ble', m)

# ---------------------------------------------------------------- l'orchestre
NOTES = {'C': 0, 'D': 2, 'E': 4, 'F': 5, 'G': 7, 'A': 9, 'B': 11}
def mid(n):
    if not isinstance(n, str): return n
    m = re.match(r'([A-G])([#b]*)(-?\d)$', n); return NOTES[m[1]]+m[2].count('#')-m[2].count('b')+12*(int(m[3])+1)
V, K = 'vsco-2-ce/', 'vcsl/'
INSTR = {  # dossier, motif, octave à ajouter aux noms de fichiers (None : mesurée)
    'violons': V+'Strings/Violin Section/susVib', 'violons_trem': V+'Strings/Violin Section/Trem', 'violons_pizz': V+'Strings/Violin Section/Pizz', 'violons_spic': V+'Strings/Violin Section/Spic',
    'altos': V+'Strings/Viola Section/susvib', 'altos_trem': V+'Strings/Viola Section/trem', 'altos_pizz': V+'Strings/Viola Section/pizz', 'altos_spic': V+'Strings/Viola Section/spic',
    'celli': V+'Strings/Cello Section/susvib', 'celli_trem': V+'Strings/Cello Section/trem', 'celli_pizz': V+'Strings/Cello Section/pizzT', 'celli_spic': V+'Strings/Cello Section/spic',
    'basse': V+'Strings/Solo Contrabass/SusVib', 'basse_pizz': V+'Strings/Solo Contrabass/Pizz', 'basse_spic': V+'Strings/Solo Contrabass/Spic', 'violon': V+'Strings/Solo Violin/Arco Vib', 'harpe': V+'Strings/Harp',
    'basson': V+'Woodwinds/Bassoon/vib', 'basson_stac': V+'Woodwinds/Bassoon/stac', 'clarinette': V+'Woodwinds/Clarinet/susLong', 'flute': V+'Woodwinds/Flute/susvib', 'hautbois': V+'Woodwinds/Oboe/Vib',
    'cor': V+'Brass/F Horn/sus', 'cor_stac': V+'Brass/F Horn/stac', 'trombone': V+'Brass/OldTrombone/Sustain', 'trombone_stac': V+'Brass/Tenor Trombone/stac', 'tuba': V+'Brass/Tuba/sus', 'tuba_stac': V+'Brass/Tuba/stac',
    'piano': V+'Keys/Upright Nr1', 'glock': K+'Idiophones/Struck Idiophones/Glockenspiel', 'marimba': K+'Idiophones/Struck Idiophones/Marimba', 'vibra': K+'Idiophones/Struck Idiophones/Vibraphone/Soft Mallets', 'vibra_arc': K+'Idiophones/Struck Idiophones/Vibraphone/Bowed', 'verres': K+'Idiophones/Friction Idiophones/Wine Glasses/Sustains', 'cloches': K+'Idiophones/Struck Idiophones/Tubular Bells 1',
    'choeur': 52, 'voix': 53, 'accordeon': 21, 'celesta': 8, 'boite': 10}
NUANCE = {'pp': 1, 'p': 1, 'soft': 1, 'mp': 2, 'medium': 2, 'mf': 2, 'f': 3, 'loud': 3, 'ff': 4}
def frequence(x, f0):
    """Fréquence vraie près d'un ton attendu, lue sur les six premiers partiels."""
    n = 1 << 17; y = np.zeros(n); k = min(len(x), n); y[:k] = x[:k]*np.hanning(k); X = np.abs(np.fft.rfft(y)); c = []; p = []
    for h in range(1, 7):
        a, b = int(f0*h*2**(-60/1200)*n/SR), int(f0*h*2**(60/1200)*n/SR)+2
        if b > len(X)-2: break
        j = a+int(np.argmax(X[a:b])); c.append(1200*np.log2(j*SR/n/h/f0)); p.append(X[j])
    p = np.array(p); return float(np.average(c, weights=p)), float(p.sum())
def octave_vraie(x, m):
    """Le nom du fichier peut être une octave trop bas : on compare l'autocorrélation au nom."""
    y = x[int(.15*SR):int(.15*SR)+32768]
    if len(y) < 4096: y = x
    a = np.fft.irfft(np.abs(np.fft.rfft(y*np.hanning(len(y)), 1 << 17))**2); a /= a[0]; f = 440*2**((m-69)/12); s = []
    for o in (-1, 0, 1, 2):
        q = SR/(f*2**o); i = int(q); s.append(a[max(2, int(i*.97)):int(i*1.03)+2].max() if q > 4 else 0)
    b = max(s); return next(o for o, v in reversed(list(zip((-1, 0, 1, 2), s))) if v > .88*b)
@functools.lru_cache(None)
def banque(inst):
    """{hauteur: [(nuance, fichier)]} ; pour le chœur et les claviers GM, notes rendues une fois par fluidsynth."""
    d = INSTR[inst]; b = {}
    if isinstance(d, int):
        q = os.path.join(CACHE, 'sf'); os.makedirs(q, exist_ok=True); notes = list(range(36, 97, 3)); w = os.path.join(q, f'{d}.wav')
        if not os.path.exists(w):
            def vl(v): return bytes([0x80 | v >> 14 & 127, 0x80 | v >> 7 & 127, v & 127])
            e = b'\x00\xc0'+bytes([d]); 
            for k in notes: e += b'\x00\x90'+bytes([k, 84])+vl(480*5)+b'\x80'+bytes([k, 0])+vl(480*3)[:3]; e = e[:-3]+vl(480*3); e += b'\xb0\x07\x64'
            e += b'\x00\xff\x2f\x00'; m = b'MThd'+struct.pack('>IHHH', 6, 0, 1, 480)+b'MTrk'; t = b'\x00\xff\x51\x03\x0f\x42\x40'+e; open(w[:-4]+'.mid', 'wb').write(m+struct.pack('>I', len(t))+t)
            subprocess.run(['fluidsynth', '-ni', '-R', '0', '-C', '0', '-g', '1', '-r', str(SR), '-F', w+'.t.wav', '/usr/share/sounds/sf2/FluidR3_GM.sf2', w[:-4]+'.mid'], check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL); os.replace(w+'.t.wav', w)
        for i, k in enumerate(notes): b[k] = [(1, (w, i*8.))]
        return b
    l = []
    for f in sorted(glob.glob(os.path.join(CACHE, d, '**', '*.wav'), recursive=True)):
        s = os.path.basename(f); m = re.search(r'[_ ]([A-G]#?)(-?\d)[_.]', s)
        if not m or 'elease' in f or 'Decay' in s: continue
        v = re.search(r'_v(\d)', s); v = int(v[1]) if v else next((NUANCE[z] for z in re.split(r'[_.]', s) if z in NUANCE), 2); l.append((mid(m[1]+m[2]), v, f))
    ech = l[::max(1, len(l)//9)]; o = []
    for m, v, f in ech: x, sr = sf.read(f, always_2d=True); o.append(octave_vraie(resample_poly(x.mean(1), SR, sr) if sr != SR else x.mean(1), m))
    d8 = int(np.median(o))*12
    for m, v, f in l: b.setdefault(m+d8, []).append((v, (f, None)))
    return b
@functools.lru_cache(400)
def echantillon(f, t0, m):
    if t0 is None: x, sr = sf.read(f, always_2d=True)
    else: x, sr = sf.read(f, start=int(t0*SR), frames=int(7.9*SR), always_2d=True)
    x = x.T[:2]; x = np.vstack([x, x])[:2]
    if sr != SR: x = resample_poly(x, SR, sr, axis=1)
    e = env(x.mean(0), 4); k = np.nonzero(e > e.max()*.05)[0][0]; x = x[:, max(0, k-int(.006*SR)):]; q = x[:, int(.1*SR):int(3*SR)].mean(0); c, _ = frequence(q if len(q) > 4000 else x.mean(0), 440*2**((m-69)/12))
    return x/db(lufs_max(x[:, :int(7*SR)])+23), (c if abs(c) < 55 else 0.)
class Partition:
    """Une piste stéréo et son envoi vers la salle. Le temps se compte en battements."""
    def __init__(s, bpm, battements, seed): s.b = 60/bpm; s.n = int(round(battements*s.b*SR)); s.o = np.zeros((2, s.n+int(9*SR))); s.e = np.zeros_like(s.o); s.r = H(seed); s.tour = {}
    def son(s, x, t, g=1., pan=0., salle=.3, sec=1.):
        a = (pan+1)*np.pi/4; i = max(0, int(t*s.b*SR)); y = np.array([x[0]*np.cos(a), x[1]*np.sin(a)])*1.41*g; pose(s.o, y*sec, i/SR); pose(s.e, y*salle, i/SR)
    def note(s, inst, n, t, d, v=.6, pan=0., salle=.3, att=None, rel=.18, gonfle=None, jeu=1., vib=0.):
        """v : nuance de 0 à 1 (timbre et volume). gonfle : (début, sommet, fin) en gain relatif."""
        m = mid(n); b = banque(inst); k = min(b, key=lambda q: (abs(q-m), q)); l = sorted(b[k]); nv = sorted({c for c, _ in l}); c = nv[min(len(nv)-1, int(v*len(nv)))]; l = [f for q, f in l if q == c]
        i = s.tour[inst] = s.tour.get(inst, -1)+1; f = l[i % len(l)]; x, cents = echantillon(f[0], f[1], k); r = 2**((m-k-cents/100+s.r.normal(0, .025)*jeu)/12); D = d*s.b+rel; N = int(D*SR); court = any(z in inst for z in ('pizz', 'spic', 'stac')) or inst in ('harpe', 'piano', 'glock', 'marimba', 'vibra', 'cloches', 'celesta', 'boite')
        L = int(N*r)+4
        if x.shape[1] < L and not court:  # la tenue s'allonge par fondus enchaînés dans sa partie stable
            a, z = int(x.shape[1]*.3), int(x.shape[1]*.82); fo = int(.35*SR); q = x[:, a:z]; o = x[:, :z].copy()
            while o.shape[1] < L and q.shape[1] > 2*fo: u = np.sin(np.linspace(0, np.pi/2, fo)); o = np.concatenate([o[:, :-fo], o[:, -fo:]*u[::-1]+q[:, :fo]*u, q[:, fo:]], 1)
            x = o
        N = min(N, int((x.shape[1]-2)/r)); p = np.arange(N)*r
        if vib: p = p+vib*np.sin(PI2*5.2*np.arange(N)/SR)*np.clip(np.arange(N)/SR-.25, 0, .6)
        j = p.astype(int); j = np.clip(j, 0, x.shape[1]-2); w = p-j; y = x[:, j]*(1-w)+x[:, j+1]*w; e = np.ones(N)
        if att: q = min(N, int(att*SR)); e[:q] = np.sin(np.linspace(0, np.pi/2, q))**2
        q = min(N, int(rel*SR)); e[-q:] *= np.cos(np.linspace(0, np.pi/2, q))**1.5
        if gonfle: e *= np.interp(np.linspace(0, 1, N), np.linspace(0, 1, len(gonfle)), gonfle)
        s.son(y*e, t+s.r.normal(0, .007)/s.b*jeu, db(-26*(1-v))*s.r.uniform(.94, 1.06), pan, salle)
    def chant(s, inst, txt, t, v=.6, tr=0, lie=1.04, **k):
        """« E5:.5 C6:2 -:1 » : hauteur:durée, « - » pour un silence. Le milieu des phrases respire."""
        l = [(a.split(':')[0], float(a.split(':')[1])) for a in txt.split()]; T0 = sum(d for _, d in l); u = 0
        for n, d in l:
            if n != '-': s.note(inst, mid(n)+tr, t+u, d*lie, min(1, v+.09*np.sin(np.pi*u/T0)+(.05 if d >= 2 else 0)), **k)
            u += d
        return t+u
    def coup(s, f, t, g=.5, pan=0., salle=.35, ton=1., d=None, haut=None):
        """Percussion : un fichier de la bibliothèque."""
        l = sorted(glob.glob(os.path.join(CACHE, f)))
        if not l: raise FileNotFoundError(f)
        x, _ = echantillon_brut(l[s.r.integers(len(l))]); 
        if ton != 1: x = np.array([tord(c, ton) for c in x])
        if d: x = fondu(x[:, :int(d*SR)], .001, d*.4)
        if haut: x = filt(x, None, haut)
        s.son(x, t, g, pan, salle)
    def fin(s, nom, d=2.4, haut=5200, m=1., boucle_=True, eq=None, cible=-20., q=3):
        x = s.o+reverb(s.e, d, m, haut, 'salle', 0., .02, 150)[:, :s.o.shape[1]]; x = filt(x, 32)
        if eq: x = eq(x)
        if boucle_: o = x[:, :s.n].copy(); r = x[:, s.n:]; o[:, :r.shape[1]] += r[:, :s.n]; x = o
        else: e = env(np.abs(x).max(0), 50); x = fondu(x[:, :np.nonzero(e > e.max()*db(-50))[0][-1]], .001, 2)
        lar = (x[0]+x[1])/2; cot = (x[0]-x[1])/2; x = np.array([lar+cot, lar-cot]); ecrit(nom, x, cible, q, sorte='long', serrage=5)
@functools.lru_cache(100)
def echantillon_brut(f):
    x, sr = sf.read(f, always_2d=True); x = x.T[:2]; x = np.vstack([x, x])[:2]
    if sr != SR: x = resample_poly(x, SR, sr, axis=1)
    k = np.nonzero(np.abs(x).max(0) > np.abs(x).max()*.03)[0][0]; x = x[:, max(0, k-60):]; return x/db(lufs_max(x)+20), 0
GC, TIMB, GONG = 'vsco-2-ce/VSCO 1 Percussion/drums/bass/bdrum_%s_*.wav', 'vsco-2-ce/Percussion/Timpani/Timpani%d_Hit_v%d_rr*_Sum.wav', 'vsco-2-ce/VSCO 1 Percussion/varMetal/Gong/gong_*.wav'
CYMB = 'vcsl/Idiophones/Struck Idiophones/Suspended Cymbal 1/susCymb1_%s*.wav'

# ---------------------------------------------------------------- la musique
# Le thème A est une berceuse dont le motif, bref-bref-long, est celui du caquet de ponte.
A1 = 'E5:.5 E5:.5 C6:2 B5:1 A5:2 E5:.5 E5:.5 D6:2 C6:1 B5:2 E5:.5 E5:.5 E6:2 D6:1 C6:1 B5:1 A5:1 G#5:2'; A2 = 'E5:.5 E5:.5 C6:2 B5:1 A5:2 E5:.5 E5:.5 F6:2 E6:1 D6:2 C6:.5 B5:.5 C6:2 A5:1 B5:1 C6:1 G#5:1 A5:3'
HA1 = [('A2', 'E3 A3 C4 E4'), ('F2', 'C3 F3 A3 E4'), ('D2', 'D3 A3 D4 F4'), ('G2', 'D3 G3 B3 F4'), ('C3', 'E3 G3 C4 E4'), ('F2', 'C3 A3 D4 F4'), ('E2', 'B2 E3 G#3 D4')]
HA2 = [('A2', 'E3 A3 C4 E4'), ('F2', 'C3 F3 A3 E4'), ('D2', 'A2 D3 F3 A3'), ('Bb2', 'F3 Bb3 D4 F4'), ('A2', 'E3 A3 C4 E4'), ('E2', 'B2 E3 G#3 D4'), ('A2', 'E3 A3 B3 E4')]
@recette
def m_titre():
    p = Partition(66, 60, 'titre'); H8 = [('A2', 'E3 A3 B3 E4')]*2+HA1+[('E2', 'B2 E3 F3 D4')]+HA2+[('A2', 'E3 A3 C4 E4')]*2+[('E2', 'B2 F3 G#3 D4')]
    for b, (ba, ac) in enumerate(H8):
        t = b*3; a = ac.split()
        for i, n in enumerate([ba, a[0], a[1], a[2], a[3], a[2]]): p.note('harpe', n, t+i*.5, 3.5, .52 if i == 0 else .40, pan=-.35, salle=.4)
        p.note('basse', mid(ba)-(12 if mid(ba) > 43 else 0), t, 3.05, .50, pan=.25, att=.35, rel=.6, salle=.35)
        for n, q in zip(a[1:], (-.4, .1, .4)): p.note('altos' if mid(n) > 52 else 'celli', n, t, 3.05, .34, pan=q, att=.5, rel=.7, salle=.5, gonfle=(.7, 1, .8))
        if b >= 2: p.coup(GC % 'muted_mp', t, .20, 0, .4); p.coup(GC % 'muted_mp', t+.55, .11, 0, .4)
        if b % 4 == 1: p.note('verres', 'E5', t, 6, .34, pan=.5, att=1., rel=1.5, salle=.7)
    p.chant('boite', A1, 5, .56, 12, 2.2, pan=.12, salle=.55); p.chant('celesta', A1, 5, .44, 0, 1.6, pan=.15, salle=.5)
    p.chant('clarinette', A2, 29, .60, -12, pan=-.12, salle=.45, att=.05, rel=.25); p.chant('violon', A2, 29, .42, 0, pan=.2, salle=.6, att=.12, rel=.35)
    for b in range(9, 18):
        for n in H8[b][1].split()[1:]: p.note('choeur', mid(n)+12, b*3, 3.05, .31, att=.7, rel=1., salle=.8, pan=p.r.uniform(-.5, .5), gonfle=(.6, 1, .7))
    p.note('boite', 'E6', 54, 2, .42, salle=.7); p.note('boite', 'E6', 54.5, 2, .40, salle=.7); p.note('boite', 'F6', 55, 4, .5, salle=.7); p.coup(TIMB % (2, 1), 57, .12, .2, .6)
    p.fin('m_titre', 3.0, 4600)
@recette
def m_ferme():
    p = Partition(104, 120, 'ferme'); F = 'F3 A3 C4'; h = {'F': ('F2', 'A3 C4 F4'), 'C': ('C2', 'G3 C4 E4'), 'C7': ('C2', 'G3 Bb3 E4'), 'Bb': ('Bb1', 'F3 Bb3 D4'), 'Dm': ('D2', 'F3 A3 D4'), 'Gm': ('G2', 'G3 Bb3 D4'), 'Am': ('A1', 'E3 A3 C4'), 'A7': ('A1', 'E3 G3 C#4')}
    G = 'F Bb C7 F F Dm Gm C7 F Bb C7 F Bb F C7 F Dm Am Bb F Gm Dm A7 C7 F Bb C7 F Bb F C7 F F C7 F C7'.split()
    G = G+'F Dm Gm C7'.split()
    for b, c in enumerate(G):
        t = b*3; ba, ac = h[c]; p.note('basse_pizz', ba, t, 1.6, .56, pan=.2, salle=.25)
        for i in (1, 2):
            for n, q in zip(ac.split(), (-.35, -.2, .3)): p.note('celli_pizz' if mid(n) < 57 else 'altos_pizz', n, t+i, .9, .40 if i == 1 else .35, pan=q, salle=.3)
        if 16 <= b < 24 or b >= 32:
            for n in ac.split(): p.note('accordeon', n, t+1, .7, .28, pan=.45, salle=.3, rel=.15); p.note('accordeon', n, t+2, .6, .24, pan=.45, salle=.3, rel=.15)
        if b % 4 in (0, 3) and b > 3:
            for n in ac.split()[1:]: p.note('violons', mid(n)+12, t, 3.05, .27, pan=-.5, att=.4, rel=.6, salle=.5)
    M1 = 'C4:.5 C4:.5 A4:2 G4:1 F4:2 C4:.5 C4:.5 Bb4:2 A4:1 A4:2 C4:.5 C4:.5 C5:2 Bb4:1 A4:2 D4:.5 E4:.5 G4:1 F4:1 D4:1 C4:2'; M2 = 'C4:.5 C4:.5 A4:2 G4:1 F4:2 C4:.5 C4:.5 Bb4:2 A4:1 A4:2 F4:.5 G4:.5 Bb4:1 A4:1 G4:1 A4:1 G4:1 F4:1 E4:1 D4:1 E4:1 F4:3'
    for t0, voix in ((-1, (('basson', -12, .66, -.1),)), (23, (('basson', -12, .64, -.1), ('clarinette', 0, .50, .25))), ):
        m = M1 if t0 < 0 else M2
        for i, tr, v, q in voix: p.chant(i, m if t0 >= 0 else m.split(' ', 2)[2], t0 if t0 >= 0 else 0, v, tr, .98, pan=q, salle=.32, rel=.14, att=.02)
    B = 'A4:.5 A4:.5 D5:2 E5:1 C5:2 A4:.5 A4:.5 D5:2 C5:1 A4:2 G4:.5 A4:.5 Bb4:2 D5:1 A4:2 F4:.5 G4:.5 A4:1 G4:1 C#5:1 C5:2'
    p.chant('clarinette', B, 47, .62, 0, 1., pan=.2, salle=.35, rel=.16, att=.03); p.chant('basson', 'D3:3 C3:3 F3:3 A3:3 Bb3:3 A3:3 G3:3 E3:2', 48, .46, 0, 1., pan=-.3, salle=.35)
    p.chant('basson', M2, 71, .62, -12, .98, pan=-.1, salle=.3, rel=.14); p.chant('flute', M2, 71, .52, 12, 1., pan=.35, salle=.42, rel=.18); p.chant('glock', 'A6:3 F6:3 Bb6:3 A6:3 F6:3 A6:3 G6:3 F6:3', 72, .30, 0, 1., pan=.5, salle=.5)
    for t in (96, 102): p.chant('flute', 'C5:.5 C5:.5 F5:1', t+1, .46, 0, .9, pan=.35, salle=.45); p.chant('basson_stac', 'C3:.5 C3:.5 E3:1', t+4, .58, 0, .9, pan=-.15, salle=.3)
    p.chant('clarinette', 'C5:.5 C5:.5 A5:2 F5:1 G5:2 F5:1 E5:1.5 D5:.5 C5:1', 107, .54, 0, .98, pan=.2, salle=.4); p.chant('basson_stac', 'C3:.5 D3:.5 E3:.5', 118.5-1, .5, 0, .9, pan=-.1)
    p.fin('m_ferme', 1.5, 5200, .9)
@recette
def m_nuit():
    p = Partition(54, 54, 'nuit'); r = p.r
    for t, n, d in ((0, 'A1', 13), (13, 'F1', 13), (26, 'D2', 14), (40, 'E1', 14)):
        p.note('basse', n, t, d, .50, pan=.1, att=1.5, rel=2.5, salle=.5, gonfle=(.6, 1, .7, .9)); p.note('celli', mid(n)+(19 if n != 'F1' else 16), t+2, d-1.5, .32, pan=-.3, att=2.5, rel=3, salle=.6)
        p.note('violons_trem', mid('E5') if n != 'F1' else mid('F5'), t+3, d-4, .20, pan=.45, att=3, rel=3, salle=.8)
    for t, n in ((1, 'E5'), (8, 'B4'), (15, 'F5'), (22, 'C5'), (29, 'A4'), (36, 'D5'), (43, 'B4'), (49, 'E5')): p.note('vibra_arc' if t % 2 else 'verres', n, t, 5, .42, pan=r.uniform(-.6, .6), att=.8, rel=2.5, salle=.8)
    for t, m in ((4, 'E4:.5 E4:.5 C5:3'), (11, 'B4:1 A4:3'), (18, 'E4:.5 E4:.5 D5:3'), (25, 'C5:1 A4:3'), (32, 'E4:.5 E4:.5 F5:3'), (39, 'E5:1 D5:1 B4:3'), (46, 'A4:1 G#4:4')): p.chant('piano' if t in (11, 25, 39) else 'harpe', m, t, .50, 0, 3., pan=-.25, salle=.7)
    p.chant('clarinette', 'E4:1 F4:3 -:2 E4:4', 20, .38, 0, pan=.3, salle=.6, att=.25, rel=.6); p.chant('violon', 'A5:3 G#5:4', 45, .36, 0, pan=.35, salle=.8, att=.5, rel=1)
    for t in (6, 19, 34, 47): p.coup(GC % 'muted_mp', t, .26, 0, .6); p.coup(GC % 'muted_mp', t+.6, .15, 0, .6)
    for n in ('A3', 'C4', 'E4'): p.note('voix', n, 27, 11, .32, att=3, rel=4, salle=1., pan=r.uniform(-.6, .6), gonfle=(.5, 1, .5))
    p.fin('m_nuit', 3.8, 4000)
@recette
def m_renard():
    p = Partition(152, 112, 'renard'); r = p.r; ac = ['A']*4+['F']*2+['E']*2+['A']*4+['Bb']*2+['E']*2+['D']*2+['A']*2+['Bb']*2+['E']*2+['A']*2+['E']*2; fo = {'A': (33, (57, 60, 64)), 'F': (29, (57, 60, 65)), 'E': (28, (56, 59, 65)), 'Bb': (34, (58, 62, 65)), 'D': (38, (57, 62, 65))}
    for b, c in enumerate(ac):
        t = b*4; f, tri = fo[c]; mo = [0, 0, 12, 0, 0, 13 if c != 'E' else 8, 0, 7]
        for i, m in enumerate(mo): p.note('celli_spic', f+12+m, t+i*.5, .45, .72 if i in (0, 3, 6) else .56, pan=-.3, salle=.22); 
        for i in (0, 1.5, 3): p.note('basse_spic', f if f >= 28 else f+12, t+i, .5, .74, pan=.2, salle=.25)
        for i in range(8): p.coup('vcsl/Membranophones/Struck Membranophones/Frame Drum/HDrumL_Hand_rr*_Sum.wav', t+i*.5, (.30 if i in (0, 3, 6) else .12)*r.uniform(.8, 1.1), .3, .25)
        p.coup('vcsl/Idiophones/Struck Idiophones/Slit Drum/LogDrumHi_*_v1_rr1_Sum.wav', t+1, .13, -.5, .3); p.coup('vcsl/Idiophones/Struck Idiophones/Slit Drum/LogDrumHi_*_v1_rr1_Sum.wav', t+2.5, .17, -.5, .3)
        if b >= 4:
            for i in (0, 1.5, 3): p.note('altos_spic', tri[int(i) % 3], t+i+.5, .45, .56, pan=.4, salle=.25)
        if b % 2 == 0: p.coup(GC % 'f', t, .56, 0, .4); p.coup(TIMB % (1+b//2 % 4, 3), t+3, .28, .15, .4)
        if b % 4 == 3:
            for n in tri: p.note('trombone_stac', n-12, t+3, .5, .75, pan=-.1, salle=.4); p.note('cor_stac', n, t+3.5, .5, .72, pan=.35, salle=.45)
            p.coup(GC % 'ff', t+3, .4, 0, .4)
    for t, tr in ((15, 0), (47, 0), (79, 5)): p.chant('cor', 'E4:.5 E4:.5 C5:3 B4:1 A4:3 E4:.5 E4:.5 D5:2 C5:1 B4:3', t, .74, tr if tr < 5 else 0, 1., pan=.3, salle=.45, rel=.12)
    for t in (32, 64, 88): p.chant('violons_spic', 'A5:.5 G#5:.5 A5:.5 E5:.5 F5:.5 E5:.5 D5:.5 E5:.5 C6:.5 B5:.5 C6:.5 A5:.5 G#5:.5 F5:.5 E5:.5 G#5:.5', t, .66, 0, .9, pan=-.45, salle=.3); p.chant('clarinette', 'A5:1 E5:1 F5:1 D5:1 C6:1 A5:1 G#5:1 E5:1', t, .50, 0, .8, pan=.2, salle=.3)
    for t, n in ((24, 'E5'), (56, 'F5'), (104, 'E5')): p.note('violons_trem', n, t, 7.8, .68, pan=-.4, att=.4, rel=.2, salle=.4, gonfle=(.25, .6, 1.2)); p.note('violons_trem', mid(n)+1, t+4, 3.8, .5, pan=-.3, att=.4, rel=.2, salle=.4, gonfle=(.3, 1.2)); p.coup(CYMB % 'roll_f1', t+4, .30, .4, .3, d=4*p.b)
    p.fin('m_renard', 1.5, 4600, .85)
@recette
def m_graine():
    p = Partition(80, 80, 'graine'); r = p.r  # une pulsation de graine tous les deux temps : même battement que graine_pulse
    for b in range(16):
        t = b*5; mo = ('A3 E4 Bb4 E4 D#4' if b % 4 < 2 else 'A3 F4 B4 F4 E4').split()
        for i, n in enumerate(mo): p.note('marimba', n, t+i, 1.5, .54-.05*(i % 2), pan=-.4+.2*i, salle=.5); p.note('harpe', mid(n)+12, t+i+.5, 2, .40, pan=.4-.2*i, salle=.6) if b >= 2 else None
        if b % 2 == 0:
            for n, q in (('A1', 0), ('E2', .3)): p.note('basse' if n == 'A1' else 'celli', n, t, 10.2, .55, pan=q, att=1.2, rel=1.5, salle=.5, gonfle=(.7, 1, .7))
        if b >= 3: p.note(('verres', 'vibra_arc')[b % 2], ('E5', 'Bb4', 'F5', 'D#5')[b % 4], t+2, 5, .42, pan=r.uniform(-.7, .7), att=1, rel=2, salle=.8)
        if 4 <= b < 15:
            for n in (('E3', 'Bb3', 'E4') if b % 2 == 0 else ('F3', 'A3', 'D#4')): p.note('voix' if b < 9 else 'choeur', n, t, 5.1, .32+.006*b, pan=r.uniform(-.6, .6), att=1.2, rel=1.6, salle=.9, gonfle=(.5, 1, .5))
    for t in range(0, 80, 2): p.coup(GC % 'muted_mp', t, .30, 0, .35); p.coup(GC % 'muted_mp', t+.48, .13, 0, .35)
    p.chant('celesta', 'E5:.5 E5:.5 C6:3 -:1 B5:1 Bb5:4 E5:.5 E5:.5 D#6:3 -:1 C6:1 B5:1 Bb5:3', 24, .46, 0, 2.2, pan=.2, salle=.7); p.chant('violons_trem', 'E5:5 F5:5 E5:5 D#5:5', 50, .30, 0, pan=-.4, att=1, rel=1, salle=.8); p.chant('clarinette', 'E4:.5 E4:.5 Bb4:4 A4:1 E4:4 E4:.5 E4:.5 C5:3 B4:1 Bb4:5', 49, .52, 0, pan=.1, salle=.6, att=.08, rel=.4)
    mu = murmures(16, 'mg', 1.); w = np.array([mu, np.roll(mu, 9000)])/np.abs(mu).max(); p.son(w*np.sin(np.pi*np.linspace(0, 1, w.shape[1])), 40, .05, 0, .6); p.fin('m_graine', 3.2, 4200)
@recette
def m_film():
    p = Partition(66, 63, 'film'); r = p.r  # 0-24 : dans l'œuf ; 24-27 : la coquille cède ; 27-54 : le jour ; 54 : une ombre
    for t in range(0, 24, 3): p.coup(GC % 'muted_mp', t, .26+.004*t, 0, .4); p.coup(GC % 'muted_mp', t+.55, .14, 0, .4)
    p.note('basse', 'A1', 0, 12, .44, att=2, rel=2, salle=.5); p.note('basse', 'F1', 12, 9, .5, att=1, rel=1, salle=.5); p.note('basse', 'E1', 21, 6, .56, att=.5, rel=.6, salle=.5, gonfle=(.7, 1.2))
    for t, n in ((0, 'E5'), (6, 'B4'), (12, 'C5'), (18, 'E5')): p.note('verres', n, t, 6, .42, pan=.3, att=1.5, rel=2, salle=.8)
    p.chant('boite', 'E5:.5 E5:.5 C6:3 -:2 E5:.5 E5:.5 D6:3', 5, .48, 0, 2.2, pan=.1, salle=.7); p.chant('celli', 'E3:1 C4:2 B3:1 A3:2 E3:1 D4:2 C4:1 B3:3', 11, .52, 0, pan=-.2, salle=.5, att=.25, rel=.4)
    for i in range(18): p.note('harpe', ('A3', 'C4', 'E4', 'F4', 'A4', 'C5')[i % 6], 12+i*.5, 3, .34+.006*i, pan=-.4, salle=.5)
    for n in ('B3', 'E4', 'G#4'): p.note('altos_trem', n, 20, 7, .50, pan=.3, att=2, rel=.3, salle=.5, gonfle=(.2, .6, 1.3)); p.note('choeur', mid(n)+12, 22, 5, .46, att=2, rel=.8, salle=.9, gonfle=(.2, 1.2))
    p.note('violons_trem', 'E5', 21, 6, .5, pan=-.4, att=2, rel=.3, salle=.5, gonfle=(.2, 1.3)); p.coup('vcsl/Membranophones/Struck Membranophones/Bass Drum 2/bassdrum_cresc_med.wav', 23.5, .7, 0, .4, d=3.2); p.coup(CYMB % 'roll_f1', 24, .3, .3, .5, d=3)
    H9 = [('A2', 'C#4 E4 A4'), ('D2', 'D4 F#4 A4'), ('E2', 'D4 G#4 B4'), ('A2', 'C#4 E4 A4'), ('F#2', 'C#4 F#4 A4'), ('B2', 'D4 F#4 B4'), ('E2', 'D4 G#4 B4'), ('A2', 'C#4 E4 A4'), ('A2', 'C#4 E4 A4')]
    p.coup(GC % 'ff', 27, .30, 0, .6); p.coup(CYMB % 'hit_f1', 27, .16, .3, .6)
    for b, (ba, tri) in enumerate(H9):
        t = 27+b*3; f = max(.0, .10-.016*max(0, b-4)*1.6); p.note('basse', mid(ba)-(12 if mid(ba) > 42 else 0), t, 3.05, .52+f*.6, pan=.15, att=.12, rel=.5, salle=.4); p.note('celli', ba, t, 3.05, .50+f, pan=.2, att=.15, rel=.5, salle=.45)
        for n, q in zip(tri.split(), (-.3, .1, .35)): p.note('altos', n, t, 3.05, .44+f, pan=q, att=.2, rel=.5, salle=.5); p.note('cor', mid(n)-12 if mid(n) > 64 else n, t, 3.0, .38+f, pan=.4, att=.2, rel=.5, salle=.55) if b < 6 else None; p.note('choeur', mid(n)+(12 if mid(n) < 64 else 0), t, 3.05, .30+f, pan=-q, att=.3, rel=.8, salle=.9) if b < 7 else None
        a = [mid(ba)+12]+[mid(n) for n in tri.split()]+[mid(tri.split()[0])+12, mid(tri.split()[1])+12]
        for i, n in enumerate(a): p.note('harpe', n, t+i*.5, 3, .46, pan=-.4, salle=.45)
    M = 'E5:.5 E5:.5 C#6:2 B5:1 A5:2 E5:.5 E5:.5 D6:2 C#6:1 C#6:2 E5:.5 E5:.5 E6:2 D6:1 C#6:1 B5:1 F#5:1 B5:1 G#5:1 E5:1 A5:5'
    p.chant('violons', M, 26, .80, 0, 1.06, pan=-.3, salle=.45, att=.06, rel=.35); p.chant('flute', M, 26, .56, 0, 1., pan=.3, salle=.5, rel=.25); p.chant('violon', M, 26, .5, 0, 1.03, pan=-.1, salle=.5, att=.05, rel=.3); p.chant('glock', 'C#7:3 A6:3 B6:3 A6:3 F#6:3 B6:3 G#6:3 A6:3', 27, .42, 0, 1, pan=.5, salle=.6)
    p.chant('boite', 'E5:.5 E5:.5 C#6:3', 53, .46, 0, 2.4, pan=.1, salle=.8); p.chant('boite', 'E5:.5 E5:.5 C6:4', 57, .42, 0, 2.4, pan=.1, salle=.9); p.note('basse', 'A1', 56.5, 5, .42, att=1.2, rel=2, salle=.5); p.note('violons_trem', 'E5', 57, 4.5, .20, att=1.5, rel=2, salle=.9); p.fin('m_film', 3.0, 5200, boucle_=False)
@recette
def m_monstre():
    p = Partition(92, 78, 'monstre'); r = p.r; ha = ['A', 'A', 'Bb', 'A', 'F', 'Bb', 'E', 'E']; tri = {'A': (33, (57, 60, 64)), 'Bb': (34, (58, 62, 65)), 'F': (29, (57, 60, 65)), 'E': (28, (56, 59, 65)), 'D': (38, (57, 62, 65)), 'Eb': (39, (58, 63, 67))}
    G = ['A', 'Bb']+ha+ha+['D', 'Eb', 'D', 'E', 'A', 'Bb', 'E', 'E']
    for b, c in enumerate(G):
        t = b*3; f, tr = tri[c]; p.coup(GC % ('fff' if b % 4 == 2 else 'ff'), t, .6, 0, .4); p.coup(TIMB % (2+b % 3, 4), t+2, .42, .2, .4); p.coup(TIMB % (2+b % 3, 3), t+2.5, .36, .2, .4)
        p.coup('vsco-2-ce/VSCO 1 Percussion/drums/other/ethnic/giant/mallet/*.wav', t+1.5, .36, -.3, .35)
        for i, m in enumerate((0, 0, 12, 0, 1, 0)): p.note('celli_spic', f+12+m, t+i*.5, .5, .74 if i % 3 == 0 else .62, pan=-.3, salle=.25); p.note('basse_spic', f if f >= 28 else f+12, t+i*.5, .5, .60, pan=.25, salle=.25) if i % 2 == 0 else None
        p.note('tuba', f if f >= 29 else f+12, t, 2.9, .76, pan=.05, att=.03, rel=.2, salle=.4)
        for n, q in zip(tr, (-.5, 0, .5)):
            p.note('trombone', n-12, t, 2.9, .66, pan=q*.4, att=.03, rel=.2, salle=.4, gonfle=(1, .7, 1))
            if b >= 2: p.note('choeur', n+(12 if b >= 10 and n < 60 else 0), t, 3.05, .56, pan=q, att=.12, rel=.5, salle=.7); p.note('altos_trem', n, t, 3., .52, pan=.4, att=.05, rel=.3, salle=.4)
    M = 'E4:.5 E4:.5 C5:2 B4:1 Bb4:2 E4:.5 E4:.5 D5:2 C5:1 A4:2 E4:.5 E4:.5 F5:2 E5:1 D5:1 C5:1 Bb4:1 G#4:3 F4:1 E4:1'
    for t, l in ((5, (('cor', 0, .84, .3), ('trombone', -12, .82, -.2))), (29, (('cor', 0, .86, .3), ('trombone', -12, .84, -.2), ('violons', 12, .78, -.45), ('hautbois', 12, .5, .1)))):
        for i, tr, v, q in l: p.chant(i, M, t, v, tr, 1., pan=q, salle=.45, att=.015, rel=.14)
    for k in range(4): p.chant('violons_spic', 'A5:.5 Bb5:.5 A5:.5 G#5:.5 A5:.5 E5:.5', 54+k*3, .66, (0, 1, 0, -1)[k], .9, pan=-.45, salle=.3); p.chant('trombone_stac', 'D3:.5 D3:.5 Ab3:2', 54+k*3, .84, (0, 1, 0, 2)[k], .8, pan=-.1, salle=.4)
    p.chant('choeur', 'E5:.5 E5:.5 C6:2 B5:1 Bb5:2 E5:.5 E5:.5 F5:4', 65, .66, 0, 1., pan=0, att=.05, rel=.4, salle=.9); p.chant('cor', 'E4:.5 E4:.5 C5:2 B4:1 Bb4:2 E4:.5 E4:.5 F4:4', 65, .8, 0, 1., pan=.3, salle=.5)
    for t in (6, 30, 66): p.coup(GONG, t, .36, .1, .5)
    p.coup(CYMB % 'roll_f1', 27, .36, .4, .4, d=3*p.b); p.coup(CYMB % 'roll_f1', 75, .36, .4, .4, d=3*p.b); p.note('violons_trem', 'E5', 72, 6, .72, pan=-.4, att=.5, rel=.1, salle=.4, gonfle=(.3, 1.2)); p.fin('m_monstre', 2.2, 4200, .9, cible=-18.5)

# ---------------------------------------------------------------- interface et écran du studio
def petite(d=3.): return Partition(60, d, 'ui')
def rend(p, d, mouille=1., haut=5000): return serre((p.o+reverb(p.e, d, mouille, haut, 'ui', 0., .01, 150)[:, :p.o.shape[1]]).mean(0), -48, .002, .05)
@recette
def interface():
    b = lambda a, c, ton: fondu(extrait('bois_table', a, c, 220, 7000, 1.2, ton), .0005, .06)
    def mar(n, t=0, v=.6, d=.5): p = petite(); p.note('marimba', n, t, d, v, salle=.1); return p
    serie('ui_touche', [add(b(3.95, 4.2, 1.9)[:3500], serre(mar('E5').o.mean(0), -40, .002, .02), .8), add(b(7.68, 7.95, 1.9)[:3500], serre(mar('G5').o.mean(0), -40, .002, .02), .8)], -22)
    p = petite(); p.note('marimba', 'E5', 0, .4, .6, salle=.15); p.note('marimba', 'A4', .085, .5, .6, salle=.15); ecrit('ui_retour_1', add(b(6.35, 6.65, 1.7)[:3500], rend(p, .6), .8), -22)
    p = petite(); [p.note('marimba', n, i*.07, .6, .5+.05*i, salle=.2) for i, n in enumerate(('A4', 'E5', 'A5'))]; p.note('harpe', 'A5', .15, 1.2, .5, salle=.3); ecrit('ui_ouvre_1', add(fondu(extrait('paille', 12.2, 12.5, 900, 7000, 1., seuil=None), .05, .15), rend(p, .8), .8, .12), -22)
    p = petite(5); [(p.note('harpe', n, t, 3, .62, pan=-.2, salle=.4), p.note('glock', mid(n)+12, t+.01, 2.5, .44, pan=.2, salle=.5), p.note('celesta', n, t, 2, .5, salle=.4)) for n, t in (('E5', 0), ('E5', .17), ('C6', .34))]; ecrit('objectif_1', p.o[:, :int(4.5*SR)]*1+reverb(p.e, 2., 1., 5200, 'ui', 0.)[:, :int(4.5*SR)], -19)
    p = petite(6.5); p.coup(GONG, .5, .5, 0, .5); p.coup(GC % 'f', .5, .45, 0, .5)
    for n, q in (('A2', .2), ('E3', -.3), ('A3', .3)): p.note('celli_trem', n, 0, 4.5, .55, pan=q, att=.7, rel=2, salle=.6, gonfle=(.3, 1.2, .7, .2))
    for n, q in (('A3', -.5), ('E4', .5), ('B4', 0)): p.note('choeur', n, .1, 4.4, .5, pan=q, att=1., rel=2.2, salle=.9, gonfle=(.2, 1.1, .8, .2))
    p.note('basse', 'A1', .2, 4.5, .62, att=.4, rel=2, salle=.4); p.note('cloches', 'A4', .5, 4, .42, salle=.8); [p.note('boite', n, t, 3, .46, salle=.8) for n, t in (('E6', 2.), ('E6', 2.35), ('C7', 2.7))]; x = p.o+reverb(p.e, 3.4, 1., 3800, 'ui', 0.)[:, :p.o.shape[1]]; ecrit('chapitre_1', fondu(filt(x, 45)[:, :int(8*SR)], .01, 3.2), -17)
    # Écran du studio : une bulle ronde, une goutte qui tombe et chante, un éclat de verre.
    t = T(.22); f = 380+900*(t/.16)**1.6; s = np.sin(PI2*np.cumsum(np.minimum(f, 1900))/SR)*np.sin(np.pi*np.clip(t/.13, 0, 1))**.6*(t < .13); o = np.zeros(int(.6*SR)); pose(o, s, .0, .7); pose(o, extrait('bulles', 3.0, 3.25, 300, 6000, 0., 1.3), .02, .45); pose(o, modes(.12, [1320, 2650], [.02, .012], [1, .4], H('po')), .125, .5); ecrit('splash_pop_1', reverb(o, .5, .2, 6000, 50), -18)
    o = np.zeros(int(2.4*SR)); t = T(.12)
    for at, f0, g in ((.02, 820, 1.), (.135, 1250, .55), (.21, 1650, .25)): pose(o, np.sin(PI2*np.cumsum(f0*(1+1.1*(t/.12)**2))/SR)*np.exp(-t/.028)*(1-np.exp(-t/.0015)), at, g)
    p = petite(); p.note('verres', 'A5', .1, 1.6, .5, att=.01, rel=1.2, salle=.5); p.note('glock', 'A6', .1, 1.8, .4, salle=.5); pose(o, p.o.mean(0), 0, .9); ecrit('splash_goutte_1', reverb(o, 1.8, .4, 6000, 51), -18)
    p = petite(4); [p.note('glock', n, i*.045, 2, .30+.02*i, pan=-.7+i*.17, salle=.6) for i, n in enumerate(('A5', 'C#6', 'E6', 'A6', 'B6', 'C#7', 'E7', 'A7'))]; [p.note('verres', n, .05, 1.8, .36, att=.3, rel=1.4, salle=.7, pan=q) for n, q in (('E5', -.5), ('A5', .5))]; ecrit('splash_reflet_1', p.o[:, :int(4*SR)]+reverb(p.e, 2.2, 1., 8000, 'ui', 0.)[:, :int(4*SR)], -20)
def add(a, b, g=1., h=1.): o = np.zeros(max(len(a), len(b))); o[:len(a)] += a/np.abs(a).max()*h; o[:len(b)] += b/np.abs(b).max()*g; return o

def lance(n):
    import traceback
    try: RECETTES[n]()
    except Exception: raise RuntimeError(traceback.format_exc())

if __name__ == '__main__':
    motif = sys.argv[2] if len(sys.argv) > 2 else ''; l = [f for n, f in RECETTES.items() if re.search(motif, n)]
    with ProcessPoolExecutor(4) as p:
        for f, a in [(f.__name__, p.submit(lance, f.__name__)) for f in l]:
            try: a.result(); print('fait', f, flush=True)
            except Exception as x: print('ÉCHEC', f, x, flush=True)
