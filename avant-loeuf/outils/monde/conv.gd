extends SceneTree
## godot --headless -s outils/monde/conv.gd -- <dossier brut> : grilles et masques bruts -> matieres/terrain/*.res
func _init():
	var d: String = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://matieres/terrain"))
	for f: Array in [["h_fin", 513, Image.FORMAT_RF], ["h_moy", 769, Image.FORMAT_RF], ["h_loin", 257, Image.FORMAT_RF], ["m_fin_a", 1024, Image.FORMAT_RGBA8], ["m_fin_b", 1024, Image.FORMAT_RGBA8], ["m_moy", 1024, Image.FORMAT_RGBA8], ["m_loin", 1024, Image.FORMAT_RGBA8], ["m_bruit", 256, Image.FORMAT_RGBA8]]:
		var im := Image.create_from_data(f[1], f[1], false, f[2], FileAccess.get_file_as_bytes("%s/%s.bin" % [d, f[0]]))
		if f[0] in ["m_loin", "m_bruit"]:
			im.generate_mipmaps()
		print(f[0], " ", ResourceSaver.save(im, "res://matieres/terrain/%s.res" % f[0], ResourceSaver.FLAG_COMPRESS))
	quit()
