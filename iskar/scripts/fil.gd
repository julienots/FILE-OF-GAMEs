class_name Fil extends Node3D
## Un métal suit le chemin tracé au doigt et transperce tout ce qu'il croise, puis revient à la main.
var pts := PackedVector3Array()
var sujet = null              # objet tenu qui fait le trajet, sinon une lance
var _s := 0.0
var _k := 0
var _p := Vector3.ZERO
var _vus := {}
var _av := Vector3.FORWARD
var _deg := 150.0
var _r := 0.9
var _lance: MeshInstance3D
var _retour := false
static func partir(chemin: PackedVector3Array, s = null) -> Fil:
	var f := Fil.new(); f.top_level = true; f.pts = lisser(lisser(chemin)); f.sujet = s; Jeu.moi.scene.add_child(f); return f
static func lisser(p: PackedVector3Array) -> PackedVector3Array: # coupe les angles
	if p.size() < 3: return p
	var o := PackedVector3Array([p[0]]); for i in p.size() - 1: o.append(p[i].lerp(p[i + 1], 0.25)); o.append(p[i].lerp(p[i + 1], 0.75))
	o.append(p[-1]); return o
func _ready() -> void:
	_p = pts[0]; _deg = 150.0 * Etat.degats()
	if sujet: _deg *= pow(maxf(sujet.masse, 0.2), 0.35); _r = sujet.rayon * 0.8; sujet.freeze = true; sujet.set_physics_process(false); sujet.collision_layer = 0
	else:
		_lance = MeshInstance3D.new(); _lance.mesh = Pieux.maille(); _lance.material_override = Objets.mat(Color(1, 1, 1)); add_child(_lance)
	Son.la("lancer", _p, 4, 1.25)
func _physics_process(dt: float) -> void:
	var j := Jeu.moi; var jo := j.joueur; var pas := 78.0 * dt; var a := _p
	while pas > 0:
		var b := pts[_k + 1] if _k + 1 < pts.size() else jo.centre() + Vector3.UP * 0.4; if _k + 1 >= pts.size(): _retour = true
		var d := b - _p; var l := d.length()
		if l > pas: _p += d / l * pas; _av = _av.lerp(d / l, 1 - exp(-26 * dt)).normalized(); pas = 0
		else:
			_p = b; pas -= l; _k += 1
			if _retour: _finir(); return
	var se := _p - a; _s += dt
	for c in j.cibles.duplicate():
		if not is_instance_valid(c) or not c.vivant or c.tenu if "tenu" in c else not c.vivant: continue
		var cc: Vector3 = c.centre(); var k := clampf((cc - a).dot(se) / maxf(se.length_squared(), 0.001), 0, 1); if (a + se * k).distance_to(cc) > c.rayon + _r or _s - _vus.get(c.get_instance_id(), -9.0) < 0.8: continue
		_vus[c.get_instance_id()] = _s; c.blesser(_deg, _av, "masse"); FX.gerbe("etincelles", cc, 1.1); FX.distord(cc, 2.6, 0.3); Son.la("impact", cc, 4, 1.3); FX.secouer(0.2, cc); Etat.vibrer(30)
	FX.trait_(a, _p, Color(1, 0.5, 0.18), 0.16, 0.5); if Engine.get_physics_frames() % 6 == 0: FX.gerbe("etincelles", _p, 0.25)
	var bz := Basis.looking_at(_av, Vector3.UP if absf(_av.y) < 0.95 else Vector3.RIGHT)
	if sujet and is_instance_valid(sujet): sujet.global_transform = Transform3D(bz * Basis(Vector3.FORWARD, _s * 9.0), _p)
	elif _lance: _lance.global_transform = Transform3D(bz * Basis(Vector3.RIGHT, -PI / 2) * Basis(Vector3.UP, _s * 22.0) * Basis.from_scale(Vector3(0.42, 1.9, 0.42)), _p - _av * 0.95)
func _finir() -> void:
	if sujet and is_instance_valid(sujet): sujet.freeze = false; sujet.set_physics_process(true)
	else: FX.gerbe("etincelles", _p, 0.4); Son.la("saisir", _p, -4, 1.4)
	queue_free()
