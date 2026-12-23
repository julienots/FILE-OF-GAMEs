extends Node3D
## Banc d'animation : planche de poses. args : sortie perso scénario(course, marche, vol, repos, geste…) angle(0 dos, 90 profil, 180 face) nb pas(s) [dist]
var a: PackedStringArray; var j: Node3D; var p: Perso; var n := 0; var t := 0.0
func _ready() -> void:
	a = OS.get_cmdline_user_args(); var e := Environment.new(); var sk := Sky.new(); var ps := PanoramaSkyMaterial.new(); ps.panorama = ImageTexture.create_from_image(Image.load_from_file(OS.get_environment("CIEL"))); sk.sky_material = ps; sk.radiance_size = Sky.RADIANCE_SIZE_128; e.sky = sk; e.background_mode = Environment.BG_SKY; e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY; e.ambient_light_energy = 1.0; e.tonemap_exposure = 1.15; e.tonemap_mode = Environment.TONE_MAPPER_AGX
	var we := WorldEnvironment.new(); we.environment = e; add_child(we); var l := DirectionalLight3D.new(); l.rotation = Vector3(-0.8, 0.7, 0); l.light_energy = 1.5; l.shadow_enabled = true; add_child(l)
	var s := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(30, 30); s.mesh = pm; var m := StandardMaterial3D.new(); m.albedo_color = Color(0.32, 0.33, 0.34); s.material_override = m; add_child(s)
	p = Perso.creer(a[1], Color(1, 0.48, 0.16), a[1] == "soldat"); p.proche = 60; add_child(p)
	var c := Camera3D.new(); add_child(c); c.fov = 32; var hv := float(a[7]) if a.size() > 7 else 1.0; var d := float(a[6]) if a.size() > 6 else 5.2; var an := deg_to_rad(float(a[3])); c.position = Vector3(sin(an) * d, hv + 0.1, cos(an) * d); c.look_at(Vector3(0, hv, 0)); c.current = true
	for i in 90: _regle(1.0 / 60.0); p._process(1.0 / 60.0)
	p.set_process(false)
func _regle(dt: float) -> void:
	t += dt; match a[2]:
		"course": p.vit = 7.6; p.position.z = 0.0
		"trot": p.vit = 4.0
		"marche": p.vit = 1.7
		"vol": p.mode = "vol"; p.pench = 0.0
		"file": p.mode = "vol"; p.pench = 1.0
		"repos": p.vit = 0.0
		"garde": p.combat = true
		_: p.combat = true; if t > 1.5 and p._an == "" and not has_meta("ok"): set_meta("ok", 1); p.action(a[2])
func _process(_dt: float) -> void:
	if n > 0: get_viewport().get_texture().get_image().save_png("%s_%02d.png" % [a[0], n - 1])
	if n >= int(a[4]): get_tree().quit(); return
	var r := float(a[5]); while r > 0: var q := minf(r, 1.0 / 60.0); _regle(q); p._process(q); r -= q
	n += 1
