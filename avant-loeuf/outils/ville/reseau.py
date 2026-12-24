"""Le réseau des rues : noeuds et liens que suivent les passants et les voitures. Appelé par ville.py ; rend un dictionnaire pour ville.json."""
import math
import numpy as np
from shapely.geometry import LineString, Point
import plan as P

def reseau(pas=11.0, colle=3.4):
	N = []; L = {}; grille = {}
	def noeud(x, z):
		k = (int(x // 8), int(z // 8))
		for i in range(-1, 2):
			for j in range(-1, 2):
				for n in grille.get((k[0] + i, k[1] + j), []):
					if math.hypot(N[n][0] - x, N[n][1] - z) < colle: return n
		N.append([round(float(x), 2), round(float(z), 2)]); grille.setdefault(k, []).append(len(N) - 1); return len(N) - 1
	noms = list(P.LIGNES); coupes = {n: [] for n in noms}
	for i, a in enumerate(noms):       # carrefours d'abord : les autres noeuds s'y accrochent
		for b in noms[i + 1:]:
			la, lb = P.LIGNES[a], P.LIGNES[b]; g = la.intersection(lb); pts = [q for q in (g.geoms if hasattr(g, "geoms") else [g]) if q.geom_type == "Point"]
			for m, n in ((la, lb), (lb, la)):
				for e in (m.coords[0], m.coords[-1]):
					if n.distance(Point(e)) < 6: pts.append(Point(e))
			for q in pts: coupes[a].append(la.project(q)); coupes[b].append(lb.project(q)); noeud(q.x, q.y)
	for a in noms:
		l = P.LIGNES[a]; w, t, r, z = P.INFO[a]; c = sorted(set([0.0, l.length] + coupes[a])); s = []
		for x, y in zip(c, c[1:]): n = max(1, round((y - x) / pas)); s += [x + (y - x) * k / n for k in range(n)]
		s.append(l.length); av = -1
		for x in s:
			q = l.interpolate(x)
			if abs(q.x) > 445 or q.y < -590 or q.y > 640: av = -1; continue
			n = noeud(q.x, q.y)
			if av >= 0 and n != av: L.setdefault((min(n, av), max(n, av)), [w / 2, t, "vfc".index(z), "pat".index(r)])
			av = n
	for nom, poly, r in P.PLACES:      # places : un centre relié au pourtour, réservé aux piétons
		c = poly.centroid; v = [i for i, q in enumerate(N) if poly.buffer(7).contains(Point(q))]; m = noeud(c.x, c.y)
		for i in v[::2]:
			if i != m: L.setdefault((min(i, m), max(i, m)), [0.0, 5.0, 0 if c.y > 330 else (1 if c.y > -20 else 2), 3])
	return {"n": N, "l": [[a, b, *k] for (a, b), k in L.items()]}
if __name__ == "__main__":
	r = reseau(); V = {}; print(len(r["n"]), len(r["l"]))
	for a, b, *_ in r["l"]: V.setdefault(a, set()).add(b); V.setdefault(b, set()).add(a)
	vu = {0}; f = [0]
	while f:
		for k in V[f.pop()]:
			if k not in vu: vu.add(k); f.append(k)
	print("composante", len(vu), "impasses", sum(len(v) == 1 for v in V.values()))
