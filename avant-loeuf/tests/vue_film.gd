extends Node
## vue_film <sortie> <quoi> : studio | charge | oeuf | menus. Planche de 6 images de l'interface.
var im: Array = []
func _prend() -> void: await RenderingServer.frame_post_draw; im.append(get_viewport().get_texture().get_image())
func _ready() -> void:
	var a := OS.get_cmdline_user_args(); var T := get_tree()
	match a[2]:
		"studio", "charge":
			var s = load("res://scripts/splash.gd").new(); add_child(s)
			if a[2] == "studio":
				s.studio(); var t0 := Time.get_ticks_msec(); for t in [350, 950, 1250, 1500, 2000, 2500]:
					while Time.get_ticks_msec() - t0 < t: await T.process_frame
					await _prend()
			else:
				s.chargement(); await T.process_frame; for p in [.1, .45, 1.0]: s.progres = p; s._vu = p; await T.create_timer(.1).timeout; await _prend()
				await T.create_timer(1.0).timeout; await _prend()
		"oeuf":
			var h = load("res://scripts/hud.gd").new(); var faux := FauxJeu.new(); faux.hud = h; h.jeu = faux; add_child(faux); add_child(h); h.bandes = true; var o = load("res://scripts/oeuf.gd").new(); o.jeu = faux; add_child(o); o.eveille(.2); await T.create_timer(.6).timeout; await _prend(); o._om = -.05; await T.create_timer(.1).timeout; await _prend(); o._om = -1.6; o.actif = true; seed(4)
			for k in 8: o._t = 1.0; o.tape(Vector2(randf_range(480, 860), randf_range(210, 430))); await T.process_frame; if k in [1, 4, 7]: await T.create_timer(.35).timeout; await _prend()
			o._t = 1.0; o.tape(Vector2(640, 300)); await T.create_timer(.9).timeout; await _prend()
		"menus":
			var r := ColorRect.new(); r.color = Color(.35, .38, .36); r.set_anchors_preset(Control.PRESET_FULL_RECT); add_child(r); var m = load("res://scripts/menus.gd").new(); add_child(m)
			for p in ["titre", "pause", "_sur", "credits"]: m.call(p); await T.create_timer(.5).timeout; await _prend()
			m.reglages("titre"); await T.create_timer(.5).timeout; await _prend()
	var W := 960; var H := 540; var p := Image.create(W * 2, H * ceili(im.size() / 2.0), false, Image.FORMAT_RGB8)
	for i in im.size(): im[i].convert(Image.FORMAT_RGB8); im[i].resize(W, H, Image.INTERPOLATE_LANCZOS); p.blit_rect(im[i], Rect2i(0, 0, W, H), Vector2i(i % 2 * W, i / 2 * H))
	p.save_png(a[1]); T.quit()
class FauxJeu extends Node3D:
	var hud; var vue; var joueuse = null; var robot := true
