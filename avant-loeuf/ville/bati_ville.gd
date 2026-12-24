extends Node3D
## Les bâtiments debout, blessés, tombés. Un maillage par pâté et par distance ; l'état de chaque bâtiment vit dans une texture lue au sommet,
## donc rien n'est créé ni remplacé quand un mur s'ouvre ou qu'un immeuble s'effondre.
const DEBOUT := 0
const TOMBE := 1
const RASE := 2
const CASE := 50.0
const VUE := [70.0, 95.0, 102.0, 190.0]        # portée des maillages fins selon la qualité
var ville: Node3D
var n := 0
var centre := PackedVector3Array()              # pied du bâtiment
var haut := PackedFloat32Array()
var pv := PackedFloat32Array()
var etat := PackedByteArray()
var zone_de := PackedByteArray()
var immeuble := PackedByteArray()
var volume := PackedFloat32Array()
var rayon := PackedFloat32Array()
var contour: Array[PackedVector2Array] = []
var corps: Array = []
var pate_de := PackedInt32Array()
var mat: ShaderMaterial
var mat_abime: ShaderMaterial
var mat_fer: ShaderMaterial
var pates: Array = []                           # {fin, loin, fer, abime, c, r}
var _tx := PackedFloat32Array()
var _im: Image
var _tex: ImageTexture
var _sale := false
var _grille := {}
var _trous := PackedByteArray()
var _coup := PackedFloat32Array()
var _chutes: Array = []                         # {i, t, d, phase}
var _tot := {}
var _rest := {}
var _gravats: Array[MultiMesh] = []
var _gx: Array = []                             # tas posés : [centre, transformée, teinte]
var _oeil := Vector3(1e9, 0, 0)
var _attente: Array = []
var tour_pieds := {}                            # les six jambes de la grande tour : numéro -> direction vers le dehors
var tour_corps := -1
var _balaie: Array = []                         # le fût qui se couche écrase ce qui est dessous : [départ, sens, longueur, avancée]

func batit(avance: Callable) -> void:
	name = "Bati"; var l: Array = ville.plan["batiments"]; n = l.size(); _tx.resize(n * 24); centre.resize(n); haut.resize(n); pv.resize(n); etat.resize(n); zone_de.resize(n); immeuble.resize(n); volume.resize(n); rayon.resize(n); _trous.resize(n); _coup.resize(n); pate_de.resize(n)
	var noms: Array = ville.plan["pates"].keys()
	for i in n:
		var b: Dictionary = l[i]; var c := Vector3(b["c"][0], b["y"], b["c"][1]); centre[i] = c; haut[i] = b["h"]; pv[i] = 1.0; zone_de[i] = ville.ZONES.find(b["zone"]); immeuble[i] = 1 if b["genre"] == "immeuble" else 0; volume[i] = b["v"]; var q := PackedVector2Array(); var r := 0.0
		for k in b["p"]: q.append(Vector2(k[0], k[1])); r = maxf(r, Vector2(k[0] - c.x, k[1] - c.z).length())
		if Geometry2D.is_polygon_clockwise(q): q.reverse()
		contour.append(q); rayon[i] = r; _tot[b["zone"]] = _tot.get(b["zone"], 0.0) + volume[i]; pate_de[i] = noms.find(b["pate"])
		_ecrit(i, 0, Vector4(0, 0, 0, 1)); _ecrit(i, 4, Vector4(c.x, c.y, c.z, haut[i])); _ecrit(i, 5, Vector4(r, 1.0 if b.has("tour") else 0.0, float(b.get("assise", 0.0)), 0))
		if b.has("tour"):
			if b["tour"] == "pied": tour_pieds[i] = float(b["sens"])
			else: tour_corps = i
		for x in range(int(floor((c.x - r) / CASE)), int(floor((c.x + r) / CASE)) + 1):
			for z in range(int(floor((c.z - r) / CASE)), int(floor((c.z + r) / CASE)) + 1):
				var k := Vector2i(x, z)
				if not _grille.has(k): _grille[k] = PackedInt32Array()
				_grille[k].append(i)
	_rest = _tot.duplicate(); _im = Image.create_from_data(6, n, false, Image.FORMAT_RGBAF, _tx.to_byte_array()); _tex = ImageTexture.create_from_image(_im)
	var p := {"etat": _tex, "baie": PackedVector4Array(ville.plan.get("baies", []).map(func(v): return Vector4(v[0], v[1], v[2], v[3])))}; mat = ville.matiere("bati_ville", p); mat_abime = ville.matiere("bati_abime", p); mat_fer = ville.matiere("fer", {"etat": _tex, "motif": load("res://matieres_ville/fer.webp")})
	for k in noms.size():
		var nom: String = noms[k]; var d: Dictionary = ville.plan["pates"][nom]; var a := Vector3(d["min"][0], d["min"][1], d["min"][2]); var z := Vector3(d["max"][0], d["max"][1], d["max"][2]); var e := {"nom": nom, "abime": false, "c": (a + z) / 2, "r": (z - a).length() * .5}
		for f: Array in [["fin", "0", mat], ["loin", "1", mat], ["fer", "2", mat_fer]]:
			var ch := "res://matieres_ville/maillages/pate_%s_%s.res" % [nom, f[1]]
			if not ResourceLoader.exists(ch): continue
			var mi := MeshInstance3D.new(); mi.name = "%s_%s" % [nom, f[0]]; mi.mesh = load(ch); mi.material_override = f[2]; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.custom_aabb = AABB(a, z - a).grow(6.0); add_child(mi); e[f[0]] = mi
		pates.append(e)
		if k % 6 == 0: avance.call(float(k) / noms.size() * .7); await get_tree().process_frame
	# Une collision par bâtiment : contour convexe, plus haut que le faîte pour que rien ne reste coincé dessus
	for i in n:
		var s := StaticBody3D.new(); s.collision_layer = 1; s.collision_mask = 0; var f := ConvexPolygonShape3D.new(); var v := PackedVector3Array(); var b: Dictionary = l[i]; var t: float = haut[i] * float(b.get("col", 1.0))
		for q in contour[i]: v.append(Vector3(q.x, centre[i].y - 1.5, q.y)); v.append(Vector3(q.x, centre[i].y + t, q.y))
		f.points = v; var c := CollisionShape3D.new(); c.shape = f; s.add_child(c); add_child(s); corps.append(s)
		if i % 60 == 0: avance.call(.7 + .3 * i / n); await get_tree().process_frame
	for q in 2:
		var m := MultiMesh.new(); m.transform_format = MultiMesh.TRANSFORM_3D; m.use_colors = true; m.mesh = load("res://matieres_ville/maillages/gravats_%d.res" % q); m.instance_count = 48 if q == 0 else n; m.visible_instance_count = 0; var mi := MultiMeshInstance3D.new(); mi.multimesh = m; mi.material_override = ville.matiere("gravats"); mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.custom_aabb = AABB(Vector3(-700, -20, -700), Vector3(1400, 80, 1400)); add_child(mi); _gravats.append(m)
	qualite(2)

func _ecrit(i: int, k: int, v: Vector4) -> void: var o := i * 24 + k * 4; _tx[o] = v.x; _tx[o + 1] = v.y; _tx[o + 2] = v.z; _tx[o + 3] = v.w; _sale = true
func autour(p: Vector3, r: float) -> PackedInt32Array:
	var o := PackedInt32Array()
	for x in range(int(floor((p.x - r) / CASE)), int(floor((p.x + r) / CASE)) + 1):
		for z in range(int(floor((p.z - r) / CASE)), int(floor((p.z + r) / CASE)) + 1):
			for i: int in _grille.get(Vector2i(x, z), []): if etat[i] == DEBOUT and not i in o: o.append(i)
	return o
## Point de la façade le plus proche de p, dans le plan.
func _bord(i: int, p: Vector3) -> Vector3:
	var q := Vector2(p.x, p.z); var c := contour[i]; var d := 1e18; var m := q
	for k in c.size():
		var s := Geometry2D.get_closest_point_to_segment(q, c[k], c[(k + 1) % c.size()]); var e := s.distance_squared_to(q)
		if e < d: d = e; m = s
	return Vector3(m.x, clampf(p.y, centre[i].y + .5, centre[i].y + haut[i]), m.y)
func _touche(i: int, p: Vector3, r: float) -> bool:
	if p.y - r > centre[i].y + haut[i] or p.y + r < centre[i].y - 3.0: return false
	if Vector2(p.x - centre[i].x, p.z - centre[i].z).length() > rayon[i] + r: return false
	return Geometry2D.is_point_in_polygon(Vector2(p.x, p.z), contour[i]) or Vector2(p.x, p.z).distance_to(_plat(_bord(i, p))) < r
static func _plat(v: Vector3) -> Vector2: return Vector2(v.x, v.z)

## Un coup porté par la poule ou par un obus. Plus petit qu'elle : il tombe. Plus grand : il s'ouvre, puis tombe.
func frappe(p: Vector3, r: float, force: float, gain: float, c: Dictionary) -> void:
	for i in autour(p, r):
		if not _touche(i, p, r): continue
		var k := force / haut[i]
		if k < .10 or ville.temps - _coup[i] < .22: continue
		_coup[i] = ville.temps; var b := _bord(i, p); var d := Vector2(centre[i].x - p.x, centre[i].z - p.z)
		if k >= 1.0 / maxf(gain, .5): effondre(i, d.angle(), c); continue
		blesse(i, b, clampf(force * .30, .7, haut[i] * .30), pow(k, 1.25) * 1.15 * gain)
		if pv[i] <= 0.0: effondre(i, d.angle(), c)
func blesse(i: int, p: Vector3, r: float, degats: float) -> void:
	if etat[i] != DEBOUT: return
	pv[i] -= degats; var k := _trous[i] % 3; _trous[i] += 1; _ecrit(i, 1 + k, Vector4(p.x, p.y, p.z, r)); _casse_vitres(i, .35 + .65 * (1.0 - maxf(pv[i], 0.0))); _abime(i)
	if ville.effets: ville.effets.gravats(p, Vector3(p.x - centre[i].x, 0, p.z - centre[i].z).normalized(), r)
func _abime(i: int) -> void:
	var e: Dictionary = pates[pate_de[i]]
	if not e.abime: e.abime = true; e.fin.material_override = mat_abime; e.loin.material_override = mat_abime
func _casse_vitres(i: int, x: float) -> void:
	var o := i * 24 + 2
	if _tx[o] < x: _tx[o] = x; _sale = true
func effondre(i: int, sens: float, c := {}) -> void:
	if etat[i] != DEBOUT: return
	etat[i] = TOMBE; pv[i] = 0.0; _abime(i); var h := haut[i]; var duree := clampf(.9 + sqrt(h) * .46, 1.5, 6.0)
	if i == tour_corps: duree = 7.5; _balaie.append([Vector3(centre[i].x, ville.hauteur(centre[i].x, centre[i].z), centre[i].z), Vector3(cos(sens), 0, sin(sens)), h * .92, 0.0, ville.temps + duree * .90])
	elif tour_pieds.has(i): sens = tour_pieds[i] + randf_range(-.5, .5); duree = 3.2; _jambe_cede()
	var z: String = ville.ZONES[zone_de[i]]; _rest[z] -= volume[i]
	if is_instance_valid(corps[i]): corps[i].queue_free()
	corps[i] = null
	if not c.is_empty(): c["immeubles" if immeuble[i] else "maisons"] += 1; c["volume"] += volume[i]
	_ecrit(i, 0, Vector4(.001, sens, 1, 0)); _chutes.append({"i": i, "t": 0.0, "d": duree, "sens": sens, "p": 0})
	ville.tombe.emit(centre[i], h); ville.avale.emit("immeubles" if immeuble[i] else "maisons", centre[i] + Vector3.UP * h * .5)
	if ville.effets: ville.effets.effondrement(Vector3(centre[i].x, ville.hauteur(centre[i].x, centre[i].z), centre[i].z), contour[i], h, duree)
	if ville.foule: ville.foule.evacue(i, centre[i], rayon[i])
## Quatre jambes à terre sur six : le haut part du côté où il n'est plus tenu.
func _jambe_cede() -> void:
	var v := Vector2.ZERO; var k := 0
	for j: int in tour_pieds: if etat[j] != DEBOUT: k += 1; v += Vector2.from_angle(tour_pieds[j])
	if k >= 4 and tour_corps >= 0: (func(): effondre(tour_corps, v.angle() if v.length() > .1 else randf() * TAU)).call_deferred()
func _process(dt: float) -> void:
	if _gravats.size() < 2: return
	for q in range(_balaie.size() - 1, -1, -1):
		var b: Array = _balaie[q]
		if ville.temps < b[4]: continue
		for z in 2:
			b[3] += 7.0; var p: Vector3 = b[0] + b[1] * b[3]; p.y = ville.hauteur(p.x, p.z) + 4.0
			if ville.effets: ville.effets.poussiere(p, 11.0, 7)
			frappe(p, 9.0, 60.0, 1.0, {})
			if ville.semis: ville.semis.ecrase(p, 10.0, 1e3, {})
			ville.tombe.emit(p, 40.0)
		if b[3] > b[2]: _balaie.remove_at(q)
	var k := _chutes.size() - 1
	while k >= 0:
		var q: Dictionary = _chutes[k]; q.t += dt; var i: int = q.i; var t: float = q.t / q.d
		if q.p == 0 and t > .55:
			q.p = 1
			if i != tour_corps: _pose_gravats(i)
			_oeil.x = 1e9
			if ville.semis: ville.semis.ecrase(centre[i], rayon[i] + 2.0, 1e3, {})
		if t >= 1.0: _ecrit(i, 0, Vector4(2, q.sens, 1, 0)); etat[i] = RASE; _attente.append(i); _chutes.remove_at(k)
		else: _ecrit(i, 0, Vector4(t, q.sens, 1, 0))
		k -= 1
	if _chutes.is_empty() and not _attente.is_empty(): var i: int = _attente.pop_back(); ville.ombres.rase(contour[i], centre[i].y)
	elif _attente.size() > 6: var i: int = _attente.pop_front(); ville.ombres.rase(contour[i], centre[i].y)
	if _sale: _sale = false; _im.set_data(6, n, false, Image.FORMAT_RGBAF, _tx.to_byte_array()); _tex.update(_im)
	var cam := get_viewport().get_camera_3d()
	if cam and (cam.global_position.distance_squared_to(_oeil) > 64.0): _oeil = cam.global_position; _trie()
func _pose_gravats(i: int) -> void:
	var r := Rect2(contour[i][0], Vector2.ZERO)
	for q in contour[i]: r = r.expand(q)
	var a := 0.0; var l := 0.0
	for q in contour[i].size(): var e: Vector2 = contour[i][(q + 1) % contour[i].size()] - contour[i][q]; if e.length() > l: l = e.length(); a = -e.angle()
	var ax := Vector2(cos(-a), sin(-a)); var x0 := 1e9; var x1 := -1e9; var z0 := 1e9; var z1 := -1e9
	for q in contour[i]: var u := q.dot(ax); var v := q.dot(Vector2(-ax.y, ax.x)); x0 = minf(x0, u); x1 = maxf(x1, u); z0 = minf(z0, v); z1 = maxf(z1, v)
	var h := clampf(haut[i] * .10, .8, 2.9); var m := ax * (x0 + x1) / 2 + Vector2(-ax.y, ax.x) * (z0 + z1) / 2; var b := Basis(Vector3.UP, a) * Basis.from_scale(Vector3((x1 - x0) * .54, h, (z1 - z0) * .56)); _gx.append([Vector3(m.x, centre[i].y, m.y), Transform3D(b, Vector3(m.x, centre[i].y - .15, m.y)), Color(randf_range(.85, 1.1), randf_range(.85, 1.05), randf_range(.8, 1.0), randf())])
## Range les tas et les pâtés par distance à l'oeil.
func _trie() -> void:
	var v: float = VUE[ville.niveau_q]; var haute := maxf(0.0, _oeil.y - 30.0)
	for e in pates: var d: float = maxf(0.0, e.c.distance_to(_oeil) - e.r * .75) + haute * .5; var pres: bool = d < v; e.fin.visible = pres; e.loin.visible = not pres; if e.has("fer"): e.fer.visible = d < v * .8
	var a := 0; var b := 0
	for g in _gx:
		if a < 48 and g[0].distance_squared_to(_oeil) < 4900.0: _gravats[0].set_instance_transform(a, g[1]); _gravats[0].set_instance_color(a, g[2]); a += 1
		elif b < n: _gravats[1].set_instance_transform(b, g[1]); _gravats[1].set_instance_color(b, g[2]); b += 1
	_gravats[0].visible_instance_count = a; _gravats[1].visible_instance_count = b
func qualite(_q: int) -> void: _oeil.x = 1e9

## Vitres soufflées dans un rayon.
func brise(p: Vector3, r: float) -> void:
	var m := 0
	for i in autour(p, r):
		var d := maxf(0.0, Vector2(p.x - centre[i].x, p.z - centre[i].z).length() - rayon[i])
		if d < r: _casse_vitres(i, clampf(1.15 - d / r, .1, 1.0)); m += 1; if m < 6 and ville.effets: ville.effets.verre(_bord(i, p + Vector3.UP * minf(haut[i] * .4, 6.0)))
	if m > 0: ville.vitres.emit(p, r)
## Un battement d'ailes arrache les toits des petites maisons et couche ce qui est bien plus petit qu'elle.
func vent(p: Vector3, dir: Vector3, r: float, force: float) -> void:
	for i in autour(p, r):
		var v := centre[i] - p; v.y = 0.0
		if v.length() > r + rayon[i] or v.normalized().dot(dir.normalized()) < .3: continue
		var k := force / haut[i]
		if k > .35: blesse(i, _bord(i, p + Vector3.UP * haut[i]), minf(force * .22, haut[i] * .3), pow(k, 1.4) * .35)
		if pv[i] <= 0.0: effondre(i, dir.signed_angle_to(Vector3.RIGHT, Vector3.UP))
func proche(p: Vector3, force: float, genre: String):
	var m := -1; var d := 1e18; var im := 1 if genre == "immeubles" else 0
	for i in n:
		if etat[i] != DEBOUT or immeuble[i] != im or haut[i] * .28 > force: continue
		var e := centre[i].distance_squared_to(p)
		if e < d: d = e; m = i
	if m < 0: return null
	var b := _bord(m, p); return Vector3(b.x, ville.hauteur(b.x, b.z), b.z)
func reste(z: String) -> float: return clampf(_rest.get(z, 0.0) / maxf(_tot.get(z, 1.0), 1.0), 0.0, 1.0) if _rest.get(z, 0.0) > 1.0 else 0.0
