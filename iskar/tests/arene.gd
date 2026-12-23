extends Node
## Banc des pouvoirs dans la vraie ville. godot --fixed-fps 30 tests/arene.tscn -- sortie scénario n pas(images) [x,z] [heure] ; scénarios : voir _acte
var j: Jeu; var f := 0; var a: PackedStringArray; var sc := ""; var t0 := 0; var n := 0
func _ready() -> void:
	a = OS.get_cmdline_user_args(); sc = a[1]; Etat.sauver_actif = false; Etat.nouveau(); Etat.opt["qualite"] = int(OS.get_environment("Q")) if OS.has_environment("Q") else 1; Etat.etape = 2; Etat.gagner(16000); Etat.opt["soustitres"] = false
	j = load("res://main.tscn").instantiate(); get_tree().root.add_child.call_deferred(j); await get_tree().create_timer(0.4).timeout; j.fige_qualite = true; j.jouer(false); await get_tree().create_timer(1.6).timeout; j._partie += 1; j.libre = false
	j.vider(); var q := (a[4] if a.size() > 4 else "0,196").split(","); var p := j.monde.sol(Vector3(float(q[0]), 0, float(q[1]))); j.debuter(p + Vector3.UP * 0.1, float(OS.get_environment("LACET")) if OS.has_environment("LACET") else 0.0); j.monde.fige = true; j.monde.heure = float(a[5]) if a.size() > 5 else 10.5; j.monde.regler(0, true); j.joueur.tangage = -0.08; if OS.has_environment("VOL"): j.joueur.decoller()
	j.hud.afficher(false); j.hud._band[2] = 0.0; if OS.has_environment("HUD"): j.hud.afficher(true)
	var av := Vector3(-sin(j.joueur.lacet), 0, -cos(j.joueur.lacet)); var d := av.cross(Vector3.UP)
	if sc in ["figer", "lever", "pieux", "leviter", "onde", "lancer", "tracer"]: for i in 7: var s := j._soldat(Vector2(p.x, p.z) + Vector2(av.x, av.z) * (17 + (i % 3) * 4) + Vector2(d.x, d.z) * (i - 3) * 2.2, true); s.rotation.y = j.joueur.lacet + PI
	if sc in ["demonter", "lancer", "leviter", "pieux", "broyer", "accumuler"]: for i in 5: var e := Engin.creer(["voiture", "voiture", "camion", "voiture", "bus"][i] if sc == "leviter" else "voiture", j.monde.sol(p + av * (11 + i * 7) + d * ((i % 2) * 7 - 3.0)) + Vector3.UP * 1.2, 0.3 * i); j.scene.add_child(e)
	t0 = 1
func _physics_process(_dt: float) -> void:
	if t0 == 0: return
	var jo := j.joueur; f += 1; jo.pv = Etat.vie_max(); jo.flux = Etat.flux_max(); _acte(jo)
func _acte(jo: Joueur) -> void:
	if sc == "budget" and f == 20: _budget()
	if f in [20, 60, 85, 120] and OS.has_environment("LUMS"): for l in get_tree().root.find_children("*", "Light3D", true, false): print("LUM f", f, " ", l.get_path(), " ", l.visible, " e ", l.light_energy, " ", l.global_position, " ", l.get("omni_range"))
	if f == 5 and sc.begins_with("duel_"): _duel(sc.trim_prefix("duel_"))
	if f == 5 and sc.begins_with("fin_"): _duel(sc.trim_prefix("fin_"), false)
	if f == 5 and sc == "lena": _lena()
	if sc.begins_with("combat_"):
		if f == 5: var h := Heros.creer(sc.trim_prefix("combat_"), j._place(16)); j.scene.add_child(h); h.position.y += 3.0; j.boss = [h]; h.actif = true; h.pv = h.pvm * 0.95
		jo.dep = Vector2(sin(f * 0.02), 0.2); jo.veut_bouclier = f % 160 > 120
	if sc.begins_with("vitrine"): _vitrine(jo)
	if sc == "parcours": _parcours(jo)
	if sc == "boost": _boost(jo)
	match sc:
		"courir": jo.dep = Vector2(0, 1)
		"marcher": jo.dep = Vector2(0, 0.4)
		"cote": jo.dep = Vector2(1, 0); jo.tient_eclats = true
		"voler": jo.dep = Vector2(0, 1); if f == 1: jo.sauter()
			
		"planer": if f == 1: jo.sauter()
		"figer": jo.veut_bouclier = f < 170
		"lever": if f == 20: jo.emprise()
			
		"lancer": if f == 10 or f == 70: jo.emprise() if f == 10 else jo.lancer()
		"demonter": if f == 10: jo.broyer()
		"broyer": if f == 5: jo.emprise()
		"pieux": if f == 10: jo.pieux()
		"onde": if f == 10: jo.onde()
		"leviter": if f == 5: jo.lancer_tempete()
			
		"arracher": if f == 5: jo.arrachement()
		"meteore": if f == 5: jo.meteore()
	if sc == "accumuler" and f % 14 == 0 and f < 170: jo.emprise()
	if sc == "accumuler" and f > 200: jo.tient_lancer = true
	if sc == "tracer" and f == 8: j.hud.appuyer("fil", true)
	if sc == "tracer" and f > 8 and jo.trace and f < 40:
		var c: Array = j.cibles.filter(func(q): return q is Soldat); var u := (f - 9) / 29.0 * (c.size() - 1); var a0: Vector3 = c[int(u)].centre(); var b0: Vector3 = c[mini(int(u) + 1, c.size() - 1)].centre(); j.hud._trait.append(jo.cam.unproject_position(a0.lerp(b0, u - int(u))) + Vector2(0, sin(f * 0.6) * 30))
	if sc == "tracer" and f == 40: jo.fil_fin(j.hud._trait); j.hud._trait = PackedVector2Array()
	if sc == "cargo" and f == 10: jo.emprise()
	if sc == "cargo" and f == 330: jo.lancer()
	if sc == "broyer" and f == 45: jo.broyer()
func _duel(g: String, pres := true) -> void:
	j.libre = false; var h := Heros.creer(g, j._place(12)); j.scene.add_child(h); j.boss = [h]; if g in ["aster", "nox"]: h.position.y += 3.0
	if pres: await j._presenter(h, Heros.D[g]["v"][0], {"volta": "vo0", "cendre": "ce0", "bastion": "ba0", "aster": "as0", "nox": "nx2"}[g]); h.actif = true; return
	await get_tree().process_frame; h.tomber_(); await get_tree().create_timer(0.3).timeout; await j._achever(h, j._partie)
## Où partent les triangles : on cache une famille à la fois.
func _budget() -> void:
	var v := get_viewport().get_viewport_rid(); var lire := func() -> Array: return [RenderingServer.viewport_get_render_info(v, 0, 1), RenderingServer.viewport_get_render_info(v, 1, 1), RenderingServer.viewport_get_render_info(v, 0, 2) + RenderingServer.viewport_get_render_info(v, 1, 2)]
	await get_tree().process_frame; await get_tree().process_frame; var b: Array = lire.call(); print("BUDGET total vue %d ombre %d appels %d" % b); var fam := {}
	for n in get_tree().root.find_children("*", "GeometryInstance3D", true, false):
		if not n.is_visible_in_tree(): continue
		var me: Mesh = n.mesh if n is MeshInstance3D else (n.multimesh.mesh if n is MultiMeshInstance3D and n.multimesh else null); var k: String = String(n.get_parent().name).rstrip("0123456789").left(18) + "/" + (me.resource_path.get_slice("::", 0).get_file() if me and me.resource_path != "" else String(n.name).left(18).rstrip("0123456789"))
		if not fam.has(k): fam[k] = []
		fam[k].append(n)
	var r := []; for k in fam:
		for n in fam[k]: n.layers = 0
		await get_tree().process_frame; await get_tree().process_frame; var c: Array = lire.call(); r.append([b[0] - c[0], b[1] - c[1], b[2] - c[2], fam[k].size(), k]); for n in fam[k]: n.layers = 1
	r.sort_custom(func(x, y): return x[0] + x[1] > y[0] + y[1]); for x in r.slice(0, 22): print("  vue %7d  ombre %7d  appels %4d  x%d %s" % x)
	get_tree().quit()
func _vitrine(jo: Joueur) -> void: # vitrine:objet[:couleur] : tour d'un objet, une vue tous les « pas »
	var q := sc.split(":"); var c := Color(q[2]) if q.size() > 2 else Color(0.55, 0.08, 0.06); var o := jo.global_position + Vector3(0, 0, 6)
	if f == 3: jo.visible = false; jo.suivi = false; var m := MeshInstance3D.new(); m.mesh = Objets.mesh(q[1]); m.material_override = Objets.mat(c, q[1]); m.name = "V"; j.scene.add_child(m); m.global_position = o; m.rotation.y = 0.5
	if f < 4: return
	var t: AABB = j.scene.get_node("V").mesh.get_aabb(); var r := t.size.length() * 0.62 + 0.6; var a := 0.35 + (t0 / int(self.a[3])) * TAU / 4.0; jo.cam.global_position = o + Vector3(cos(a) * r, t.size.y * float(OS.get_environment("VH") if OS.has_environment("VH") else "0.72") + 0.25, sin(a) * r); jo.cam.look_at(o + Vector3.UP * t.size.y * 0.42); jo.cam.fov = 48
## Marche, course, arrêt, envol, sur place, vol, virage, arrêt, piqué. VUE=angle,distance,hauteur filme le corps ; RELEVE=fichier note os et cape à chaque image.
var _re := []
func _parcours(jo: Joueur) -> void:
	var t := f / float(Engine.physics_ticks_per_second); var y := 0.0
	if t > 0.8 and t < 2.2: y = 0.4
	elif t > 2.2 and t < 4.4 or t > 7.0 and t < 14.0: y = 1.0
	jo.dep = Vector2(0.0, y); if t > 12.0 and t < 13.6: jo.lacet += 0.016
	if t > 14.0 and t < 15.2: jo.dep = Vector2(1.0, 0.0)
	if f == int(5.2 * Engine.physics_ticks_per_second) or f == int(16.0 * Engine.physics_ticks_per_second): jo.sauter()
	jo.monte = 0.35 if t > 5.4 and t < 7.0 else 0.0
	if OS.has_environment("VUE"):
		var q := OS.get_environment("VUE").split(","); jo.suivi = false; var a := jo.rotation.y + deg_to_rad(float(q[0])); var c := jo.global_position + Vector3.UP * 1.05; jo.cam.global_position = c + Vector3(sin(a), 0, cos(a)) * float(q[1]) + Vector3.UP * float(q[2]); jo.cam.look_at(c + Vector3.UP * (float(q[3]) if q.size() > 3 else 0.0)); jo.cam.fov = 45
	if OS.has_environment("RELEVE") and f % 4 == 0:
		var sk := jo.p.sk; var b := []; for i in sk.get_bone_count(): var T := sk.global_transform * sk.get_bone_global_pose(i); for v in [T.basis.x, T.basis.y, T.basis.z, T.origin - jo.global_position]: b.append_array([v.x, v.y, v.z])
		var c := []; for v in jo.p.cape._x: var w: Vector3 = v - jo.global_position; c.append_array([w.x, w.y, w.z])
		_re.append({"t": t, "os": b, "cape": c, "v": jo.velocity.length(), "clip": jo.p.clip, "an": jo.p._an})
		if t > 18.0:
			var bi := []; var k := jo.p.sk; var me: MeshInstance3D = null; for m in k.get_children(): if m is MeshInstance3D and me == null: me = m
			for i in me.skin.get_bind_count():
				var T := me.skin.get_bind_pose(i); var id := me.skin.get_bind_bone(i)
				if id < 0: id = k.find_bone(me.skin.get_bind_name(i))
				bi.append([id, [T.basis.x.x, T.basis.x.y, T.basis.x.z, T.basis.y.x, T.basis.y.y, T.basis.y.z, T.basis.z.x, T.basis.z.y, T.basis.z.z, T.origin.x, T.origin.y, T.origin.z]])
			var ar := me.mesh.surface_get_arrays(0); var vs := []; for v in ar[0]: vs.append_array([v.x, v.y, v.z])
			var fi := FileAccess.open(OS.get_environment("RELEVE"), FileAccess.WRITE); fi.store_string(JSON.stringify({"f": _re, "bind": bi, "v": vs, "b": Array(ar[Mesh.ARRAY_BONES]), "w": Array(ar[Mesh.ARRAY_WEIGHTS]), "ix": Array(ar[Mesh.ARRAY_INDEX])})); fi.close(); get_tree().quit()
## Boost en vol dans toutes les directions : relève l'inclinaison maximale du corps et le tour complet éventuel.
var _bo := [0.0, 0.0, 0.0, 0.0]
func _boost(jo: Joueur) -> void:
	var t := f / float(Engine.physics_ticks_per_second); if f == 3: jo.sauter()
	jo.monte = 0.6 if t < 1.2 else 0.0; jo.dep = Vector2([0.0, 1.0, -1.0, 0.7, 0.0][int(t / 1.6) % 5], [1.0, 0.0, 0.0, 0.7, 1.0][int(t / 1.6) % 5]) if t > 1.2 else Vector2.ZERO
	if t > 1.4 and f % int(0.8 * Engine.physics_ticks_per_second) == 0: jo.dash()
	var B := jo.p.sk.global_basis.orthonormalized(); var r := absf(asin(clampf(B.x.y, -1, 1))); var l := jo.p.sk.global_basis.y.normalized(); _bo[0] = maxf(_bo[0], r); _bo[1] = maxf(_bo[1], absf(angle_difference(_bo[3], jo.rotation.y)) * Engine.physics_ticks_per_second); _bo[3] = jo.rotation.y; _bo[2] = maxf(_bo[2], acos(clampf(l.y, -1, 1)))
	if f % 60 == 0: print("tri boost t %.1f roulis max %.0f° lacet max %.0f°/s bascule max %.0f°" % [t, rad_to_deg(_bo[0]), rad_to_deg(_bo[1]), rad_to_deg(_bo[2])])
	if OS.has_environment("DBG") and f % 8 == 0: print("tri t %.2f joueur %s cam %s libre %.2f ep %s visible %s" % [t, jo.global_position.snapped(Vector3.ONE * 0.1), (jo.cam.global_position - jo.global_position).snapped(Vector3.ONE * 0.1), jo._libre(jo.global_position + Vector3.UP * 1.6, jo.cam.global_position), jo._ep.snapped(Vector2.ONE * 0.1), jo.p.visible])
func _lena() -> void:
	var h := Heros.creer("nox", j._place(12)); j.scene.add_child(h); await get_tree().process_frame; h.tomber_(); await j.film.lena(h)
func _process(_dt: float) -> void:
	if t0 == 0: return
	var pas := int(a[3]); t0 += 1
	if t0 % pas == 0:
		await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("%s_%02d.png" % [a[0], n]); n += 1
		if n >= int(a[2]): print("tri ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), " appels ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)); get_tree().quit()
