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

# ================================================================ DEUXIÈME LOT : du fermier à l'œuf de l'univers
def ecrit3(nom, x, cible=-18., **o):
    # Une aspiration ou un avion naissent de rien : on coupe ce qui ne s'entend pas encore, pour que le son réponde au geste.
    x = np.atleast_2d(x); a = np.abs(x).max(0); k = np.nonzero(a > a.max()*.02)[0][0]
    if k > .035*SR: x = fondu(x[:, k-int(.012*SR):], .012, 0)
    ecrit(nom, x, cible, 3.5 if x.shape[-1] < 2.5*SR else 2, **o)  # les longs fracas se passent d'un débit élevé
def serie3(nom, l, cible, **o): [ecrit3('%s_%d' % (nom, i+1), x, cible, **o) for i, x in enumerate(l)]
def piste(d): return np.zeros(int(d*SR))
def clair(x, mini=-6.5):
    """Un téléphone ne rend rien sous 200 Hz : on retient le grave jusqu'à ce que le médium pèse au moins « mini » dB du total."""
    b = filt(x, None, 190, 2); m = x-b; k = (filt(m, 250, 5000)**2).sum(); eb, em = (b**2).sum(), (m**2).sum(); c = db(mini)**2; g = np.sqrt(max(.02, k/c-em)/(eb+1e-12)); return b*min(1, g)+m
def norme(x): return x/(np.abs(x).max()+1e-9)
def sature(x, k): return sale(norme(x), k)  # toujours ramené à 1 d'abord : sinon tout s'aplatit et le choc disparaît
def brut(k, a, b, bas=30, haut=None, ton=1., net=0., bords=(.004, .05)):
    """Un passage tel quel, sans porte ni resserrage : pour les matières continues."""
    x = lit(k, a, b); x = filt(x, bas, haut, 2)
    if net: x = debruite(x, net, .06)
    return norme(fondu(tord(x, ton) if ton != 1 else x, *bords))
def choc(k, t0, d, tau, ton=1., bas=28, haut=None, reste=.12):
    """Détonation ou choc calé sur son attaque exacte. Les vieilles bandes sont tassées : on leur rend une chute (tau, plus un reste qui roule)."""
    x = filt(lit(k, max(0, t0-.3), t0+d+.5), bas, haut, 2); e = env(x, 3); i = np.nonzero(e > e.max()*.35)[0][0]; x = tord(x[max(0, i-int(.004*SR)):], ton); x = x[:int(d/ton*SR)]; t = np.arange(len(x))/SR
    return norme(fondu(x*(np.exp(-t/tau)*(1-reste)+reste*np.exp(-t/(tau*5))), .0015, min(1., d*.3)))
def forme(x, *p):
    """Enveloppe par points (temps, gain)."""
    return x*np.interp(np.arange(x.shape[-1])/SR, [a for a, _ in p], [b for _, b in p])
def masse(d, f0, f1, tau, chute=.06, k=2.4, r=None):
    """Le poids d'un choc : une fréquence qui tombe, assez salie pour s'entendre sur un petit haut-parleur."""
    t = T(d); f = f1+(f0-f1)*np.exp(-t/chute); s = np.sin(PI2*np.cumsum(f)/SR)*np.exp(-t/tau)*(1-np.exp(-t/.002)); s = sale(s*1.3, k)
    if r is not None: s = s+filt(r.standard_normal(len(t)), 90, 420)*np.exp(-t/(tau*.5))*.5
    return fondu(s, .0005, d*.3)
def deja(nom):
    """Reprend un son déjà fabriqué : les échos du premier chapitre viennent des mêmes fichiers."""
    x, sr = sf.read(os.path.join(ICI, '..', 'son', nom+'.ogg'), always_2d=True); return norme(x.mean(1))
def rue(x, d=2.4, m=.24, haut=2600, g=1.):
    """Entre des façades : trois renvois nets, puis la queue de la ville."""
    y = np.concatenate([x, np.zeros(int(.9*SR))]); e = filt(x, 160, 2200)
    for t, a in ((.083, .20), (.19, .15), (.37, .12), (.71, .07)): pose(y, e, t*g, a)
    return reverb(y, d, m, haut, 'rue').mean(0)
def corps(x, clair=.16, d=.8, m=.22, g=2.2):
    """Entendu du dedans de la poule : l'air manque, la chair porte. Résonances du coffre, aigus réduits à un fil par l'os."""
    y = filt(x, 26, 640, 2); z = .55*y
    for f, a in ((58, .6), (112, .8), (196, .8), (318, .9), (505, .85), (790, .5)): z = z+a*filt(y, f*.88, f*1.13, 1)
    z = sale(z/(np.abs(z).max()+1e-9)*1.1, g)+clair*filt(x, 850, 4200)/(np.abs(x).max()+1e-9)
    return reverb(z, d, m, 950, 'corps', bas=45)
def os_craquent(r, d, n, ton=.8, w=None):
    o = piste(d+.8); s = [('os_celeri', 2.2, 2.7), ('os_celeri', 6.3, 6.9), ('os_celeri', 9.7, 10.1), ('os_batons', 2.0, 2.4), ('os_batons', 4.95, 5.4), ('bois_branche', 1.1, 1.4), ('bois_branche', 4.8, 5.1), ('os_crac', 7.9, 8.6), ('os_cou', 0, .3)]
    for k in range(n): t = d*k/n+r.uniform(0, d/n); pose(o, extrait(*s[r.integers(len(s))], 110, None, 1., ton*r.uniform(.75, 1.25)), t, r.uniform(.3, 1)*(np.interp(t/d, *w) if w else 1))
    return o
def pluie(o, sons, r, t0, etal, n, g=(.05, .5), ton=(.8, 1.4), d=.12):
    """Débris qui s'espacent : des éclats tirés au sort, de plus en plus rares et faibles."""
    for k in range(n):
        x = sons[r.integers(len(sons))]; a = r.integers(max(1, len(x)-int(d*SR))); y = tord(x[a:a+int(d*SR*r.uniform(.4, 1))], r.uniform(*ton)); u = r.exponential(etal); pose(o, fondu(norme(y), .0008, .04), t0+u, r.uniform(*g)*np.exp(-u/etal/2.2))
    return o
def st(S, x, t, pan=0., g=1.):
    a = (pan+1)*np.pi/4; return pose(S, np.array([x*np.cos(a), x*np.sin(a)])*1.41 if x.ndim == 1 else x, t, g)

# ---------------------------------------------------------------- le fermier
@recette
def fermier():
    e = extrait; l = []
    for i, (a, b) in enumerate(((5.1, 5.9), (6.9, 7.75), (8.7, 9.65))):  # le verre fin éclate, le filament claque, les éclats retombent
        r = H(('lampe', i)); o = piste(1.7); pose(o, e('ampoule', a, b, 260, None, 1.1, 1.05-.05*i), .0, 1.); pose(o, e('globe_verre', (1.2, 3.2, 1.2)[i], (1.95, 4.0, 1.95)[i], 500, None, 1.1, .93+.07*i), .018, .45); pose(o, masse(.12, 260, 120, .02), 0, .35)
        pluie(o, [e('verre_petit', t, t+.4, 1500, None, 0) for t in (3.3, 11.2, 34.6)], r, .16, .24, 16, (.04, .3), (1., 1.7), .1); l.append(dehors(o, .8, .1, 5000))
    serie3('lampe_casse', l, -16.5)
    l = []
    for i, v in enumerate((((2.1, 2.95, 0), (2.9, 3.4, .95), (3.45, 3.95, 1.45), (4.85, 5.35, 2.1)), ((5.35, 5.95, 0), (6.0, 6.7, .62), (6.8, 7.35, 1.45), (7.5, 8.2, 2.05)))):
        o = piste(3.2); [pose(o, fondu(e('homme_peur', a, b, 220, 6500, 1.5, .97, seuil=None), .05, .12), t, .8) for a, b, t in v]; pose(o, fondu(e('homme_respire', 1.7+i*3.4, 2.6+i*3.4, 300, 6000, 1.4, seuil=None), .1, .2), 2.35, .35); l.append(serre(o, -40, .01, .15))
    serie3('homme_souffle', l, -20)
    l = []
    for i in range(2):  # trois syllabes brouillées dont la dernière monte : on entend la question, jamais les mots
        r = H(('appel', i)); x = filt(lit('homme_lit', 60+i*70, 110+i*70), 80, None); v = env(x, 25); s = np.percentile(v, 60); b = np.nonzero(np.diff((v > s*.8).astype(int)))[0]
        y = [x[max(0, a-500):c+500] for a, c in zip(b[:-1], b[1:]) if v[(a+c)//2] > s*.8 and .12 < (c-a)/SR < .34]; y = [y[k] for k in r.permutation(len(y))[:4]]; o = piste(2.6); t = .02
        for k, z in enumerate(y): z = norme(z); z = glisse(z, .92, .9) if k < 3 else glisse(etire(z, 1.7), .92, 1.32); pose(o, fondu(z, .015, .06), t, (.7, .8, .75, 1.)[k]); t += len(z)/SR*.86+(.1 if k == 1 and i else 0)
        f, u, Z = stft(o, SR, nperseg=1024, noverlap=768); M = gaussian_filter(np.abs(Z), (2.4, 2.4)); y = istft(M*np.exp(1j*np.angle(Z)), SR, nperseg=1024, noverlap=768)[1]
        l.append(serre(dehors(cloche(filt(y, 140, 1500, 2), 480, 4), 1.5, .22, 1600), -42, .005, .2))
    serie3('homme_appel', l, -18.5)
    o = piste(.9); pose(o, e('arme_charge', 14.65, 14.95, 250, None, 1.), .0, .45); pose(o, e('arme_vide', 1.5, 1.85, 180, None, 1.), .24, 1.); pose(o, masse(.08, 300, 160, .012), .24, .25); ecrit3('fusil_clic_1', dehors(o, .7, .1, 4000), -20)
    o = piste(1.9); x = e('corps_terre', 4.6, 5.6, 45, 1500, 1.2, .82); pose(o, x, .0, 1.); pose(o, e('corps_sac', 9.3, 10.1, 40, 900, 1., .62), .03, .8); pose(o, masse(.5, 88, 44, .11), .035, .8); pose(o, e('corps_terre', 10.9, 11.7, 90, 1300, 1.2, .9), .42, .3); pose(o, fondu(e('paille', 12, 13.2, 300, 2200, 1., .8, seuil=None), .05, .7), .06, .16)
    ecrit3('chute_corps_1', dehors(filt(o, None, 1100, 1), .8, .14, 900), -17)
    o = piste(2.4); r = H('lt'); pose(o, e('plateau_tole', 3.45, 5.1, 220, 7000, 1.1, .92), 0, .8); pose(o, e('seau_2', 3.1, 4.0, 150, None, 1.2, 1.2), .0, .5); pose(o, e('globe_verre', 3.2, 4.0, 400, None, 1.1), .03, .7); pose(o, masse(.15, 210, 110, .03), 0, .5)
    for t, g in ((.52, .4), (.83, .26), (1.06, .16), (1.2, .1)): pose(o, e('lanterne_2', 1.9+t, 2.2+t, 500, None, 1., 1.5, seuil=None), t, g); pose(o, modes(.3, [1240, 2150, 3380, 5020], [.09, .07, .05, .03], [1, 1, .6, .4], r), t, g*.5)
    pose(o, fondu(brut('lance_flammes', .7, 2.2, 200, 3000, 1.3), .05, .7), .35, .16); ecrit3('lanterne_tombe_1', dehors(o, .9, .1, 5000), -17)
    o = piste(2.); r = H('carreau'); pose(o, e('vitre_1', 4.45, 6.0, 200, None, 1.1), 0, 1.); pose(o, masse(.12, 240, 120, .02), 0, .4); pluie(o, [e('verre_petit', t, t+.5, 1200, None, 0) for t in (3.3, 19.7, 34.6, 43.4)], r, .3, .3, 14, (.04, .25), (.9, 1.5)); ecrit3('carreau_1', dehors(o, .8, .1, 5000), -16.5)
    l = []
    for i in range(2):  # la gerbe tape dans la plume comme dans un édredon ; deux plombs seulement repartent en sifflant
        r = H(('plomb', i)); o = piste(1.5); s = e('corps_sac', 6.4+4.2*i, 7.2+4.2*i, 60, 1600, 1., .95); pose(o, s, .0, .7); pl = [e('aile_5', a, a+.3, 300, 7000, 1., seuil=None) for a in (7.8, 8.5, 5.05)]; tk = [e('corps_terre', a, a+.12, 200, 3000, 0, 1.6) for a in (4.65, 8.05, 10.95)]
        for k in range(17): t = abs(r.normal(0, .045)); pose(o, fondu(tord(tk[k % 3], r.uniform(.9, 1.5)), .0006, .03), t, r.uniform(.15, .6)); pose(o, fane(tord(pl[k % 3], r.uniform(.8, 1.3)), .05), t, r.uniform(.05, .22))
        pose(o, e('ricochet_1', (5.2, 8.2)[i], (6.2, 8.85)[i], 700, 6500, 1.4, (1.18, 1.05)[i]), .035, .38); pose(o, e('ricochet_1', (9.6, 1.8)[i], (10.5, 2.8)[i], 900, 6500, 1.4, 1.35), .11, .16); pose(o, brut('aile_6', .3, 1.2, 900, 8000, .8, 1.), .08, .14); l.append(dehors(o, 1.2, .12, 4500))
    serie3('plomb', l, -16)

    # La paille qui cède sous un poids : froissement plein, puis quelques brins qui se redressent.
    l = []
    for i in range(2): o = piste(1.5); pose(o, forme(e('paille', 12+8*i, 12.9+8*i, 250, 9000, 1., .85, seuil=None), (0, 0), (.05, 1), (.35, .5), (1.05, 0)), 0, 1.); pose(o, forme(e('paille', 5+i, 5.7+i, 700, 9000, 1., seuil=None), (0, 0), (.1, 1), (.7, 0)), .5, .3); pose(o, e('corps_sac', 6.4+1.3*i, 6.8+1.3*i, 60, 700, 1., .9), 0, .3); l.append(dehors(o, .6, .08))
    serie3('paille', l, -20)

# ---------------------------------------------------------------- le vol
def battue(r, i, ampleur=1., t2=.52):
    """Un battement : l'aile prend l'air, le jette vers le bas, revient en bruissant."""
    o = piste(1.7); a = (4.95, 3.75, 8.45, 4.5, 7.0)[i % 5]; v = brut('air_coups_1', 11.4+i*.9, 12.6+i*.9, 70, 1500, .62); v = forme(v, (0, .0), (.16, .35), (.27, 1.), (.36, .55), (.62, .12), (1.2, 0)); pose(o, v, 0, .95)
    c = tord(extrait('toile_claque', (2.05, 6.95, 11.55, 14.65, 28.45)[i % 5], (2.6, 7.4, 11.95, 15.15, 28.9)[i % 5], 45, 5000, 0, seuil=None), .5); k = np.argmax(env(c, 8))/SR; pose(o, c, .27-k, .75)
    pose(o, tord(extrait('aile_5', a, a+.5, 90, 6500, 1.1, seuil=None), .58), .2, .6); s = masse(.7, 66*ampleur**-.3, 33*ampleur**-.3, .15, .09, 2.8); pose(o, s, .245, .8*ampleur); p = brut('drapeau', 8.6+i*3, 9.2+i*3, 250, 5000, .7); pose(o, forme(p, (0, .1), (.2, 1), (.8, 0)), t2, .3); return o
@recette
def vol():
    e = extrait; l = [clair(fondu(serre(dehors(battue(H(('ga', i)), i, 1.15), 1.1, .1, 2600), -40, .002, .1), .015, .15), -6) for i in range(5)]; serie3('grande_aile', l, -15.5, serrage=6)
    r = H('dec'); o = piste(4.2); pose(o, e('terre_lutte', 9.6, 10.6, 120, 5000, 1., .8, seuil=None), .0, .4); pose(o, e('corps_sac', 9.3, 10.0, 40, 1200, 1., .7), .16, .7)
    for k, t in enumerate((.12, .62, 1.05, 1.44, 1.80)): pose(o, battue(r, k, 1.1-.05*k, .4), t, (1., .95, .85, .7, .55)[k])
    g = brut('vent_rafale', 20, 24.5, 160, 3500); pose(o, forme(g, (0, 0), (.4, .1), (1.6, .8), (2.4, 1), (4.4, 0)), .1, .55); pose(o, e('terre_tombe', 6, 7.2, 500, None, 1., seuil=None), .3, .14); ecrit3('decolle_1', clair(dehors(o, 1.3, .12, 3000), -6), -14.5, serrage=6)
    o1 = piste(1.3); pose(o1, tord(e('aile_4', .45, 1.3, 110, 7500, 1.2, .82, seuil=None), 1.05), 0, .7); [pose(o1, e('pas_terre', a, a+.4, 55, 5000, 1.2, .95), t, g) for a, t, g in ((.75, .36, .8), (1.45, .47, .6))]; pose(o1, e('terre_pelle', .05, .22, 250, 7000, 1., .8), .5, .35); pose(o1, e('paille', 5, 5.6, 500, 7000, 1., seuil=None), .4, .16)
    r = H('att2'); o2 = piste(3.); pose(o2, battue(r, 1, 1.1), 0, .7); pose(o2, battue(r, 3, 1.1, .4), .42, .6); pose(o2, e('corps_terre', 8.0, 9.1, 40, 3500, 1.1, .62), .78, 1.); pose(o2, masse(.7, 80, 36, .16), .79, .9); pose(o2, e('corps_terre', 10.9, 11.8, 40, 3500, 1.1, .7), .98, .7); pose(o2, tord(e('terre_pelle', 1.28, 1.48, 150, 6000, 1.), .45), 1.02, .5); pluie(o2, [e('terre_tombe', a, a+.6, 400, None, 1., seuil=None) for a in (6, 9, 14)], r, .95, .35, 26, (.05, .28))
    r = H('att3'); o3 = piste(6.); pose(o3, forme(brut('vent_rafale', 40, 42, 120, 3000), (0, .0), (.9, 1), (1.1, .2), (2, 0)), 0, .5); pose(o3, battue(r, 0, 1.3), .15, .8)
    for t, g, k in ((.95, 1., .5), (1.32, .8, .56)): pose(o3, choc('explose_9', 3.0, 3, .3, .75, 28, 3500), t, .7*g); pose(o3, masse(1.3, 62, 27, .32, .09), t, 1.*g); pose(o3, e('pierre_lourde', .2, 1.0, 40, None, 1., k), t, .7*g); pose(o3, fane(e('corps_sac', 9.3, 9.85, 30, 1500, 1., .4), .3), t+.01, .7*g)
    pose(o3, forme(brut('eboulis_leger', 8, 12, 300, None, .8), (0, .2), (.2, 1), (1.4, .4), (4.5, 0)), 1.0, .4); pose(o3, forme(brut('briques', 4.3, 7.6, 120, None, .7), (0, 1), (2., .5), (4.4, 0)), 1.3, .35); ecrit3('atterrit_1', dehors(o1, .8, .1), -18); ecrit3('atterrit_2', clair(dehors(o2, 1.2, .12, 3000)), -14.5, serrage=6); ecrit3('atterrit_3', clair(rue(o3, 2.6, .2)), -12.5, serrage=7)
    l = []
    for i, v in enumerate(((('oies_1', 164.5, 171.5, .9), ('oies_3', 10.2, 16.8, .5)), (('o_1856170', 6.2, 13.4, .8), ('oies_1', 176, 183, .35)), (('oies_1', 184, 191, .55), ('o_859329', 26.5, 33.6, .5), ('o_1856170', 14.9, 21.8, .7)))):
        o = piste(7.6)
        for k, a, b, g in v: x = debruite(filt(lit(k, a, b), 480, 6500, 3), 1.5, .08); pose(o, norme(x), .1, g)
        w = np.interp(np.arange(len(o))/SR, [0, 1.4, 4, 7.4], [.12, .8, 1, 0]); l.append(dehors(fondu(o*w, .4, 1.5), 2.4, .2, 3200, 5))
    serie3('oies', l, -20)
    l = []
    for i in range(2): o = piste(1.8); g = brut('vent_rafale', 60+i*20, 62+i*20, 120, 4500); pose(o, forme(g, (0, 0), (.28, 1), (.6, .35), (1.7, 0)), 0, .7); pose(o, e('drapeau', (16.55, 12.7)[i], (17.1, 13.2)[i], 90, 6000, 1.1, .74, seuil=None), .2, 1.); pose(o, e('drapeau', (6.7, 9.9)[i], (7.1, 10.8)[i], 120, 6000, 1.1, .85, seuil=None), .52, .5); pose(o, masse(.3, 90, 50, .06), .27, .4); l.append(clair(dehors(o, 1., .08), -5))
    serie3('claque_vent', l, -17)

# ---------------------------------------------------------------- la ville
@recette
def ville_gens():
    e = extrait; l = []
    F = (((('foule_panique_1', 19.0, 22.0), 1., 0), (('foule_reagit', 27, 32), .5, 0)), ((('foule_panique_1', 32.3, 37), 1., 0), (('foule_femmes', 5.5, 10), .25, .3)), ((('foule_panique_1', 57.0, 62.), .9, 0), (('foule_horreur', 2., 6.5), .6, .1)), ((('foule_panique_2', 1.7, 6.2), .7, 0), (('foule_panique_1', 48.3, 53.), .8, .2)))
    for i, v in enumerate(F):
        o = piste(5.6)
        for (k, a, b), g, t in v: x = brut(k, a, b, 260, 3600, 1., 0, (.12, .9)); pose(o, x, t, g)
        o = forme(o, (0, .5), (.35, 1), (2.8, .85), (5.2, 0)); l.append(rue(cloche(o, 2600, -5, .8), 3., .42, 2200))
    serie3('foule_cri', l, -18)
    cri = lambda k, a, b, ton=1., pb=3300: cloche(e(k, a, b, 200, pb, 1.2, ton, seuil=-30), 1500, -3, 1.)
    serie3('cri_homme', [rue(cri('cri_h_1', .05, 3.45, .96), 2.2, .26), rue(cri('cri_h_3', 0, 1.75), 2.2, .26), rue(fondu(cri('hommes_crient', 6.0, 7.2, 1.03), .01, .15), 2.2, .3)], -18.5)
    serie3('cri_femme', [rue(cri('cri_f_2', 14.85, 16.1), 2.4, .28), rue(cri('cri_f_1', 35.9, 39.3, .92), 2.4, .3), rue(cri('cri_f_2', 6.45, 8.2, .97), 2.4, .3)], -19)
    k = lambda n, a, b, t=1.: e(n, a, b, 180, 5500, 1.2, t, seuil=-30); o = piste(2.); pose(o, k('klaxon_2', 2.15, 3.25), 0, 1.); o3 = piste(4.2); pose(o3, k('klaxon_3', 15.95, 19.75), 0, 1.)
    serie3('klaxon', [rue(k('klaxon_1', 2.45, 3.75), 1.8, .16), rue(o, 1.8, .16), rue(o3, 1.8, .18)], -17.5)
    l = []
    for i in range(3):  # la caisse plie, les vitres sautent, la tôle gémit encore un peu
        r = H(('auto', i)); o = piste(3.6); x = (('tole_1', .3, 3.4), ('tole_2', .3, 2.45), ('tole_5', 7.2, 10.6))[i]; pose(o, fondu(e(*x, 60, None, 0, (.92, .9, .85)[i], seuil=None), .002, .8), .0, 1.); pose(o, masse(.5, 110, 48, .11), .01, .7); pose(o, e('tole_6', (0., 2.2, 4.4)[i]+.3, (2., 4.1, 6.3)[i], 90, None, 0, .8, seuil=None)*.8, .06, .5)
        g = glisse(brut('tole_crie', (8.2, 20.5, 33.0)[i], (9.8, 22.1, 34.6)[i], 300, 5000), .75, .42); pose(o, forme(g, (0, 0), (.3, 1), (1.6, .5), (3, 0)), .35, .28); pose(o, e('vitre_5', (1.4, 3.6, 5.8)[i], (3., 5.2, 7.4)[i], 900, None, 1.), .05, .35); pluie(o, [e('tuyaux', a, a+.8, 300, None, 1.) for a in (1.5, 6., 14.5)], r, .7, .45, 7, (.05, .25), (.8, 1.4), .3); l.append(rue(sature(o, 1.4), 1.8, .15))
    serie3('voiture_froisse', l, -14, serrage=6)
    l = []; V = ((('vitre_3', 8.05, 9.7), ('vitre_1', .7, 2.4)), (('vitre_4', .6, 3.6), ('vitre_2', 9.4, 11.7)), (('vitre_4', 7.1, 10.4), ('vitre_1', 4.5, 6.)), (('verre_grand', 5.4, 7.9), ('vitre_3', 12.55, 13.8)))
    for i, v in enumerate(V):  # une façade entière : le coup, la nappe qui descend, l'averse sur le trottoir
        r = H(('vit', i)); o = piste(4.6); pose(o, e(*v[0], 220, None, 1.), 0, 1.); pose(o, e(*v[1], 200, None, 1., .9), .09, .6); pose(o, masse(.2, 170, 80, .04), 0, .4); ec = [e('verre_petit', t, t+.7, 1000, None, 0) for t in (3.3, 6.4, 11.2, 19.7, 34.6, 48.3)]; pluie(o, ec, r, .45, .55, 46, (.04, .38), (.7, 1.5), .16); l.append(rue(o, 2., .15, 5000))
    serie3('vitres', l, -15.5)
@recette
def ville_pierre():
    e = extrait; l = []
    for i in range(3):  # le mur parle avant de céder : la fissure court, puis un filet de gravats
        r = H(('mur', i)); o = piste(3.); t = 0
        for k in range(6+i): x = e(*(('beton', 13.1, 13.5), ('pierre_lourde', .2, .6), ('beton', 28., 28.4), ('bois_long', 21.2, 21.7), ('pierre_lourde', 6.7, 7.1))[(k+i) % 5], 110, None, 1., r.uniform(.6, 1.)); pose(o, fondu(x[:int(.35*SR)], .0008, .12), t, 1. if k == 0 else r.uniform(.3, .8)); t += r.uniform(.05, .3)
        g = brut('glace_2', 1.2+i*1.6, 2.4+i*1.6, 200, None, .45); pose(o, forme(g, (0, .2), (.5, 1), (2.4, 0)), .1, .4); pose(o, forme(brut('porte_geante', 23.5+i*4, 25.5+i*4, 60, 2500, .55), (0, 0), (.6, 1), (2.8, 0)), 0, .45); pose(o, masse(.5, 90, 42, .1), .0, .6); pose(o, forme(brut('briques', 13.2, 14.9, 200, None, .9), (0, 0), (.4, 1), (1.8, 0)), .9, .3); l.append(rue(o, 1.8, .15))
    serie3('mur_craque', l, -16)
    l = []
    for i in range(3): r = H(('grav', i)); o = piste(3.6); pose(o, fondu(brut(*(('briques', 4.3, 7.5), ('beton', 23.9, 27.1), ('briques', 13.2, 16.3))[i], 80, None, .85, .8), .01, 1.4), 0, 1.); pose(o, forme(brut('eboulis_leger', 6+i*7, 9.2+i*7, 400, None, .9), (0, .4), (.3, 1), (3.3, 0)), .05, .5); pluie(o, [e('beton', a, a+.6, 200, None, 1.) for a in (4.2, 11.1, 15.8)], r, .6, .7, 9, (.1, .45), (.9, 1.5), .2); l.append(rue(o, 1.6, .13, 3500))
    serie3('gravats', l, -17)
    S = ((60.7, 71.5, 8.6), (85.2, 97., 10.4), (150.4, 160.6, 9.4), (175., 185.6, 11.6)); l = []
    for i, (a, b, D) in enumerate(S):
        r = H(('imm', i)); o = piste(D+2.5); c = 2.3+.35*i  # c : l'instant où tout part
        # Il tient encore : un étage lâche, les poutres et la ferraille geignent.
        pose(o, e('beton', (13.1, 27.6, 8.7, 15.8)[i], (14.3, 28.6, 10.1, 16.8)[i], 45, None, 1., .55), 0, .55); pose(o, masse(.9, 74, 36, .2, r=r), 0, .5); pose(o, forme(glisse(brut('tole_grince', 2.4, 5.6, 120, 4000), .5, .3), (0, 0), (.8, 1), (c, .8), (c+1.2, 0)), .2, .34); pose(o, forme(brut('porte_geante', 24+i*5, 27+i*5, 40, 3000, .5), (0, .2), (c-.3, 1), (c+1.5, 0)), .15, .55)
        pose(o, forme(brut('bois_long', 31.9, 35., 150, None, .6), (0, 0), (1.2, .7), (c, 1), (c+.8, 0)), .5, .3)
        # Les étages s'empilent, de plus en plus vite.
        t = c-.55; pas = .52; pl = [('pierre_lourde', .2, 1.), ('pierre_lourde', 4.5, 5.2), ('beton', 4.2, 5.4), ('beton', 7.3, 8.2), ('pierre_lourde', 6.7, 7.6), ('beton', 11.1, 11.9)]
        for k in range(9): x = e(*pl[(k+i) % 6], 40, None, 1., r.uniform(.42, .56)); pose(o, x, t, .42+.05*k); pose(o, masse(.7, r.uniform(70, 88), 34, .13), t, .4+.04*k); t += pas; pas = max(.13, pas*.76)
        # La chute : prise réelle d'immeuble, séisme dessous, souffle de poussière devant.
        x = brut(*(('immeuble_1', a, b)), 40, None, .86, 0, (.25, 2.5)); pose(o, forme(x, (0, .3), (.9, 1), (3.5, 1), (len(x)/SR, .0)), c, 1.); q = brut('explose_1', .35, 11, 26, 900, .8); pose(o, forme(q, (0, 1), (2.5, .9), (5, .5), (D-c+1, 0)), c+.45, 1.05); q = brut('volcan_1', (2.15, 9.6, 16.5, 2.15)[i], (6.4, 14., 21., 6.4)[i], 60, 5000, .82); pose(o, fondu(q, .12, 1.5), c+.8, .5)
        pose(o, forme(brut('seisme_1', 1, 12, 26, 500, .9), (0, 0), (c+1, 1), (D-2, .5), (D+.8, 0)), 0, .5); pose(o, fondu(e('vitre_4' if i % 2 else 'verre_grand', (0, .7, 1.2, 7.1)[i], (4.6, 5.7, 7.6, 12.)[i], 1300, None, 0, (.9, .8, .72, .85)[i], seuil=None), .3, 2), c+.25+.3*i, .22); pose(o, fondu(e('tole_6', i*1.6, i*1.6+6, 80, None, 0, .7, seuil=None), .3, 2.), c+1.1, .3); pose(o, forme(brut('eboulis_leger', 6+i*4, 18+i*4, 1500, None, .9), (0, 0), (.5, .5), (2.2, 1), (5, .6), (9, 0)), c, .42)
        # Il ne reste que des gravats, un dernier bloc, du verre.
        pose(o, forme(brut('eboulis_leger', 5.5+i*3, 13.+i*3, 250, None, .85), (0, 0), (2.4, .8), (4.6, .7), (8.5, 0)), c+1.2, .42); pose(o, e('pierre_lourde', 8.3, 9.2, 40, None, 1., .62), D-2.1, .36); pose(o, masse(.5, 75, 40, .1), D-2.1, .3); pluie(o, [e('beton', u, u+.7, 180, None, 1.) for u in (4.2, 17.8, 23.9)]+[e('verre_petit', 34.6, 35.2, 900, None, 0)], r, D-2.6, .9, 14, (.05, .22), (.8, 1.3), .25)
        l.append(clair(rue(fondu(sature(o, 1.7), .002, 1.6), 3.2, .2, 2400), -6))
    serie3('immeuble_tombe', l, -12, serrage=8)
    # La cloche : deux volées justes, le joug casse, elle tombe en tournant, se fend sur le parvis et ne sonne plus que fêlée.
    r = H('cloche'); o = piste(9.5); b = e('grosse_cloche_1', 59.2, 65.4, 90, 6500, 1.1, .74, seuil=None); b2 = e('grosse_cloche_1', 12.75, 18.5, 90, 6500, 1.1, .70, seuil=None); pose(o, fondu(b, .001, 1.), 0, .75); pose(o, b2[:int(2.6*SR)]*np.linspace(1, .5, int(2.6*SR)), 1.25, .7); pose(o, e('bois_branche', 1.1, 1.4, 70, None, 1., .5), 2.05, .7); pose(o, brut('tole_grince', .3, 1.7, 100, None, .7), 1.9, .3)
    for t, g, u in ((2.55, .8, .73), (2.86, .55, .76), (3.4, .85, .69)): y = e('grosse_cloche_1', 24., 27., 90, 6500, 1.1, u, seuil=None); n = np.arange(len(y)); y = np.interp(n+np.sin(PI2*2.3*n/SR)*90*np.minimum(1, n/SR), n, y); pose(o, fondu(y, .001, .8), t, g)
    t = 4.55; f = e('grosse_cloche_1', 48., 51.2, 60, 5000, 1.1, .6, seuil=None); f = sale(f*(1+.6*np.sign(np.sin(PI2*47*np.arange(len(f))/SR))*np.exp(-np.arange(len(f))/SR/.9)), 2.5); pose(o, fondu(f, .0005, 1.5), t, 1.); pose(o, choc('explose_2', .1, 3.2, .4, .7, 28, 3500), t, .8); pose(o, masse(1.2, 80, 34, .26), t, .9); pose(o, e('pierre_lourde', .2, 1., 40, None, 1., .5), t, .7); pose(o, fondu(f, .001, .8)[:int(1.4*SR)], t+.72, .4); pose(o, fondu(f, .001, .6)[:int(1.*SR)], t+1.15, .2); pose(o, forme(brut('briques', 4.3, 7.6, 90, None, .8), (0, 1), (1.5, .6), (4, 0)), t+.05, .45)
    ecrit3('cloche_folle_1', rue(o, 3.4, .22, 2600), -14.5, serrage=6)
    o = piste(4.6); x = debruite(filt(lit('train_3', 10.4, 13.9), 350, 5500, 3), 1.6, .06); pose(o, fondu(norme(x), .02, .4), 0, 1.); pose(o, forme(brut('train_1', 22, 26, 250, 4000), (0, .2), (1, .5), (4, 0)), 0, .16); ecrit3('train_siffle_1', rue(o, 3.4, .4, 2400), -19)
    l = []
    for i in range(4):  # la patte : le sol encaisse, l'asphalte éclate, les griffes se plantent, tout ce qui est debout tinte
        r = H(('pas', i)); o = piste(3.6); pose(o, masse(1.5, 74, (29, 31, 27, 30)[i], .34, .07, 2.8, r), .004, 1.); pose(o, choc(*(('explose_9', 3.0), ('explose_2', .1), ('explose_4', 28.6), ('explose_9', 24.5))[i], 2.6, .3, (.72, .8, .66, .76)[i], 28, 3200, .1), 0, .9); pose(o, fane(e('corps_sac', (9.3, 7.7, 10.6, 6.4)[i], (9.3, 7.7, 10.6, 6.4)[i]+.55, 28, 1800, 1., .38), .3), 0, .6); pose(o, e('beton', (13.1, 4.2, 15.8, 28.)[i], (14.3, 5.4, 16.8, 28.9)[i], 80, None, 1., .66), .012, .6)
        for k in range(3): pose(o, tord(e('terre_pelle', (.05, 1.28, 2.87)[k], (.22, 1.48, 3.02)[k], 200, 6000, 1.), .42), .05+.03*k, .24)
        pose(o, forme(brut('eboulis_leger', 7+i*5, 10+i*5, 350, None, .9), (0, .3), (.12, 1), (.8, .35), (3.2, 0)), .03, .36); v = e('verre_petit', (3.3, 6.4, 34.6, 11.2)[i], (4.2, 7.2, 35.4, 12.)[i], 1800, None, 0, 1.3); pluie(o, [v], r, .12, .35, 12, (.02, .12), (.9, 1.6), .1); l.append(clair(rue(sature(o, 1.6), 2.6, .18, 2000, 1.2), -6.5))
    serie3('pas_geant', l, -13, serrage=8)
def gorge(r, d, i):
    """L'air aspiré par une gueule grande comme une rue : il monte, il siffle, il emporte."""
    x = brut('vent_ouragan', 8+i*9, 8+i*9+d*1.2, 90, 5000); x = glisse(x, .55, 1.5, 1.5)[:int(d*SR)]; g = extrait('tigre', (25.9, 27.6)[i % 2], (29.4, 29.5)[i % 2], 60, 4000, 1.2, seuil=None)[::-1]; g = glisse(g, .5, .85); g = g[-int(d*SR):]; o = piste(d); u = np.linspace(0, 1, len(o)); pose(o, x, 0, .8); pose(o, norme(g), d-len(g)/SR, .7)
    s = brut('avale_os', 5+i*.6, 6.6+i*.6, 200, 5000, .7); pose(o, s, max(0, d-len(s)/SR), .3); return o*u**1.7
def fermeture(r, i, ton=.6):
    """Le bec se referme, la chair colle, la bouchée descend."""
    o = piste(1.9); pose(o, tord(deja('machoire_claque_%d' % (i % 3+1)), .72*ton/.6), 0, .8); pose(o, extrait('boue', (0., 1.6, 16.8, 21.4)[i], (.9, 2.5, 17.8, 21.9)[i], 70, 5000, 1., .62), .02, .6); pose(o, tord(extrait('sang', 2.05, 2.8, 80, 6000, 1.), .55), .06, .45); a = extrait('avale', .1, .5, 45, 4000, 1., seuil=None); pose(o, tord(a, .42*ton/.6), .42, 1.); pose(o, glisse(masse(.9, 95, 38, .3), 1., .8), .44, .6); pose(o, tord(a, .3), .75, .55); return o
@recette
def geante():
    e = extrait; l = []
    for i in range(4): r = H(('eng', i)); d = (1.1, 1.3, .9, 1.5)[i]; o = piste(d+2.2); pose(o, gorge(r, d, i), 0, .85); pose(o, fermeture(r, i, .6-.03*i), d-.02, 1.); pluie(o, [e('briques', a, a+.8, 150, None, 1.) for a in (4.3, 8.1, 13.2)], r, d*.4, .3, 8, (.05, .2), (.8, 1.4), .2); l.append(clair(rue(sature(o, 1.5), 1.6, .13, 2400), -5))
    serie3('engloutit', l, -14, serrage=7)
    # Rugissement de la géante : le caquet du poulailler ralenti quatre à huit fois, les fauves dans sa gorge, la ville qui renvoie.
    app = [('g_1096233', .05, 1.42), ('g_1750637', 2.98, 3.82), ('p_peur', 58.95, 59.9)]; bete = [('demon', 37.2, 40.5), ('demon', .3, 4.6), ('ours', .3, 2.)]; cot = [('p_garage', 19.2, 19.62), ('p_glousse', 2.36, 2.7), ('g_1750637', 2.15, 2.72)]; l = []
    for i in range(3):
        r = H(('rg', i)); o = piste(9.5); c = tord(e(*cot[i], 260), .4); pose(o, c, 0, .8); pose(o, masse(.6, 100, 48, .14), .01, .4); d = len(c)/SR*.82; h = e(*app[i], 260, seuil=-30); g1 = glisse(h, .62, .17, .7); g2 = glisse(h, .42, .11, .6); pose(o, g1, d, .8); pose(o, g2, d+.03, .7)
        b = e(*bete[i], 40, 6000, 1., seuil=-34); b = tord(b, (.56, .52, .4)[i]); n = max(len(b), len(g1)); f, u, Z = stft(np.pad(b, (0, n-len(b))), SR, nperseg=4096, noverlap=3072); G = np.zeros(n); G[:len(g1)] = g1; M = np.abs(stft(G, SR, nperseg=4096, noverlap=3072)[2]); M = gaussian_filter1d(M/(M.max(0)+1e-6), 3, axis=0); b2 = norme(istft(Z*(.4+1.9*M), SR, nperseg=4096, noverlap=3072)[1][:n]); a = np.minimum(1, np.arange(n)/SR/.6)**1.4; pose(o, b2*a, d+.15, 1.)
        t = np.arange(n)/SR; w = gaussian_filter1d(np.abs(b2), 2200)*2.2; pose(o, sale(np.sin(PI2*np.cumsum(33+3.5*lent(n, 6, r))/SR)*1.4, 2.)*w*a, d+.15, .75); v = filt(r.standard_normal(n), 900, 4500)*w; pose(o, v*a, d+.2, .12); pose(o, forme(brut('elephant', 5., 8.6, 60, 4000, .55), (0, 0), (.8, .7), (3, 1), (6, 0)), d+.4, .28)
        y = cloche(filt(sature(o, 2.4), 30), 900, 3, .7); y = serre(y, -38, .003, .4); l.append(clair(rue(y, 4.2, .3, 2200, 1.6), -4))
    serie3('rugit_geant', l, -12, serrage=8)
    # Gloussement : le même « cot, cot » que dans la cour, ralenti jusqu'à faire trembler les vitres. On doit le reconnaître, c'est tout l'effroi.
    P = [('p_glousse', .26, .98), ('p_glousse', 2.36, 2.95), ('p_glousse', 6.42, 6.96), ('p_glousse', 16.03, 16.62), ('p_garage', 18.9, 19.72)]; mots = (((1, 0, .36, .8), (2, 1.55, .35, .85), (0, 3.0, .33, 1.)), ((3, 0, .33, .85), (1, 1.75, .36, .7), (1, 2.85, .38, .75), (2, 3.95, .30, 1.)), ((4, 0, .34, .95), (2, 2.7, .29, 1.))); l = []
    for i, m in enumerate(mots):
        r = H(('gg', i)); o = piste(9.); ev = piste(9.)
        for k, t, ton, g in m: x = e(*P[k], 170, None, 1.7); y = tord(x, ton); pose(o, y, t, g); pose(o, tord(filt(x, 170, 2400), ton*.5)[:len(y)]*np.linspace(1, 0, min(len(y), int(len(x)/ton*2)))[:len(y)], t, g*.35); pose(ev, gaussian_filter1d(np.abs(y), 900), t, g); pose(o, masse(.7, 82, 36, .17), t+.005, .5*g)
        ev = ev/ev.max(); al = tord(lit('alligator', 8.2, 14.), .7); al = norme(filt(al, 60, 3000)); al = np.tile(al, 3)[:len(o)]; so = filt(r.standard_normal(len(o)), 700, 5000); o = cloche(sature(o, 1.5), 210, 4, .9)+al*ev*.55+so*ev*.035; o = filt(o, 32); o = o+.25*filt(o, 1100, 3500)
        o = serre(o, -44, .003, .4); y = np.concatenate([o, np.zeros(int(2.2*SR))]); w = filt(o, 180, 1300); [pose(y, w, t, g) for t, g in ((.44, .2), (.97, .13), (1.62, .07))]; l.append(clair(reverb(y, 3.6, .2, 1800, 'rue').mean(0), -4))
    serie3('gloussement_geant', l, -14, serrage=7)
    l = []
    for i in range(2):
        r = H(('gd', i)); o = piste(3.8); pose(o, os_craquent(r, 2.3, 17, .62, ([0, .5, .9, 1], [.35, .7, 1, .6])), .05, .9); p = brut('aile_2', 12.95, 15.6, 180, None, .8); pose(o, p*np.linspace(.15, 1, len(p)), .1, .28); [pose(o, hauteur(e('velcro', 2.35, 3.2, 90, None, 1.), .6), t, g) for t, g in ((.4, .3), (1.6, .45))]; pose(o, forme(e('alligator', 15.2+i*7.8, 17.8+i*7.8, 45, 2500, 1.2, .7, seuil=None), (0, 0), (2, 1), (3.6, 0)), .1, .6); u = T(2.6); pose(o, sale(np.sin(PI2*np.cumsum(34+22*u/2.6)/SR)*1.3, 2)*(u/2.6)**1.5*np.minimum(1, (2.6-u)/.12), .1, .55); pose(o, masse(.8, 80, 36, .2), 2.62, .8); pose(o, tord(deja('gloussement_%d' % (i*2+2)), .5-.08*i), 2.75, .6); l.append(clair(rue(sature(o, 1.4), 1.6, .13, 2400), -5))
    serie3('grandit', l, -15.5, serrage=6)
    l = []
    for i in range(2):  # syllabes françaises battues comme des cartes puis criées dans un pavillon de tôle
        r = H(('hp', i)); x = filt(lit('homme_lit', 40+i*95, 130+i*95), 120, None); v = env(x, 22); s = np.percentile(v, 60); b = np.nonzero(np.diff((v > s*.75).astype(int)))[0]; y = [x[max(0, a-400):c+500] for a, c in zip(b[:-1], b[1:]) if v[(a+c)//2] > s*.75 and .08 < (c-a)/SR < .42]; o = piste(6.); t = .35
        for k in r.permutation(len(y))[:19]:
            z = norme(y[k]); z = z[::-1] if r.random() < .4 else z; pose(o, fondu(tord(z, r.uniform(.93, 1.02)), .008, .03), t, r.uniform(.75, 1)); t += len(z)/SR*.9+(.32 if r.random() < .16 else 0)
            if t > 4.6: break
        o = filt(o, 420, 3000, 3); o = cloche(cloche(o, 900, 7, 2.), 1900, 6, 2.5); o = sale(norme(o)*1.2, 5.); o += filt(r.standard_normal(len(o)), 500, 3500)*.02*np.interp(np.arange(len(o))/SR, [0, .05, t+.2, t+.25], [0, 1, 1, 0]); pose(o, modes(.05, [900, 1900], [.01, .006], [1, .6], r), .02, .7); q = T(.5); pose(o, np.sin(PI2*(1420+30*q)*q)*np.sin(np.pi*q/.5)**2, .06 if i else t+.02, .13); o = o[:int((t+.7)*SR)]
        y = np.concatenate([o, np.zeros(int(1.4*SR))]); w = filt(o, 500, 2200); [pose(y, w, a, g) for a, g in ((.21, .4), (.48, .26), (.83, .15))]; l.append(reverb(y, 3., .3, 2200, 'rue').mean(0))
    serie3('haut_parleur', l, -19)

# ---------------------------------------------------------------- l'armée
@recette
def armee():
    e = extrait; l = []
    for i, (k, t) in enumerate((('tir_1', 0.05), ('tir_2', 0.05), ('tir_1', 4.25), ('tir_3', 0.05))): o = piste(1.6); pose(o, choc(k, t, 1.1, .12, (1., .92, .9, .96)[i], 60, None, .1), 0, 1.); pose(o, masse(.2, 170, 75, .035), 0, .45); l.append(rue(o, 2.4, .2, 2800, 1.3))
    serie3('coup_feu', l, -14.5, serrage=6)
    l = []
    for i, (k, a, b) in enumerate((('mitraille_1', .3, 3.32), ('mitraille_3', 2.1, 5.1))):  # le claquement et le grave de chaque coup, puis la rue qui le garde
        x = filt(lit(k, a, b), 60, None); x = norme(x); v = env(x, 6); g = np.clip(v/(uniform_filter1d(v, int(.12*SR))+1e-6), .3, 2.2); y = norme(fondu(x*g, .002, .05)); o = piste(3.6); pose(o, y, 0, 1.); pose(o, sale(filt(y, 45, 150)*3, 2), 0, .4); l.append(rue(o, 2.2, .2, 2600, 1.2))
    serie3('mitrailleuse', l, -15.5)
    l = []
    for i, (k, t) in enumerate((('canon_1', 24.6), ('canon_4', .2), ('canon_3', .1))):  # le départ d'un char : la gifle, le recul de l'acier, le tonnerre au fond de l'avenue
        o = piste(5.); pose(o, choc(k, t, 4., .28, (.9, .95, .86)[i], 30, None, .2), 0, 1.); pose(o, choc('tir_2', .05, .8, .07, .5, 80), 0, .5); pose(o, masse(.8, 105, 38, .15), .0, .8); pose(o, e('corps_bois' if i == 2 else 'plateau_tole', (1.5, 3.4, 3.6)[i], (2.2, 4.4, 4.3)[i], 120, 3500, 1., .5), .09, .18); pose(o, forme(brut('tonnerre_3', 8.5, 12.5, 35, 900), (0, 0), (.4, 1), (3.8, 0)), .3, .35); l.append(clair(rue(sature(o, 1.4), 3.2, .22, 2200, 1.6), -6))
    serie3('char_tir', l, -13, serrage=7)
    l = []
    for i, (k, a, b) in enumerate((('obus_1', .2, 2.15), ('obus_3', 13.55, 16.4))): x = debruite(filt(lit(k, a, b), 300, 6000, 3), 1.3, .08); x = norme(x)*np.linspace(.25, 1, len(x))**1.3; l.append(rue(fondu(glisse(x, 1.12, .8), .15, .12), 1.6, .12))
    serie3('obus_siffle', l, -18)
    l = []; X = (('explose_1', .3, 9, .7), ('explose_5', 1.8, 7, .5), ('explose_9', 9.7, 5, .45), ('explose_6', 7.6, 5, .5))
    for i, (k, t, d, tau) in enumerate(X):
        r = H(('exp', i)); o = piste(d+1.5); pose(o, choc(k, t, d, tau, (.92, .95, .85, .9)[i], 28, None, .3), 0, 1.); pose(o, choc('tir_2', .05, .9, .06, .42, 60), 0, .55); pose(o, masse(1.4, 92, 30, .3, .08), .004, .95); pose(o, forme(brut('eboulis_leger', 6+i*6, 11.+i*6, 500, None, .9), (0, 0), (.5, .3), (1.1, 1), (2.4, .4), (5, 0)), .2, .34)
        pluie(o, [e('briques', a, a+.7, 150, None, 1.) for a in (4.3, 8.1, 13.2)]+[e('beton', a, a+.6, 200, None, 1.) for a in (4.2, 11.1)], r, .7, .8, 14, (.06, .3), (.8, 1.5), .22); l.append(clair(rue(sature(o, 1.7), 3.4, .22, 2200, 1.5), -6))
    serie3('explosion', l, -12.5, serrage=8)
    l = []
    for k, a, b in (('avion_1', 12.6, 20.6), ('avion_3', 17.6, 25.6)):  # chasseur à hélice, puis premier réacteur
        x = norme(filt(lit(k, a, b), 45, 7000)); v = gaussian_filter1d(np.abs(x), SR*.25); p = np.argmax(v)/SR; w = np.exp(-((np.arange(len(x))/SR-p)/1.5)**2)*.85+.15*np.exp(-((np.arange(len(x))/SR-p)/3.)**2); l.append(rue(fondu(x*w, .5, 1.2), 2.6, .16, 2000, 2.))
    serie3('avion_passe', l, -16)
    r = H('chute'); o = piste(9.5); x = brut('avion_plonge', 3.2, 8.4, 60, 6000, 1., 0, (.3, .05)); x = glisse(x, 1., 1.35, 1.6)*np.linspace(.35, 1, int(len(glisse(x, 1., 1.35, 1.6))))**1.4; d = len(x)/SR; pose(o, x, 0, .75); y = brut('avion_2', 2, 7, 70, 4000, .9); m = 1+.8*np.sign(lent(len(y), 9, r)); pose(o, forme(y*m, (0, .3), (3.5, .7), (4.4, 0)), 0, .4)
    pose(o, choc('explose_1', .3, 6, .6, .85, 28, None, .3), d+.02, 1.); pose(o, masse(1.4, 86, 30, .3), d+.02, .9); pose(o, brut('tole_1', .3, 3.4, 60, None, .8, 0, (.002, 1.)), d+.05, .6); pose(o, forme(brut('eboulis_leger', 12, 17, 400, None, .9), (0, 0), (.6, 1), (5, 0)), d+.3, .3); pluie(o, [e('tuyaux', a, a+.8, 300, None, 1.) for a in (1.5, 6., 14.5)], r, d+.7, .7, 8, (.08, .3), (.7, 1.3), .4); ecrit3('chute_appareil_1', clair(rue(sature(o, 1.5), 3.2, .22, 2200, 1.4), -5), -13.5, serrage=7)

# ---------------------------------------------------------------- la Terre et l'espace, entendus du dedans
def craquelure2(r, d, n, ton, monte=1.):
    """Fissure qui court : des éclats de coquille ralentis, si serrés au début qu'ils font un déchirement."""
    o = piste(d+1.2); b = [('os_batons', 2.0, 2.4), ('bois_eclats', 1., 1.5), ('bois_brindille', .5, .9), ('os_celeri', 6.3, 6.9), ('glace_3', 1., 1.5)]
    c = [deja('coquille_craque_%d' % k) for k in (1, 2, 3, 4)]; c = c+[extrait(*x, 90, None, 1., 1.) for x in b[:4]]
    for k in range(n): u = (k+r.random())/n; pose(o, tord(c[r.integers(len(c))], ton*r.uniform(.6, 1.35)), d*u**monte, r.uniform(.25, 1)*(1-.5*u))
    return o
def dedans(x, clair_=.16, d=1.1, m=.26, cible=-4.5): return clair(corps(x, clair_, d, m), cible)
@recette
def planete():
    e = extrait; l = []
    for i in range(5):
        # Exactement le coup de bec du tout premier chapitre, à l'échelle d'une planète : même geste, même oreille, dix fois plus bas.
        r = H(('ct', i)); b = deja('bec_coquille_%d' % (i+1)); o = piste(5.); pose(o, filt(b, 500, 6000), 0, .3); pose(o, tord(b, .5), .0, .55); pose(o, tord(b, .24), .004, .9); pose(o, tord(b, .12), .008, .7); pose(o, masse(2., (92, 84, 98, 80, 88)[i], (33, 31, 35, 29, 32)[i], .42, .09, 2.6), .004, 1.)
        # La planète est creuse : elle sonne, longtemps, comme une cloche de pierre.
        pose(o, modes(4.6, np.array([49, 81.5, 118, 163, 205, 287, 402, 566, 731])*(1, .96, 1.04, .92, 1.)[i], [1.5, 1.4, 1.3, 1.2, 1.3, 1.15, 1., .7, .5], [.7, .6, .7, .6, .75, .7, .6, .36, .22], r, .008)*(1-np.exp(-T(4.6)/.006))*np.interp(T(4.6), [0, 2.6, 4.55], [1, 1, 0]), .008, .42)
        pose(o, craquelure2(r, .5+.08*i, 9+2*i, .5, .8), .07+.03*i, .32); pose(o, forme(brut('eboulis_5', 11+i, 14.+i, 60, 2500, .5), (0, 0), (.3, 1), (1.6, .3), (4, 0)), .1, .3); q = filt(o[:int(1.1*SR)], 60, 900); [pose(o, fondu(q, .02, .5), t, g) for t, g in ((1.32+.05*i, .16), (2.55+.07*i, .075))]; l.append(dedans(o, .42, 2.6, .34, -3.5))
    serie3('coquille_terre', l, -13.5, serrage=7)
    l = []
    for i in range(4):
        r = H(('cr', i)); o = piste(4.6); pose(o, craquelure2(r, (1.6, 2.2, 1.1, 2.6)[i], (26, 34, 22, 40)[i], .42, (1.5, .7, 1.8, 1.)[i]), 0, .7); pose(o, forme(brut(*(('glace_1', 1., 5.), ('glace_2', 1., 5.), ('glace_3', 1., 4.5), ('navire_craque', 14, 18))[i], 50, None, .5), (0, .3), (.5, 1), (2.4, .7), (4.4, 0)), 0, .6)
        pose(o, choc('arbre_tombe', 32.0, 2., .35, .4, 35), 0, .7); pose(o, masse(1.6, 72, 30, .35), .0, .7); pose(o, forme(brut('eboulis_1', 6+i*7, 10+i*7, 30, 1500, .7), (0, 0), (.8, 1), (4, 0)), .1, .6); l.append(dedans(o, .34, 1.8, .26))
    serie3('croute_craque', l, -14.5, serrage=6)
    # La coquille s'ouvre : silence, une fissure, elle fait le tour du monde, tout cède, puis l'air de la planète s'échappe et il reste une note.
    r = H('ouvre'); D = 13.; o = piste(D); b = deja('bec_coquille_3'); pose(o, tord(b, .16), 0, .7); pose(o, masse(2., 84, 30, .4), .004, .8); [pose(o, tord(deja('coquille_craque_%d' % (k+1)), .4), t, g) for k, (t, g) in enumerate(((.9, .35), (1.35, .4), (1.7, .5), (1.95, .6)))]
    pose(o, craquelure2(r, 2.7, 95, .45, .55), 1.9, .8); x = brut('glace_2', 1., 6., 45, None, .55); pose(o, forme(x, (0, 0), (2.6, 1), (4, .6), (7, 0)), 1.4, .7); x = brut('porte_geante', 24, 30, 35, 3000, .55); pose(o, forme(x, (0, .1), (3., 1), (4.6, .8), (9, 0)), 1.2, .75)
    t0 = 4.75; o = forme(o, (0, 1.), (.6, .9), (2., .5), (t0-.4, .62), (t0-.13, .06), (t0-.01, .05), (t0, .4), (t0+2, .3), (D, .2)); pose(o, choc('explose_1', .3, 11, 1.3, .7, 26, None, .3), t0, 2.); pose(o, choc('explose_9', 9.7, 5, .5, .6, 26, None, .2), t0, 1.7); pose(o, choc('explose_8', 3.1, 9, .9, .55, 26, 2500, .4), t0+.03, 1.1); pose(o, masse(4.5, 78, 24, 1.1, .3, 2.6), t0, 1.8); pose(o, tord(deja('coquille_cede_1'), .33), t0-.02, 1.8); pose(o, tord(deja('coquille_cede_1'), .5), t0+.02, 1.4); pose(o, forme(brut('seisme_1', 1, 9, 26, 600, .8), (0, 0), (.5, 1), (4, .7), (8., 0)), t0, .7)
    pose(o, craquelure2(r, 2.6, 80, .62, 1.9), t0, 1.4); pose(o, forme(brut('eboulis_leger', 8, 15, 900, None, .8), (0, .6), (.5, 1), (2.4, .6), (7, 0)), t0, .75); pose(o, fondu(e('verre_grand', 0, 5, 1000, 7000, 0, .45, seuil=None), .02, 3), t0+.05, .3)
    v = glisse(brut('vent_ouragan', 20, 27, 120, 5000), 1.1, .45); pose(o, forme(v, (0, 0), (.5, 1), (2.5, .6), (7, 0)), t0+.3, .45); pose(o, forme(brut('eboulis_1', 10, 18, 40, 2500, .8), (0, 0), (.6, 1), (4, .5), (8, 0)), t0+.4, .6); [pose(o, tord(e('pierre_lourde', a, a+.8, 40, None, 1.), .3), t0+t, g) for a, t, g in ((.2, 1.5, .6), (4.5, 2.5, .45), (6.7, 3.9, .3), (2.6, 5.4, .16))]
    y = dedans(sature(o, 1.2), .75, 3.4, .3, -4.5); n = y.shape[1]; q = Partition(60, 14, 'ouv'); [q.note('choeur', a, 5.2, 4.8, .5, pan=p, att=1.8, rel=3, salle=1., gonfle=(.1, .7, 1.1, .2)) for a, p in (('A2', -.4), ('E3', .4), ('B3', .1))]; q.note('basse', 'A1', 5., 5., .55, att=1.2, rel=3, salle=.6); w = q.o+reverb(q.e, 4., 1., 2600, 'ouv', 0.)[:, :q.o.shape[1]]
    y[:, :min(n, w.shape[1])] += w[:, :n]/np.abs(w).max()*np.abs(y).max()*.34; ecrit3('coquille_ouvre_1', fondu(y, .001, 3.4), -12, serrage=8)
    l = []
    for i in range(2):  # le jaune : on aspire longuement une chose chaude et épaisse
        r = H(('jaune', i)); o = piste(4.6); x = brut('lave_2', (28., 40.)[i], (31.4, 44.)[i], 50, 3000, .7); pose(o, forme(x, (0, .2), (1.2, 1), (3.2, .9), (4.4, 0)), 0, .7); s = brut('avale_os', (4.9, 13.6)[i], (7.8, 16.6)[i], 150, 3500, .62); pose(o, forme(s, (0, 0), (.4, 1), (2.8, .8), (3.6, 0)), .1, .45)
        for k in range(9+3*i): pose(o, tord(e('sang', 2.05, 2.8, 70, 4000, 1.), r.uniform(.35, .6)), .2+k*.33/(1+.3*i)+r.uniform(0, .1), r.uniform(.2, .5)); pose(o, glisse(extrait('bulles', 3.0, 3.25, 100, 3000, 0., .5), .5, 1.), .3+k*.31, r.uniform(.15, .4))
        a = e('avale', .1, .5, 45, 4000, 1., seuil=None); pose(o, tord(a, .3), 3.3, 1.); pose(o, masse(1., 86, 34, .25), 3.34, .7); l.append(dedans(o, .3, 1., .22))
    serie3('jaune_boit', l, -16)
    l = [dedans(forme(add(brut('fusee_3', (28.2, 57.9)[i], (34., 64.)[i], 35, 4000), choc('canon_2', 32.9, 3, .4, .8), .6), (0, .8), (.35, 1), (1.6, .8), (5.6, 0)), .3, 1.2, .2) for i in (0, 1)]; serie3('missile_part', l, -17)
    l = []
    for i in range(3): r = H(('mex', i)); o = piste(4.6); pose(o, choc(*(('explose_9', 24.6), ('explose_4', 8.7), ('explose_2', .1))[i], 3.6, .35, (.7, .62, .66)[i], 26, None, .25), 0, 1.); pose(o, masse(2., (76, 70, 82)[i], 27, .4), 0, 1.); pose(o, modes(2.4, [92, 141, 233, 376], [.7, .5, .3, .2], [.5, .5, .3, .2], r), .01, .3); pluie(o, [e('beton', a, a+.6, 200, None, 1.) for a in (4.2, 11.1)], r, .4, .6, 8, (.05, .2), (.4, .8), .3); l.append(dedans(o, .26, 1.6, .24))
    serie3('missile_explose', l, -14.5, serrage=7)
    l = []
    for i in range(2): x = brut('volcan_1', (2.1, 9.55)[i], (7.4, 15.)[i], 30, 4500, .7, 0, (.01, 2.)); o = piste(8.); pose(o, x, 0, 1.); pose(o, choc('explose_8', 3.1, 6, .7, .6, 26), 0, .7); pose(o, masse(2.4, 66, 25, .6, .2), 0, .9); pose(o, forme(brut('lave_1', 3+i*8, 9+i*8, 80, 4000, .8), (0, 0), (1.2, 1), (6, 0)), .4, .4); l.append(dedans(sature(o, 1.4), .32, 1.8, .22))
    serie3('eruption', l, -15, serrage=6)
@recette
def espace():
    e = extrait; l = []
    for i in range(4):  # un grain picoré : aspiration, bec qui claque, et le grain est une lune
        r = H(('astre', i)); d = (1., 1.5, .7, 2.2)[i]; o = piste(d+3.4); pose(o, gorge(r, d, i), 0, .7); k = d-.02; b = deja('bec_coquille_%d' % (i+1)); pose(o, tord(b, .3), k, .9); pose(o, tord(deja('machoire_claque_%d' % (i % 3+1)), .5), k, .8); pose(o, masse(1.4, (84, 74, 96, 64)[i], (34, 30, 38, 27)[i], .3), k, .9); pose(o, craquelure2(r, .9, 14, .4), k+.12, .4)
        [pose(o, tord(e('pierre_lourde', a, a+.8, 50, None, 1.), .36), k+t, g) for a, t, g in ((.2, .25, .5), (4.5, .6, .4))]; a = e('avale', .1, .5, 45, 4000, 1., seuil=None); pose(o, tord(a, .26), k+.95, 1.); pose(o, glisse(masse(1.4, 80, 32, .4), 1., .7), k+1., .7); l.append(dedans(o, .26, 1.4, .24))
    serie3('astre_avale', l, -14.5, serrage=6)
    # Le Soleil : il rugit, la gorge s'ouvre, tout monte d'un cran, le bec se ferme, et plus rien, sauf une braise et le cœur.
    r = H('soleil'); D = 10.4; o = piste(D); f = brut('fusee_1', 12, 19.6, 30, 5000, .9, 0, (.3, .05)); q = forme(glisse(f, .75, 1.5, 1.8), (0, .25), (2.5, .5), (5.4, 1), (5.9, 1)); pose(o, q, 0, .9); pose(o, forme(brut('volcan_4', 60, 67, 26, 1500, 1.), (0, .6), (5.8, 1), (7, 1)), 0, .8); g = gorge(r, 4.2, 1); pose(o, g, 1.7, 1.1); pose(o, forme(brut('lance_flammes', 40, 46.5, 200, 6000, .9), (0, .1), (5.9, 1), (7.2, 1)), 0, .5)
    n = int(5.9*SR); u = np.arange(n)/n; pose(o, sale(np.sin(PI2*np.cumsum(30+46*u**2)/SR)*1.2, 2.4)*(.2+.8*u**2), 0, .7); q = Partition(60, 12, 'sol'); [q.note('choeur', a, .3, 5.4, .7, pan=p, att=2.2, rel=.12, salle=.5, gonfle=(.1, .4, 1., 1.5)) for a, p in (('A2', -.4), ('E3', .4), ('Bb3', 0), ('E4', .2))]; pose(o, q.o.mean(0)/np.abs(q.o).max(), 0, .5)
    c = int(5.9*SR); o[c:] *= np.exp(-np.arange(len(o)-c)/SR/.012); pose(o, fermeture(r, 1, .42), 5.9, 1.2); pose(o, masse(2., 88, 26, .4), 5.92, 1.2); y = corps(o, .55, 1., .16); y = clair(y, -3.8); y *= np.interp(np.arange(y.shape[1])/SR, [0, 7.2, 8.6, D+1], [1, 1, .25, 0])
    z = piste(D+1.2); a = e('avale', .1, .5, 45, 4000, 1., seuil=None); pose(z, tord(a, .2), 7., .5); br = fondu(brut('feu_3', 4, 7.4, 1500, 7000), .2, 2.4); pose(z, br, 7.1, .06); z2 = Partition(60, 12, 'sol2'); z2.note('verres', 'E5', 7.4, 2., .4, att=.3, rel=1.4, salle=.8); z2.note('verres', 'A4', 7.4, 2., .3, att=.4, rel=1.4, salle=.8); w = z2.o+reverb(z2.e, 3., 1., 3000, 'sol', 0.)[:, :z2.o.shape[1]]; k = min(y.shape[1], w.shape[1]); h = np.abs(y).max(); y[:, :k] += w[:, :k]/np.abs(w).max()*h*.07; k = min(k, len(z)); y[:, :k] += filt(z[:k], 40, 5000)*h*.8; ecrit3('soleil_avale_1', fondu(y, .004, 1.6), -12.5, serrage=8)
    l = []
    for i, (a, b, c) in enumerate((('E6', 'C6', 'A3'), ('D6', 'B5', 'G#3'), ('C6', 'A5', 'E3'), ('B5', 'G#5', 'E3'))):
        p = petite(6.); r = H(('et', i)); p.note('verres', a, 0, 1.1-.05*i, .62, att=.02, rel=1.2, salle=.8); p.note('verres', b, .55+.1*i, 1.8, .5, att=.12, rel=2.2, salle=1.); p.note('glock', a, 0, 1.6, .34, salle=.8); p.note('violon' if i < 2 else 'celli', c, .4, 2.6, .24, att=.7, rel=1.6, salle=1.)
        y = p.o+reverb(p.e, 4.2, 1., 4200, 'ui', 0.)[:, :p.o.shape[1]]; y = y[:, :int(5.4*SR)]; n = y.shape[1]; k = np.arange(n); s = np.interp(k*1.-np.cumsum(np.interp(k/SR, [0, .5, 3, 5.4], [0, 0, .03+.012*i, .06+.02*i])), k, y[0]), np.interp(k*1.-np.cumsum(np.interp(k/SR, [0, .5, 3, 5.4], [0, 0, .03+.012*i, .06+.02*i])), k, y[1]); y = np.array(s); h = np.abs(y).max()
        st(y, extrait('verre_petit', (3.3, 6.4, 11.2, 34.6)[i], (3.9, 7., 11.9, 35.2)[i], 1500, None, 0, .8), .0, .2, .07*h); y = y+.05*h*fondu(filt(r.standard_normal(n), 300, 2400), .5, 3.)*np.interp(k/SR, [0, .5, 1.2, 4], [0, 1, .4, 0])*.4; l.append(fondu(y, .001, 2.2))
    serie3('etoile_eteint', l, -20.5)
    l = []
    for i in range(3):  # une galaxie : des milliers de poussières qui tournent vers la gorge, sifflements d'aurores, et la gorgée
        r = H(('gal', i)); S = np.zeros((2, int(6.6*SR))); d = 3.1+.4*i; x = norme(filt(lit('sifflements', (1.8, 17.2, 25.5)[i], (6.4, 21.8, 30.1)[i]), 900, 5000, 3)); v = env(x, 6); x = norme(debruite(x*np.minimum(1, np.median(v)*1.6/(maximum_filter1d(v, 900)+1e-6)), 1.6, .08)); st(S, forme(glisse(x, .9, .6), (0, .3), (2.6, 1), (d, .8), (d+.2, 0)), 0, .4, .35); p = Partition(60, 9, ('gal', i)); g = 'A5 C6 E6 B5 D6 G#5 F6 E5'.split()
        for k in range(34): u = k/34; p.note(('celesta', 'glock', 'harpe')[k % 3], g[r.integers(8)], u**.7*d*.95, .7, .3+.35*u, pan=np.sin(k*.9)*(1-u), salle=.8)
        for k in range(12): p.note('verres', g[k % 8], k*d/13, .5, .3+.02*k, pan=np.cos(k*1.3)*(1-k/12), att=.1, rel=.3, salle=.9)
        w = p.o+reverb(p.e, 2.6, 1., 5000, 'gal', 0.)[:, :p.o.shape[1]]; n = S.shape[1]; w = np.array([glisse(c[:int(d*1.08*SR)], 1.15, .62, 2.) for c in w]); w = norme(w); w *= np.interp(np.arange(w.shape[1])/SR, [0, .4, d, d+.5], [.3, .5, 1, 0]); pose(S, w, 0, .55); o = piste(6.6); pose(o, gorge(r, d, i+1), 0, .6); pose(o, fermeture(r, i, .4), d, .9); pose(o, masse(1.8, 78, 28, .4), d, .9); y = dedans(o, .28, 1.6, .24); y = norme(y)[:, :n]; S[:, :y.shape[1]] += y*.9; l.append(fondu(S, .02, 1.))
    serie3('galaxie_avale', l, -16, serrage=6)
    # L'œil : la paupière colle, se décolle, une lumière de chœur et de verre se lève, le motif du début passe une fois, tout petit.
    r = H('oeil'); D = 9.5; S = np.zeros((2, int(D*SR))); [st(S, tord(e('velcro', 2.35, 3.2, 60, 3500, 1.), .33), t, p, g) for t, p, g in ((.35, -.5, .28), (1.0, .4, .36), (1.7, 0, .42))]; [st(S, tord(e('sang', 2.05, 2.8, 60, 5000, 1.), .4), t, p, g) for t, p, g in ((.1, .2, .35), (.8, -.3, .4), (1.5, .3, .5), (2.1, -.1, .5))]; st(S, tord(e('boue', 16.8, 17.8, 50, 3000, 1.), .4), .3, 0, .45); st(S, forme(brut('porte_geante', 45.5, 49, 35, 1600, .5), (0, 0), (1.6, 1), (3.4, .4), (6.6, 0)), .1, 0, .55)
    st(S, masse(2.6, 70, 26, .6), 2.35, 0, .8); st(S, tord(deja('coeur_1'), .6), .0, 0, .5); st(S, tord(deja('coeur_1'), .55), 4.9, 0, .55); st(S, forme(brut('aurores', 20, 28, 700, 4000, .8), (0, 0), (3, 1), (9, 0)), 1.5, .3, .1)
    p = Partition(60, 11, 'oeil'); [p.note('choeur', a, 1.7+.12*k, 5.6, .62, pan=q, att=2.4, rel=2.2, salle=1., gonfle=(.05, .6, 1.2, .3)) for k, (a, q) in enumerate((('A2', -.4), ('E3', .4), ('A3', -.2), ('E4', .3), ('B4', 0)))]; [p.note('voix', a, 2.6, 4.6, .42, pan=q, att=2., rel=2.2, salle=1., gonfle=(.05, .8, 1.1, .2)) for a, q in (('E5', -.3), ('B5', .3))]; [p.note('violons_trem', a, 2., 4.8, .3, pan=q, att=2., rel=2., salle=.9, gonfle=(.05, .7, 1.1, .2)) for a, q in (('A4', -.6), ('E5', .6))]
    [p.note('verres', a, 2.5+k*.16, 3.4, .36, pan=-.6+.24*k, att=.3, rel=2., salle=1.) for k, a in enumerate(('A4', 'E5', 'A5', 'B5', 'E6'))]; p.note('basse', 'A1', 2.3, 5.4, .62, att=.5, rel=2.4, salle=.5); p.coup(CYMB % 'roll_f1', .5, .3, .2, .9); [p.note('boite', a, t, 2., .5, salle=.9) for a, t in (('E6', 5.6), ('E6', 5.95), ('C7', 6.3))]
    w = p.o+reverb(p.e, 4.4, 1., 3600, 'oeil', 0.)[:, :p.o.shape[1]]; n = S.shape[1]; w = norme(w)[:, :n]; S = norme(S)*.5; S[:, :w.shape[1]] += w*.75; ecrit3('oeil_ouvre_1', fondu(filt(S, 28), .01, 2.8), -15, serrage=6)
    # L'univers est pondu : un effort, un silence, puis le petit bruit d'un œuf ordinaire sur de la paille. Et la salle immense qui le redit.
    r = H('pond'); S = np.zeros((2, int(8.5*SR))); f = add(tord(deja('gloussement_3'), .5), forme(e('alligator', 15.2, 17.8, 45, 2500, 1.2, .8, seuil=None), (0, 0), (2, 1), (3.2, 0)), .7); pose(S, norme(dedans(f, .3)), 0, .42)
    t = 2.9; b = deja('pond_1'); b = fondu(b[int(.9*SR):], .02, .1); st(S, b, t, 0, .9); k = np.argmax(env(filt(b, None, 900), 10))/SR; st(S, masse(1.8, 90, 34, .4), t+k-.01, 0, .4); st(S, tord(b[:int(1.*SR)], .35), t+k+.7, -.4, .22); st(S, tord(b[:int(.8*SR)], .2), t+k+1.7, .5, .16)
    p = Partition(60, 10, 'pond'); [p.note(a, n, t+.25+u, 3., v, pan=q, att=att, rel=2., salle=1.) for a, n, u, v, q, att in (('verres', 'A4', 0, .4, 0, .3), ('verres', 'E5', .1, .36, .3, .3), ('choeur', 'A3', 0, .36, -.3, .9), ('choeur', 'E4', 0, .34, .3, .9), ('choeur', 'C#5', .2, .3, 0, 1.))]; w = p.o+reverb(p.e, 4.4, 1., 3600, 'oeil', 0.)[:, :p.o.shape[1]]; w = norme(w)[:, :S.shape[1]]; S[:, :w.shape[1]] += w*.3; S = S+reverb(S, 4.6, .3, 2600, 'cosmos', 0., .03)[:, :S.shape[1]]; ecrit3('pond_univers_1', fondu(S, .004, 2.6), -16, serrage=6)
    c = deja('coeur_1'); o = piste(2.6); pose(o, tord(c, .62), 0, 1.); pose(o, masse(.9, 62, 34, .2), .0, .5); pose(o, tord(c, .5), .55, .22); ecrit3('coeur_lent_1', clair(corps(o, .1, 1.6, .24, 2.6), -8).mean(0), -18.5)
@recette
def interface2():
    # Nouvelle taille : le motif monte d'un octave dans trois registres à la fois, et la salle grandit derrière lui.
    p = petite(5.5)
    for k, (n, t) in enumerate((('A3', 0), ('A3', .17), ('E4', .34), ('A4', .56))):
        p.note('marimba', n, t, 1.2, .5+.05*k, salle=.2+.15*k); p.note('harpe', n, t, 2.4, .5+.05*k, pan=-.3+.2*k, salle=.3+.15*k); p.note('basse_pizz', mid(n)-12, t, .8, .5, salle=.2)
    [p.note('cor', n, .56, 1.7, .5, pan=q, att=.12, rel=1.2, salle=.7, gonfle=(.4, 1.1, .8, .2)) for n, q in (('A3', -.3), ('E4', .3))]; p.note('celesta', 'A5', .56, 2., .45, salle=.6); p.coup(GC % 'f', .56, .35, 0, .5); ecrit3('etape_taille_1', fondu((p.o+reverb(p.e, 2.8, 1., 4200, 'ui', 0.)[:, :p.o.shape[1]])[:, :int(4.6*SR)], .0005, 2.), -18)
    b = fondu(extrait('bois_table', 7.68, 7.95, 200, 7000, 1.2, 1.5), .0005, .06); p = petite(3); p.note('harpe', 'E5', 0, 1.2, .55, salle=.35); p.note('harpe', 'B5', .075, 1.4, .5, salle=.4); p.note('marimba', 'E4', 0, .5, .5, salle=.15); x = p.o+reverb(p.e, 1.4, 1., 5000, 'ui', 0.)[:, :p.o.shape[1]]; pose(x, np.array([b, b]), 0, np.abs(x).max()*.7); ecrit3('choix_1', fondu(x[:, :int(1.8*SR)], .0005, .7), -21)

# ---------------------------------------------------------------- les nappes du deuxième lot
def large(k, t0, d, bas=30, haut=None, net=0., ton=1., pan=.35):
    """Une prise longue ouverte en stéréo : la même matière prise à deux instants, jamais une fausse largeur."""
    i = sf.info(os.path.join(CACHE, 'dl', k+'.wav')); n = int(d*SR); g = lambda a: tord(filt(lit(k, a, a+d*ton+.2), bas, haut, 2), ton)[:n]
    a = g(t0); dec = 3.7 if t0+3.7+d*ton+.3 < i.duration else -min(3.7, max(0., t0-.1)); b = g(t0+dec); n = min(len(a), len(b)); a, b = a[:n], b[:n]
    if net: a, b = debruite(a, net, .1), debruite(b, net, .1)
    S = np.array([a+pan*b, pan*a+b]); return S/(np.sqrt((S**2).mean())*8+1e-9)
def nappe2(nom, m, fond=3., cible=-30.): ecrit(nom, boucle(m, fond), cible, .6, sorte='long', plafond=-2)
def tapis(k, t0, dispo, d, fond=2., **o):
    """Allonge une prise trop courte : passages successifs croisés à puissance égale, départs différents."""
    S = np.zeros((2, int(d*SR))); t = 0.; i = 0
    while t < d: x = large(k, t0+(.37*i % 1)*max(0, dispo*.25), dispo*.72, **o); n = x.shape[1]; f = int(fond*SR); u = np.sin(np.linspace(0, np.pi/2, f)); x[:, :f] *= u; x[:, -f:] *= u[::-1]; pose(S, x, t-fond if t else -fond*.99); t += n/SR-fond-(0 if t else fond); i += 1
    return S
def place2(S, x, t, pan=0., g=1., loin=0.):
    """Un événement posé dans l'espace ; il passe la couture de la boucle si besoin (le fondu s'en charge)."""
    if loin: x = reverb(filt(x, 90, 5200*(1-loin)+500), 3., loin, 2200, 'loin').mean(0)
    return st(S, norme(x), t, pan, g)
@recette
def nappes_ciel():
    d = 32.; S = large('vent_haut', 8, d, 60, 6000)*1.; r = H('avol'); n = S.shape[1]; S += large('vent_rafale', 22, d, 140, 4500)[:, :n]*(.55+.4*lent(n, .12, r)).clip(.1, 1.3)
    s = filt(large('vent_rafale', 60, d, 900, 5000), 1200, 3200)[:, :n]*(lent(n, .2, r).clip(0, 2)**1.5)*.35; S[:, :s.shape[1]] += s
    for t, p, g in ((5.5, -.4, .055), (13.2, .5, .045), (14.1, .4, .05), (22.4, -.2, .055)): place2(S, extrait('drapeau', *((6.7, 7.1) if g > .05 else (12.7, 13.2)), 150, 5000, 1.1, .7, seuil=None), t, p, g)
    nappe2('a_vol', S, 3.)
    d = 36.; S = large('village_1', 136, d, 60, 9000)*1.; r = H('avil'); [place2(S, extrait('enfants_loin', a, a+3.4, 300, 4000, 1.4, seuil=None), t, p, .05, .75) for a, t, p in ((22, 4., .6), (31, 19.5, .5))]
    place2(S, filt(lit('village_2', 14, 25), 300, 5000), 9.5, -.5, .045, .6)
    place2(S, extrait('voix_francaises', 9, 14.5, 250, 3500, 1.3, seuil=None), 24., .3, .045, .7); place2(S, fondu(brut('vieille_auto', 6, 14, 60, 2500), 2.5, 3.), 14., -.7, .05, .6); nappe2('a_village', S, 3.)
@recette
def nappes_ville():
    d = 42.; r = H('aville'); S = large('rue_1', 57, d, 45, 8000)*1.; n = S.shape[1]; q = tapis('pas_ville', 3, 32, d, bas=300, haut=7000)[:, :n]; S[:, :q.shape[1]] += q*.16
    for k, a, b, t, p0, p1, g in (('tram_1', 4, 17.5, 2.5, -.9, .9, .3), ('tram_2', 60, 80, 20.5, .9, -.8, .3)):  # un tramway traverse, avec son timbre
        x = fondu(norme(filt(lit(k, a, b), 60, 6500)), 2.2, 3.5); u = (np.linspace(p0, p1, len(x))+1)*np.pi/4; pose(S, np.array([x*np.cos(u), x*np.sin(u)]), t, g)
    x = extrait('tram_1', 19.75, 22.6, 700, 6000, 1.8, seuil=None); place2(S, fondu(x, .005, 1.), 5.2, -.3, .1, .35); place2(S, extrait('klaxon_1', 1.55, 2.0, 200, 5000), 15.2, .6, .06, .7); place2(S, extrait('klaxon_4', 3.5, 4.2, 200, 5000), 33.5, -.5, .05, .8); place2(S, extrait('voix_francaises', 9, 18, 200, 4500, 1.2, seuil=None), 9., .4, .1, .3); place2(S, extrait('voix_francaises', 21.5, 30, 200, 4500, 1.2, seuil=None), 27., -.4, .1, .35); place2(S, filt(lit('glas', 0.3, 9), 100, 4000), 31., .7, .05, .8); nappe2('a_ville', S, 3.)
    d = 38.; S = large('foule_panique_3', 5, d, 220, 3600)*.8; n = S.shape[1]; q = tapis('foule_reagit', 27, 16, d, bas=200, haut=2600)[:, :n]; S[:, :q.shape[1]] += q*.5; S = reverb(S, 3.2, .55, 1900, 'pan', .5)[:, :n]; S = S/(np.sqrt((S**2).mean())*8); q = large('rue_1', 100, d, 40, 900); S[:, :q.shape[1]] += q[:, :n]*.7; x = brut('sirene_1', 3, 33, 250, 3000); place2(S, fondu(x, 5, 6), 3., .4, .075, .8)
    for t, k, a, b, p, g in ((4, 'klaxons_foule', 2, 9, -.6, .08), (20, 'klaxons_foule', 9, 17, .6, .08), (12.4, 'explose_7', 13.5, 17, .2, .2), (27.5, 'explose_4', 8.7, 11.8, -.5, .18), (17., 'vitre_4', 7.1, 11., .5, .06), (31., 'tole_2', .3, 2.4, -.3, .07), (8., 'immeuble_1', 27.5, 31.8, .7, .14)): place2(S, brut(k, a, b, 60, 4000, .95), t, p, g, .7)
    nappe2('a_panique', S, 3.)
    d = 38.; r = H('aruines'); L = lambda k: sf.info(os.path.join(CACHE, 'dl', k+'.wav')).duration; S = tapis('feu_1', 1, min(40, L('feu_1')-6), d, bas=60, haut=9000)*.8; n = S.shape[1]; q = tapis('feu_3', 1, min(40, L('feu_3')-6), d, bas=300, haut=9000)[:, :n]; S[:, :q.shape[1]] += q*.35; q = large('vent_gronde', 5, d, 40, 700)[:, :n]; S[:, :q.shape[1]] += q*.8
    x = brut('sirene_3', 10, 26.2, 200, 3500); x = glisse(x, 1., .55, 2.); place2(S, fondu(x, 4, 5), 2.5, -.4, .13, .7)
    for t, k, a, b, p, g in ((6., 'briques', 13.2, 16.4, .5, .14), (14.5, 'eboulis_leger', 9, 13, -.6, .1), (21.4, 'briques', 8.1, 10.4, -.2, .12), (24.5, 'tole_grince', 2.4, 7.6, .6, .09), (29.6, 'beton', 27.6, 30.2, .3, .13), (32., 'tole_crie', 21, 25, -.5, .05), (11., 'verre_petit', 34.5, 36, .2, .04)): place2(S, brut(k, a, b, 80, 6000, .85), t, p, g, .45)
    nappe2('a_ruines', S, 3.)
@recette
def nappes_guerre():
    x = lit('sirene_1', 2, 51); x = filt(x, 180, 6500, 3); S = reverb(x/np.abs(x).max(), 3.6, .38, 2400, 'sirene', .85)[:, :len(x)]; e = np.roll(filt(x, 250, 1800), int(.62*SR)); e[:int(.62*SR)] = 0; S += np.array([.10*e, .22*e]); nappe2('sirene', S[:, int(1.*SR):int(45*SR)], 4., -24)
    S = large('helico_1', 9, 26, 32, 7000, pan=.5); nappe2('helico', S, 2.5, -24)
    d = 30.; S = large('char_1', 4, d, 30, 6000)*1.; n = S.shape[1]; q = large('char_2', 14, d, 200, 6500)[:, :n]; S[:, :q.shape[1]] += q*.45; q = large('char_3', 60, d, 30, 2500, ton=.88)[:, :n]; S[:, :q.shape[1]] += q*.6; nappe2('chars', S, 2.5, -24)
@recette
def nappes_espace():
    # En orbite : la poule entend d'abord son propre corps, puis, très loin, des hommes qui parlent dans le poste.
    d = 44.; n = int(d*SR); r = H('orbite'); t = np.arange(n)/SR; S = tapis('cabine', 52, 34, d, fond=4., bas=26, haut=380, ton=.62)[:, :n]*1.1; q = tapis('trou_noir', .5, 29, d, fond=4., bas=40, haut=700, ton=.7)[:, :n]; S[:, :q.shape[1]] += q*.55
    b = np.zeros(n); [pose(b, tord(battement(H(('orb', k)), .62), .8), 1.5+k*4.4, .9+.1*r.random()) for k in range(9)]; S += np.array([b, b])*.16/np.abs(b).max()*1.
    x = filt(lit('radio_espace', 8, 8+d-.2), 420, 2600, 3); f, u, Z = stft(x, SR, nperseg=2048, noverlap=1536); x = istft(gaussian_filter(np.abs(Z), (3., 3.))*np.exp(1j*np.angle(Z)), SR, nperseg=2048, noverlap=1536)[1]; w = (.35+.65*lent(len(x), .11, r)).clip(0, 1.4); x = reverb(x*w, 2.6, .5, 2200, 'radio', .8)[:, :n]; S[:, :x.shape[1]] += x/np.abs(x).max()*np.array([[.09], [.13]]); place2(S, filt(lit('radio_morse', 17, 23.5), 1500, 2900), 17.5, .7, .012, .6); place2(S, fondu(filt(lit('sifflements', 25.6, 28.), 1100, 4000), .3, .8), 31., -.6, .02, .6); nappe2('a_orbite', S, 5.)
    d = 36.; n = int(d*SR); r = H('asoleil'); S = tapis('fusee_1', 13, 27, d, fond=4., bas=26, haut=900, ton=.8)[:, :n]*1.; q = tapis('volcan_4', 160, 52, d, fond=4., bas=30, haut=1600)[:, :n]; S[:, :q.shape[1]] += q*.8; q = tapis('feu_4', 2, min(36, sf.info(os.path.join(CACHE, 'dl', 'feu_4.wav')).duration-6), d, fond=4., bas=250, haut=5000, ton=.45)[:, :n]; q = q*(.55+.3*lent(q.shape[1], .16, r)).clip(.15, 1.1); S[:, :q.shape[1]] += q*.7
    t = np.arange(S.shape[1])/SR; g = sum(a*np.sin(PI2*f*t+k)*(1+.6*np.sin(PI2*round(d*v)/d*t+k*1.7)) for k, (f, a, v) in enumerate(((49., .5, .08), (73.5, .4, .11), (98.2, .3, .05), (147.3, .16, .14), (196.5, .1, .09)))); S += np.array([g, np.roll(g, 900)])*.045; [place2(S, brut('volcan_1', a, a+4.6, 40, 2500, .75, 0, (.8, 2.)), tt, p, .2, .3) for a, tt, p in ((9.6, 7., -.4), (2.1, 22., .5))]; nappe2('a_soleil', S, 5., -28)
    # Le vide : presque rien. Une salle sans murs, un souffle de poule de loin en loin, une goutte de lumière.
    d = 46.; n = int(d*SR); r = H('avide'); S = tapis('trou_noir', .5, 29, d, fond=5., bas=70, haut=520, ton=.62)[:, :n]*.6; q = tapis('aurores_graves', 11, 12, d, fond=3., bas=200, haut=1200, ton=.6)[:, :n]; q = np.array([c*np.minimum(1, np.median(env(c, 8))*1.8/(maximum_filter1d(env(c, 8), 1200)+1e-6)) for c in q]); S[:, :q.shape[1]] += q*.22
    p = Partition(60, int(d), 'avide'); [p.note('verres', a, tt, 3.4, .3, pan=q, att=1., rel=2.4, salle=1.) for a, tt, q in (('E5', 6., -.5), ('B5', 15.5, .6), ('A5', 25., -.2), ('G#5', 34.2, .4))]; w = p.o+reverb(p.e, 5., 1., 2200, 'vide', 0.)[:, :p.o.shape[1]]; w = w[:, :n]; S[:, :w.shape[1]] += w[:, :S.shape[1]]/np.abs(w).max()*.10; [place2(S, tord(battement(H(('vd', k)), .5), .55), 3.+k*10.6, 0, .09) for k in range(4)]; nappe2('a_vide', S, 6., -33)

# ---------------------------------------------------------------- les musiques du deuxième lot
O = K+'Aerophones/Edge-blown Aerophones/Pipe Organ/'; INSTR.update({'orgue': O+'Loud', 'orgue_doux': O+'Quiet', 'orgue_pied': O+'Loud Pedal'})
PEAU = 'vsco-2-ce/VSCO 1 Percussion/drums/other/ethnic/giant/mallet/*.wav'; MAIN = 'vcsl/Membranophones/Struck Membranophones/Frame Drum/HDrumL_Hand_rr*_Sum.wav'; ROULE = 'vcsl/Membranophones/Struck Membranophones/Bass Drum 2/bassdrum_%s.wav'
CAISSE = 'vsco-2-ce/Percussion/Snare2-%s_rr*_Sum.wav'; ENCLUME = 'vsco-2-ce/Percussion/Anvil_Hit1_v%d_Sum.wav'; FREIN = 'vsco-2-ce/Percussion/BrakeDrum1_Hammer_v%d_Sum.wav'; BILLOT = 'vsco-2-ce/Percussion/LogDrumLo_MedM_v%d_rr*_Sum.wav'
# Le même air, en majeur : la phrase du film, puis sa réponse, plus haute.
MJ = 'E5:.5 E5:.5 C#6:2 B5:1 A5:2 E5:.5 E5:.5 D6:2 C#6:1 C#6:2 E5:.5 E5:.5 E6:2 D6:1 C#6:1 B5:1 F#5:1 B5:1 G#5:1 E5:1 A5:5'
MJ2 = 'E5:.5 E5:.5 E6:2 C#6:1 D6:2 F#5:.5 F#5:.5 F#6:2 D6:1 E6:2 A5:.5 B5:.5 C#6:2 B5:1 A5:2 F#5:.5 G#5:.5 A5:2 B5:1 C#6:2 B5:.5 A5:.5 B5:5'
HM = [('A2', 'C#4 E4 A4'), ('D2', 'D4 F#4 A4'), ('E2', 'D4 G#4 B4'), ('A2', 'C#4 E4 A4'), ('F#2', 'C#4 F#4 A4'), ('B2', 'D4 F#4 B4'), ('E2', 'D4 G#4 B4'), ('A2', 'C#4 E4 A4'), ('A2', 'C#4 E4 A4')]
HM2 = [('A2', 'C#4 E4 A4'), ('B2', 'D4 F#4 B4'), ('D2', 'D4 F#4 A4'), ('C#3', 'E4 A4 C#5'), ('F#2', 'C#4 F#4 A4'), ('D2', 'D4 F#4 A4'), ('B2', 'D4 F#4 B4'), ('E2', 'C#4 E4 A4'), ('E2', 'B3 E4 G#4'), ('E2', 'D4 G#4 B4')]
def assise(p, t, H, f, tr=0, m=3, harpe=.46, cor=0., choeur=0., timb=0., trem=0.):
    """L'orchestre dessous : basses, celli, altos tenus, arpège de harpe ; cors, chœur, timbales et trémolo à la demande."""
    for b, (ba, tri) in enumerate(H):
        u = t+b*m; B = mid(ba)+tr; N = [mid(n)+tr for n in tri.split()]; p.note('basse', B-(12 if B > 40 else 0), u, m*1.02, f+.06, pan=.15, att=.12, rel=.5, salle=.4); p.note('celli', B, u, m*1.02, f+.02, pan=.22, att=.15, rel=.5, salle=.45); p.note('celli', B+7, u, m*1.02, f-.14, pan=.3, att=.2, rel=.5, salle=.45)
        for n, q in zip(N, (-.3, .1, .35)):
            p.note('altos', n, u, m*1.02, f-.05, pan=q, att=.2, rel=.5, salle=.5)
            if cor: p.note('cor', n-12 if n > 64 else n, u, m, cor, pan=.4, att=.16, rel=.5, salle=.55, gonfle=(.7, 1.1, .9))
            if choeur: p.note('choeur', n+(12 if n < 64 else 0), u, m*1.02, choeur, pan=-q*1.5, att=.3, rel=.8, salle=.9)
            if trem: p.note('violons_trem', n+12, u, m, trem, pan=-.5, att=.2, rel=.4, salle=.5)
        if harpe:
            a = [B+12]+N+[N[0]+12, N[1]+12]; [p.note('harpe', n, u+i*m/6, 3, harpe-.03*(i % 2), pan=-.4, salle=.45) for i, n in enumerate(a)]
        if timb: p.coup(TIMB % (1+b % 3, 3), u, timb, .15, .45); p.coup(GC % 'f', u, timb*1.1, 0, .4)
@recette
def m_fermier():
    # La chasse à l'envers : le motif du renard, mais c'est la contrebasse qui marche derrière l'homme, et elle ne court pas.
    p = Partition(72, 84, 'fermier'); r = p.r; ha = 'A A Bb A F E A A Bb A D Eb A Bb E E A A F Bb A E A A Bb D E E'.split(); fo = {'A': (33, (57, 60, 64)), 'F': (29, (57, 60, 65)), 'E': (28, (56, 59, 65)), 'Bb': (34, (58, 62, 65)), 'D': (38, (57, 62, 65)), 'Eb': (39, (58, 63, 67))}
    so = [extrait('homme_peur', a, b, 250, 3000, 1.5, .8, seuil=None) for a, b in ((2.1, 2.95), (6., 6.7), (4.85, 5.4))]
    for b, c in enumerate(ha):
        t = b*3; f, tri = fo[c]; f1 = f if f > 27 else f+12; plein = b in range(8, 14) or b in range(18, 28)
        for i, (u, m) in enumerate(((0, 0), (.75, 0), (1.5, 12 if b % 4 == 3 else 7), (2.25, 1 if b % 2 else 0))): p.note('basse_pizz', f1+m, t+u, .8, (.7, .5, .6, .46)[i], pan=.1, salle=.3)
        p.note('basse', f1, t, 3.05, .42, pan=.2, att=.6, rel=.6, salle=.4, gonfle=(.4, 1, .7)); p.coup(MAIN, t, .34, -.25, .35, .8); p.coup(MAIN, t+.75, .14, -.25, .35, .85); p.coup(MAIN, t+2.25, .20, -.3, .35, .8)
        p.coup(GC % 'muted_mp', t, .34, 0, .4); p.coup(GC % 'muted_mp', t+.42, .2, 0, .4)
        if b % 2 == 1: x = so[(b//2) % 3]; w = np.array([x, x])*np.sin(np.pi*np.linspace(0, 1, len(x)))**.7; p.son(w, t+1.2, .20, (-.5, .5)[b//2 % 2], .5)
        if plein:
            for i in range(6): p.note('celli_spic', f1+12+(0, 0, 1, 0, 0, 7)[i], t+i*.5, .4, .40+.12*(i % 3 == 0), pan=-.35, salle=.25)
            p.coup(BILLOT % 1, t+1, .16, .5, .4); p.coup(BILLOT % 1, t+2.5, .12, .5, .4)
        if b >= 4 and b % 4 in (0, 1): p.note('violons_trem', (76, 77)[b % 2], t, 3.05, .30, pan=.45, att=.8, rel=.7, salle=.8)
        if b in (7, 13, 21, 27): p.note('altos_trem', tri[2], t, 3, .5, pan=.4, att=1., rel=.1, salle=.4, gonfle=(.2, 1.3)); p.coup(CYMB % 'roll_f1', t+.5, .16, .4, .5, d=2.4*p.b)
    I = 'A2:.5 A2:.5 F3:2 E3:1 Eb3:2 A2:.5 A2:.5 Bb2:2 A2:1 G#2:3'
    for t, inst, tr, v, q in ((11, 'celli', 0, .62, -.2), (26, 'basson', 0, .60, -.2), (53, 'celli', 0, .72, -.2), (53, 'trombone', 0, .46, .1), (68, 'basson', 12, .56, .2)): p.chant(inst, I, t, v, tr, 1., pan=q, salle=.45, att=.06, rel=.3)
    p.chant('clarinette', 'E4:.5 E4:.5 C5:2 B4:1 Bb4:3', 41, .46, 0, 1., pan=.35, salle=.6, att=.06, rel=.4); p.chant('boite', 'E6:.5 E6:.5 F6:3', 47, .34, 0, 2., pan=.4, salle=.9); p.fin('m_fermier', 2.2, 4000, q=1.5)
@recette
def m_envol():
    # Première échappée : l'air du film quitte la chambre. Il part seul, il prend l'orchestre, puis il change de ciel.
    p = Partition(84, 126, 'envol')
    for b in range(6):
        t = b*3; [p.note('violons_trem', n, t, 3.05, .26+.03*b, pan=q, att=.4, rel=.6, salle=.7) for n, q in (('E5', -.5), ('A5', -.2))]; p.note('basse', 'A1', t, 3.05, .44+.02*b, pan=.1, att=.4, rel=.6, salle=.4); [p.note('harpe', n, t+i*.5, 3, .40+.02*b, pan=-.4+.12*i, salle=.5) for i, n in enumerate(('A2 E3 A3 C#4 E4 A4' if b % 2 == 0 else 'A2 F#3 A3 D4 F#4 A4').split())]
        if b >= 3: [p.note('altos', n, t, 3.05, .30+.04*(b-3), pan=.3, att=.4, rel=.5, salle=.5) for n in (('C#4', 'E4') if b % 2 == 0 else ('D4', 'F#4'))]
    p.chant('flute', 'E5:.5 E5:.5 C#6:3 -:1 B5:1 A5:3', 5, .50, 0, 1.03, pan=.3, salle=.6, att=.06, rel=.4); p.coup(ROULE % 'cresc_med', 15.2, .5, 0, .4, d=2.); p.coup(CYMB % 'roll_f1', 16, .16, .3, .5, d=1.4)
    # Le chant aux celli et au cor, dans le grave : une grosse bête qui apprend.
    assise(p, 18, HM, .44, harpe=.46); p.chant('celli', MJ, 17, .82, -12, 1.05, pan=-.15, salle=.45, att=.06, rel=.35); p.chant('cor', MJ, 17, .60, -12, 1.02, pan=.3, salle=.55, att=.05, rel=.3); p.chant('clarinette', 'A4:3 F#4:3 G#4:3 A4:3 A4:3 B4:3 B4:3 C#5:3 E5:3', 18, .36, 0, 1., pan=.35, salle=.5, att=.2, rel=.4)
    for i, n in enumerate('E4 F#4 G#4 A4 B4 C#5 D5 E5 F#5 G#5 A5 B5'.split()): p.note('violons', n, 42+i*.25, .34, .5+.025*i, pan=-.35, salle=.4, att=.02, rel=.12); p.note('flute', mid(n)+12 if i < 6 else n, 42+i*.25, .3, .4+.02*i, pan=.35, salle=.45, att=.02, rel=.1)
    # L'orchestre entier : la réponse, plus haute.
    assise(p, 45, HM2, .56, harpe=.5, cor=.44, choeur=.34, timb=.24); p.coup(CYMB % 'hit_f1', 45, .22, .3, .6)
    p.chant('violons', MJ2, 44, .86, 0, 1.06, pan=-.3, salle=.45, att=.05, rel=.35); p.chant('violons', MJ2, 44, .62, -12, 1.06, pan=-.15, salle=.45, att=.05, rel=.35); p.chant('flute', MJ2, 44, .58, 0, 1., pan=.3, salle=.5, rel=.25); p.chant('hautbois', MJ2, 44, .44, 0, 1., pan=.2, salle=.5, rel=.2, att=.03)
    p.chant('cor', 'A3:3 B3:3 A3:2 D4:1 C#4:3 A3:2 C#4:1 D4:3 F#4:2 E4:1 E4:3 G#4:3 B4:3', 45, .66, 0, 1., pan=.4, salle=.6, att=.08, rel=.3)
    # Un ton de ciel plus haut (do majeur), les cuivres ouvrent, le chœur tient l'horizon.
    p.coup(ROULE % 'cresc_med', 72.3, .7, 0, .4, d=2.); p.coup(CYMB % 'roll_f1', 72.5, .30, .3, .5, d=2.); assise(p, 75, HM[:8], .62, tr=3, harpe=.52, cor=.56, choeur=.46, timb=.34, trem=.34); p.coup(CYMB % 'hit_f1', 75, .34, .3, .6); p.coup(GONG, 75, .24, -.2, .6); p.coup(CYMB % 'hit_f1', 87, .22, .3, .6)
    p.chant('violons', MJ, 74, .94, 3, 1.06, pan=-.3, salle=.5, att=.04, rel=.4); p.chant('violon', MJ, 74, .56, 3, 1.05, pan=-.1, salle=.5, att=.04, rel=.3); p.chant('trombone', MJ, 74, .60, 3-24, 1., pan=.1, salle=.5, att=.03, rel=.25); p.chant('flute', MJ, 74, .62, 3, 1., pan=.35, salle=.5, rel=.25); p.chant('cor', 'C4:3 F4:3 D4:2 G4:1 E4:3 C4:2 E4:1 F4:3 D4:2 G4:1 G4:3', 75, .76, 0, 1., pan=.45, salle=.6, att=.05, rel=.3); p.chant('glock', 'E6:3 C6:3 D6:3 C6:3 E6:3 F6:3 D6:3 E6:3', 75, .42, 0, 1., pan=.5, salle=.6)
    for b, n in enumerate(('C2', 'F1', 'G1', 'C2', 'A1', 'D2', 'G1', 'C2')): p.note('tuba', mid(n)+(12 if mid(n) < 29 else 0), 75+b*3, 2.9, .60, pan=.05, att=.04, rel=.3, salle=.45)
    # On plane : tout s'allège, l'air revient une dernière fois à la flûte et à la harpe, sans se poser.
    assise(p, 99, [('F2', 'C4 F4 A4'), ('C3', 'C4 E4 G4'), ('F2', 'C4 F4 A4'), ('C3', 'C4 E4 G4'), ('D2', 'D4 F4 A4'), ('G2', 'D4 G4 B4')], .42, harpe=.44, choeur=.28); p.chant('flute', 'G5:.5 G5:.5 A5:3 C6:3 G5:2 G5:.5 G5:.5 F6:2 E6:1 E6:3 D6:2 C6:1 D6:3', 98, .52, 0, 1.03, pan=.25, salle=.6, att=.05, rel=.4); p.chant('violons', 'A5:6 G5:6 A5:6', 99, .36, 0, 1.04, pan=-.4, salle=.6, att=.6, rel=1.2)
    [p.note(i, n, 117, 7.5, v, pan=q, att=a, rel=2.6, salle=.7) for i, n, v, q, a in (('basse', 'C2', .46, .1, .4), ('celli', 'G2', .42, .25, .5), ('altos', 'E4', .4, -.3, .5), ('altos', 'G4', .4, .3, .5), ('violons', 'D6', .34, -.4, .8), ('violons', 'G5', .34, -.2, .8), ('choeur', 'C5', .3, 0, .8), ('choeur', 'D5', .26, .3, 1.))]
    p.chant('celesta', 'G5:.5 G5:.5 E6:3', 119, .44, 0, 2., pan=.3, salle=.8); [p.note('harpe', n, 117+i*.25, 4, .44, pan=-.4+.1*i, salle=.6) for i, n in enumerate('C3 G3 D4 E4 G4 D5 E5 G5'.split())]; p.fin('m_envol', 3.2, 5400, boucle_=False, q=1.5)
@recette
def m_ville():
    # Cinq paliers d'un demi-ton. À chaque palier la bête a grandi. L'accordéon, lui, joue toujours la même java, de plus en plus faux.
    p = Partition(96, 160, 'ville'); r = p.r; base = [38, 39, 40, 41, 43]; suite = [0, 0, 1, 0, 0, -4, 1, 7]  # degrés du palier
    def java(t, tr, v, faux, n=8, q=.4):
        """La valse du bal, trois temps sur quatre, lames désaccordées, qui boite."""
        M = 'A4:.5 A4:.5 F5:2 E5:1 D5:2 A4:.5 A4:.5 G5:2 F5:1 E5:3 C#5:1 E5:1 G5:1 F5:3 -:1'.split(); u = 0
        for k, z in enumerate(M):
            a, d = z.split(':'); d = float(d); retard = .06*faux*np.sin(k*2.1)
            if a != '-':
                for c, g in ((0, 0), (.16+.10*faux, -.08), (-.13-.12*faux, -.10)): p.note('accordeon', mid(a)+tr+c+faux*.25*np.sin(k*1.3), t+u+max(0, retard), d*.96, v+g, pan=q+c*.3, salle=.35, att=.03, rel=.12, vib=6*faux)
            u += d
        for k in range(int(u//3)):
            for i in (1, 2): [p.note('accordeon', n+tr+faux*.2*np.sin(k+i), t+1+k*3+i, .4, v-.16, pan=q-.1, salle=.3, rel=.08) for n in ((57, 62, 65) if k % 3 != 1 else (57, 61, 67))]
        return t+u
    for b in range(40):
        t = b*4; s = b//8; k = b % 8; R = base[s]; f = R+suite[k]; tri = (f+12, f+15 if suite[k] in (0,) else f+16, f+19); calme = s == 3
        for u, g in ((0, .72), (2, .5)): p.coup(GC % ('fff' if s in (2, 4) else 'ff'), t+u, g*(.75+.09*s if not calme else .45), 0, .45); p.coup(PEAU, t+u+.02, (.24+.07*s)*(.4 if calme else 1), -.2, .4, .8)
        p.coup(TIMB % (2+b % 3, 3+(s > 1)), t+3.5, (.2+.05*s)*(.4 if calme else 1), .2, .45)
        for i, m in enumerate((0, 0, 12, 0, 1, 0, 0, 12 if k % 2 else 7)): p.note('basse_spic' if s else 'basse_pizz', f-12 if f-12 > 27 else f, t+i*.5, .45, (.46+.05*s)*(1 if i % 4 == 0 else .82), pan=.2, salle=.25) if i % (1 if s in (2, 4) else 2) == 0 else None; (p.note('celli_spic', f+m, t+i*.5, .45, .44+.06*s+.1*(i % 3 == 0), pan=-.3, salle=.25) if s in (1, 2, 4) else None)
        if s: p.note('tuba', f if f > 33 else f+12, t, 3.8, .52+.05*s if not calme else .4, pan=.05, att=.04, rel=.2, salle=.4, gonfle=(1, .75, .9))
        else: p.note('basse', f-12 if f-12 > 27 else f, t, 4.05, .44, pan=.1, att=.3, rel=.5, salle=.4)
        if s in (1, 2, 4):
            for n, q in zip(tri, (-.4, 0, .4)):
                p.note('trombone', n, t, 3.7, .48+.06*s, pan=q*.5, att=.05, rel=.2, salle=.4, gonfle=(.9, .6, 1.1))
                if s > 1: p.note('choeur', n+12, t, 4.05, .42+.04*s, pan=q, att=.15, rel=.5, salle=.8); p.note('altos_trem', n+12, t, 4, .46+.03*s, pan=.4, att=.1, rel=.3, salle=.4)
        if s in (2, 4):
            for i in range(16): p.note('violons_spic', R+36+(0, 1, 0, -1, 0, 3, 1, 0)[i % 8]+(suite[k] if suite[k] > 0 else 0), t+i*.25, .24, .44+.1*(i % 4 == 0), pan=-.45, salle=.3) if s == 4 or i % 2 == 0 else None
            p.coup(FREIN % 2, t+1, .12, .5, .5); p.coup(ENCLUME % 2, t+3, .10, .5, .5) if s == 4 else None
        if k == 7: p.coup(ROULE % 'cresc_short', t+1.2, .5, 0, .4, d=1.7); p.coup(CYMB % 'roll_f1', t+1, .16+.05*s, .4, .5, d=1.8); [p.note('violons_trem', R+36+j, t, 4, .4+.07*s, pan=-.4, att=.6, rel=.1, salle=.4, gonfle=(.2, 1.3)) for j in (0, 1)]
        if k == 0 and s: p.coup(CYMB % 'hit_f1', t, .14+.06*s, .3, .6); p.coup(GONG, t, .18+.05*s, -.1, .6)
    motif = 'A3:.5 A3:.5 F4:3 E4:1 Eb4:3 A3:.5 A3:.5 G4:3 F4:1 D4:3 -:1 A3:.5 A3:.5 Bb4:3 A4:1 G4:2 F4:1 E4:1 C#4:4'
    java(4, 0, .50, .25); java(20-1, 0, .44, .4, q=-.4)
    for s, l in ((1, (('trombone', -12, .78, -.1), ('cor', 0, .66, .35))), (2, (('trombone', -12, .86, -.1), ('cor', 0, .84, .35), ('tuba', -12, .7, .1))), (4, (('trombone', -12, .94, -.1), ('cor', 0, .92, .35), ('violons', 12, .84, -.45), ('hautbois', 12, .5, .15)))):
        for i, tr, v, q in l: p.chant(i, motif, s*32+1-(0), v, tr+base[s]-38, 1., pan=q, salle=.45, att=.02, rel=.16)
    java(64+16, 2, .42, .7); java(96, 3, .62, 1.); java(96+19.5, 3, .56, 1.5, q=-.3); java(128+6, 5, .52, 1.3)
    p.chant('basson_stac', 'D3:.5 D3:.5 A2:1 D3:1 -:1 '*4, 98, .56, 3, .9, pan=-.2, salle=.3); p.coup('vsco-2-ce/VSCO 1 Percussion/varWood/ratchet1.wav', 124, .10, .5, .4); p.fin('m_ville', 2.2, 4400, .85, cible=-18.5, q=1.5)
@recette
def m_armee():
    # Une marche qui avance sans regarder où : caisses, cuivres graves, puis des trous dans les rangs.
    p = Partition(108, 180, 'armee'); r = p.r; ha = 'D D Eb D Bb A D D Eb D G Eb D Bb A A D D F Eb D Bb Eb A G G D D Eb Eb A A D D Eb D Bb A D Eb D D Bb Eb A'.split()
    fo = {'D': (38, (57, 62, 65)), 'Eb': (39, (58, 63, 67)), 'Bb': (34, (58, 62, 65)), 'A': (33, (57, 61, 64)), 'G': (31, (58, 62, 67)), 'F': (29, (57, 60, 65))}
    for b, c in enumerate(ha):
        t = b*4; f, tri = fo[c]; mid_ = 24 <= b < 30; F = b >= 16 and not mid_; g = .7 if b < 8 else (.55 if mid_ else 1.)
        for u, v in ((0, 5), (.5, 1), (.75, 1), (1, 3), (1.5, 1), (2, 5), (2.5, 1), (2.75, 1), (3, 3), (3.25, 1), (3.5, 3), (3.75, 1)): p.coup(CAISSE % ('HitSN_v%d' % v), t+u, (.26 if v == 5 else .17 if v == 3 else .09)*g*r.uniform(.85, 1.1), .15, .35)
        if b % 8 == 7: p.coup(CAISSE % 'rollSN_v3', t+2, .22, .15, .4, d=2*p.b)
        for u in (0, 2): p.coup(GC % ('ff' if F else 'f'), t+u, (.6 if u == 0 else .42)*g, 0, .4)
        p.coup(PEAU, t+1.5, .22*g, -.3, .4); p.coup(TIMB % (2+b % 3, 4 if F else 3), t+3, .28*g, .25, .4)
        for i in range(8): p.note('celli_spic', f+(0 if f > 35 else 12)+(0, 0, 7, 0, 1, 0, 7, 0)[i], t+i*.5, .4, (.52 if i % 4 == 0 else .42)+.1*F, pan=-.35, salle=.25)
        for i in (0, 2): p.note('tuba_stac' if i else 'tuba', f if f > 28 else f+12, t+i, .5 if i else 1.6, .7 if F else .58, pan=.05, att=None if i else .03, rel=.15, salle=.4); p.note('basse_spic', f if f < 40 else f-12, t+i, .5, .62, pan=.25, salle=.25); p.note('basse_spic', f if f < 40 else f-12, t+i+1.5, .5, .52, pan=.25, salle=.25)
        if b >= 8 and not mid_:
            for n, q in zip(tri, (-.4, 0, .4)): p.note('trombone_stac', n-12, t+1, .5, .62+.1*F, pan=q*.5-.1, salle=.4); p.note('trombone_stac', n-12, t+3.5, .5, .66+.1*F, pan=q*.5-.1, salle=.4)
        if F:
            for n, q in zip(tri, (-.5, 0, .5)): p.note('choeur', n+(12 if b >= 32 else 0), t, 4.05, .50, pan=q, att=.12, rel=.5, salle=.8); p.note('altos_trem', n, t, 4, .52, pan=.4, att=.08, rel=.3, salle=.4)
        if mid_: [p.note('violons_trem', n, t, 4.05, .42, pan=q, att=.8, rel=.6, salle=.7) for n, q in ((mid('D5')+(b % 2), -.5), (mid('A5'), .4))]
        if b in (8, 16, 30, 32, 40): p.coup(CYMB % 'hit_f1', t, .22, .3, .6); p.coup(GONG, t, .24, -.1, .6)
        if b in (7, 15, 29, 39): p.coup(CYMB % 'roll_f1', t+1.5, .26, .3, .5, d=1.5); p.coup(ROULE % 'cresc_short', t+1.6, .5, 0, .4, d=1.4)
    M = 'A3:.5 A3:.5 F4:3 E4:1 D4:3 A3:.5 A3:.5 G4:3 F4:1 F4:3 A3:.5 A3:.5 Bb4:3 A4:1 G4:2 F4:1 Eb4:1 D4:3 C#4:1 A3:3'
    for t, l in ((31, (('cor', 0, .74, .35),)), (63, (('cor', 0, .84, .35), ('trombone', -12, .82, -.15))), (127, (('cor', 0, .9, .35), ('trombone', -12, .9, -.15), ('violons', 12, .84, -.4), ('hautbois', 12, .5, .1)))):
        for i, tr, v, q in l: p.chant(i, M, t, v, tr, .98, pan=q, salle=.45, att=.015, rel=.14)
    p.chant('trombone', 'D4:.5 D4:.5 Bb3:2 A3:1 Ab3:4 D4:.5 D4:.5 Eb4:3 D4:4', 99, .62, -12, 1., pan=-.1, salle=.6, att=.03, rel=.3); p.chant('clarinette', 'A4:.5 A4:.5 F5:3 E5:1 Eb5:4', 107, .5, 0, 1., pan=.3, salle=.6, rel=.3); p.chant('violons_spic', 'D6:.5 Eb6:.5 D6:.5 C#6:.5 D6:.5 A5:.5 Bb5:.5 C#6:.5 '*3, 164, .62, 0, .9, pan=-.45, salle=.3)
    p.fin('m_armee', 1.8, 4400, .85, cible=-18.5, q=1.5)
@recette
def m_terre():
    # L'air du premier jour, deux fois plus lent, à l'orgue : une berceuse chantée à une planète qu'on casse.
    p = Partition(60, 90, 'terre'); H8 = [('A1', 'E3 A3 C4'), ('F1', 'F3 A3 C4'), ('D2', 'F3 A3 D4'), ('Bb1', 'F3 Bb3 D4'), ('E2', 'E3 G#3 D4'), ('A1', 'E3 A3 C4'), ('F1', 'F3 A3 E4'), ('D2', 'F3 A3 D4'), ('E2', 'E3 B3 D4'), ('A1', 'E3 A3 E4'), ('Bb1', 'F3 Bb3 D4'), ('C2', 'E3 G3 C4'), ('F1', 'F3 A3 C4'), ('D2', 'F3 A3 D4'), ('E2', 'E3 G#3 D4')]
    for b, (ba, tri) in enumerate(H8):
        t = b*6; f = min(1, b/9) if b < 13 else .55; B = mid(ba); N = [mid(n) for n in tri.split()]; p.note('orgue_pied', B if B > 30 else B+12, t, 6.05, .55, pan=0, att=.25, rel=.9, salle=.5, gonfle=(.8, 1, .9)); p.note('basse', B if B > 27 else B+12, t, 6.05, .5, pan=.1, att=.6, rel=1., salle=.4); p.note('celli_trem', B+12, t, 6., .34+.2*f, pan=.3, att=1., rel=.8, salle=.5, gonfle=(.5, 1.1, .7))
        for n, q in zip(N, (-.5, .1, .5)): p.note('choeur', n, t, 6.1, .46+.12*f, pan=q, att=.9, rel=1.4, salle=1., gonfle=(.6, 1.1, .7)); p.note('orgue_doux', n, t, 6.05, .36+.1*f, pan=-q*.5, att=.4, rel=1., salle=.6)
        if b >= 4: [p.note('choeur', n+12, t, 6.1, .30+.16*f, pan=-q, att=1.2, rel=1.4, salle=1., gonfle=(.5, 1.1, .7)) for n, q in zip(N[1:], (-.6, .6))]
        if 6 <= b < 13: [p.note('trombone', n-12 if n > 57 else n, t, 5.8, .42+.18*f, pan=.2-.2*k, att=.5, rel=.6, salle=.6, gonfle=(.4, 1.1, .6)) for k, n in enumerate(N[:2])]
        # Le bec : deux coups brefs, un long. Le même rythme que l'air.
        for u, g in ((0, .62), (.75, .34), (1.5, .5)) if b % 2 else ((0, .62),): p.coup(GC % ('fff' if f > .6 else 'ff'), t+u, g*(.6+.5*f), 0, .6, .85); p.coup(PEAU, t+u+.01, g*.45*(.4+.6*f), -.2, .6, .7)
        p.coup(TIMB % (2+b % 3, 3), t+4.5, .16+.12*f, .2, .6); p.coup(MAIN, t+3, .14, .4, .6, .7)
        if b in (6, 9, 12): p.coup(GONG, t, .34, -.1, .7, .8)
        if b in (5, 8, 11): p.coup(ROULE % 'cresc_med', t+3.2, .5, 0, .5, d=2.6); p.coup(CYMB % 'roll_f1', t+3.6, .2, .3, .6, d=2.2)
    L = 'E4:1 E4:1 C5:4 B4:2 A4:4 E4:1 E4:1 D5:4 C5:2 B4:4 E4:1 E4:1 E5:4 D5:1 C5:1 B4:3 A4:3 G#4:4'
    p.chant('orgue_doux', L, 4, .52, 0, 1.03, pan=.1, salle=.7, att=.08, rel=.4); L2 = 'E4:1 E4:1 C5:4 B4:2 A4:4 E4:1 E4:1 F5:4 E5:2 D5:4 C5:1 B4:1 C5:3 A4:3 B4:4 G#4:2 A4:4'
    for i, tr, v, q in (('orgue', 0, .62, .05), ('cor', 0, .74, .4), ('violons', 12, .62, -.4), ('choeur', 12, .56, 0)): p.chant(i, L2, 40, v, tr, 1.03, pan=q, salle=.7, att=.06, rel=.4)
    p.chant('boite', 'E5:1 E5:1 C6:3', 80, .40, 0, 2.4, pan=.2, salle=1.); p.fin('m_terre', 4.4, 3400, .95, q=1.5)
@recette
def m_espace():
    # Entre les mondes : cloches de verre, chœur sans corps, et le cœur de la poule qui bat une fois toutes les six secondes.
    p = Partition(60, 90, 'espace'); r = p.r; H6 = [('A1', 'E4 B4', 'A3 C4'), ('F1', 'E4 C5', 'A3 C4'), ('D2', 'E4 A4', 'F3 C4'), ('Bb1', 'F4 A4', 'Bb3 D4'), ('A1', 'E4 B4', 'A3 C4'), ('E1', 'F4 B4', 'G#3 D4'), ('F1', 'G4 C5', 'A3 E4'), ('G1', 'F4 D5', 'B3 D4'), ('A1', 'E4 C#5', 'A3 E4')]
    for b, (ba, hi, lo) in enumerate(H6):
        t = b*10; B = mid(ba); p.note('basse', B if B > 27 else B+12, t, 10.1, .50, pan=.05, att=2., rel=2.4, salle=.5, gonfle=(.6, 1, .7)); p.note('orgue_doux', B+12, t, 10.1, .28, pan=0, att=2.4, rel=2.4, salle=.7)
        for n, q in zip(hi.split(), (-.6, .6)): p.note('voix', n, t+.5, 9.8, .44, pan=q, att=2.6, rel=2.6, salle=1., gonfle=(.3, 1.1, .4)); p.note('violons', mid(n)+12, t+2, 8, .22, pan=-q, att=2.8, rel=2.4, salle=.9, gonfle=(.3, 1, .4))
        for n, q in zip(lo.split(), (.4, -.4)): p.note('choeur', n, t, 10.1, .40, pan=q, att=2.2, rel=2.4, salle=1., gonfle=(.5, 1, .5)); p.note('altos', n, t, 10.1, .26, pan=-q, att=2., rel=2., salle=.6)
        for k, u in enumerate((0, 1.5, 3., 5., 7.)): n = (hi.split()+lo.split())[(k*3+b) % 4]; p.note(('verres', 'vibra_arc', 'verres')[k % 3], mid(n)+(12 if mid(n) < 72 else 0), t+u, 3.6, .42, pan=np.sin(b*1.7+k*2.3)*.8, att=.5, rel=2., salle=1.)
        for u in (0, 5.): p.coup(GC % 'muted_mp', t+u, .34, 0, .6, .8); p.coup(GC % 'muted_mp', t+u+.62, .19, 0, .6, .8)
        [p.note('harpe', n, t+.02+i*.33, 5, .38, pan=-.5+.2*i, salle=.8) for i, n in enumerate([B+24]+[mid(x) for x in lo.split()+hi.split()])]
    p.chant('celesta', 'E5:.7 E5:.7 C6:4 B5:2 A5:4', 9, .46, 0, 2., pan=.25, salle=.9); p.chant('celesta', 'E5:.7 E5:.7 D6:4 C6:2 B5:5', 29, .44, 0, 2., pan=-.25, salle=.9); p.chant('violon', 'E5:.7 E5:.7 E6:4 D6:2 C6:2 B5:2 A5:3 G#5:5', 49, .44, 0, 1.04, pan=.15, salle=.9, att=.15, rel=.8); p.chant('cor', 'E4:1 E4:1 C5:4 B4:3 A4:4 C#5:6', 69, .50, 0, 1.03, pan=.4, salle=.9, att=.15, rel=.8); p.chant('boite', 'E6:.7 E6:.7 C#7:3', 83, .40, 0, 2., pan=-.2, salle=1.); p.fin('m_espace', 5., 3600, 1.05, q=1.5)
@recette
def m_soleil():
    # Le Soleil : un seul long crescendo, l'orgue ouvert en grand, l'air en majeur, trop fort, trop beau. Puis on l'avale.
    p = Partition(72, 90, 'soleil'); HS = [('A1', 'A3 E4 B4'), ('A1', 'A3 E4 C5'), ('F1', 'A3 E4 C5'), ('F1', 'A3 F4 C5'), ('D2', 'A3 F4 D5'), ('E2', 'G#3 E4 D5')]
    for b, (ba, tri) in enumerate(HS):
        t = b*6; f = b/6; B = mid(ba); N = [mid(n) for n in tri.split()]; p.note('orgue_pied', B if B > 30 else B+12, t, 6.05, .5+.1*f, att=.5, rel=.6, salle=.5); p.note('basse', B if B > 27 else B+12, t, 6.05, .5+.15*f, pan=.1, att=.5, rel=.6, salle=.4)
        for n, q in zip(N, (-.5, 0, .5)): p.note('choeur', n, t, 6.05, .40+.22*f, pan=q, att=1., rel=.9, salle=1., gonfle=(.6, 1.1, .8)); p.note('violons_trem', n+12, t, 6.05, .34+.26*f, pan=-q, att=.8, rel=.5, salle=.6); p.note('orgue_doux', n, t, 6.05, .30+.2*f, pan=q*.5, att=.6, rel=.6, salle=.6)
        for i in range(12): p.note('harpe', ([B+24]+N+[N[0]+12, N[1]+12])[(0, 2, 1, 3, 2, 4, 3, 5, 4, 3, 2, 1)[i]], t+i*.5, 2, .40+.12*f, pan=-.4, salle=.5)
        for i in range(2 if b < 3 else 4): p.coup(GC % 'f', t+i*(3 if b < 3 else 1.5), (.3+.25*f)*(1 if i == 0 else .7), 0, .5); p.coup(TIMB % (2+b % 3, 3), t+i*(3 if b < 3 else 1.5)+.02, .16+.2*f, .2, .5)
    p.chant('cor', 'E4:1 E4:1 C5:4 B4:2 A4:4 E4:1 E4:1 D5:4 C5:2 B4:4', 10, .66, 0, 1.03, pan=.35, salle=.6, att=.05, rel=.4); p.chant('violons', 'E5:12 F5:6 E5:6', 12, .5, 0, 1.03, pan=-.4, salle=.6, att=1., rel=.6); p.coup(ROULE % 'cresc_med', 33.2, .8, 0, .5, d=2.3); p.coup(CYMB % 'roll_f1', 33, .36, .3, .5, d=2.5)
    # Plein jour.
    assise(p, 36, HM, .66, harpe=.5, cor=.62, choeur=.54, timb=.36, trem=.40); [p.coup(CYMB % 'hit_f1', t, g, .3, .6) for t, g in ((36, .4), (48, .28), (57, .3))]; p.coup(GONG, 36, .36, -.1, .7)
    for i, tr, v, q in (('violons', 0, .95, -.35), ('violons', 12, .5, -.2), ('orgue', 0, .66, .05), ('trombone', -24, .72, .1), ('cor', -12, .80, .4), ('choeur', 0, .58, 0)): p.chant(i, MJ, 35, v, tr, 1.05, pan=q, salle=.55, att=.04, rel=.35)
    for b, (ba, tri) in enumerate(HM): B = mid(ba); p.note('orgue_pied', B-12 if B > 40 else B, 36+b*3, 3.05, .62, att=.05, rel=.4, salle=.5); [p.note('orgue', mid(n), 36+b*3, 3.05, .5, pan=q, att=.05, rel=.4, salle=.55) for n, q in zip(tri.split(), (-.3, 0, .3))]; p.note('tuba', B if B > 33 else B+12, 36+b*3, 2.9, .64, att=.04, rel=.2, salle=.45)
    # La gorge : la lumière glisse vers le grave, accord par accord, se tord, et s'éteint d'un coup.
    for b, (ba, tri) in enumerate((('A2', 'C#4 E4 A4'), ('G2', 'B3 E4 G4'), ('F2', 'A3 C4 F4'), ('Eb2', 'G3 Bb3 Eb4'), ('D2', 'F3 A3 D4'), ('Bb1', 'D3 F3 Bb3'))):
        t = 63+b*2; B = mid(ba); f = .66+.05*b; p.note('orgue_pied', B if B > 30 else B+12, t, 2.05, f, att=.05, rel=.12, salle=.4); p.coup(GC % 'fff', t, .6, 0, .4); p.coup(TIMB % (2+b % 3, 4), t+1, .36, .2, .4)
        for n, q in zip(tri.split(), (-.4, 0, .4)): p.note('choeur', mid(n)+12, t, 2.05, f-.06, pan=q, att=.05, rel=.12, salle=.6); p.note('trombone', n if mid(n) < 65 else mid(n)-12, t, 2., f, pan=q*.5, att=.04, rel=.1, salle=.4); p.note('orgue', n, t, 2.05, f-.1, pan=-q, att=.04, rel=.12, salle=.4); p.note('violons_trem', mid(n)+24 if mid(n) < 62 else mid(n)+12, t, 2.05, f, pan=-.4, att=.05, rel=.1, salle=.4)
    p.coup(CYMB % 'roll_f1', 72, .4, .3, .3, d=2.4); p.coup(ROULE % 'cresc_med', 72.2, .9, 0, .3, d=2.3); p.coup(GC % 'fff', 75.1, .9, 0, .9, .7)
    p.note('verres', 'E5', 77.5, 6, .40, pan=-.3, att=1., rel=3., salle=1.); p.chant('boite', 'E5:.8 E5:.8 C6:4', 80, .36, 0, 2.2, pan=.1, salle=1.); p.note('basse', 'A1', 79, 8, .30, att=2., rel=3., salle=.6); p.fin('m_soleil', 3.6, 4600, boucle_=False, cible=-18.5, q=1.5)
@recette
def m_vide():
    # Presque rien : l'air du début, dont il ne reste que les trois premières notes, et la place des autres.
    p = Partition(54, 54, 'vide'); p.chant('boite', 'E5:.6 E5:.6 C6:4', 3, .50, 0, 2.4, pan=.1, salle=1.); p.chant('boite', 'E5:.6 E5:.6 -:5 B5:3', 17, .44, 0, 2.4, pan=.1, salle=1.); p.chant('boite', 'E5:.6 E5:.6 F5:4', 32, .46, 0, 2.4, pan=.1, salle=1.); p.note('boite', 'E5', 46, 4, .40, pan=.1, salle=1.)
    for t, n, d, q in ((0, 'A4', 11, -.4), (11, 'E5', 9, .5), (20, 'G#4', 9, -.5), (29, 'A4', 10, .4), (39, 'B4', 9, -.3), (47, 'E5', 7, .3)): p.note('verres', n, t, d*.6, .36, pan=q, att=2., rel=4., salle=1.)
    for t, n, d in ((0, 'A1', 19), (19, 'E2', 10), (29, 'F1', 11), (40, 'E1', 14)): p.note('basse', n if mid(n) > 27 else mid(n)+12, t, d, .36, pan=0, att=3., rel=3.5, salle=.6, gonfle=(.5, 1, .5)); p.note('voix', mid(n)+(31 if n[0] != 'F' else 28), t+2, d-3, .28, pan=(-.5, .5)[t % 2], att=3., rel=4., salle=1., gonfle=(.3, 1, .3))
    p.chant('violon', 'C6:5 B5:6', 23, .28, 0, 1.03, pan=.3, salle=1., att=.8, rel=1.5); p.note('piano', 'A2', 9, 6, .34, pan=-.2, salle=.9); p.note('piano', 'E2', 40.5, 6, .32, pan=-.2, salle=.9)
    for t in (12, 25, 38, 51): p.coup(GC % 'muted_mp', t, .20, 0, .7, .8); p.coup(GC % 'muted_mp', t+.6, .11, 0, .7, .8)
    p.fin('m_vide', 5., 3000, 1.1, cible=-23, q=1.5)
@recette
def m_fin():
    # L'air entier, pour la dernière fois. D'abord un vieux piano, seul. Puis tout ce qu'il a traversé vient jouer avec lui.
    p = Partition(66, 121, 'fin')
    p.chant('piano', A1, 1, .56, 0, 1.6, pan=0, salle=.45)
    for b, (ba, ac) in enumerate(HA1):
        if b >= 2: p.note('piano', mid(ba), 2+b*3, 3, .40, pan=-.15, salle=.45); a = ac.split(); p.note('piano', a[1], 2+b*3+1, 2, .32, pan=-.1, salle=.45); p.note('piano', a[2], 2+b*3+2, 1.4, .30, pan=-.1, salle=.45)
    p.note('verres', 'E5', 14, 9, .26, pan=.5, att=2., rel=2.5, salle=1.)
    # Deuxième phrase : un violon, un violoncelle, la harpe du premier matin.
    t0 = 25; p.chant('violon', A2, t0, .60, 0, 1.04, pan=.12, salle=.6, att=.08, rel=.35)
    for b, (ba, ac) in enumerate([('A2', 'E3 A3 C4 E4'), ('F2', 'C3 F3 A3 E4'), ('D2', 'D3 A3 D4 F4'), ('F2', 'C3 A3 D4 F4'), ('A2', 'E3 A3 C4 E4'), ('E2', 'B2 E3 G#3 D4'), ('A2', 'E3 A3 C4 E4')]):
        t = 26+b*3; a = ac.split(); [p.note('harpe', n, t+i*.5, 3.4, .44 if i == 0 else .36, pan=-.35, salle=.45) for i, n in enumerate([ba, a[0], a[1], a[2], a[3], a[2]])]; p.note('celli', ba, t, 3.05, .40+.01*b, pan=.25, att=.3, rel=.6, salle=.5)
        if b >= 2: [p.note('altos', n, t, 3.05, .30+.02*b, pan=q, att=.4, rel=.6, salle=.5) for n, q in zip(a[1:3], (-.3, .3))]
        if b >= 3: p.note('basse', mid(ba)-(12 if mid(ba) > 43 else 0), t, 3.05, .42, pan=.1, att=.3, rel=.6, salle=.4)
    # Le jour se lève en majeur.
    for n, q in (('E4', -.3), ('B4', .3), ('G#4', 0)): p.note('choeur', n, 47, 5.1, .42, pan=q, att=1.6, rel=.6, salle=.9, gonfle=(.2, 1.2))
    p.note('basse', 'E2', 47, 5.1, .54, pan=.1, att=.6, rel=.4, salle=.4); p.note('orgue_doux', 'E3', 47, 5.1, .34, att=1.6, rel=.6, salle=.6); p.note('violons_trem', 'E5', 47, 5.1, .5, pan=-.4, att=1.4, rel=.3, salle=.5, gonfle=(.2, 1.3)); p.coup(ROULE % 'cresc_med', 48.9, .7, 0, .45, d=2.8); p.coup(CYMB % 'roll_f1', 49.2, .26, .3, .5, d=2.6)
    assise(p, 52, HM, .56, harpe=.5, cor=.46, choeur=.40, timb=.22); p.coup(CYMB % 'hit_f1', 52, .26, .3, .6); p.coup(GONG, 52, .20, -.1, .6)
    for i, tr, v, q in (('violons', 0, .86, -.3), ('violon', 0, .5, -.1), ('flute', 0, .56, .3), ('celli', -12, .62, .2)): p.chant(i, MJ, 51, v, tr, 1.06, pan=q, salle=.5, att=.05, rel=.35)
    p.chant('cor', 'A3:3 A3:3 B3:3 C#4:3 C#4:3 D4:3 D4:3 C#4:2 E4:1', 52, .60, 0, 1., pan=.4, salle=.6, att=.08, rel=.3)
    # La réponse, au sommet : l'orgue et le chœur, et la petite boîte à musique qui s'entend quand même.
    p.coup(ROULE % 'cresc_short', 76.6, .6, 0, .45, d=1.4); p.coup(CYMB % 'roll_f1', 76, .32, .3, .5, d=1.8); assise(p, 79, HM2, .64, harpe=.52, cor=.58, choeur=.52, timb=.34, trem=.34); [p.coup(CYMB % 'hit_f1', t, g, .3, .6) for t, g in ((79, .36), (85, .22), (91, .24))]; p.coup(GONG, 79, .28, -.1, .6)
    for i, tr, v, q in (('violons', 0, .94, -.3), ('violons', -12, .66, -.15), ('flute', 0, .60, .3), ('trombone', -24, .60, .1), ('orgue', 0, .50, .05), ('choeur', 0, .52, 0)): p.chant(i, MJ2, 78, v, tr, 1.06, pan=q, salle=.55, att=.05, rel=.4)
    for b, (ba, _) in enumerate(HM2): B = mid(ba); p.note('orgue_pied', B-12 if B > 42 else B, 79+b*3, 3.05, .52, att=.06, rel=.5, salle=.5)
    p.chant('boite', 'E6:.5 E6:.5 E7:3', 84, .50, 0, 2., pan=.3, salle=.8)
    # Tout s'efface. Trois notes, comme au premier écran. Et la dernière s'ouvre au lieu de se fermer.
    for i, n, v, q, a in (('basse', 'A1', .5, .1, .3), ('celli', 'E3', .42, .25, .3), ('altos', 'A3', .4, -.3, .3), ('altos', 'C#4', .4, .3, .3), ('choeur', 'E4', .36, -.4, .5), ('choeur', 'A4', .36, .4, .5), ('violons', 'E5', .34, -.4, .6), ('orgue_doux', 'A2', .30, 0, .5)): p.note(i, n, 109, 5.5, v, pan=q, att=a, rel=3., salle=.7, gonfle=(1, .8, .4))
    [p.note('harpe', n, 109+i*.3, 4, .46-.01*i, pan=-.4+.1*i, salle=.6) for i, n in enumerate('A2 E3 A3 C#4 E4 A4 C#5 E5'.split())]; p.chant('boite', 'E5:.6 E5:.6 C#6:4', 112.5, .50, 0, 2.2, pan=.1, salle=.9); p.note('verres', 'B5', 114, 3, .30, pan=-.4, att=1., rel=3., salle=1.); p.note('verres', 'E5', 114, 3, .30, pan=.4, att=1., rel=3., salle=1.); p.fin('m_fin', 3.4, 5000, boucle_=False, q=1.5)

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
