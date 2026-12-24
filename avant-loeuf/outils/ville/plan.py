"""Le plan de la ville : relief, rivière, rues, îlots, parcelles. Module lu par bati.py, sol.py et semis.py.
python3 outils/ville/plan.py <image.png> : dessine le plan pour contrôle. Repère : x est, z sud (nord = -z), mètres."""
import math, sys
import numpy as np
from shapely.geometry import LineString, Polygon, Point, MultiPolygon, box
from shapely.ops import unary_union
from shapely import prepare, contains_xy, distance, points

R = np.random.default_rng(1960)
u = lambda a, b: float(R.uniform(a, b))
COTE = 600.0
EAU = -3.1; LIT = -5.2

# --- Rivière : axe, largeur entre quais
RIV = [(-760, 40), (-600, 22), (-420, -4), (-240, -34), (-80, -40), (80, -22), (230, -8), (390, -34), (560, -60), (760, -40)]
LARG_RIV = 46.0
def lisse(p, pas=6.0, ferme=False):
	"""Courbe de Catmull-Rom centripète ré-échantillonnée tous les `pas` mètres."""
	p = np.asarray(p, float)
	if len(p) == 2: n = max(2, int(np.linalg.norm(p[1] - p[0]) / pas) + 1); return np.linspace(p[0], p[1], n)
	q = np.vstack([2 * p[0] - p[1], p, 2 * p[-1] - p[-2]]) if not ferme else np.vstack([p[-1], p, p[0], p[1]])
	o = []
	for i in range(1, len(q) - 2):
		a, b, c, d = q[i - 1:i + 3]; n = max(2, int(np.linalg.norm(c - b) / pas))
		for t in np.arange(n) / n: o.append(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
	if not ferme: o.append(q[-2])
	return np.array(o)
axe_riv = LineString(lisse(RIV)); riviere = axe_riv.buffer(LARG_RIV / 2, join_style=1).simplify(.15)

# --- Rues : nom, points, largeur de chaussée, largeur de trottoir, revêtement (p pavés, a asphalte, t terre), zone
RUES = [
	# Village
	("grand_route", [(64, 760), (58, 640), (40, 575), (14, 535), (-4, 505)], 6.4, 1.2, "a", "v"),
	("rue_eglise", [(-4, 505), (-20, 482), (-22, 455), (-8, 425), (12, 392), (18, 350), (8, 310)], 6.6, 1.5, "p", "v"),
	("rue_lavoir", [(-4, 505), (-52, 520), (-98, 512), (-140, 488), (-190, 480), (-300, 500)], 4.8, 1.1, "p", "v"),
	("rue_ferme", [(-22, 455), (-70, 440), (-118, 446), (-140, 488)], 4.4, 1.0, "p", "v"),
	("rue_four", [(-8, 425), (40, 438), (84, 462), (92, 510), (40, 575)], 4.6, 1.0, "p", "v"),
	("chemin_champs", [(84, 462), (150, 446), (230, 470), (380, 480), (640, 520)], 4.0, 0.0, "t", "v"),
	("rue_tilleuls", [(-70, 440), (-84, 402), (-60, 368), (18, 350)], 4.6, 1.1, "p", "v"),
	# Faubourgs
	("avenue_faubourg", [(8, 310), (-8, 240), (-34, 165), (-56, 80), (-62, 20), (-62, -100)], 9.0, 2.6, "p", "f"),
	("rue_gare", [(8, 310), (70, 286), (120, 250), (150, 206), (168, 150), (188, 80), (196, 20), (196, -90)], 8.4, 2.6, "p", "f"),
	("rue_usines", [(-300, 306), (-200, 296), (-110, 300), (8, 310)], 7.0, 1.8, "a", "f"),
	("rue_jardins", [(-300, 214), (-210, 206), (-110, 214), (-14, 226), (60, 214), (150, 206)], 6.4, 1.8, "a", "f"),
	("rue_ecoles", [(-290, 122), (-190, 116), (-110, 122), (-44, 128), (60, 132), (174, 128), (300, 118)], 6.8, 1.9, "p", "f"),
	("quai_sud", [(-640, 66), (-420, 40), (-240, 8), (-80, 2), (80, 20), (230, 34), (390, 8), (640, -8)], 8.0, 2.4, "p", "f"),
	("rue_ouest", [(-300, 306), (-306, 214), (-290, 122), (-262, 11)], 6.4, 1.8, "a", "f"),
	("rue_lilas", [(-200, 296), (-206, 206), (-188, 116), (-168, 3)], 6.0, 1.7, "a", "f"),
	("rue_ateliers", [(-110, 300), (-112, 214), (-110, 122), (-120, 1)], 6.0, 1.7, "p", "f"),
	("rue_puits", [(70, 286), (60, 214), (62, 132), (66, 19)], 6.0, 1.7, "p", "f"),
	("rue_silo", [(174, 128), (250, 140), (300, 118), (312, 26)], 6.4, 1.6, "a", "f"),
	# Capitale
	("quai_nord", [(-640, -6), (-420, -50), (-240, -82), (-80, -87), (80, -70), (230, -56), (390, -80), (640, -104)], 9.5, 3.4, "p", "c"),
	("boulevard", [(-62, -100), (-58, -150), (-42, -214), (6, -262), (48, -286)], 13.0, 4.6, "p", "c"),
	("avenue_tour", [(196, -90), (182, -140), (150, -196), (100, -246), (48, -286), (30, -350), (34, -420), (40, -470)], 13.0, 4.6, "p", "c"),
	("rue_cathedrale", [(-220, -84), (-206, -140), (-188, -196), (-160, -262), (-128, -330), (-100, -400)], 9.0, 3.0, "p", "c"),
	("rue_halles", [(-206, -140), (-140, -146), (-58, -150), (20, -148), (94, -150), (182, -140), (262, -150)], 8.6, 2.8, "p", "c"),
	("rue_arts", [(-188, -196), (-110, -206), (-42, -214), (20, -206), (76, -204), (150, -196), (240, -214)], 8.2, 2.7, "p", "c"),
	("rue_nord", [(-160, -262), (-80, -272), (6, -262)], 8.2, 2.7, "p", "c"),
	("rue_est", [(100, -246), (180, -266), (262, -276)], 8.2, 2.7, "p", "c"),
	("rue_seche", [(20, -73), (20, -148), (20, -206), (6, -262)], 7.4, 2.5, "p", "c"),
	("rue_tisse", [(110, -68), (94, -150), (76, -204)], 7.4, 2.5, "p", "c"),
	("rue_perle", [(-136, -86), (-140, -146), (-110, -206)], 7.4, 2.5, "p", "c"),
	("rue_cloitre", [(-80, -272), (-52, -340), (30, -350)], 7.4, 2.5, "p", "c"),
	("bd_est", [(286, -62), (262, -150), (240, -214), (262, -276), (240, -350), (180, -410), (40, -470)], 11.0, 3.8, "p", "c"),
	("rue_dome", [(180, -266), (152, -330), (180, -410)], 7.8, 2.6, "p", "c"),
	("rue_mansarde", [(30, -350), (90, -334), (152, -330), (240, -350)], 7.8, 2.6, "p", "c"),
	("bd_nord", [(-128, -330), (-52, -340)], 8.0, 2.6, "p", "c"),
	("bd_ouest", [(-220, -84), (-270, -150), (-262, -240), (-210, -330), (-100, -400), (40, -470)], 11.0, 3.8, "p", "c"),
	("rue_couvent", [(-262, -240), (-188, -196)], 7.4, 2.5, "p", "c"),
	("rue_vignes", [(-210, -330), (-160, -262)], 7.4, 2.5, "p", "c"),
]
# --- Places : nom, centre, rayon ou polygone, revêtement
PLACES = [("place_village", Polygon([(-52, 488), (-36, 500), (-6, 509), (4, 492), (2, 462), (-14, 440), (-40, 446), (-56, 466)]).buffer(3).buffer(-1), "d"),
	("place_etoile", Point(48, -286).buffer(33, 32), "p"), ("parvis", Polygon([(-172, -208), (-118, -214), (-104, -262), (-150, -262), (-168, -240)]), "d"),
	("place_gare", Polygon([(150, 236), (186, 246), (196, 176), (164, 166)]).buffer(2), "p"), ("esplanade_tour", Point(48, -520).buffer(62, 40), "g"), ("place_mansarde", Point(30, -350).buffer(17, 24), "p")]
PONTS = [("pont_vieux", (-62, 18), (-62, -92), 15.0), ("pont_neuf", (196, 26), (196, -66), 15.0)]
RAILS = [[(232, 214), (300, 224), (420, 236), (560, 262), (760, 300)], [(232, 222), (300, 232), (420, 244), (560, 270), (760, 308)], [(232, 232), (300, 241), (380, 250), (470, 252.5)]]

LIGNES = {n: LineString(lisse(p, 5.0)) for n, p, *_ in RUES}
INFO = {n: (l, t, r, z) for n, p, l, t, r, z in RUES}
_ch = [LIGNES[n].buffer(INFO[n][0] / 2, cap_style=1, quad_segs=6) for n in LIGNES]
chaussee = unary_union(_ch + [p for n, p, r in PLACES if r == "p"]).buffer(3.2, quad_segs=6).buffer(-3.2, quad_segs=6)      # angles arrondis aux carrefours
ponts = [LineString([a, b]).buffer(l / 2, cap_style=2) for _, a, b, l in PONTS]
eau = riviere.difference(unary_union(ponts)) if False else riviere
chaussee_t = chaussee.difference(riviere.buffer(.5))
trot = unary_union([LIGNES[n].buffer(INFO[n][0] / 2 + INFO[n][1], cap_style=1, quad_segs=6) for n in LIGNES if INFO[n][1] > 0] + [p for n, p, r in PLACES if r != "g"] + [p.buffer(5) for n, p, r in PLACES if r == "p"])
voirie = unary_union([chaussee, trot]).buffer(1.6, quad_segs=4).buffer(-1.6, quad_segs=4)
emprise_rail = unary_union([LineString(lisse(r)).buffer(4.2, cap_style=2) for r in RAILS]).buffer(2).buffer(-2)

prepare(riviere)
def _bruit(x, z, f, g):
	i, j = np.floor(x * f), np.floor(z * f); a, b = x * f - i, z * f - j; a, b = a * a * (3 - 2 * a), b * b * (3 - 2 * b)
	h = lambda p, q: np.modf(np.abs(np.sin(p * 127.1 + q * 311.7 + g * 74.7) * 43758.5453))[0]
	return ((h(i, j) * (1 - a) + h(i + 1, j) * a) * (1 - b) + (h(i, j + 1) * (1 - a) + h(i + 1, j + 1) * a) * b) * 2 - 1
def _ss(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def relief(x, z):
	"""Hauteur du sol hors rivière : presque plat, le village sur une bosse, la tour sur une butte, des collines au bord."""
	x = np.asarray(x, float); z = np.asarray(z, float)
	d = distance(points(x, z), axe_riv) - LARG_RIV / 2
	h = 2.6 * _bruit(x, z, 1 / 210, 1) + 1.1 * _bruit(x, z, 1 / 90, 2) + 1.6
	h = h + 5.5 * np.exp(-((x + 25) ** 2 + (z - 470) ** 2) / 190. ** 2) + 9.0 * _ss(-330, -500, z) * np.exp(-((x - 48) / 330.) ** 2) + 3.0 * _ss(-60, -260, z)
	r = np.maximum(np.abs(x), np.abs(z)); h = h + 46 * _ss(560, 1500, np.hypot(x, z * .9)) * (.55 + .5 * _bruit(x, z, 1 / 420, 5)) * (1 - .8 * _ss(300, 500, -z)) + _ss(460, 700, r) * 5 * _bruit(x, z, 1 / 160, 6)
	return h * _ss(4, 70, d)
def hauteur(x, z):
	h = relief(x, z); return np.where(contains_xy(riviere, np.asarray(x, float), np.asarray(z, float)), LIT, h)

# --- Îlots
domaine = box(-COTE, -COTE, COTE, COTE)
reste = domaine.difference(unary_union([voirie, riviere.buffer(1.2), emprise_rail] + [p for n, p, r in PLACES if r == "g"]))
ILOTS = [g for g in (reste.geoms if isinstance(reste, MultiPolygon) else [reste]) if g.area > 120]
quais = riviere.buffer(9).difference(riviere)

def bouts(poly, seuil=24.0):
	"""Découpe un contour en côtés (chaînes presque droites). Rend la liste ordonnée, sens horaire vu du dessus conservé."""
	p = np.array(poly.exterior.coords)[:-1]
	if Polygon(p).exterior.is_ccw: p = p[::-1]
	return p

if __name__ == "__main__":
	from PIL import Image, ImageDraw
	E = 1.0; N = int(2 * COTE * E); im = Image.new("RGB", (N, N), (120, 140, 90)); d = ImageDraw.Draw(im)
	def f(g, c):
		for q in (g.geoms if hasattr(g, "geoms") else [g]):
			if q.is_empty: continue
			d.polygon([((x + COTE) * E, (z + COTE) * E) for x, z in q.exterior.coords], fill=c)
			for h in q.interiors: d.polygon([((x + COTE) * E, (z + COTE) * E) for x, z in h.coords], fill=(120, 140, 90))
	f(riviere, (70, 100, 130)); f(voirie, (170, 165, 155)); f(chaussee, (90, 90, 95)); f(emprise_rail, (60, 50, 40))
	for q in ponts: f(q, (200, 190, 170))
	for i, g in enumerate(ILOTS): f(g, (150, 150 - i % 5 * 12, 110 + i % 7 * 14)); c = g.representative_point(); d.text(((c.x + COTE) * E, (c.y + COTE) * E), "%d:%d" % (i, g.area), fill=(0, 0, 0))
	im.save(sys.argv[1]); print(len(ILOTS))
