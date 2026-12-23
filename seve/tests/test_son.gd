extends Node
## Vérifie l'autoload Son : tous les noms du contrat, musiques, tension, ambiances, noms absents.
## godot --headless --path seve res://tests/test_son.tscn
const HEROS := ["braise", "pic", "mousse", "glouk", "motte", "hulotte", "luce", "aman"]
const EFFETS := ["impact", "impact_mur", "ko", "retour", "goutte_prise", "goutte_depot", "goutte_tombe", "source_jet", "cosse_coup", "cosse_casse",
	"arbre_stade", "arbre_fleur", "arbre_coup", "soin", "bouclier", "explosion", "super_pret", "sans_munition", "pas_herbe", "herbe_entree", "compte",
	"partez", "crue", "dix_secondes", "vague", "ui_clic", "ui_retour", "ui_onglet", "ui_achat", "ui_refus", "ui_deblocage", "ui_petales", "ui_compteur",
	"texte", "glouk_plouf", "motte_sortie", "rejeton_tir", "brulure", "etourdi"]
var fautes := 0

func verifie(ok: bool, quoi: String) -> void:
	if not ok:
		fautes += 1
		print("ECHEC : ", quoi)

func _ready() -> void:
	var noms := EFFETS.duplicate()
	for h in HEROS:
		for q in ["tir", "super", "voix_ko", "voix_joie", "voix_super", "voix_choix"]:
			noms.append(h + "_" + q)
	for m in ["sec_rampant", "sec_cracheur", "sec_colosse", "grand_sec"]:
		for q in ["cri", "attaque", "ko"]:
			noms.append(m + "_" + q)
	for n in noms:
		verifie(Son.existe(n), "effet absent " + n)
		verifie(not Son._variantes(n).is_empty(), "effet illisible " + n)
	for i in noms.size():
		Son.jouer(noms[i], Vector3(randf_range(-20, 20), 0, randf_range(-10, 10)) if i % 3 else null)
		if i % 6 == 0:
			await get_tree().process_frame
	Son.jouer("nom_inconnu"); Son.jouer("nom_inconnu", Vector3.ZERO)
	Son.jouer("impact", Vector3(500, 0, 0))
	for i in 40:
		Son.jouer("impact", Vector3(i % 9, 0, 0)); await get_tree().process_frame
	var actifs := 0
	for p in Son._places:
		if p.playing and p.get_meta("nom", "") == "impact": actifs += 1
	verifie(actifs <= Son.PAR_NOM, "trop de voix identiques : %d" % actifs)
	verifie(is_equal_approx(Son.gamme(5), 2.0) and is_equal_approx(Son.gamme(0), 1.0), "gamme")
	for m in ["menu", "combat_a", "combat_b", "nuit", "boss", "final", "victoire", "defaite", "egalite", "inconnue", "menu"]:
		Son.musique(m, 0.1)
		await get_tree().create_timer(0.35).timeout
		verifie(Son._mus[Son._mus_active].playing == (m != "inconnue"), "musique " + m)
		if m.begins_with("combat"):
			var s = Son._mus[Son._mus_active].stream
			verifie(s is AudioStreamSynchronized, "couche de tension " + m)
			verifie(is_equal_approx(s.get_sync_stream(0).get_length(), s.get_sync_stream(1).get_length()), "durées " + m)
			Son.tension(1.0); await get_tree().create_timer(1.5).timeout
			verifie(s.get_sync_stream_volume(1) > -1.0, "tension montée " + m)
			Son.tension(0.0); await get_tree().create_timer(1.5).timeout
			verifie(s.get_sync_stream_volume(1) <= -59.0, "tension coupée " + m)
	for a in ["clairiere", "automne", "marais", "givre", "chene"]:
		Son.ambiance(a); await get_tree().process_frame
		verifie(Son._amb[Son._amb_active].playing, "ambiance " + a)
	Son.ambiance("inconnue"); Son.ambiance("")
	Son.etouffer(true); await get_tree().create_timer(0.5).timeout
	verifie(Son._filtre.cutoff_hz < 3000.0, "étouffé"); Son.etouffer(false)
	await get_tree().create_timer(1.5).timeout
	verifie(not AudioServer.is_bus_effect_enabled(AudioServer.get_bus_index("Musique"), 0), "filtre rendu")
	Son.volumes(0.0, 0.5); verifie(AudioServer.is_bus_mute(AudioServer.get_bus_index("Musique")), "muet"); Son.volumes(1.0, 1.0)
	Son.effacer_musique(); Son.arreter("impact"); Son.silence_effets(); Son.musique("")
	await get_tree().create_timer(1.5).timeout
	verifie(not Son._mus[0].playing and not Son._mus[1].playing, "silence final")
	print("test_son : %d noms, %d faute(s)" % [noms.size(), fautes])
	get_tree().quit(1 if fautes else 0)
