class_name Maison extends Node3D
## Une maison complète : façades, toit qui s'affaisse, quatre pièces éclairées séparément, escalier, meubles, objets à hanter,
## chemins et places pour les habitants. Le plan est écrit une fois, le miroir retourne tout.
const S = preload("res://kit/surface.gd")
const Props = preload("res://kit/props/props.gd")
const E := 0.30            # épaisseur des murs
const CL := 0.14           # cloisons
const HG := 2.75           # plafond du bas
const Y1 := 3.0            # plancher du haut
const HU := 2.45
const COUCHES := [2, 4, 8, 16]
const COUPLES := ["boulanger", "notaire", "garde"]

var d: Dictionary
var pieces: Array[Dictionary] = []
var objets: Array[Objet] = []
var portes: Array[Objet] = []
var noeuds := {}
var liens: Array = []
var places: Array[Dictionary] = []
var lits: Array[Dictionary] = []
var fenetres: Array[Dictionary] = []
var facade: Node3D
var dedans: Node3D
var habitants: Array = []
var brisee := false
var noeud_pris := false
var fumee: CPUParticles3D
var L: float
var P: float
var mir := false
var px: float
var pu: float
var zs: float
var xt: float
var xf_: float
var dz: float
var _g: Array[Geo] = []
var _ext: Geo
var _libre := {}

func X(x: float) -> float: return -x if mir else x
func V(x: float, y: float, z: float) -> Vector3: return Vector3(X(x), y, z)
func T(x: float, y: float, z: float, yaw := 0.0) -> Transform3D: return Transform3D(Basis(Vector3.UP, -yaw if mir else yaw), V(x, y, z))

func construire(data: Dictionary) -> void:
	d = data
	name = "Maison_" + d["id"]
	L = d["l"]; P = d["p"]; mir = d["miroir"]
	var h := absi(hash(d["id"]))
	px = 0.8 + 0.12 * (h % 3)
	pu = 0.5 + 0.12 * (h % 4)
	dz = P / 2 - E - 1.05
	zs = -P / 2 + E + 0.52
	xf_ = px - 0.95
	xt = xf_ - 3.3
	facade = Node3D.new(); facade.name = "Facade"; add_child(facade)
	dedans = Node3D.new(); dedans.name = "Dedans"; add_child(dedans)
	var x0 := -L / 2 + E
	var x1 := L / 2 - E
	var z0 := -P / 2 + E
	var z1 := P / 2 - E
	for r in [["Salle", x0, px - CL / 2, 0.0, HG], ["Atelier", px + CL / 2, x1, 0.0, HG], ["Chambre", x0, pu - CL / 2, Y1, HU], ["Petite chambre", pu + CL / 2, x1, Y1, HU]]:
		var n := Node3D.new()
		n.name = r[0]
		dedans.add_child(n)
		pieces.append({"nom": r[0], "node": n, "x0": r[1], "x1": r[2], "z0": z0, "z1": z1, "y": r[3], "h": r[4], "couche": COUCHES[pieces.size()], "lampe": null, "feu": null, "vitre": null, "lumiere": null})
		var g := Geo.new(h % 9973, 0.045)
		g.mir = mir
		_g.append(g)
	_ext = Geo.new(h % 9973, 0.045)
	_ext.mir = mir
	_baies()
	_murs()
	_escalier()
	_atre()
	_toit()
	_facade()
	var e := _ext.pose(facade, true, 1, "Murs")
	e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	_vitres()
	_portes()
	_chemins()
	_meubler()
	for i in 4:
		var mi := _g[i].pose(pieces[i]["node"], false, pieces[i]["couche"])
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_fondre(i)
	_g.clear()
	_ext = null

# ---------------------------------------------------------------- baies

func _baies() -> void:
	var w := 0.95
	var hw := 1.15
	var xa: float = pieces[0]["x0"] + 1.5
	fenetres = [
		{"mur": "av", "c": xa, "y": 0.95, "l": w, "h": hw, "p": 0}, {"mur": "av", "c": (px + L / 2 - E) / 2, "y": 0.95, "l": w * 1.15, "h": hw, "p": 1},
		{"mur": "av", "c": xa + 1.15, "y": Y1 + 0.8, "l": w * 0.9, "h": 1.05, "p": 2}, {"mur": "av", "c": (pu + L / 2 - E) / 2 + 0.1, "y": Y1 + 0.8, "l": w * 0.9, "h": 1.05, "p": 3},
		{"mur": "ar", "c": (px + L / 2 - E) / 2 + 0.3, "y": 1.0, "l": w, "h": 1.0, "p": 1}, {"mur": "ar", "c": (pu + L / 2 - E) / 2 - 0.2, "y": Y1 + 0.8, "l": w * 0.85, "h": 1.0, "p": 3},
		{"mur": "g", "c": 1.75, "y": Y1 + 0.8, "l": w * 0.85, "h": 1.0, "p": 2}, {"mur": "d", "c": 0.9, "y": 0.95, "l": w, "h": hw, "p": 1},
		{"mur": "d", "c": -0.9, "y": Y1 + 0.8, "l": w * 0.85, "h": 1.0, "p": 3}]
	fenetres.append({"mur": "av", "c": _xporte(), "y": -0.02, "l": 1.05, "h": 2.12, "p": 0, "porte": true})

func _xporte() -> float: return px - 1.25

## Pan de mur vertical. cote : av (+z), ar (-z), g (-x), d (+x). a0, a1 : étendue le long du mur. dans : face tournée vers la pièce.
func _mur(g: Geo, cote: String, a0: float, a1: float, plan: float, y: float, h: float, dans: bool, layer: int, tint: Color, trous: Array, ao: Array) -> void:
	var u: Vector3
	match cote:
		"av": u = Vector3.LEFT if dans else Vector3.RIGHT
		"ar": u = Vector3.RIGHT if dans else Vector3.LEFT
		"g": u = Vector3.FORWARD if dans else Vector3.BACK
		"d": u = Vector3.BACK if dans else Vector3.FORWARD
	var plus := u.x + u.z > 0.0
	var dep := a0 if plus else a1
	var o := Vector3(dep, y, plan) if cote in ["av", "ar"] else Vector3(plan, y, dep)
	var rs := []
	for t in trous:
		var c: float = t["c"]
		var deb: float = (c - t["l"] / 2 - a0) if plus else (a1 - c - t["l"] / 2)
		rs.append(Rect2(deb, t["y"] - y, t["l"], t["h"]))
	g.pan(o, u, Vector3.UP, a1 - a0, h, layer, tint, rs, ao, 0.65)

func _murs() -> void:
	var enduit := Color(d["enduit"])
	var papier := Color(d["papier"])
	var lay_ext: int = {"torchis": S.ENDUIT, "pierre": S.MURET, "brique": S.BRIQUE}[d["style"]]
	for c in ["av", "ar", "g", "d"]:
		var tr := fenetres.filter(func(f): return f["mur"] == c)
		var long: bool = c in ["av", "ar"]
		var plan: float = {"av": P / 2, "ar": -P / 2, "g": -L / 2, "d": L / 2}[c]
		_mur(_ext, c, -L / 2 if long else -P / 2, L / 2 if long else P / 2, plan, -0.35, 5.9, false, lay_ext, enduit, tr, [0.0, 0.7, 0.0, 0.0])
	for i in 4:
		var p := pieces[i]
		var g := _g[i]
		var bas := i < 2
		var lay := S.PAPIER if not bas or (i == 1 and d["metier"] in ["etude", "chapelle"]) else S.ENDUIT
		var tint := papier.lightened(0.12) if lay == S.PAPIER else Color("8f7c62").lerp(papier, 0.35)
		if i == 3: tint = papier.lerp(Color("6b6f78"), 0.35).lightened(0.1)
		var ao := [0.7, 0.8, 0.6, 0.6]
		for c in ["av", "ar", "g", "d"]:
			var tr := fenetres.filter(func(f): return f["mur"] == c and f["p"] == i)
			var plan: float = {"av": p["z1"], "ar": p["z0"], "g": p["x0"], "d": p["x1"]}[c]
			# Porte de cloison.
			if (c == "d" and i in [0, 2]) or (c == "g" and i in [1, 3]):
				tr = [{"c": dz if bas else 0.55, "y": p["y"] - 0.02, "l": 0.92, "h": 2.02}]
			var long: bool = c in ["av", "ar"]
			_mur(g, c, p["x0"] if long else p["z0"], p["x1"] if long else p["z1"], plan, p["y"], p["h"], true, lay, tint, tr, ao)
			_plinthes(g, c, p, tr, plan)
		# Embrasures.
		for f in fenetres:
			if f["p"] == i: _embrasure(g, f, tint if not f.has("porte") else Color("5a4836"))
		var trou := []
		if i == 0: trou = [Rect2(xt - p["x0"], 0, 2.75, 1.06)]
		var lx: float = p["x1"] - p["x0"]
		var lz: float = p["z1"] - p["z0"]
		# Plancher (normale +y : x × -z) puis plafond (normale -y : x × z).
		var sol_l := S.DALLE if i == 0 and d["style"] != "torchis" else (S.PARQUET if not bas or i == 1 else S.PLANCHE)
		var trs := []
		if i == 2: trs = [Rect2(xt - p["x0"], lz - 1.06, 2.75, 1.06)]
		g.pan(Vector3(p["x0"], p["y"], p["z1"]), Vector3.RIGHT, Vector3.FORWARD, lx, lz, sol_l, Color("6b5138") if sol_l != S.DALLE else Color("77706a"), trs, [0.5, 0.5, 0.5, 0.5], 0.7, sol_l != S.PARQUET)
		g.pan(Vector3(p["x0"], p["y"] + p["h"], p["z0"]), Vector3.RIGHT, Vector3.BACK, lx, lz, S.PLANCHE, Color("54422f"), trou, [0.6, 0.6, 0.6, 0.6], 0.7, true)
		# Solives.
		var n := maxi(2, roundi(lx / 1.15))
		for k in n:
			var x: float = p["x0"] + lx * (k + 0.5) / n
			var zd: float = p["z0"]
			if i == 0 and x > xt - 0.1 and x < xt + 2.85: zd += 1.1
			g.poutre(Vector3(x, p["y"] + p["h"] - 0.08, zd), Vector3(x, p["y"] + p["h"] - 0.08, p["z1"]), 0.15, 0.19, S.MADRIER, Color("4a3828"), 0.03, Vector3.UP, 0.8)
		if i == 0:
			g.poutre(Vector3(p["x0"], HG - 0.14, 0.35), Vector3(p["x1"], HG - 0.14, 0.35), 0.24, 0.28, S.MADRIER, Color("43311f"), 0.03, Vector3.UP, 0.75)
			g.poutre(Vector3(xt, HG - 0.1, p["z0"] + 1.1), Vector3(xt + 2.8, HG - 0.1, p["z0"] + 1.1), 0.12, 0.22, S.MADRIER, Color("43311f"), 0.0)
		# Poteaux d'angle.
		for q in [[p["x0"], p["z0"]], [p["x1"], p["z0"]], [p["x0"], p["z1"]], [p["x1"], p["z1"]]]:
			g.poutre(Vector3(q[0], p["y"], q[1]), Vector3(q[0], p["y"] + p["h"], q[1]), 0.17, 0.17, S.MADRIER, Color("4a3828"), 0.02, Vector3.BACK, 0.6)
	# Épaisseur du plancher autour de la trémie.
	var gg := _g[2]
	var z: float = pieces[0]["z0"] + 1.06
	gg.pan(Vector3(xt, HG, z), Vector3.RIGHT, Vector3.UP, 2.75, 0.25, S.PLANCHE, Color("54422f"), [], [0, 0, 0, 0], 1.0)
	for s in [0, 1]:
		var x: float = xt + 2.75 * s
		gg.poutre(Vector3(x, Y1 - 0.13, z), Vector3(x, Y1 - 0.13, z - 1.06), 0.06, 0.26, S.PLANCHE, Color("54422f"), 0.0)
	# Garde-corps.
	var bois := Color("4d3a29")
	gg.poutre(Vector3(xt + 0.1, Y1 + 0.95, z + 0.04), Vector3(xt + 2.8, Y1 + 0.95, z + 0.04), 0.07, 0.08, S.MADRIER, bois, 0.02)
	gg.poutre(Vector3(xt + 2.8, Y1 + 0.95, z + 0.04), Vector3(xt + 2.8, Y1 + 0.95, z - 1.06), 0.07, 0.08, S.MADRIER, bois, 0.02)
	for k in 13:
		var x := lerpf(xt + 0.1, xt + 2.8, k / 12.0)
		var gros := 0.09 if k % 12 == 0 else 0.035
		gg.poutre(Vector3(x, Y1, z + 0.04), Vector3(x, Y1 + 0.95 + (0.12 if k % 12 == 0 else 0.0), z + 0.04), gros, gros, S.MADRIER, bois, 0.01, Vector3.BACK)
	for k in 4:
		gg.poutre(Vector3(xt + 2.8, Y1, z - 0.2 - k * 0.24), Vector3(xt + 2.8, Y1 + 0.95, z - 0.2 - k * 0.24), 0.035, 0.035, S.MADRIER, bois, 0.01, Vector3.BACK)

func _plinthes(g: Geo, c: String, p: Dictionary, trous: Array, plan: float) -> void:
	var long: bool = c in ["av", "ar"]
	var a0: float = p["x0"] if long else p["z0"]
	var a1: float = p["x1"] if long else p["z1"]
	var dehors := 1.0 if c in ["ar", "g"] else -1.0
	var coupes := [a0]
	for t in trous:
		if t["y"] < p["y"] + 0.1: coupes.append_array([t["c"] - t["l"] / 2 - 0.06, t["c"] + t["l"] / 2 + 0.06])
	coupes.append(a1)
	var pt := func(a: float, y: float, o: float) -> Vector3:
		return Vector3(a, y, plan + o * dehors) if long else Vector3(plan + o * dehors, y, a)
	for k in range(0, coupes.size(), 2):
		g.poutre(pt.call(coupes[k], p["y"] + 0.07, 0.015), pt.call(coupes[k + 1], p["y"] + 0.07, 0.015), 0.045, 0.15, S.PLANCHE, Color("3f3024"), 0.0, Vector3.UP, 0.7)
	# Chambranles.
	for t in trous:
		var b := Color("46352a")
		var e0: float = t["c"] - t["l"] / 2 - 0.05
		var e1: float = t["c"] + t["l"] / 2 + 0.05
		var bas: float = maxf(t["y"], p["y"])
		var haut: float = t["y"] + t["h"]
		var tr := Vector3.BACK if not long else Vector3.RIGHT
		for e in [e0, e1]: g.poutre(pt.call(e, bas, 0.02), pt.call(e, haut + 0.05, 0.02), 0.06 if not long else 0.11, 0.11 if not long else 0.06, S.MADRIER, b, 0.008, tr if not long else Vector3.BACK)
		g.poutre(pt.call(e0 - 0.09, haut + 0.06, 0.025), pt.call(e1 + 0.09, haut + 0.06, 0.025), 0.07, 0.13, S.MADRIER, b, 0.01)
		if t["y"] > p["y"] + 0.1:
			g.poutre(pt.call(e0 - 0.08, bas - 0.03, 0.06), pt.call(e1 + 0.08, bas - 0.03, 0.06), 0.2, 0.05, S.MADRIER, b, 0.0)

func _embrasure(g: Geo, f: Dictionary, tint: Color) -> void:
	var c: float = f["c"]
	var l: float = f["l"]
	var y: float = f["y"]
	var h: float = f["h"]
	var long: bool = f["mur"] in ["av", "ar"]
	var s := 1.0 if f["mur"] in ["av", "d"] else -1.0
	var pl: float = (P if long else L) / 2 - E
	var ax := Vector3.RIGHT if long else Vector3.BACK
	var nz := (Vector3.BACK if long else Vector3.RIGHT) * s
	var o := nz * pl + ax * c + Vector3.UP * y
	for q in [-1.0, 1.0]:
		var bord: Vector3 = o + ax * q * l / 2
		var nn: Vector3 = -ax * q
		# u x w = nn avec w = haut
		var u := Vector3.UP.cross(nn)
		var dep := bord if u.dot(nz) > 0.0 else bord + nz * E
		g.pan(dep, u, Vector3.UP, E, h, S.ENDUIT, tint, [], [0, 0, 0, 0], 1.0)
	var u2 := ax if ax.cross(nz).y > 0.0 else -ax
	g.pan(o - u2 * l / 2, u2, nz, l, E, S.PLANCHE, Color("5b4733"), [], [0, 0, 0, 0], 1.0)
	g.pan(o + Vector3.UP * h + u2 * l / 2, -u2, nz, l, E, S.ENDUIT, tint, [], [0, 0, 0, 0], 1.0)
	if f.has("porte"): return
	var bois := Color("4b3827")
	var q0 := o + nz * (E - 0.16)
	for x in [-l / 2 + 0.03, 0.0, l / 2 - 0.03]: g.poutre(q0 + ax * x, q0 + ax * x + Vector3.UP * h, 0.05, 0.05, S.MADRIER, bois, 0.0, nz)
	for k in 4: g.poutre(q0 - ax * l / 2 + Vector3.UP * lerpf(0.03, h - 0.03, k / 3.0), q0 + ax * l / 2 + Vector3.UP * lerpf(0.03, h - 0.03, k / 3.0), 0.04, 0.04 if k % 3 else 0.06, S.MADRIER, bois, 0.0)

# ---------------------------------------------------------------- escalier, âtre

func _escalier() -> void:
	var g := _g[0]
	var n := 13
	for k in n:
		var h := Y1 * (k + 1) / n
		var x := xf_ - 3.3 * (k + 0.5) / n
		var w := 3.3 / n
		g.bloc(Vector3(x, h - 0.025, zs), Vector3(1.04, 0.05, w + 0.05), S.PLANCHE, Color("6a5038"), Basis(Vector3.UP, PI / 2), 0.9)
		g.pan(Vector3(x + w / 2, h - Y1 / n, zs + 0.5), Vector3.FORWARD, Vector3.UP, 1.0, Y1 / n - 0.03, S.PLANCHE, Color("4d3a2a"), [], [0, 0, 0, 0], 2.0)
		g.pan(Vector3(x - w / 2, 0, zs + 0.5), Vector3.RIGHT, Vector3.UP, w, h - 0.04, S.PLANCHE, Color("4a3929"), [], [0.5, 0, 0, 0], 0.8, true)
	g.poutre(Vector3(xf_ + 0.05, 0.12, zs + 0.52), Vector3(xf_ - 3.3, Y1 + 0.02, zs + 0.52), 0.05, 0.22, S.MADRIER, Color("43311f"), 0.0)
	# Main courante.
	g.poutre(Vector3(xf_ + 0.02, 1.02, zs + 0.5), Vector3(xf_ - 2.0, 1.02 + 2.0 * Y1 / 3.3, zs + 0.5), 0.06, 0.07, S.MADRIER, Color("4d3a29"), 0.02)
	for k in 6:
		var x := xf_ + 0.02 - k * 0.39
		g.poutre(Vector3(x, maxf(0.0, (xf_ - x) * Y1 / 3.3), zs + 0.5), Vector3(x, 1.02 + (xf_ - x) * Y1 / 3.3, zs + 0.5), 0.04 if k else 0.1, 0.04 if k else 0.1, S.MADRIER, Color("4d3a29"), 0.01, Vector3.BACK)

func _atre() -> void:
	var g := _g[0]
	var x: float = pieces[0]["x0"]
	var z := 0.35
	var pierre := Color("6f665b")
	for s in [-1.0, 1.0]:
		for k in 4:
			g.bloc(Vector3(x + 0.26 + 0.01 * (k % 2), 0.16 + k * 0.3, z + s * 0.78), Vector3(0.3, 0.29, 0.54), S.ROCHE if k % 2 else S.MOELLON, pierre.darkened(0.06 * (k % 3)), Basis(Vector3.UP, PI / 2), 0.9)
	g.poutre(Vector3(x + 0.3, 1.36, z - 1.05), Vector3(x + 0.3, 1.36, z + 1.05), 0.52, 0.2, S.MADRIER, Color("3a2a1c"), 0.02)
	g.poutre(Vector3(x + 0.32, 1.49, z - 1.12), Vector3(x + 0.32, 1.49, z + 1.12), 0.62, 0.05, S.PLANCHE, Color("4a3625"), 0.01)
	# Hotte.
	var a := [Vector3(x + 0.5, 1.5, z + 0.95), Vector3(x + 0.5, 1.5, z - 0.95), Vector3(x + 0.26, HG, z - 0.6), Vector3(x + 0.26, HG, z + 0.6)]
	var n: Vector3 = (a[3] - a[0]).cross(a[1] - a[0]).normalized()
	if n.x < 0: n = -n
	g.tri(a[0], a[1], a[2], n, Vector3.FORWARD, S.ENDUIT, Color("81715c"))
	g.tri(a[0], a[2], a[3], n, Vector3.FORWARD, S.ENDUIT, Color("81715c"))
	for s in [[0, 3, 1.0], [1, 2, -1.0]]:
		var m := Vector3(0, 0.4, s[2]).normalized()
		g.tri(a[s[0]], a[s[1]], Vector3(x, HG, z + s[2] * 0.6), m, Vector3.RIGHT, S.ENDUIT, Color("6f614e"))
		g.tri(a[s[0]], Vector3(x, HG, z + s[2] * 0.6), Vector3(x, 1.5, z + s[2] * 0.95), m, Vector3.RIGHT, S.ENDUIT, Color("6f614e"))
	# Foyer noirci.
	g.pan(Vector3(x + 0.02, 0.0, z + 0.65), Vector3.FORWARD, Vector3.UP, 1.3, 1.28, S.CENDRE, Color("1c1815"), [], [0.0, 0.8, 0.3, 0.3], 0.5)
	g.bloc(Vector3(x + 0.36, 0.05, z), Vector3(1.36, 0.1, 0.72), S.DALLE, Color("4a443e"), Basis(Vector3.UP, PI / 2))
	for k in 4:
		var yy := 0.16 + 0.09 * (k / 2)
		g.poutre(Vector3(x + 0.18 + 0.12 * (k % 2), yy, z - 0.34 + 0.05 * k), Vector3(x + 0.26 + 0.1 * (k % 2), yy + 0.03, z + 0.36 - 0.04 * k), 0.1, 0.1, S.ECORCE, Color("2c2018"), 0.01)

# ---------------------------------------------------------------- toit et façades

func _toit() -> void:
	var g := _ext
	var he := 5.45
	var ov := 0.55
	var hr: float = {4: 2.5, 5: 2.9, 27: 3.2}[int(d["toit"])]
	var hx := L / 2 + 0.42
	var lay: int = d["toit"]
	var tint: Color = {4: Color("6e3f30"), 5: Color("454c58"), 27: Color("6b5b43")}[lay]
	var pente := Vector3(0, hr, -P / 2).normalized()
	var ls := Vector2(P / 2, hr).length() + ov
	var graine := float(absi(hash(d["id"])) % 50)
	for s in [1.0, -1.0]:
		var w := Vector3(0, pente.y, pente.z * s)
		var o := Vector3(-hx * s, he, P / 2 * s) - w * ov
		var ond := func(p: Vector3, x: float, y: float) -> Vector3:
			var k := y / ls
			var ventre := 0.16 * sin(PI * x / (2 * hx)) * (0.35 + 0.65 * k) + 0.07 * sin(PI * k)
			return p + Vector3(0, -ventre + 0.035 * sin(x * 1.7 + graine) * sin(k * 4.0 + 1.0), 0)
		g.pan(o, Vector3.RIGHT * s, w, 2 * hx, ls, lay, tint, [], [0, 0, 0, 0], 0.55, false, ond)
		var nn: Vector3 = (Vector3.RIGHT * s).cross(w).normalized()
		g.pan(o + Vector3.RIGHT * s * 2 * hx - nn * 0.1, Vector3.LEFT * s, w, 2 * hx, ls, S.PLANCHE, Color("3a2d22"), [], [0, 0, 0, 0], 0.9, true, func(p, x, y): return ond.call(p, 2 * hx - x, y))
		# Rives.
		for e in [-hx, hx]:
			g.poutre(Vector3(e, he, P / 2 * s) - w * ov - nn * 0.05, Vector3(e, he + hr, 0) - nn * 0.05, 0.05, 0.2, S.MADRIER, Color("3b2c20"), 0.02, nn)
		g.poutre(Vector3(-hx, he, P / 2 * s) - w * ov - nn * 0.05, Vector3(hx, he, P / 2 * s) - w * ov - nn * 0.05, 0.06, 0.14, S.MADRIER, Color("3b2c20"), 0.02)
		for k in 9:
			var x := lerpf(-L / 2, L / 2, k / 8.0)
			g.poutre(Vector3(x, he, P / 2 * s) - w * (ov - 0.06) - nn * 0.16, Vector3(x, he, P / 2 * s) + w * 0.2 - nn * 0.16, 0.09, 0.12, S.MADRIER, Color("3b2c20"), 0.0)
	# Faîtage.
	for k in 14:
		var a := lerpf(-hx, hx, k / 14.0)
		var b := lerpf(-hx, hx, (k + 1) / 14.0)
		var ya := he + hr - 0.16 * sin(PI * (a + hx) / (2 * hx))
		var yb := he + hr - 0.16 * sin(PI * (b + hx) / (2 * hx))
		g.poutre(Vector3(a, ya + 0.02, 0), Vector3(b + 0.03, yb + 0.05, 0), 0.26, 0.12, lay if lay != 5 else S.ROUILLE, tint.lightened(0.05) if lay != 5 else Color("4a4f55"), 0.0)
	# Pignons.
	var ep: int = {"torchis": S.ENDUIT, "pierre": S.MURET, "brique": S.BRIQUE}[d["style"]]
	for s in [1.0, -1.0]:
		var x: float = s * L / 2
		g.tri(Vector3(x, he + 0.05, P / 2), Vector3(x, he + 0.05, -P / 2), Vector3(x, he + hr, 0), Vector3(s, 0, 0), Vector3(0, 0, -s), ep, Color(d["enduit"]))
		if d["style"] == "torchis":
			var b := Color("3d2d20")
			var xx: float = x + 0.03 * s
			g.poutre(Vector3(xx, he + 0.06, -P / 2), Vector3(xx, he + 0.06, P / 2), 0.1, 0.2, S.MADRIER, b, 0.02)
			g.poutre(Vector3(xx, he, 0), Vector3(xx, he + hr - 0.1, 0), 0.18, 0.1, S.MADRIER, b, 0.02, Vector3(s, 0, 0))
			g.poutre(Vector3(xx, he + hr * 0.48, -P * 0.25), Vector3(xx, he + hr * 0.48, P * 0.25), 0.1, 0.16, S.MADRIER, b, 0.02)
			for q in [-1.0, 1.0]:
				g.poutre(Vector3(xx, he + 0.1, q * P * 0.27), Vector3(xx, he + hr * 0.46, q * 0.12), 0.15, 0.1, S.MADRIER, b, 0.03, Vector3(s, 0, 0))
	# Lucarnes.
	var nl := 2 if d["style"] != "pierre" else 1
	for k in nl:
		_lucarne(lerpf(-L * 0.24, L * 0.24, 0.5 if nl == 1 else float(k)), he, hr, lay, tint)
	# Souche de cheminée.
	var cx := -L / 2 + 0.55
	var top := he + hr + 0.75
	g.poutre(Vector3(cx, he + 0.6, 0.35), Vector3(cx, top, 0.35), 0.85, 0.62, S.BRIQUE if d["style"] != "pierre" else S.MOELLON, Color("6b4436") if d["style"] != "pierre" else Color("6f675d"), 0.02, Vector3.RIGHT)
	g.bloc(Vector3(cx, top + 0.05, 0.35), Vector3(1.0, 0.12, 0.78), S.DALLE, Color("5d5850"))
	for q in [-0.2, 0.2]:
		g.tour(Vector3(cx, top + 0.1, 0.35 + q), [[0.12, 0.0], [0.1, 0.3], [0.13, 0.33], [0.12, 0.38], [0.02, 0.36]], S.TUILE, Color("7a4634"), 10)
	fumee = CPUParticles3D.new()
	fumee.position = V(cx, top + 0.5, 0.35)
	fumee.amount = 14; fumee.lifetime = 5.0; fumee.preprocess = 5.0
	fumee.direction = Vector3(0.4, 1, 0.1); fumee.spread = 9.0
	fumee.gravity = Vector3(0.12, 0.1, 0.05)
	fumee.initial_velocity_min = 0.6; fumee.initial_velocity_max = 0.9
	fumee.scale_amount_min = 0.7; fumee.scale_amount_max = 1.2
	fumee.scale_amount_curve = Fx.courbe([[0, 0.35], [1, 2.4]])
	fumee.color_ramp = Fx.degrade([[0.0, Color(.5, .52, .56, 0)], [0.15, Color(.5, .52, .56, 0.26)], [1.0, Color(.5, .52, .56, 0)]])
	fumee.mesh = Fx.carte(1.0, Fx.mat_fumee())
	facade.add_child(fumee)

func _lucarne(x: float, he: float, hr: float, lay: int, tint: Color) -> void:
	var g := _ext
	var l := 1.15
	var zf := P / 2 - 0.75
	var yb := he + hr * (0.75 / (P / 2)) - 0.05
	var h := 0.95
	var recul := (h + 0.42) / hr * (P / 2)
	g.pan(Vector3(x - l / 2, yb, zf), Vector3.RIGHT, Vector3.UP, l, h, S.ENDUIT, Color(d["enduit"]), [Rect2(0.28, 0.16, l - 0.56, h - 0.3)], [0, 0.3, 0, 0], 0.6)
	g.pan(Vector3(x - l / 2 + 0.2, yb + 0.1, zf - 0.1), Vector3.RIGHT, Vector3.UP, l - 0.4, h - 0.15, S.CENDRE, Color("0c0d10"), [], [0, 0, 0, 0], 1.0)
	g.poutre(Vector3(x, yb + 0.12, zf - 0.04), Vector3(x, yb + h - 0.12, zf - 0.04), 0.04, 0.04, S.MADRIER, Color("2e2219"), 0.0, Vector3.BACK)
	g.tri(Vector3(x - l / 2, yb + h, zf), Vector3(x + l / 2, yb + h, zf), Vector3(x, yb + h + 0.5, zf), Vector3.BACK, Vector3.RIGHT, S.ENDUIT, Color(d["enduit"]))
	for s in [-1.0, 1.0]:
		var e: float = x + s * l / 2
		g.tri(Vector3(e, yb, zf), Vector3(e, yb + h, zf), Vector3(e, yb + h, zf - h / hr * P / 2), Vector3(s, 0, 0), Vector3(0, 0, -s), S.ARDOISE, Color("4a4d55"))
		g.poutre(Vector3(e, yb - 0.05, zf + 0.02), Vector3(e, yb + h, zf + 0.02), 0.1, 0.08, S.MADRIER, Color("3d2d20"), 0.01, Vector3.BACK)
		var w := Vector3(-s * (l / 2 + 0.16), 0.62, 0)
		var lw := w.length()
		w /= lw
		var bas := Vector3(e + s * 0.16, yb + h - 0.12, zf + 0.22)
		if s > 0: g.pan(bas, Vector3.FORWARD, w, recul + 0.2, lw, lay, tint, [], [0, 0, 0, 0], 0.6)
		else: g.pan(bas + Vector3.FORWARD * (recul + 0.2), Vector3.BACK, w, recul + 0.2, lw, lay, tint, [], [0, 0, 0, 0], 0.6)
		g.poutre(bas + Vector3(0, -0.03, 0), bas + w * lw + Vector3(0, -0.03, 0), 0.05, 0.12, S.MADRIER, Color("3d2d20"), 0.0)

func _facade() -> void:
	var g := _ext
	var bois := Color("3d2d20")
	var volet: Color = [Color("4c5a5c"), Color("56604a"), Color("5c4338"), Color("4a5266")][absi(hash(d["id"])) % 4]
	# Soubassement de pierre.
	for c in [["av", L], ["ar", L], ["g", P], ["d", P]]:
		var long: bool = c[0] in ["av", "ar"]
		var s := 1.0 if c[0] in ["av", "d"] else -1.0
		var pl: float = (P if long else L) / 2 * s
		var a: float = -c[1] / 2 - 0.05
		var fin: float = c[1] / 2 + 0.05
		var i := 0
		while a < fin - 0.05:
			var w := g.rng.randf_range(0.42, 0.75)
			var b := minf(a + w, fin)
			if fin - b < 0.2: b = fin
			var porte: bool = c[0] == "av" and b > _xporte() - 0.6 and a < _xporte() + 0.6
			if not porte:
				var o := Vector3((a + b) / 2, 0.08, pl + s * 0.02) if long else Vector3(pl + s * 0.02, 0.08, (a + b) / 2)
				g.bloc(o, Vector3(b - a - 0.012, 0.62 + g.rng.randf_range(-0.05, 0.07), 0.2), S.MOELLON if i % 3 else S.ROCHE, Color("6d655a").darkened(g.rng.randf() * 0.15), Basis.IDENTITY if long else Basis(Vector3.UP, PI / 2))
			a = b
			i += 1
	for f in fenetres:
		_cadre(f, bois, volet)
	if d["style"] == "torchis": _pans_de_bois(bois)
	else: _chaines()
	# Marches et auvent de la porte.
	var x := _xporte()
	g.bloc(Vector3(x, -0.07, P / 2 + 0.3), Vector3(1.6, 0.14, 0.62), S.DALLE, Color("6b665e"))
	g.bloc(Vector3(x + 0.03, -0.16, P / 2 + 0.6), Vector3(1.9, 0.14, 0.6), S.DALLE, Color("625d55"))
	g.pan(Vector3(x - 0.95, 2.42, P / 2 + 0.78), Vector3.RIGHT, Vector3(0, 0.42, -0.78).normalized(), 1.9, 0.9, int(d["toit"]), Color("5c4a40") if d["toit"] == 4 else Color("454c58"), [], [0, 0, 0, 0], 0.5)
	g.pan(Vector3(x + 0.95, 2.36, P / 2 + 0.78), Vector3.LEFT, Vector3(0, 0.42, -0.78).normalized(), 1.9, 0.9, S.PLANCHE, Color("3a2d22"), [], [0, 0, 0, 0], 0.9)
	for s in [-1.0, 1.0]:
		g.poutre(Vector3(x + s * 0.85, 1.78, P / 2 + 0.03), Vector3(x + s * 0.85, 2.42, P / 2 + 0.7), 0.08, 0.1, S.MADRIER, bois, 0.0)
		g.poutre(Vector3(x + s * 0.85, 2.42, P / 2), Vector3(x + s * 0.85, 2.42, P / 2 + 0.76), 0.08, 0.1, S.MADRIER, bois, 0.0)

func _cadre(f: Dictionary, bois: Color, volet: Color) -> void:
	var g := _ext
	var long: bool = f["mur"] in ["av", "ar"]
	var s := 1.0 if f["mur"] in ["av", "d"] else -1.0
	var pl: float = (P if long else L) / 2 * s
	var pt := func(a: float, y: float, o: float) -> Vector3:
		return Vector3(a, y, pl + o * s) if long else Vector3(pl + o * s, y, a)
	var nn := Vector3(0, 0, s) if long else Vector3(s, 0, 0)
	var e0: float = f["c"] - f["l"] / 2
	var e1: float = f["c"] + f["l"] / 2
	var y0: float = f["y"]
	var y1: float = y0 + f["h"]
	var pierre: bool = d["style"] != "torchis"
	var lay := S.DALLE if pierre else S.MADRIER
	var t := Color("857c6d") if pierre else bois
	for e in [e0 - 0.07, e1 + 0.07]: g.poutre(pt.call(e, y0 - 0.04, 0.03), pt.call(e, y1 + 0.04, 0.03), 0.15, 0.12, lay, t, 0.0 if pierre else 0.012, nn)
	g.poutre(pt.call(e0 - 0.2, y1 + 0.09, 0.035), pt.call(e1 + 0.2, y1 + 0.09, 0.035), 0.14, 0.2, lay, t, 0.0 if pierre else 0.015)
	if f.has("porte"): return
	g.poutre(pt.call(e0 - 0.18, y0 - 0.06, 0.08), pt.call(e1 + 0.18, y0 - 0.06, 0.08), 0.26, 0.09, lay, t, 0.0)
	# Volets ouverts, jamais tout à fait parallèles au mur.
	var lv: float = f["l"] / 2
	for q in [-1.0, 1.0]:
		var gond: float = e0 - 0.12 if q < 0 else e1 + 0.12
		if g.rng.randf() < 0.08: continue
		var ouv := g.rng.randf_range(0.04, 0.2)
		var bout: float = gond + q * lv
		for k in 4:
			var a0: float = lerpf(gond, bout, (k + 0.5) / 4.0)
			var rec := 0.07 + ouv * (k + 0.5) / 4.0
			g.poutre(pt.call(a0, y0 - 0.02, rec), pt.call(a0, y1 + 0.02, rec), lv / 4.0 - 0.008, 0.035, S.PLANCHE, volet.darkened(g.rng.randf() * 0.18), 0.004, nn)
		for yy in [y0 + 0.18, y1 - 0.18]:
			g.poutre(pt.call(gond, yy, 0.1), pt.call(bout, yy, 0.1 + ouv), 0.03, 0.07, S.PLANCHE, volet.darkened(0.2), 0.0)

func _pans_de_bois(b: Color) -> void:
	var g := _ext
	for c in ["av", "ar", "g", "d"]:
		var long: bool = c in ["av", "ar"]
		var s := 1.0 if c in ["av", "d"] else -1.0
		var pl: float = (P if long else L) / 2 * s
		var demi: float = (L if long else P) / 2
		var nn := Vector3(0, 0, s) if long else Vector3(s, 0, 0)
		var pt := func(a: float, y: float, o := 0.02) -> Vector3:
			return Vector3(a, y, pl + o * s) if long else Vector3(pl + o * s, y, a)
		for y in [0.42, 2.86, 5.38]: 
			if y < 1.0 and c == "av":
				g.poutre(pt.call(-demi, y), pt.call(_xporte() - 0.6, y), 0.12, 0.2, S.MADRIER, b, 0.02)
				g.poutre(pt.call(_xporte() + 0.6, y), pt.call(demi, y), 0.12, 0.2, S.MADRIER, b, 0.02)
			else: g.poutre(pt.call(-demi, y), pt.call(demi, y), 0.13, 0.22, S.MADRIER, b, 0.025)
		for et in 2:
			var y0 := 0.5 if et == 0 else 2.95
			var y1 := 2.78 if et == 0 else 5.3
			var bs := fenetres.filter(func(f): return f["mur"] == c and (f["y"] > 2.5) == (et == 1))
			var n := roundi(demi * 2 / 1.25)
			var avant := -demi
			for k in n + 1:
				var a := lerpf(-demi + 0.09, demi - 0.09, float(k) / n)
				var gene := false
				for f in bs:
					if absf(a - f["c"]) < f["l"] / 2 + 0.28: gene = true
				if not gene: g.poutre(pt.call(a, y0), pt.call(a, y1), 0.17 if k in [0, n] else 0.13, 0.12, S.MADRIER, b.darkened(g.rng.randf() * 0.15), 0.03, nn)
				if k > 0 and (k % 3 == 1 or k == n):
					var m := (a + avant) / 2
					var libre := true
					for f in bs:
						if absf(m - f["c"]) < f["l"] / 2 + 0.95: libre = false
					if libre:
						var dia := 1.0 if (k + et) % 2 else -1.0
						g.poutre(pt.call(m - 0.5 * dia, y0 + 0.05, 0.01), pt.call(m + 0.5 * dia, y1 - 0.05, 0.01), 0.13, 0.1, S.MADRIER, b, 0.05, nn)
				avant = a
			for f in bs:
				if f.has("porte"): continue
				for q in [-0.2, 0.2]: g.poutre(pt.call(f["c"] + q, y0, 0.01), pt.call(f["c"] + q, f["y"] - 0.1, 0.01), 0.1, 0.1, S.MADRIER, b, 0.02, nn)

func _chaines() -> void:
	var g := _ext
	var t := Color("8a8172")
	for q in [[1, 1], [1, -1], [-1, 1], [-1, -1]]:
		for k in 15:
			var y := 0.55 + k * 0.335
			var gr := k % 2 == 0
			g.bloc(Vector3(q[0] * (L / 2 - (0.2 if gr else 0.11)), y, q[1] * (P / 2 - (0.11 if gr else 0.2))), Vector3(0.46 if gr else 0.28, 0.32, 0.28 if gr else 0.46), S.DALLE, t.darkened(g.rng.randf() * 0.14))
	for s in [[1, 0], [-1, 0], [0, 1], [0, -1]]:
		var a := Vector3(-L / 2, 2.88, s[0] * (P / 2 + 0.01)) if s[0] else Vector3(s[1] * (L / 2 + 0.01), 2.88, -P / 2)
		var b := Vector3(L / 2, 2.88, s[0] * (P / 2 + 0.01)) if s[0] else Vector3(s[1] * (L / 2 + 0.01), 2.88, P / 2)
		g.poutre(a, b, 0.14, 0.13, S.DALLE, t, 0.01)

func _vitres() -> void:
	for i in 4:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for f in fenetres:
			if f["p"] != i or f.has("porte"): continue
			var long: bool = f["mur"] in ["av", "ar"]
			var s := 1.0 if f["mur"] in ["av", "d"] else -1.0
			var pl: float = ((P if long else L) / 2 - 0.12) * s
			var n := Vector3(0, 0, s) if long else Vector3(X(s), 0, 0)
			var ax := Vector3.UP.cross(n)
			var o := V(f["c"], f["y"] + f["h"] / 2, pl) if long else V(pl, f["y"] + f["h"] / 2, f["c"])
			for q in [[-1, 1], [1, 1], [1, -1], [-1, 1], [1, -1], [-1, -1]]:
				st.set_normal(n)
				st.set_uv(Vector2(q[0] * 0.5 + 0.5, 0.5 - q[1] * 0.5))
				st.add_vertex(o + ax * q[0] * f["l"] / 2 + Vector3.UP * q[1] * f["h"] / 2)
		var mi := MeshInstance3D.new()
		mi.name = "Vitres%d" % i
		mi.mesh = st.commit()
		var m := ShaderMaterial.new()
		m.shader = preload("res://shaders/vitre.gdshader")
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		facade.add_child(mi)
		pieces[i]["vitre"] = m
		# Rai de lune (ou de jour) qui tombe de la fenêtre.
		var f0: Dictionary = fenetres.filter(func(f): return f["p"] == i and not f.has("porte"))[0]
		var sp := SpotLight3D.new()
		sp.position = V(f0["c"], f0["y"] + f0["h"] + 0.35, P / 2 + 0.5)
		sp.rotation = Vector3(-0.62, 0.12 * (1 if i % 2 else -1), 0)
		sp.spot_angle = 24.0; sp.spot_range = 7.0; sp.spot_attenuation = 0.6
		sp.light_cull_mask = pieces[i]["couche"]
		sp.light_color = Color("7e9cc8"); sp.light_energy = 1.6
		sp.shadow_enabled = false
		pieces[i]["node"].add_child(sp)
		pieces[i]["lune"] = sp

# ---------------------------------------------------------------- portes, chemins

func _portes() -> void:
	var bois := Color("5a3f2a")
	_porte(Vector3(_xporte() - 0.5, 0, P / 2 - 0.14), 0.0, 1.0, 2.08, bois, 0, true)
	_porte(Vector3(px, 0, dz - 0.44), -PI / 2, 0.88, 1.98, Color("5d4632"), 0, false)
	_porte(Vector3(pu, Y1, 0.55 - 0.44), -PI / 2, 0.88, 1.98, Color("5d4632"), 2, false)

func _porte(gond: Vector3, yaw: float, l: float, h: float, tint: Color, piece: int, entree: bool) -> void:
	var g := Geo.new(int(gond.x * 100) + 7)
	g.mir = mir
	var n := 5
	for k in n:
		g.poutre(Vector3((k + 0.5) * l / n, 0.02, 0), Vector3((k + 0.5) * l / n, h, 0), l / n - 0.006, 0.05, S.PLANCHE, tint.darkened(g.rng.randf() * 0.15), 0.0, Vector3.BACK)
	for y in [0.35, h * 0.55, h - 0.3]:
		for s in [-1, 1]: g.poutre(Vector3(0.04, y, 0.035 * s), Vector3(l - 0.04, y, 0.035 * s), 0.03, 0.11, S.MADRIER, tint.darkened(0.25), 0.0)
	for s in [-1, 1]:
		g.tour(Vector3(l - 0.1, 1.0, 0.05 * s), [[0.0, -0.03], [0.03, -0.015], [0.03, 0.015], [0.0, 0.03]], S.ROUILLE, Color("6a6050"), 8)
	var o := Objet.new()
	o.name = "Porte"
	o.genre = "porte"
	o.maison = self; o.piece = piece
	o.transform = T(gond.x, gond.y, gond.z, yaw)
	var mi := g.pose(o, false, (1 | COUCHES[0]) if entree else (COUCHES[piece] | COUCHES[piece + 1]))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	o.corps = mi
	o.centre = V(l / 2, 1.0, 0)
	o.sens = (-1.0 if mir else 1.0) * (1.0 if entree else -1.0)
	o.entree = entree
	portes.append(o)
	dedans.add_child(o) if not entree else facade.add_child(o)
	o.pret()
	objets.append(o)

func _n(nom: String, x: float, y: float, z: float) -> void: noeuds[nom] = V(x, y, z)

func _chemins() -> void:
	var x0: float = pieces[0]["x0"]
	_n("dehors", _xporte(), 0, P / 2 + 1.5)
	_n("seuil", _xporte(), 0, P / 2 - 0.75)
	_n("avd", px - 0.55, 0, dz)
	_n("avg", x0 + 1.25, 0, P / 2 - 1.0)
	_n("arg", x0 + 1.15, 0, zs + 1.15)
	_n("ard", px - 0.5, 0, zs + 1.15)
	_n("pied", xf_ + 0.35, 0, zs)
	_n("haut", xt - 0.45, Y1, zs)
	_n("at0", px + 0.6, 0, dz)
	_n("at1", (px + L / 2 - E) / 2, 0, 0.35)
	_n("ch0", xt - 0.4, Y1, zs + 1.15)
	_n("ch1", (x0 + pu) / 2, Y1, zs + 1.3)
	_n("ch2", pu - 0.6, Y1, 0.55)
	_n("pc0", pu + 0.6, Y1, 0.55)
	_n("pc1", (pu + L / 2 - E) / 2 + 0.2, Y1, 0.4)
	liens = [["dehors", "seuil"], ["seuil", "avd"], ["seuil", "avg"], ["avg", "arg"], ["arg", "ard"], ["ard", "avd"], ["ard", "pied"], ["pied", "haut"], ["avd", "at0"], ["at0", "at1"], ["haut", "ch0"], ["ch0", "ch1"], ["ch1", "ch2"], ["ch2", "pc0"], ["pc0", "pc1"]]

func _place(noeud: String, piece: int, x: float, z: float, yaw: float, act: String, assis := false, h := 0.0) -> void:
	# Les habitants regardent vers -z : yaw est donné pour « face vers », en repère de la maison (0 : vers +z).
	places.append({"noeud": noeud, "piece": piece, "pos": V(x, pieces[piece]["y"] + h, z), "yaw": (-yaw if mir else yaw) + PI, "act": act, "assis": assis, "pris": null})

# ---------------------------------------------------------------- meubles

func _contre(nom: String, i: int, cote: String, c: float, y := 0.0, ecart := 0.03) -> Transform3D:
	var p := pieces[i]
	var t: Vector3 = Props.size(nom)
	var q := t.z / 2 + ecart
	match cote:
		"av": return T(c, p["y"] + y, p["z1"] - q, PI)
		"ar": return T(c, p["y"] + y, p["z0"] + q, 0)
		"g": return T(p["x0"] + q, p["y"] + y, c, PI / 2)
	return T(p["x1"] - q, p["y"] + y, c, -PI / 2)

func _fixe(i: int, nom: String, xf: Transform3D) -> void:
	if not _libre.has(i): _libre[i] = []
	_libre[i].append([nom, xf])

func _obj(i: int, nom: String, xf: Transform3D, genre: String, aime := "") -> Objet:
	var o := Objet.new()
	o.name = nom.capitalize().replace(" ", "")
	o.genre = genre; o.modele = nom; o.maison = self; o.piece = i; o.aime = aime
	o.transform = xf
	pieces[i]["node"].add_child(o)
	o.pret()
	objets.append(o)
	return o

func _fondre(i: int) -> void:
	if not _libre.has(i): return
	for mi in Props.fuse(pieces[i]["node"], _libre[i]):
		mi.material_override = Objet.matiere(int(str(mi.name).right(1)), false)
		mi.layers = pieces[i]["couche"]

func _lampe(i: int, xf: Transform3D, nom := "lampe_huile", energie := 1.0) -> void:
	var o := _obj(i, nom, xf, "lampe")
	pieces[i]["lampe"] = o
	var feux: Array[Vector3] = Props.fires(nom)
	o.flamme(feux[0] if feux.size() else Vector3(0, 0.3, 0), pieces[i]["couche"], 2.1 * energie, 6.5)

func _meubler() -> void:
	var aimes := {}
	for g in d["gens"]: aimes[g["aime"]] = g["id"]
	var a := pieces[0]
	var m: String = d["metier"]
	var vide := m == "vide"
	# Salle : table, chaises, vaisselle, foyer.
	var tx: float = (a["x0"] + px) / 2 - 0.05
	var tz := 0.42
	_fixe(0, "table_manger", T(tx, 0, tz))
	var ht: float = Props.size("table_manger").y
	_place("arg", 0, a["x0"] + 1.12, 0.35, -PI / 2, "warm")
	for c in [[tx - 0.55, tz - 1.0, 0.0], [tx + 0.55, tz - 1.0, 0.0], [tx + 0.1, tz + 1.02, PI]]:
		_obj(0, "chaise", T(c[0], 0, c[1], c[2]), "renverser")
	if not vide:
		_place("arg", 0, tx - 0.55, tz - 1.0, 0.0, "eat", true)
		_place("ard", 0, tx + 0.55, tz - 1.0, 0.0, "read", true)
		for c in [[tx - 0.55, tz - 0.42, "assiette"], [tx + 0.55, tz - 0.42, "assiette"], [tx - 0.2, tz - 0.35, "tasse"], [tx + 0.9, tz - 0.3, "tasse"], [tx - 0.75, tz + 0.25, "bouteille_a"], [tx + 0.35, tz + 0.2, "theiere"], [tx - 0.3, tz + 0.3, "bol"]]:
			_obj(0, c[2], T(c[0], ht, c[1], randf() * 6.0), "jeter")
	_lampe(0, T(tx + 0.02, ht, tz - 0.02), "lampe_huile", 1.0 if not vide else 0.6)
	_foyer(a)
	_fixe(0, "caisse", T(a["x0"] + 0.5, 0, -0.95, 0.2))
	if aimes.has("vitrine"): _obj(0, "vitrine", _contre("vitrine", 0, "d", 0.25), "casser", aimes["vitrine"])
	else: _obj(0, "buffet", _contre("buffet", 0, "d", 0.35), "secouer")
	if not aimes.has("vitrine"):
		var bx := X(_contre("buffet", 0, "d", 0.35).origin.x)
		for q in [["cruche", -0.3], ["bouteille_b", 0.05], ["marmite", 0.35]]: _obj(0, q[0], T(bx, Props.size("buffet").y, 0.35 + q[1], q[1] * 9), "jeter")
	if aimes.has("horloge"): _obj(0, "horloge", _contre("horloge", 0, "av", a["x0"] + 2.55), "renverser", aimes["horloge"])
	else: _obj(0, "tabouret", T(a["x0"] + 0.5, 0, 2.3), "renverser")
	_place("avg", 0, a["x0"] + 1.5, P / 2 - 1.0, 0.0, "look")
	_place("avg", 0, a["x0"] + 2.0, P / 2 - 1.25, 0.6, "sweep")
	_obj(0, "cadre_a", _contre("cadre_a", 0, "av", px - 0.4, 1.5, 0.01), "tomber")
	# Atelier.
	_atelier(m, aimes)
	# Chambre du haut.
	var c2 := pieces[2]
	var couple: bool = d["id"] in COUPLES
	var lx: float = c2["x0"] + 0.95
	_lit(2, _contre("lit_gothique", 2, "av", lx), "ch1")
	_fixe(2, "chevet", _contre("chevet", 2, "av", lx + 1.1))
	var hc: float = Props.size("chevet").y
	_lampe(2, T(lx + 1.1, Y1 + hc, c2["z1"] - 0.28), "bougeoir", 0.75)
	_obj(2, "livre", T(lx + 0.95, Y1 + hc, c2["z1"] - 0.2, 1.2), "jeter")
	if couple: _lit(2, _contre("lit_gothique", 2, "av", lx + 2.2), "ch1")
	else: _obj(2, "fauteuil", _contre("fauteuil", 2, "av", lx + 2.35), "renverser")
	_fixe(2, "armoire_gothique", _contre("armoire_gothique", 2, "g", 0.35))
	_place("ch0", 2, c2["x0"] + 1.4, -0.5, -PI / 2, "shelf")
	if aimes.has("miroir"): _obj(2, "miroir", _contre("miroir", 2, "d", -0.6, 1.15, 0.01), "tomber", aimes["miroir"])
	else: _obj(2, "cadre_a", _contre("cadre_a", 2, "d", -0.6, 1.35, 0.01), "tomber")
	if aimes.has("malle"): _obj(2, "malle", _contre("malle", 2, "d", 1.75), "secouer_fort", aimes["malle"])
	elif aimes.has("valise_a"): pass
	_place("ch1", 2, (c2["x0"] + pu) / 2, 0.6, 0.0, "pray")
	# Petite chambre.
	var p3 := pieces[3]
	var mx: float = (pu + L / 2 - E) / 2
	_lit(3, _contre("lit_gothique" if not vide else "lit_fer", 3, "d", 1.35), "pc1")
	_fixe(3, "chevet", _contre("chevet", 3, "d", 2.7))
	_lampe(3, T(p3["x1"] - 0.28, Y1 + hc, 2.7), "bougeoir", 0.75)
	_fixe(3, "commode_gothique", _contre("commode_gothique", 3, "ar", mx + 1.0))
	_obj(3, "chaise", _contre("chaise", 3, "g", -1.6), "renverser")
	_obj(3, "bougeoir_double", T(mx + 0.75, Y1 + Props.size("commode_gothique").y * 0.68, p3["z0"] + 0.28), "jeter")
	if aimes.has("valise_a"): _obj(3, "valise_a", _contre("valise_a", 3, "g", 1.9), "secouer_fort", aimes["valise_a"])
	else: _obj(3, "valise_b", _contre("valise_b", 3, "g", 1.9), "renverser")
	if aimes.has("boite"): _obj(3, "pendule", T(mx + 1.25, Y1 + Props.size("commode_gothique").y * 0.68, p3["z0"] + 0.25), "jeter", aimes["boite"])
	_place("pc1", 3, mx - 0.2, -0.6, PI, "look")
	_tapis(0, tx, 1.95, 1.5, 0.9)
	_tapis(2, lx + 1.1, 0.3, 2.2, 1.3)
	_tapis(3, mx, 0.2, 1.8, 1.2)

func _tapis(i: int, x: float, z: float, l: float, w: float) -> void:
	# Tapis tissé : bordures emboîtées et losanges, un peu de travers.
	var g := _g[i]
	var fond: Color = [Color("5a2420"), Color("2c3f3d"), Color("5a4522")][absi(hash(d["id"]) + i) % 3]
	var laine := Color("9c8560")
	var y: float = pieces[i]["y"] + 0.012
	var b := Basis(Vector3.UP, g.rng.randf_range(-0.07, 0.07))
	var c := Vector3(x, y, z)
	for k in 5:
		var r: float = [0.0, 0.05, 0.13, 0.17, 0.27][k]
		var col: Color = [laine, fond.darkened(0.3), laine.darkened(0.15), fond, fond.lightened(0.07)][k]
		g.pan(c + b * Vector3(-l / 2 + r, k * 0.0025, w / 2 - r), b * Vector3.RIGHT, b * Vector3.FORWARD, l - 2 * r, w - 2 * r, S.TOILE, col, [], [0, 0, 0, 0], 0.8)
	var n := maxi(2, int((l - 0.7) / 0.42))
	for k in n:
		for e in 2:
			var q := (0.17 if e == 0 else 0.09)
			var o := c + b * Vector3((k - (n - 1) / 2.0) * 0.42, 0.013 + e * 0.002, 0)
			var bb := b * Basis(Vector3.UP, PI / 4)
			g.pan(o + bb * Vector3(-q, 0, q), bb * Vector3.RIGHT, bb * Vector3.FORWARD, q * 2, q * 2, S.TOILE, laine if e == 0 else fond.darkened(0.35), [], [0, 0, 0, 0], 1.0)

func _foyer(a: Dictionary) -> void:
	var o := Objet.new()
	o.name = "Foyer"; o.genre = "feu"; o.maison = self; o.piece = 0
	o.transform = T(a["x0"] + 0.34, 0.14, 0.35)
	a["node"].add_child(o)
	o.pret()
	o.flamme(Vector3(0, 0.25, 0), a["couche"], 2.4, 6.0, true)
	a["feu"] = o
	objets.append(o)

func _lit(i: int, xf: Transform3D, noeud: String) -> void:
	var nom := "lit_gothique" if d["metier"] != "vide" else "lit_fer"
	_obj(i, nom, xf, "secouer")
	lits.append({"piece": i, "xf": xf, "noeud": noeud, "pris": null})

func _atelier(m: String, aimes: Dictionary) -> void:
	var p := pieces[1]
	var cx: float = (p["x0"] + p["x1"]) / 2
	var ht: float = Props.size("table_manger").y
	match m:
		"fournil":
			_fixe(1, "table_manger", _contre("table_manger", 1, "ar", cx - 0.2))
			_fixe(1, "poele", _contre("poele", 1, "d", -2.2))
			for k in 3: _fixe(1, ["tonneau_a", "caisse", "caisse_longue"][k], [_contre("tonneau_a", 1, "d", 2.5), _contre("caisse", 1, "av", cx - 0.9), _contre("caisse_longue", 1, "g", -1.6)][k])
			for q in [["bol", -0.7], ["cruche", -0.2], ["marmite", 0.3], ["bol", 0.65]]: _obj(1, q[0], T(cx + q[1], ht, p["z0"] + 0.7), "jeter")
			_obj(1, "panier", T(cx - 0.9, 0.36, p["z1"] - 0.3), "jeter")
			_place("at1", 1, cx - 0.2, p["z0"] + 1.72, PI, "stir")
			_place("at1", 1, cx - 0.9, p["z1"] - 0.95, 0.0, "shelf")
		"forge":
			_fixe(1, "poele", _contre("poele", 1, "ar", p["x1"] - 0.6))
			_fixe(1, "table_manger", _contre("table_manger", 1, "d", 0.2))
			_obj(1, "hache", T(p["x1"] - 0.5, ht, 0.7), "jeter")
			_obj(1, "pioche", _contre("pioche", 1, "ar", p["x0"] + 0.5), "renverser")
			_obj(1, "pelle", _contre("pelle", 1, "ar", p["x0"] + 1.1), "renverser")
			_obj(1, "seau", T(p["x0"] + 0.5, 0, 0.3), "renverser")
			_obj(1, "marmite", T(p["x1"] - 0.6, ht, -0.4), "jeter")
			var o := _obj(1, "cadre_b", _contre("cadre_b", 1, "av", p["x0"] + 0.6, 1.25, 0.01), "tomber", aimes.get("portrait", ""))
			o.portrait(1)
			_place("at1", 1, p["x1"] - 1.7, 0.2, PI / 2, "stir")
			_place("at1", 1, p["x0"] + 0.7, p["z1"] - 1.0, 0.0, "pray")
		"filage":
			_obj(1, "rouet", T(cx + 0.2, 0, -0.9, 0.7), "renverser", aimes.get("rouet", ""))
			_obj(1, "fauteuil_bascule", _contre("fauteuil_bascule", 1, "ar", cx + 0.9), "renverser")
			_fixe(1, "table_longue", _contre("table_longue", 1, "d", 0.6))
			_obj(1, "panier", T(p["x1"] - 0.4, 0.55, 0.3), "jeter")
			_obj(1, "panier", T(p["x1"] - 0.4, 0.55, 1.0), "jeter")
			_obj(1, "tabouret", T(cx - 0.6, 0, -1.4), "renverser")
			_fixe(1, "malle", _contre("malle", 1, "g", -2.0))
			_place("at1", 1, X(_contre("fauteuil_bascule", 1, "ar", cx + 0.9).origin.x), p["z0"] + 0.5, 0.0, "knit", true)
			_place("at1", 1, cx - 0.4, p["z1"] - 1.0, 0.0, "look")
		"etude":
			_fixe(1, "bibliotheque", _contre("bibliotheque", 1, "ar", p["x0"] + 0.8))
			_fixe(1, "bibliotheque", _contre("bibliotheque", 1, "ar", p["x0"] + 2.25))
			for k in 6: _fixe(1, "livres", T(p["x0"] + 0.8 + 1.45 * (k % 2), 0.42 + 0.43 * (k / 2), p["z0"] + 0.24))
			_fixe(1, "table_manger", T(cx + 0.35, 0, 0.15, PI / 2))
			_obj(1, "livres", T(cx + 0.2, ht, -0.45, 0.3), "jeter", aimes.get("livres", ""))
			_obj(1, "vase", T(cx + 0.5, ht, 0.8), "jeter", aimes.get("vase", ""))
			_obj(1, "buste", _contre("buste", 1, "av", cx + 1.3, 0.0), "renverser")
			_obj(1, "chaise_haute", T(cx + 1.4, 0, 0.1, -PI / 2), "renverser")
			_place("at1", 1, cx + 1.4, 0.1, -PI / 2, "write", true)
			_place("at1", 1, cx - 0.75, p["z0"] + 1.05, PI, "shelf")
		"ferme":
			_obj(1, "tonneau_vin", _contre("tonneau_vin", 1, "d", -1.2), "casser", aimes.get("tonneau_vin", ""))
			_fixe(1, "tonneau_a", _contre("tonneau_a", 1, "d", -2.2))
			_fixe(1, "tonneau_b", _contre("tonneau_b", 1, "ar", cx - 0.6))
			_fixe(1, "table_longue", _contre("table_longue", 1, "d", 1.0))
			_obj(1, "seau", T(p["x0"] + 0.5, 0, -0.4), "renverser")
			_obj(1, "echelle", _contre("echelle", 1, "ar", cx + 0.7), "renverser")
			_obj(1, "bouteille_c", T(p["x1"] - 0.4, 0.55, 0.7), "jeter")
			_obj(1, "bouteille_a", T(p["x1"] - 0.3, 0.55, 1.2), "jeter")
			_obj(1, "pelle", _contre("pelle", 1, "g", -1.8), "renverser")
			_place("at1", 1, p["x1"] - 1.2, 1.0, PI / 2, "wash")
			_place("at1", 1, cx, 1.4, 0.4, "sweep")
		"chasse":
			_fixe(1, "table_manger", T(cx + 0.3, 0, -0.9))
			_obj(1, "fusil", T(cx + 0.3, ht, -0.9, 0.2), "jeter", aimes.get("fusil", ""))
			_obj(1, "machette", _contre("machette", 1, "ar", p["x0"] + 0.4), "renverser")
			_obj(1, "tete_taureau", _contre("tete_taureau", 1, "ar", cx + 1.25, 1.45, 0.0), "tomber", aimes.get("tete_taureau", ""))
			_obj(1, "lanterne", T(cx - 0.4, ht, -0.7), "jeter")
			_fixe(1, "malle", _contre("malle", 1, "d", 2.4))
			_obj(1, "tabouret", T(cx + 0.3, 0, 0.3), "renverser")
			_obj(1, "bouteille_b", T(cx + 0.9, ht, -0.6), "jeter")
			_place("at1", 1, cx - 0.1, 0.15, PI, "stir")
			_place("at1", 1, cx, p["z1"] - 1.0, 0.0, "look")
		"chapelle":
			_fixe(1, "table_manger", _contre("table_manger", 1, "ar", cx))
			_obj(1, "chandelier", T(cx, ht, p["z0"] + 0.6), "jeter", aimes.get("chandelier", ""))
			_obj(1, "bougeoir", T(cx - 0.7, ht, p["z0"] + 0.5), "jeter")
			_obj(1, "bougeoir_bois", T(cx + 0.7, ht, p["z0"] + 0.5), "jeter")
			_fixe(1, "bibliotheque", _contre("bibliotheque", 1, "g", -2.1))
			for k in 3: _fixe(1, "livres", T(p["x0"] + 0.24, 0.42 + 0.43 * k, -2.1, PI / 2))
			_obj(1, "banc", T(cx, 0, 0.9, PI), "renverser")
			_place("at1", 1, cx, p["z0"] + 1.75, PI, "pray")
			_place("at1", 1, cx + 0.9, p["z1"] - 1.0, 0.0, "read")
		_:
			_fixe(1, "table_longue", _contre("table_longue", 1, "ar", cx))
			_obj(1, "lanterne", T(cx, 0.55, p["z0"] + 0.35), "jeter")
			_fixe(1, "echelle", _contre("echelle", 1, "d", -1.0))
	var haut := T(cx + 0.2, HG - Props.size("lustre_lanternes").y, 0.3)
	_fixe(1, "lustre_lanternes", haut) if m in ["etude", "chapelle", "chasse"] else null
	_lampe(1, T(p["x0"] + 0.28, 0.72, p["z1"] - 0.3) if not m in ["forge"] else T(p["x1"] - 0.6, ht, 0.1), "lampe_huile", 1.1)
	if not m in ["forge"]: _fixe(1, "gueridon", T(p["x0"] + 0.32, 0.16, p["z1"] - 0.3))

# ---------------------------------------------------------------- état

func piece_de(monde: Vector3) -> int:
	## Pièce qui contient ce point, -1 dehors.
	var q := to_local(monde)
	q.x = X(q.x)
	if absf(q.x) > L / 2 or absf(q.z) > P / 2 or q.y < -0.4 or q.y > Y1 + HU + 0.4: return -1
	if q.y < Y1 - 0.35: return 0 if q.x < px else 1
	return 2 if q.x < pu else 3

func eclairee(i: int) -> bool:
	if i < 0: return false
	var p := pieces[i]
	return (p["lampe"] and p["lampe"].allume) or (p["feu"] and p["feu"].allume)

func vitres() -> void:
	for i in 4:
		var v := 0.0
		if pieces[i]["lampe"] and pieces[i]["lampe"].allume: v = 0.8
		if pieces[i]["feu"] and pieces[i]["feu"].allume: v = maxf(v, 0.65) + 0.15
		pieces[i]["vitre"].set_shader_parameter("feu", v)
	fumee.emitting = pieces[0]["feu"].allume

func ranger() -> void:
	## Au matin, on ramasse. Ce qui était aimé et cassé reste cassé.
	for o in objets: o.remettre()
	vitres()
