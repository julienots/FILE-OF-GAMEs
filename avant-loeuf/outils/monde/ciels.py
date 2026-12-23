"""Ciels photographiques Poly Haven (CC0) : demi-sphère haute, soleil ramené au centre, codés t = racine(lumière/4).
python3 outils/monde/ciels.py <dossier des .hdr 2k> <projet>"""
import sys, subprocess
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter as gf
C = {'jour': ('kloofendal_48d_partly_cloudy_puresky', .42, (1.0, 1.04, .93)), 'soir': ('kloppenheim_06_puresky', .40, (1, 1, 1)), 'aube': ('belfast_sunset_puresky', .46, (1.02, 1, .98)), 'couvert': ('kloppenheim_07_puresky', .40, (1, 1, 1))}
for n, (i, m, t) in C.items():
	r = subprocess.run(['ffmpeg', '-v', 'error', '-i', f'{sys.argv[1]}/{i}.hdr', '-f', 'rawvideo', '-pix_fmt', 'gbrpf32le', '-'], capture_output=True, check=True).stdout
	a = np.frombuffer(r, '<f4').reshape(3, 1024, 2048); a = np.stack([a[2], a[0], a[1]], -1)[:512].copy()
	l = a @ [.3, .59, .11]; x = int(np.median(np.nonzero(l > np.percentile(l, 99.95))[1])); a = np.roll(a, 1024 - x, 1) * np.array(t)
	a *= m / np.median(a @ [.3, .59, .11]); a = np.where(a > 1.6, 1.6 + 2.4 * (1 - np.exp(-(a - 1.6) / 2.4)), a)
	Image.fromarray((np.sqrt(np.clip(a / 4, 0, 1)) * 255 + np.random.default_rng(1).uniform(0, 1, a.shape)).clip(0, 255).astype('u1')).save(f'{sys.argv[2]}/matieres/ciel_{n}.jpg', quality=91, subsampling=0)
	print(n, x, a[-3:].mean((0, 1)), a.mean((0, 1)))
