"""Assemble la ville. python3 outils/ville/ville.py <dossier brut> <projet> : pâtés (.bin pour conv.gd) et matieres_ville/ville.json."""
import sys, json, os, math, time
import numpy as np
from shapely.geometry import Polygon, Point, LineString, box
from shapely.ops import unary_union
import shapely
import plan as P
from plan import u, R, hauteur
import bati as B
from bati import *
import monuments as Mo
from reseau import reseau

BRUT, PROJ = sys.argv[1], sys.argv[2]; t0 = time.time()
Mo.reserve()
CENTRE_V = (-20, 470)
def ilot_bati(k, g):
	c = g.centroid; zone = "village" if c.y > 330 else ("faubourgs" if c.y > -20 else "capitale"); nom = "p%02d" % k
	if k == PARC: return
	if zone == "capitale":
		if k in Mo.MAGASINS: Mo.magasin(nom, g); return
		for f, b, coin in lots(g, 12.5, (12.5, 17.5)):
			if libre(Polygon(np.vstack([f, b[::-1]])).buffer(0).buffer(-.6)): haussmann(nom, f, b, coin=coin)
	elif zone == "faubourgs":
		if k in ATELIERS:
			T = Tour(g); n = 0
			for f, b, coin in lots(g, 20, (30, 38)):
				if coin or n > 2: continue
				q = [f[0] , f[-1], b[-1], b[0]]; po = Polygon(q)
				if po.is_valid and libre(po): atelier(nom, [np.array(z) for z in q]); RES.append(po.buffer(1)); n += 1
		vieux = k in PLEINS
		for f, b, coin in lots(g, 10.5, (10, 15) if vieux else (15, 21), coin=(1.5, 3)):
			po = Polygon(np.vstack([f, b[::-1]])).buffer(0).buffer(-.5)
			if not libre(po): continue
			if coin or vieux:
				if coin and not vieux and u(0, 1) < .35: continue
				plain(nom, f, b, boutiques=.75 if vieux else .4)
			else:         # pavillon en retrait dans son jardin
				d = f[-1] - f[0]; L = math.hypot(*d); a = math.atan2(-d[1], d[0]); n = np.array([math.sin(a), math.cos(a)]); w, p = min(u(8, 11), L - 4), u(7.5, 9.5); c = (f[0] + f[-1]) / 2 - n * (u(3.5, 6) + p / 2) + d / L * u(-1, 1); q = rect(c, a, w, p); po = Polygon(q)
				if po.within(g.buffer(.5)) and libre(po): maison(nom, q, zone, ne=int(R.choice([1, 2, 2])), style="pavillon", croupe=u(0, 1) < .5); RES.append(po.buffer(1.2)); JARDINS.append((f[0], f[-1], n, 1))
	else:
		for f, b, coin in lots(g, 8.6, (8, 13), coin=(1, 2.5), pan=.8):
			po = Polygon(np.vstack([f, b[::-1]])).buffer(0); m = (f[0] + f[-1]) / 2; dp = math.hypot(m[0] - CENTRE_V[0], m[1] - CENTRE_V[1]); 
			if B.NB_VIL >= 27 or not libre(po.buffer(-.4)): continue
			if u(0, 1) < smooth(38, 110, dp) * .62: JARDINS.append((f[0], f[-1], dehors(f[0], f[-1]), 0)); continue
			d = f[-1] - f[0]; L = math.hypot(*d); a = math.atan2(-d[1], d[0]); n = np.array([math.sin(a), math.cos(a)]); seul = dp > 62; w = L - (u(1.5, 3) if seul else 0.02); q = rect((f[0] + f[-1]) / 2 - n * 4.1, a, w, u(7.6, 8.8)); po = Polygon(q)
			if not libre(po.buffer(-.3)): continue
			maison(nom, q, zone, ne=2 if u(0, 1) < .8 else 1, boutique=dp < 48 and u(0, 1) < .7); RES.append(po.buffer(-.4)); B.NB_VIL += 1
def smooth(a, b, x): t = min(max((x - a) / (b - a), 0), 1); return t * t * (3 - 2 * t)
B.NB_VIL = 0; JARDINS = []
def cle(k):  # l'îlot qui contient ce point
	return next(i for i, g in enumerate(P.ILOTS) if g.contains(Point(*k)))
PARC = cle((-30, -395)); ATELIERS = {cle(k) for k in ((-240, 60), (120, 80), (250, 80), (-250, 260))}; PLEINS = {cle(k) for k in ((-20, 180), (30, 180), (-20, 270), (30, 270), (95, 260), (-80, 60), (110, 170))}
Mo.batit()
ordre = sorted(range(len(P.ILOTS)), key=lambda i: (P.ILOTS[i].centroid.x + 20) ** 2 + (P.ILOTS[i].centroid.y - 470) ** 2)
for k in ordre:
	g = P.ILOTS[k]
	if 1500 < g.area < 12000 and not g.intersects(P.riviere.buffer(4)): ilot_bati(k, g)
Mo.modernes(); os.makedirs(BRUT, exist_ok=True)
print("bâtiments", len(BAT), {z: sum(b["zone"] == z for b in BAT) for z in ("village", "faubourgs", "capitale", "tour")}, "%.0f s" % (time.time() - t0))
os.makedirs(BRUT, exist_ok=True); info = {}; tot = [0, 0, 0]
for f in os.listdir(BRUT):
	if f.startswith("pate_"): os.remove(BRUT + "/" + f)
Mo.ouvrages(BRUT)
for n, ms in PATES.items():
	x = np.array(ms[0].p); info[n] = {"min": [round(float(v), 1) for v in x.min(0)], "max": [round(float(v), 1) for v in x.max(0)]}
	for i, m in enumerate(ms): t = m.ecrit("%s/pate_%s_%d.bin" % (BRUT, n, i)); tot[i] += t; info[n]["t%d" % i] = t
print("triangles : fin %d, loin %d, fer %d" % tuple(tot), "%.0f s" % (time.time() - t0))
for k, b in enumerate(BAT): b["pate"] = ""
for n, ms in PATES.items():
	for i in set(int(c[0]) for c in ms[0].c0): BAT[i]["pate"] = n
json.dump({"batiments": BAT, "pates": info, "jardins": [[round(float(v), 2) for v in (*a, *b, *n, k)] for a, b, n, k in JARDINS], "lieux": Mo.LIEUX, "reseau": reseau(), "baies": json.load(open(PROJ + "/outils/ville/baies.json"))}, open(PROJ + "/matieres_ville/ville.json", "w"), separators=(",", ":"))
