extends Node3D
## Chapitre 7 : la Terre a une coquille. Première version (formes simples), API définitive.
signal touche(force: float)            # un missile a atteint `cible`
signal explose(p: Vector3, r: float)
signal casse(dir: Vector3, force: float)
const RAYON := 100.0
var pret := false
var progres := 0.0
var bouche: Callable                   # point du monde où tout s'engouffre
var cible: Node3D                      # la poule, visée par les missiles
var avancement := 0.0
var _faibles: Array[Vector3] = []; var _casse: Array[float] = []; var _ix := 0
var _globe: MeshInstance3D; var _jaune: MeshInstance3D; var _vols: Array = []; var _j := 0.0
func _ready() -> void:
	var e := WorldEnvironment.new(); e.environment = Environment.new(); e.environment.background_mode = Environment.BG_COLOR; e.environment.background_color = Color.BLACK; e.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.environment.ambient_light_color = Color(.2, .25, .4); e.environment.tonemap_mode = Environment.TONE_MAPPER_ACES; add_child(e)
	var s := DirectionalLight3D.new(); s.rotation_degrees = Vector3(-25, 50, 0); s.light_energy = 2.0; add_child(s)
	_globe = _boule(RAYON, Color(.1, .25, .5)); _jaune = _boule(82.0, Color(1, .6, .1)); _jaune.visible = false
	for i in 24: var y := 1.0 - 2.0 * (i + .5) / 24.0; var a := i * 2.39996; _faibles.append(Vector3(cos(a) * sqrt(1 - y * y), y, sin(a) * sqrt(1 - y * y))); _casse.append(0.0)
	await get_tree().process_frame; progres = 1.0; pret = true
func _boule(r: float, c: Color) -> MeshInstance3D: var m := MeshInstance3D.new(); m.mesh = SphereMesh.new(); m.mesh.radius = r; m.mesh.height = 2 * r; var k := StandardMaterial3D.new(); k.albedo_color = c; m.material_override = k; add_child(m); return m
func qualite(_n: int) -> void: pass
func hauteur(_dir := Vector3.UP) -> float: return RAYON
func faible() -> Vector3: return _faibles[_ix]
func coup(dir: Vector3, force := 1.0) -> float:
	dir = dir.normalized() if dir.length() > .001 else Vector3.UP; var k := 0; for i in 24: if _faibles[i].dot(dir) > _faibles[k].dot(dir): k = i
	_casse[k] = minf(1.0, _casse[k] + force * (1.0 if _faibles[k].dot(dir) > .97 else .35)); var t := 0.0; for c in _casse: t += c
	avancement = minf(1.0, t / 9.0); casse.emit(dir, force)
	if _casse[_ix] >= 1.0: for i in 24: if _casse[i] < 1.0: _ix = i; break
	return avancement
func ouvre(t: float) -> void: _jaune.visible = t > 0.0; _globe.visible = t < .5
func boit(x: float) -> void: _jaune.scale = Vector3.ONE * maxf(.001, 1.0 - x)
func salve(n: int) -> void:
	if cible == null: return
	for i in clampi(n, 0, 24): var m := _boule(.8, Color(1, .6, .3)); m.position = cible.global_position.normalized().rotated(Vector3.UP, .5 + i * .3) * RAYON; _vols.append([m, 0.0, m.position, 4.0 + i * .35])
func missiles() -> int: return _vols.size()
func eclaire(_n: Node3D) -> void: pass
func _process(dt: float) -> void:
	for v in _vols.duplicate():
		v[1] += dt / v[3]; v[0].position = v[2].lerp(cible.global_position if is_instance_valid(cible) else Vector3.ZERO, v[1])
		if v[1] >= 1.0: explose.emit(v[0].position, 6.0); touche.emit(.3); v[0].queue_free(); _vols.erase(v)
