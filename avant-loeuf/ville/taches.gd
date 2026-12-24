extends MultiMeshInstance3D
## Ombres des petites choses (passants, voitures, mobilier) : un seul appel, un tampon refait à la demande. Voir taches.gdshader.
var _b := PackedFloat32Array()
var _n := 0
var _max := 0
static func cree(ville: Node3D, nb: int) -> MultiMeshInstance3D:
	var t: MultiMeshInstance3D = load("res://ville/taches.gd").new(); t._max = nb; t._b.resize(nb * 16); var m := MultiMesh.new(); m.transform_format = MultiMesh.TRANSFORM_3D; m.use_custom_data = true; var q := PlaneMesh.new(); q.size = Vector2.ONE; m.mesh = q; m.instance_count = nb; m.visible_instance_count = 0; t.multimesh = m
	t.material_override = ville.matiere("taches"); (t.material_override as ShaderMaterial).render_priority = -4; t.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; t.custom_aabb = AABB(Vector3(-700, -20, -700), Vector3(1400, 200, 1400)); ville.add_child(t); return t
func vide() -> void: _n = 0
func ajoute(p: Vector3, c: float, s: float, large: float, longue: float, haute: float, force := 1.0) -> void:
	if _n >= _max: return
	var o := _n * 16; _n += 1; _b[o] = c; _b[o + 2] = s; _b[o + 3] = p.x; _b[o + 5] = 1.0; _b[o + 7] = p.y; _b[o + 8] = -s; _b[o + 10] = c; _b[o + 11] = p.z; _b[o + 12] = large; _b[o + 13] = longue; _b[o + 14] = haute; _b[o + 15] = force
## Recopie d'un bloc déjà calculé (16 nombres par ombre).
func colle(b: PackedFloat32Array) -> void:
	var q := mini(b.size() / 16, _max - _n)
	if q <= 0: return
	var t := _b.slice(0, _n * 16); t.append_array(b if q * 16 == b.size() else b.slice(0, q * 16)); t.resize(_max * 16); _b = t; _n += q
func pose() -> void: multimesh.visible_instance_count = _n; if _n > 0: multimesh.buffer = _b
