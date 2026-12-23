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
	var jo := j.joueur; f += 1; jo.pv = Etat.vie_max(); jo.flux = Etat.flux_max(); jo.main_cam = 0.0 if sc != "tirer" else 9.0; _acte(jo)
func _acte(jo: Joueur) -> void:
	if f == 5 and sc.begins_with("duel_"): _duel(sc.trim_prefix("duel_"))
	if f == 5 and sc.begins_with("fin_"): _duel(sc.trim_prefix("fin_"), false)
	if f == 5 and sc == "lena": _lena()
	if sc.begins_with("vitrine"): _vitrine(jo)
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
func _vitrine(jo: Joueur) -> void: # vitrine:objet[:couleur] : tour d'un objet, une vue tous les « pas »
	var q := sc.split(":"); var c := Color(q[2]) if q.size() > 2 else Color(0.55, 0.08, 0.06); var o := jo.global_position + Vector3(0, 0, 6)
	if f == 3: jo.visible = false; jo.suivi = false; var m := MeshInstance3D.new(); m.mesh = Objets.mesh(q[1]); m.material_override = Objets.mat(c, q[1]); m.name = "V"; j.scene.add_child(m); m.global_position = o; m.rotation.y = 0.5
	if f < 4: return
	var t: AABB = j.scene.get_node("V").mesh.get_aabb(); var r := t.size.length() * 0.62 + 0.6; var a := 0.35 + (t0 / int(self.a[3])) * TAU / 4.0; jo.cam.global_position = o + Vector3(cos(a) * r, t.size.y * float(OS.get_environment("VH") if OS.has_environment("VH") else "0.72") + 0.25, sin(a) * r); jo.cam.look_at(o + Vector3.UP * t.size.y * 0.42); jo.cam.fov = 48
func _lena() -> void:
	var h := Heros.creer("nox", j._place(12)); j.scene.add_child(h); await get_tree().process_frame; h.tomber_(); await j.film.lena(h)
func _process(_dt: float) -> void:
	if t0 == 0: return
	var pas := int(a[3]); t0 += 1
	if t0 % pas == 0:
		await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("%s_%02d.png" % [a[0], n]); n += 1
		if n >= int(a[2]): print("tri ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), " appels ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)); get_tree().quit()
