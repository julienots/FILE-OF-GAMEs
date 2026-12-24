extends Node3D
## Poussière, débris, fumée, feu, verre, traçantes : tout est réservé au chargement, un anneau par sorte, le mouvement est dans les shaders.
const NB := [120, 200, 300, 420]
const NB_D := [120, 200, 320, 480]
var ville: Node3D
var _b: MultiMesh
var _d: MultiMesh
var _t: MultiMesh
var _bb := PackedFloat32Array()
var _bd := PackedFloat32Array()
var _ib := 0
var _id := 0
var _sb := false
var _sd := false
var _mb: ShaderMaterial
var _md: ShaderMaterial
var _nb := 300
var _nd := 320
var _foyers: Array = []                           # [p, force, fin, prochain]
var _nuages: Array = []                           # effondrements en cours : [centre, contour, h, fin, prochain, début]
var traits: Array = []                            # remis à zéro à chaque image par armee.gd : [a, b, couleur, la, lb, force, queue]

func batit() -> void:
	name = "Effets"; _mb = ville.matiere("bouffee"); _md = ville.matiere("debris"); _mb.render_priority = 3
	var q := QuadMesh.new(); q.size = Vector2.ONE; _b = _multi(q, _mb, NB[3]); _bb.resize(NB[3] * 16)
	# Morceau : un pavé écorné, assez irrégulier pour ne jamais faire cube
	var v := PackedVector3Array(); var no := PackedVector3Array(); var r := RandomNumberGenerator.new(); r.seed = 4; var c := []
	for i in 8: c.append(Vector3(1 if i & 1 else -1, 1 if i & 2 else -1, 1 if i & 4 else -1) * .5 * r.randf_range(.55, 1.15))
	for f: Array in [[0, 2, 3, 1], [4, 5, 7, 6], [0, 1, 5, 4], [2, 6, 7, 3], [0, 4, 6, 2], [1, 3, 7, 5]]:
		for t: Array in [[0, 1, 2], [0, 2, 3]]:
			var a: Vector3 = c[f[t[0]]]; var b: Vector3 = c[f[t[1]]]; var d: Vector3 = c[f[t[2]]]; var n := (b - a).cross(d - a).normalized()
			if n.dot(a + b + d) < 0: n = -n
			for p in [a, b, d]: v.append(p); no.append(n)
	var ar := []; ar.resize(Mesh.ARRAY_MAX); ar[Mesh.ARRAY_VERTEX] = v; ar[Mesh.ARRAY_NORMAL] = no; var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ar); _d = _multi(m, _md, NB_D[3]); _bd.resize(NB_D[3] * 16)
	var pl := PlaneMesh.new(); pl.size = Vector2.ONE; var mt := ville.matiere("trait") as ShaderMaterial; mt.render_priority = 4; _t = _multi(pl, mt, 48); _t.visible_instance_count = 0
func _multi(m: Mesh, ma: Material, nb: int) -> MultiMesh:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.mesh = m; mm.instance_count = nb; var z := PackedFloat32Array(); z.resize(nb * 16); mm.buffer = z
	var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.material_override = ma; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.custom_aabb = AABB(Vector3(-800, -30, -800), Vector3(1600, 500, 1600)); add_child(mi); return mm
func qualite(q: int) -> void: _nb = NB[q]; _nd = NB_D[q]; _b.visible_instance_count = _nb; _d.visible_instance_count = _nd; _ib %= _nb; _id %= _nd; (_t_mat() as ShaderMaterial).set_shader_parameter("fin", 0.0 if q == 0 else 1.0)
func _t_mat() -> Material: return (get_child(2) as MultiMeshInstance3D).material_override
## Fait compiler chaque shader sous le voile de chargement.
func prechauffe() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam:
		var p := cam.global_position - cam.global_basis.z * 8.0
		for s in 4: bouffee(p, Vector3.ZERO, .3, .4, .2, .1, s)
		morceau(p, Vector3.UP, Vector3.ONE * .1, .2, 4, 0); morceau(p, Vector3.UP, Vector3.ONE * .1, .2, 4, 1)
	for i in 3: await get_tree().process_frame
## Une bouffée : sorte 0 poussière, 1 fumée, 2 flamme, 3 éclair.
func bouffee(p: Vector3, v: Vector3, t0: float, t1: float, duree: float, opac: float, sorte: int, monte := .6, frein := 1.6, clair := 1.0) -> void:
	var o := _ib * 16; _ib = (_ib + 1) % _nb; _sb = true
	_bb[o] = v.x; _bb[o + 1] = t0; _bb[o + 2] = monte; _bb[o + 3] = p.x; _bb[o + 4] = v.y; _bb[o + 5] = t1; _bb[o + 6] = frein; _bb[o + 7] = p.y; _bb[o + 8] = v.z; _bb[o + 9] = randf(); _bb[o + 10] = clair; _bb[o + 11] = p.z; _bb[o + 12] = fmod(ville.temps, 1000.0); _bb[o + 13] = duree; _bb[o + 14] = opac; _bb[o + 15] = sorte
func morceau(p: Vector3, v: Vector3, t: Vector3, duree: float, couche: int, sorte := 0) -> void:
	var o := _id * 16; _id = (_id + 1) % _nd; _sd = true; var y: float = ville.hauteur(p.x + v.x * .6, p.z + v.z * .6) + t.y * .3
	_bd[o] = v.x; _bd[o + 1] = t.x; _bd[o + 2] = y; _bd[o + 3] = p.x; _bd[o + 4] = v.y; _bd[o + 5] = t.y; _bd[o + 6] = randf(); _bd[o + 7] = p.y; _bd[o + 8] = v.z; _bd[o + 9] = t.z; _bd[o + 10] = couche; _bd[o + 11] = p.z; _bd[o + 12] = fmod(ville.temps, 1000.0); _bd[o + 13] = duree; _bd[o + 14] = 0.0; _bd[o + 15] = sorte
func _process(dt: float) -> void:
	var h := fmod(ville.temps, 1000.0); _mb.set_shader_parameter("horloge", h); _md.set_shader_parameter("horloge", h)
	for k in range(_nuages.size() - 1, -1, -1):
		var n: Array = _nuages[k]; n[4] -= dt
		if ville.temps > n[3]: _nuages.remove_at(k)
		elif n[4] < 0.0: n[4] = .16; _roule(n)
	for k in range(_foyers.size() - 1, -1, -1):
		var f: Array = _foyers[k]; f[3] -= dt
		if ville.temps > f[2]: _foyers.remove_at(k)
		elif f[3] < 0.0:
			f[3] = .26; var p: Vector3 = f[0] + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * f[1]
			bouffee(p + Vector3.UP * f[1] * .5, Vector3(0, .4, 0), f[1] * .5, f[1] * 1.0, .8, 1.0, 2, 1.6)
			if randf() < .45: bouffee(p + Vector3.UP * f[1] * 1.6, Vector3(randf_range(-.3, .3), 1.6, randf_range(-.3, .3)), f[1] * .7, f[1] * 3.2, 4.5, .42, 1, 2.2, .3)
	var nt := mini(traits.size(), 48); (get_child(2) as Node3D).visible = nt > 0
	if nt > 0:
		var t := PackedFloat32Array(); t.resize(768)
		for i in nt: var q: Array = traits[i]; var o := i * 16; var a: Vector3 = q[0]; var b: Vector3 = q[1]; var c: Color = q[2]; t[o] = a.x; t[o + 1] = b.x; t[o + 2] = c.r; t[o + 4] = a.y; t[o + 5] = b.y; t[o + 6] = c.g; t[o + 8] = a.z; t[o + 9] = b.z; t[o + 10] = c.b; t[o + 12] = q[3]; t[o + 13] = q[4]; t[o + 14] = q[5]; t[o + 15] = q[6]
		_t.buffer = t; _t.visible_instance_count = nt
	traits.clear()
	if _sb: _sb = false; _b.buffer = _bb
	if _sd: _sd = false; _d.buffer = _bd

# --- Scènes
func poussiere(p: Vector3, r: float, n: int) -> void:
	for i in mini(n, 14): var a := randf() * TAU; var d := Vector3(cos(a), 0, sin(a)); bouffee(p + d * r * .5 + Vector3.UP * r * .1, d * r * randf_range(.9, 1.6) + Vector3.UP * r * .15, r * .22, r * randf_range(.5, .8), randf_range(1.0, 1.9), .40, 0, .2, 1.9)
func bourrasque(p: Vector3, dir: Vector3, r: float) -> void:
	var u := dir.normalized(); var c := u.cross(Vector3.UP)
	for i in 12: var k := randf_range(-.6, .6); bouffee(p + (u + c * k) * r * randf_range(.15, .5), (u + c * k * .6) * r * randf_range(1.0, 1.8) + Vector3.UP * r * .06, r * .08, r * .30, randf_range(.7, 1.3), .30, 0, .3, 1.4)
	for i in 14: var k := randf_range(-.6, .6); var q := p + (u + c * k) * r * randf_range(.1, .6); q.y = ville.hauteur(q.x, q.z) + .3; morceau(q, (u + c * k) * r * randf_range(.4, .8) + Vector3.UP * randf_range(3, 8), Vector3(.3, .05, .2) * randf_range(.5, 1.3), 2.6, [11, 4, 6][randi() % 3])
## Un mur s'ouvre : éclats de pierre vers l'extérieur, plâtre.
func gravats(p: Vector3, n: Vector3, r: float) -> void:
	for i in mini(6 + int(r * 3.0), 20): var d := n + Vector3(randf_range(-.8, .8), randf_range(-.1, .9), randf_range(-.8, .8)); morceau(p + Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * r * .6, d * randf_range(1.5, 4.0 + r), Vector3(randf_range(.12, .45), randf_range(.10, .25), randf_range(.12, .35)) * clampf(r * .5, .5, 3.0), randf_range(3, 5), [0, 4, 13, 3][randi() % 4])
	for i in 4 + int(r): bouffee(p + n * r * .3 + Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * r * .5, n * r * randf_range(.4, 1.2), r * .4, r * randf_range(.9, 1.4), randf_range(1.2, 2.2), .5, 0, -.3, 1.5)
func effondrement(c: Vector3, contour: PackedVector2Array, h: float, duree: float) -> void:
	_nuages.append([c, contour, h, ville.temps + duree + .5, 0.0, ville.temps]); _roule(_nuages[-1])
	if randf() < .30: feu(c + Vector3(randf_range(-2, 2), 1.0, randf_range(-2, 2)), clampf(h * .09, .8, 2.6), randf_range(14, 30))
## Nuage qui roule au pied, façade qui crache, poutres et pans de mur qui dégringolent.
func _roule(n: Array) -> void:
	var c: Vector3 = n[0]; var q: PackedVector2Array = n[1]; var h: float = n[2]; var t: float = clampf((ville.temps - n[5]) / maxf(n[3] - n[5], .1), 0, 1); var g := clampf(h * .32, 1.6, 7.0)
	for i in (3 if h < 12.0 else 5):
		var k := randi() % q.size(); var p := q[k].lerp(q[(k + 1) % q.size()], randf()); var d := Vector3(p.x - c.x, 0, p.y - c.z).normalized(); bouffee(Vector3(p.x, c.y + g * .25, p.y), d * (3.0 + g * 1.5) * randf_range(.7, 1.3), g * .5, g * randf_range(1.2, 1.9), randf_range(2.2, 4.2), .62, 0, .25, .9, randf_range(.85, 1.15))
		if i < 2: bouffee(Vector3(p.x, c.y + h * (1.0 - t) * randf_range(.5, 1.0), p.y), d * 3.0 + Vector3.DOWN * 2.0, g * .4, g, randf_range(1.2, 2.4), .5, 0, -.5, 1.2)
		if i < 3: var y := h * (1.0 - t * t) * randf_range(.3, 1.0); var pan := randf() < .35; morceau(Vector3(p.x, c.y + y, p.y), d * randf_range(1.5, 6.0) + Vector3.UP * randf_range(-1, 3), (Vector3(randf_range(1.0, 2.6), randf_range(.8, 1.8), .35) if pan else Vector3(randf_range(1.5, 3.5), .22, .24)) * clampf(h * .07, .45, 1.5), randf_range(4, 6.5), [0, 4, 1][randi() % 3] if pan else 11)
func verre(p: Vector3) -> void:
	for i in 9: morceau(p + Vector3(randf_range(-2, 2), randf_range(-1.5, 1.5), randf_range(-2, 2)), Vector3(randf_range(-2, 2), randf_range(0, 2.5), randf_range(-2, 2)), Vector3(randf_range(.08, .25), randf_range(.08, .3), .012), randf_range(1.6, 2.6), 12, 1)
func accident(p: Vector3) -> void:
	for i in 6: morceau(p + Vector3.UP * .8, Vector3(randf_range(-4, 4), randf_range(2, 5), randf_range(-4, 4)), Vector3(randf_range(.1, .4), .06, randf_range(.1, .3)), 3.0, 10, i % 2)
	for i in 4: bouffee(p + Vector3.UP * .5, Vector3(randf_range(-2, 2), 1, randf_range(-2, 2)), .5, 2.0, 1.5, .4, 0)
	if randf() < .5: feu(p + Vector3.UP * .5, .45, randf_range(6, 14))
	else: bouffee(p + Vector3.UP, Vector3.UP, .6, 2.6, 3.5, .4, 1, 1.5)
func explosion(p: Vector3, r: float) -> void:
	ville.eclair(p, r * 6.0, Color(2.6, 1.2, .4), .35); ville.explose.emit(p, r); ville.ombres.tache(p, r * .9, .8)
	for i in 5: bouffee(p + Vector3(randf_range(-1, 1), randf_range(-.4, 1), randf_range(-1, 1)) * r * .3, Vector3(randf_range(-1, 1), randf_range(.3, 1.4), randf_range(-1, 1)) * r, r * .3, r * randf_range(.7, 1.1), randf_range(.28, .55), 1.0, 3, .5, 3.0)
	for i in 8: bouffee(p + Vector3(randf_range(-1, 1), randf_range(0, 1), randf_range(-1, 1)) * r * .3, Vector3(randf_range(-1, 1), randf_range(.3, 1.2), randf_range(-1, 1)) * r * 1.3, r * .4, r * randf_range(1.0, 1.6), randf_range(1.8, 3.2), .55, 1 if i % 2 else 0, 1.0, 1.7)
	for i in 12: morceau(p, Vector3(randf_range(-1, 1), randf_range(.6, 1.6), randf_range(-1, 1)) * r * 2.2, Vector3(randf_range(.1, .4), randf_range(.1, .2), randf_range(.1, .3)) * clampf(r * .4, .6, 2.0), 4.0, [13, 3, 4][randi() % 3])
func feu(p: Vector3, force: float, duree: float) -> void:
	_foyers.append([p, force, ville.temps + duree, 0.0])
	if _foyers.size() > [4, 6, 8, 12][ville.niveau_q]: _foyers.pop_front()
func feux(oeil: Vector3) -> Array:
	var o := []
	for f in _foyers: if f[0].distance_squared_to(oeil) < 40000.0: var v: float = .8 + .2 * sin(ville.temps * 11.0 + f[0].x) * sin(ville.temps * 7.3); o.append([f[0] + Vector3.UP * f[1], f[1] * 9.0, Vector3(1.5, .62, .18) * v * minf(1.0, (f[2] - ville.temps) * .5)])
	return o
