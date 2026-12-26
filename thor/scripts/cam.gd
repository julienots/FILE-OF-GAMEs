class_name Cam extends Camera3D
## Caméra d'épaule. Elle ne tourne jamais seule, sauf verrouillage demandé.
var th: Thor; var lac := PI; var tan_ := -0.12; var dist := 4.3; var _d := 4.3; var _p := Vector3.ZERO; var cible: Ennemi = null; var film := false; var _f := 62.0; var _t := 0.0; var recul := 0.0; var _rl := 0.0; var pousse := 0.0; var _gb := 0.0; var _hv := 0.0
func regler() -> void: near = 0.12; far = 3200.0; fov = 62.0
func tourner(d: Vector2) -> void:
	var s: float = Etat.r.sens * 0.0046; lac -= d.x * s; tan_ = clampf(tan_ - d.y * s * (-1.0 if Etat.r.inv_y else 1.0) * 0.8, -1.30, 1.15)
func av() -> Vector3: return Vector3(sin(lac), 0, cos(lac))
func dt_() -> Vector3: return Vector3(-cos(lac), 0, sin(lac))
func regard() -> Vector3: return Vector3(sin(lac) * cos(tan_), sin(tan_), cos(lac) * cos(tan_))
func placer() -> void: _p = th.global_position + Vector3.UP * 1.75; _d = dist; suivre(0.001)
func suivre(dt: float) -> void:
	_t += dt; if film or th == null: _montre(true); _secouer(); return
	var v := th.velocity.length(); var vol: bool = th.etat == Thor.VOL; var but := th.global_position + Vector3.UP * (1.75 if not vol else 1.1)
	if cible and (not is_instance_valid(cible) or cible.mort or cible.global_position.distance_to(th.global_position) > 90.0): cible = null
	if cible:
		var c := cible.centre(); var q := c - but; var l := atan2(q.x, q.z); var h := Vector2(q.x, q.z).length(); lac = lerp_angle(lac, l, 1.0 - exp(-dt * 5.0)); tan_ = lerpf(tan_, clampf(atan2(q.y * 0.55 - 0.7, maxf(h, 4.0)), -0.9, 0.8), 1.0 - exp(-dt * 3.5)); but += Vector3(q.x, 0, q.z).limit_length(24.0) * 0.12
	_p.x = lerpf(_p.x, but.x, 1.0 - exp(-dt * (16.0 + v * 0.6))); _p.z = lerpf(_p.z, but.z, 1.0 - exp(-dt * (16.0 + v * 0.6))); _p.y = lerpf(_p.y, but.y, 1.0 - exp(-dt * (10.0 + v * 0.5))); if _p.distance_to(but) > 9.0: _p = but + (_p - but).limit_length(9.0)
	var gr: bool = Jeu.i.boss != null and Jeu.i.boss.grand and Jeu.i.boss.proche(but) < 26.0; _gb = lerpf(_gb, 2.4 if gr else 0.0, 1.0 - exp(-dt * 2.0)) # face à un grand, on recule
	var vd := dist + recul + _gb + clampf(v - 9.0, 0.0, 60.0) * (0.035 if not vol else 0.008) + (cible.hauteur * 0.32 if cible else 0.0) + (0.15 if vol else 0.0); _hv = lerpf(_hv, smoothstep(5.0, 22.0, v) if vol else 0.0, 1.0 - exp(-dt * 3.0)); var r := regard(); var ep := dt_() * ((0.62 if not vol else 0.25) + _gb * 0.35); var o := _p + ep * smoothstep(0.8, 3.0, _d) + Vector3.UP * (0.12 + _gb * 0.22 + _hv * 1.35); var L := libre(o, -r, vd)
	_d = lerpf(_d, L, 1.0 - exp(-dt * (22.0 if L < _d else 4.0))); global_position = o - r * _d; look_at(o + r * 20.0, Vector3.UP); if vol: rotate_object_local(Vector3.BACK, -th._inc.z * 0.16 * _hv * minf(1.0, Etat.r.secousse))
	var f := 62.0 + clampf(v - 10.0, 0.0, 90.0) * (0.24 if not vol else 0.15) + pousse; _f = lerpf(_f, minf(f, 88.0), 1.0 - exp(-dt * 4.0)); fov = _f; pousse = lerpf(pousse, 0.0, 1.0 - exp(-dt * 5.0)); _montre(_d > 0.9); _secouer()
func _montre(x: bool) -> void: # collée à son dos, la caméra ne garde ni cape ni marteau flottants
	if th == null or th.corps == null: return
	th.corps.visible = x; if th.cape: th.cape.visible = x
	if th.mj: th.mj.visible = x or not th.mj.en_main()
func libre(o: Vector3, d: Vector3, L: float) -> float:
	var q := PhysicsRayQueryParameters3D.create(o, o + d * (L + 0.3), 2); q.hit_from_inside = false; var h := get_world_3d().direct_space_state.intersect_ray(q); if not h.is_empty(): L = minf(L, maxf(0.35, o.distance_to(h.position) - 0.3))
	var m := Monde.i; var x := m.rayon(o + Vector3.UP * 0.05, d, L + 0.35, 0.45); return maxf(0.35, minf(L, x - 0.35))
func _secouer() -> void:
	var s: float = (Fx.i.secousse if Fx.i else 0.0) * Etat.r.secousse; if s < 0.004: h_offset = 0.0; v_offset = 0.0; return
	s = s * s * 0.55 + s * 0.05; h_offset = (sin(_t * 61.0) + sin(_t * 37.3 + 1.0)) * s * 0.32; v_offset = (sin(_t * 53.0 + 2.0) + sin(_t * 41.7)) * s * 0.32; rotate_object_local(Vector3.BACK, sin(_t * 47.0) * s * 0.03)
