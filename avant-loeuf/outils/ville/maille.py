"""Maillage de la ville : un sac de sommets par morceau, écrit en brut pour conv.gd.
Par sommet : pos, nor, uv, uv2, teinte + part de ciel (rvba), c0 = (numéro du bâtiment, couche ou -1, type de travée ou -1, crasse).
Façade : uv en travées (partie entière = numéro), uv2 = taille de la travée en mètres. Autre : uv en carreaux de matière, uv2 = (0, 0)."""
import math, struct
import numpy as np
PIERRE, ENDUIT, USE, MOELLON, BRIQUE, BETON, TUILE, ARDOISE, ZINC, TOLE, METAL, BOIS, LISSE, DEBRIS, PARQUET, ARRACHE = range(16)
ECH = [2.88, 2.2, 2.6, 2.0, 1.6, 3.0, 2.4, 2.2, 2.4, 1.8, 2.0, 1.8, 2.0, 2.2, 1.6, 1.6]     # taille du carreau (m)
UP = np.array([0., 1., 0.])
V = lambda *a: np.array(a, float)
def nor(v): v = np.asarray(v, float); return v / max(math.sqrt(float(v @ v)), 1e-9)

class Maille:
	def __init__(s): s.p, s.n, s.t, s.t2, s.c, s.c0, s.i = [], [], [], [], [], [], []; s.k = 0; s.id = 0
	def face(s, P, n, T, t2, col, ao, couche, typ, crasse):
		"""Polygone convexe plan. ao : nombre ou liste par sommet."""
		P = [np.asarray(q, float) for q in P]; m = len(P); g = np.zeros(3)
		for i in range(1, m - 1): g += np.cross(P[i] - P[0], P[i + 1] - P[0])
		N = nor(g) if n is None else np.asarray(n, float); multi = N.ndim == 2; ref = N[0] if multi else N
		ao = ao if hasattr(ao, "__len__") else [ao] * m
		for j in range(m): s.p.append(P[j]); s.n.append(N[j] if multi else N); s.t.append(T[j]); s.t2.append(t2); s.c.append((col[0], col[1], col[2], ao[j])); s.c0.append((s.id, couche, typ, crasse))
		dr = g @ ref > 0
		for i in range(1, m - 1): s.i += [s.k, s.k + i + 1, s.k + i] if dr else [s.k, s.k + i, s.k + i + 1]
		s.k += m
	def mur(s, a, b, y0, y1, couche, col=(1, 1, 1), typ=-1, cw=0., ch=0., nb=0, u0=0, v0=0, ao0=.7, ao1=1., crasse=0., ya=None, yb=None):
		"""Pan vertical de a à b (xz), vu de l'extérieur a est à gauche. typ >= 0 : nb travées sur (y1-y0)/ch étages."""
		a, b = np.asarray(a, float), np.asarray(b, float); r = b - a; L = math.hypot(*r)
		if L < 1e-3 or y1 - y0 < 1e-3: return
		n = V(-r[1] / L, 0, r[0] / L); P = [V(a[0], y0 if ya is None else ya, a[1]), V(b[0], y0 if yb is None else yb, b[1]), V(b[0], y1, b[1]), V(a[0], y1, a[1])]
		if typ >= 0: e = (y1 - y0) / ch; T = [(u0, v0), (u0 + nb, v0), (u0 + nb, v0 + e), (u0, v0 + e)]; s.face(P, n, T, (L / nb, ch), col, [ao0, ao0, ao1, ao1], couche, typ, crasse)
		else:
			q = ECH[couche]; d = (a @ np.array([r[0], r[1]]) / L) / q
			s.face(P, n, [(d, P[0][1] / q), (d + L / q, P[1][1] / q), (d + L / q, y1 / q), (d, y1 / q)], (0, 0), col, [ao0, ao0, ao1, ao1], couche, -1, crasse)
	def pan(s, P, couche, col=(1, 1, 1), ao=1., crasse=0., n=None, ech=None):
		"""Pan quelconque : u horizontal, v le long de la pente."""
		P = [np.asarray(q, float) for q in P]; g = np.zeros(3)
		for i in range(1, len(P) - 1): g += np.cross(P[i] - P[0], P[i + 1] - P[0])
		N = nor(g) if n is None else nor(n)
		if n is None and N[1] < -.2 and False: N = -N
		t = np.cross(UP, N); t = V(1, 0, 0) if t @ t < 1e-4 else nor(t); b = np.cross(N, t); e = ech or ECH[couche]
		s.face(P, N, [(q @ t / e, q @ b / e) for q in P], (0, 0), col, ao, couche, -1, crasse)
	def boite(s, c, t, couche, col=(1, 1, 1), a=0., ao=1., crasse=0., faces="xXZzY", ao0=None, typ=-1):
		"""Boîte : centre, taille, rotation a autour de y."""
		c, t = np.asarray(c, float), np.asarray(t, float) / 2; ca, sa = math.cos(a), math.sin(a); X, Z = V(ca, 0, -sa), V(sa, 0, ca)
		q = lambda x, y, z: c + X * x * t[0] + UP * y * t[1] + Z * z * t[2]; a0 = ao if ao0 is None else ao0
		for f, n, co in (("X", X, ((1, -1, 1), (1, -1, -1), (1, 1, -1), (1, 1, 1))), ("x", -X, ((-1, -1, -1), (-1, -1, 1), (-1, 1, 1), (-1, 1, -1))), ("Z", Z, ((-1, -1, 1), (1, -1, 1), (1, 1, 1), (-1, 1, 1))), ("z", -Z, ((1, -1, -1), (-1, -1, -1), (-1, 1, -1), (1, 1, -1))), ("Y", UP, ((-1, 1, 1), (1, 1, 1), (1, 1, -1), (-1, 1, -1))), ("y", -UP, ((-1, -1, -1), (1, -1, -1), (1, -1, 1), (-1, -1, 1)))):
			if f in faces: s.pan([q(*k) for k in co], couche, col, [a0, a0, ao, ao] if f in "xXzZ" else ao, crasse, n)
	def ecrit(s, chemin):
		n = len(s.p); f = np.float32
		if n == 0: return 0
		with open(chemin, "wb") as h:
			h.write(struct.pack("<II", n, len(s.i)))
			for a, d in ((s.p, f), (s.n, f), (s.t, f), (s.t2, f)): h.write(np.asarray(a, d).tobytes())
			h.write(np.asarray(s.c, f).tobytes()); h.write(np.asarray(s.c0, f).tobytes()); h.write(np.asarray(s.i, np.int32).tobytes())
		return len(s.i) // 3

# --- Chaînes (suites de points xz, l'extérieur à gauche du sens de marche vu en (x, z))
def dehors(a, b): r = np.asarray(b, float) - np.asarray(a, float); L = max(math.hypot(*r), 1e-9); return np.array([-r[1] / L, r[0] / L])
def decale(ch, d, n0=None, n1=None, ferme=False, lim=1.7):
	"""Chaîne parallèle à la distance d vers l'extérieur ; n0, n1 : direction imposée aux deux bouts."""
	ch = np.asarray(ch, float); m = len(ch); o = np.zeros_like(ch)
	for i in range(m):
		if not ferme and i == 0: k = dehors(ch[0], ch[1]) if n0 is None else np.asarray(n0)
		elif not ferme and i == m - 1: k = dehors(ch[-2], ch[-1]) if n1 is None else np.asarray(n1)
		else:
			a, b = dehors(ch[i - 1], ch[i]), dehors(ch[i], ch[(i + 1) % m]); a = a if a @ a > .5 else b; b = b if b @ b > .5 else a; k = a + b; q = k @ k
			k = k * 2 / q if q > .2 else a
			L = max(math.hypot(*k), 1e-6); k = k * min(1, lim / L)
		o[i] = ch[i] + k * d
	return o
