extends Node
## Son 3.0 : chaque nom du cahier V3 existe, se lit et se joue ; les héros absents ne sont pas chargés ; salon et combat_f tournent.
## Copier essai_son_v3.gd et .tscn dans tests/, puis : godot --headless --path seve res://tests/essai_son_v3.tscn
const HEROS := ["clapet", "zigzag", "musette", "melie", "bricole", "vesper", "nuance", "rocaille", "argus", "kabuto", "ignis", "abysse", "fenrir"]
const EFFETS := ["clapet_barrage", "clapet_revient", "zigzag_ruee", "musette_bal", "melie_abeille", "melie_ruche", "bricole_plante", "bricole_explose", "bricole_aimant",
	"vesper_nuee", "vesper_boit", "nuance_copie", "rocaille_roule", "rocaille_toupie", "rocaille_renvoie", "argus_roue", "argus_rayon", "kabuto_clac", "kabuto_coupes",
	"ignis_oeuf", "ignis_renait", "ignis_vol", "abysse_tentacule", "abysse_maelstrom", "abysse_recrache", "fenrir_hurle", "fenrir_faux", "fenrir_mord",
	"carte_mythique", "joueur_arrive", "joueur_part", "pret", "trouve", "cherche", "lien_perdu", "lien_repris"]
var fautes := 0

func verifie(ok: bool, quoi: String) -> void:
	if not ok:
		fautes += 1
		print("ECHEC : ", quoi)

func attends(s: float) -> void:
	await get_tree().create_timer(s).timeout

func joue(nom: String) -> bool:
	return Son._tourne(nom)

func charges() -> Array:
	return Son._flux.keys().filter(func(n): return Son._a_qui.has(n))

func _ready() -> void:
	var noms := EFFETS.duplicate()
	for h in HEROS:
		for q in ["tir", "super", "voix_ko", "voix_joie", "voix_super", "voix_choix"]:
			noms.append(h + "_" + q)
	# --- rien de trop au démarrage ---
	while not Son._a_charger.is_empty():
		await get_tree().process_frame
	verifie(charges().is_empty(), "sons de héros chargés au démarrage : %s" % str(charges().slice(0, 5)))
	verifie(Son._flux.has("impact") and Son._flux.has("carte_mythique"), "effets communs pas préchargés")
	verifie(not Son._a_qui.has("message") and not Son._a_qui.has("brume_avance"), "effet commun rangé chez un héros")
	# --- préparer deux héros, puis deux autres ---
	Son.preparer(["ignis", "clapet"])
	while not Son._a_charger.is_empty():
		await get_tree().process_frame
	verifie(charges().all(func(n): return Son._a_qui[n] in ["ignis", "clapet"]) and charges().size() == 9 + 8, "préparer : %d sons" % charges().size())
	Son.preparer(["braise", "fenrir"])
	while not Son._a_charger.is_empty():
		await get_tree().process_frame
	verifie(charges().all(func(n): return Son._a_qui[n] in ["braise", "fenrir"]) and Son._flux.has("fenrir_faux"), "préparer : les anciens restent")
	Son.jouer("vesper_tir")
	verifie(joue("vesper_tir"), "héros oublié muet")
	while not Son._a_charger.is_empty():
		await get_tree().process_frame
	verifie(Son._flux.has("vesper_nuee"), "héros oublié : la suite ne vient pas")
	# --- chaque nom existe et part vraiment, au centre comme dans l'arène ---
	var variantes := 0
	for n in noms:
		verifie(Son.existe(n), "effet absent " + n)
		for v in Son._variantes(n):
			variantes += 1
			verifie(v.get_length() > 0.03, "effet vide " + n)
		Son.silence_effets()
		Son.jouer(n)
		verifie(joue(n), "ne se joue pas " + n)
		Son.silence_effets()
		while Time.get_ticks_msec() / 1000.0 - Son._dernier[n] < Son.ECART_MIN + 0.01:
			await get_tree().process_frame
		Son.jouer(n, Vector3(3, 0, 1))
		verifie(joue(n), "ne se joue pas dans l'arène " + n)
	Son.silence_effets()
	for n in ["clapet_tir", "zigzag_ruee", "melie_abeille", "bricole_explose", "rocaille_renvoie", "argus_rayon", "abysse_tentacule", "fenrir_mord"]:
		verifie(Son._variantes(n).size() >= 3, "variantes " + n)
	# --- la boucle d'attente ---
	Son.jouer("cherche"); await attends(0.1); Son.jouer("cherche")
	verifie(Son._plats.filter(func(p): return p.playing and p.get_meta("nom", "") == "cherche").size() == 1, "deux boucles d'attente")
	for i in 30:
		Son.jouer(noms[i])
	await attends(5.0)
	verifie(joue("cherche"), "la boucle s'arrête seule")
	Son.arreter("cherche"); await get_tree().process_frame
	verifie(not joue("cherche"), "la boucle ne s'arrête pas")
	# --- musiques ---
	Son.musique("salon", 0.1); await attends(0.5)
	var p: AudioStreamPlayer = Son._mus[Son._mus_active]
	verifie(p.playing and Son.titre("salon") != "" and p.stream.get_length() >= 75.0, "salon")
	p.seek(p.stream.get_length() - 0.6); await attends(1.2)
	verifie(p.playing and p.get_playback_position() < 3.0, "salon ne boucle pas")
	Son.musique("combat_f", 0.1); Son.tension(1.0); await attends(1.6)
	p = Son._mus[Son._mus_active]
	verifie(p.stream is AudioStreamSynchronized and Son.titre("combat_f") != "", "combat_f sans tension")
	verifie(is_equal_approx(p.stream.get_sync_stream(0).get_length(), p.stream.get_sync_stream(1).get_length()) and p.stream.get_sync_stream(0).get_length() >= 75.0, "durées combat_f")
	verifie(p.stream.get_sync_stream_volume(1) > -1.0, "tension combat_f")
	print("salon %.1f s, combat_f %.1f s" % [load("res://son/mus/salon.ogg").get_length(), p.stream.get_sync_stream(0).get_length()])
	print("SON V3 ", "OK" if fautes == 0 else "%d ECHECS" % fautes, " (", noms.size(), " noms, ", variantes, " fichiers)")
	Son.musique("", 0.05); Son.tension(0.0); await attends(0.5)
	get_tree().quit(1 if fautes else 0)
