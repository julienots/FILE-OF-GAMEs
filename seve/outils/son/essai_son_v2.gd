extends Node
## Son 2.0 : la liste enchaîne vraiment, la tension suit, chaque nom du cahier V2 existe et se lit.
## godot --headless --path seve res://tests/essai_son_v2.tscn
const HEROS := ["noisette", "nacre", "suie", "tisse", "sylve", "orage", "brasero", "selene"]
const EFFETS := ["nacre_vague", "tisse_attrape", "suie_reapparait", "orage_frappe", "brasero_envol", "brasero_impact", "selene_eclipse", "sylve_racines",
	"noix_prise", "noix_lance", "noix_rebond", "but", "but_contre", "escargot_marche", "escargot_mange", "cercle_bouge", "cercle_tient", "cercle_pris",
	"couronne_prise", "couronne_perdue", "brume_avance", "brume_brule", "elimine", "dernier_debout",
	"ressort", "terrier_entre", "terrier_sort", "fruit_apparait", "fruit_pris", "lapin", "oiseau_envol", "grenouille",
	"coffre_tombe", "coffre_secoue", "coffre_ouvre", "carte_commun", "carte_rare", "carte_epique", "carte_legendaire", "ambre", "palier", "succes",
	"emote", "bulle", "message", "arrive", "equipe_prete"]
const MUSIQUES := ["menu", "menu_b", "menu_c", "combat_a", "combat_b", "combat_c", "combat_d", "combat_e", "nuit", "boss", "final"]
const AMBIANCES := ["clairiere", "automne", "marais", "givre", "chene", "verger", "ruines", "canyon", "cendres", "lagon"]
var fautes := 0
var annonces: Array[String] = []

func verifie(ok: bool, quoi: String) -> void:
	if not ok:
		fautes += 1
		print("ECHEC : ", quoi)

func attends(s: float) -> void:
	await get_tree().create_timer(s).timeout

func actif() -> AudioStreamPlayer:
	return Son._mus[Son._mus_active]

func en_jeu() -> int:
	var n := 0
	for p in Son._mus:
		n += int(p.playing)
	return n

func _ready() -> void:
	Son.piste.connect(func(n): annonces.append(n))
	var noms := EFFETS.duplicate()
	for h in HEROS:
		for q in ["tir", "super", "voix_ko", "voix_joie", "voix_super", "voix_choix"]:
			noms.append(h + "_" + q)
	for n in noms:
		verifie(Son.existe(n), "effet absent " + n)
		for v in Son._variantes(n):
			verifie(v.get_length() > 0.03, "effet vide " + n)
		Son.jouer(n)
	for m in MUSIQUES:
		verifie(ResourceLoader.exists("res://son/mus/" + m + ".ogg"), "musique absente " + m)
		verifie(Son.titre(m) != "", "sans titre " + m)
		if m.begins_with("combat"):
			verifie(ResourceLoader.exists("res://son/mus/" + m + "_tension.ogg"), "tension absente " + m)
	verifie(Son.titre("inconnue") == "", "titre inventé")
	for a in AMBIANCES:
		Son.ambiance(a)
		await get_tree().process_frame
		verifie(Son._amb[Son._amb_active].playing and Son._amb_nom == a, "ambiance " + a)
	Son.ambiance("")
	# --- liste jouée jusqu'au bout de chaque piste, en sautant à 3 s de la fin ---
	var combats := MUSIQUES.filter(func(m): return m.begins_with("combat") and ResourceLoader.exists("res://son/mus/" + m + ".ogg"))
	Son.tension(1.0)
	annonces.clear()
	Son.liste(combats)
	var doubles := 0
	for k in 7:
		var nom := Son.musique_en_cours()
		await attends(2.7)
		verifie(en_jeu() == 1, "%d lecteurs après le fondu" % en_jeu())
		verifie(actif().stream is AudioStreamSynchronized and actif().stream.get_sync_stream_volume(1) > -2.0, "tension perdue sur " + nom)
		if k == 0:
			Son.liste(combats)
			var envers := combats.duplicate(); envers.reverse(); Son.liste(envers)
			verifie(Son.musique_en_cours() == nom and annonces.size() == 1, "liste relancée")
		var essais := 0
		while Son.musique_en_cours() == nom and essais < 3:
			essais += 1
			actif().seek(Son._duree(actif().stream) - 2.5)
			var t := 0.0
			while Son.musique_en_cours() == nom and t < 3.4:
				await get_tree().process_frame
				t += get_process_delta_time()
		doubles += int(essais > 1)
		verifie(Son.musique_en_cours() != nom, "bloquée sur " + nom)
		verifie(en_jeu() == 2, "pas de fondu enchaîné après " + nom)
	print("enchaînement : ", annonces, " ; jouées deux fois : ", doubles, "/7")
	for i in range(1, annonces.size()):
		verifie(annonces[i] != annonces[i - 1], "deux fois de suite " + annonces[i])
	var un := {}
	for n in annonces.slice(0, combats.size()):
		un[n] = true
	verifie(un.size() == combats.size(), "une piste revient avant que toutes soient passées")
	var avant := annonces.size()
	for i in 40:
		Son.passer()
		if i % 5 == 0:
			await get_tree().process_frame
	verifie(annonces.size() == avant + 40, "passer")
	for i in range(1, annonces.size()):
		verifie(annonces[i] != annonces[i - 1], "passer : deux fois de suite " + annonces[i])
	Son.musique("menu", 0.1)
	verifie(Son._liste.is_empty(), "musique() n'arrête pas la liste")
	Son.passer()
	verifie(Son.musique_en_cours() == "menu", "passer sans liste")
	avant = annonces.size()
	Son.liste(["menu", "menu_b", "absente"])
	verifie(Son.musique_en_cours() == "menu" and annonces.size() == avant, "la piste en cours aurait dû continuer")
	Son.passer()
	verifie(Son.musique_en_cours() == "menu_b", "passer vers menu_b")
	Son.musique("victoire")
	verifie(annonces[-1] == "menu_b", "jingle annoncé")
	Son.liste(["absente"])
	Son.liste([])
	await attends(2.0)
	verifie(en_jeu() == 0, "silence")
	print("SON V2 ", "OK" if fautes == 0 else "%d ECHECS" % fautes, " (", noms.size(), " effets)")
	get_tree().quit(1 if fautes else 0)
