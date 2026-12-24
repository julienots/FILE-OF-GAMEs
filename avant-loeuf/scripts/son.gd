extends Node
## Sons (singleton `Son`). Fichiers de son/, fabriqués par outils/gen_sons.py. Bus : Monde (dehors, réverbération et filtre), Pres (au creux de l'oreille : interface, coquille, cœur), Musique.
## Un fichier absent ne produit jamais d'erreur : le son est simplement muet.
const Banque = preload("res://kit/son/banque.gd")
## nom : nombre de variantes, fichiers son/<nom>_<i>.ogg
const COUPS := {
	"gloussement": 6, "caquet": 3, "alerte_sol": 4, "alerte_ciel": 2, "panique": 4, "contente": 3, "couve": 2, "roucoule_nuit": 2, "picore": 5, "gratte": 4, "pas_poule": 6, "aile": 4, "secoue": 2, "avale": 2, "pond": 1, "bec_bois": 3,
	"pepie": 6, "pepie_peur": 3, "pepie_content": 3, "chant_coq": 2,
	"renard_cri": 3, "renard_grogne": 3, "renard_gemit": 2, "renard_souffle": 2, "pas_renard": 4,
	"chien_loin": 2, "vache_loin": 2, "cloche_loin": 1, "porte_bois": 2, "bois_brise": 2, "verrou": 2, "pas_homme": 5, "grain_jete": 2, "seau": 2, "siffle": 2, "homme_marmonne": 3, "homme_effroi": 2, "lanterne": 2, "fusil": 1,
	"coeur": 1, "bec_coquille": 5, "coquille_craque": 4, "coquille_cede": 1,
	"graine_mange": 1, "mue": 1, "machoire_ouvre": 2, "machoire_claque": 3, "devore": 3, "rugit": 3,
	# Deuxième partie : le fermier, le vol, la ville, l'armée, la Terre et l'espace.
	"lampe_casse": 3, "homme_souffle": 2, "homme_appel": 2, "fusil_clic": 1, "chute_corps": 1, "lanterne_tombe": 1, "carreau": 1, "plomb": 2, "paille": 2,
	"grande_aile": 5, "decolle": 1, "atterrit": 3, "oies": 3, "claque_vent": 2,
	"foule_cri": 4, "cri_homme": 3, "cri_femme": 3, "klaxon": 3, "voiture_froisse": 3, "vitres": 4, "mur_craque": 3, "immeuble_tombe": 4, "gravats": 3, "cloche_folle": 1, "train_siffle": 1,
	"pas_geant": 4, "engloutit": 4, "rugit_geant": 3, "gloussement_geant": 3, "grandit": 2, "haut_parleur": 2,
	"coup_feu": 4, "mitrailleuse": 2, "char_tir": 3, "obus_siffle": 2, "explosion": 4, "avion_passe": 2, "chute_appareil": 1,
	"coquille_terre": 5, "croute_craque": 4, "coquille_ouvre": 1, "jaune_boit": 2, "missile_part": 2, "missile_explose": 3, "astre_avale": 4, "eruption": 2, "soleil_avale": 1, "etoile_eteint": 4, "galaxie_avale": 3, "oeil_ouvre": 1, "pond_univers": 1, "coeur_lent": 1,
	"etape_taille": 1, "choix": 1,
	"ui_touche": 2, "ui_retour": 1, "ui_ouvre": 1, "objectif": 1, "chapitre": 1, "splash_pop": 1, "splash_goutte": 1, "splash_reflet": 1}
## Boucles : gain propre en dB, à ajouter au volume demandé. Les noms en m_ vont sur le bus Musique.
const NAPPES := {"a_aube": 0.0, "a_jour": 0.0, "a_soir": 0.0, "a_nuit": 0.0, "a_poulailler": 0.0, "a_foret": 0.0, "a_vent_ble": 0.0, "coeur": 0.0, "dans_oeuf": 0.0, "graine_pulse": 0.0, "souffle_monstre": 0.0,
	"m_titre": 0.0, "m_ferme": -2.0, "m_nuit": -1.0, "m_renard": 0.0, "m_graine": 0.0, "m_film": 0.0, "m_monstre": 0.0,
	"a_vol": 0.0, "a_village": 0.0, "a_ville": 0.0, "a_panique": 0.0, "a_ruines": 0.0, "sirene": 0.0, "helico": 0.0, "chars": 0.0, "a_orbite": 0.0, "a_soleil": 0.0, "a_vide": 0.0,
	"m_fermier": 0.0, "m_envol": 0.0, "m_ville": 0.0, "m_armee": 0.0, "m_terre": 0.0, "m_espace": 0.0, "m_soleil": 0.0, "m_vide": 0.0, "m_fin": 0.0,
	"pluie": -8.0, "bourrasque": -8.0}  # ces deux-là viennent de kit/son
const UNE_FOIS := ["m_film", "m_fin"]  ## se joue en entier, sans reprise
const PRES := ["coeur", "dans_oeuf", "bec_coquille", "coquille_craque", "coquille_cede", "graine_mange",
	# Dans le vide, on n'entend que ce qui traverse le corps de la poule.
	"coquille_terre", "croute_craque", "coquille_ouvre", "jaune_boit", "missile_part", "missile_explose", "astre_avale", "eruption", "soleil_avale", "etoile_eteint", "galaxie_avale", "oeil_ouvre", "pond_univers", "coeur_lent", "a_orbite", "a_soleil", "a_vide", "etape_taille", "choix"]
## Distance (m) où un son garde toute sa force : 3 pour une poule, davantage pour ce qui porte loin.
const PORTEE := {"chant_coq": 9.0, "alerte_ciel": 5.0, "panique": 4.0, "caquet": 4.0, "renard_cri": 7.0, "porte_bois": 6.0, "bois_brise": 6.0, "fusil": 18.0, "homme_effroi": 7.0, "siffle": 6.0, "seau": 4.0, "rugit": 9.0, "machoire_claque": 6.0, "machoire_ouvre": 5.0, "chien_loin": 40.0, "vache_loin": 40.0, "cloche_loin": 60.0,
	"lampe_casse": 8.0, "homme_appel": 7.0, "homme_souffle": 3.5, "chute_corps": 5.0, "lanterne_tombe": 6.0, "carreau": 8.0, "plomb": 6.0,
	"grande_aile": 14.0, "decolle": 14.0, "atterrit": 14.0, "oies": 40.0, "claque_vent": 8.0,
	"foule_cri": 45.0, "cri_homme": 16.0, "cri_femme": 16.0, "klaxon": 28.0, "voiture_froisse": 30.0, "vitres": 24.0, "mur_craque": 40.0, "immeuble_tombe": 90.0, "gravats": 30.0, "cloche_folle": 90.0, "train_siffle": 110.0,
	"pas_geant": 80.0, "engloutit": 45.0, "rugit_geant": 120.0, "gloussement_geant": 90.0, "grandit": 50.0, "haut_parleur": 50.0,
	"coup_feu": 45.0, "mitrailleuse": 55.0, "char_tir": 90.0, "obus_siffle": 35.0, "explosion": 90.0, "avion_passe": 90.0, "chute_appareil": 100.0,
	"coquille_terre": 200.0, "croute_craque": 200.0, "jaune_boit": 200.0, "missile_part": 120.0, "missile_explose": 150.0, "astre_avale": 200.0, "eruption": 200.0, "etoile_eteint": 200.0, "galaxie_avale": 200.0}
## Justesse : ces sons-là ne varient pas de hauteur.
const JUSTES := ["objectif", "chapitre", "splash_pop", "splash_goutte", "splash_reflet", "siffle", "coquille_cede", "graine_mange", "mue", "cloche_loin",
	"coquille_ouvre", "soleil_avale", "etoile_eteint", "galaxie_avale", "oeil_ouvre", "pond_univers", "etape_taille", "choix", "cloche_folle", "train_siffle"]
const N3 := 32  ## une voix au repos ne coûte rien ; une ville qui tombe en demande beaucoup
const N2 := 14
var _v3: Array[AudioStreamPlayer3D] = []
var _v2: Array[AudioStreamPlayer] = []
var _s := {}        ## chemin : flux, ou null
var _dernier := {}  ## nom : dernière variante
var _instant := {}  ## nom : dernier départ, en ms
var _fane := {}     ## voix : baisse en dB par seconde
var _nappes := {}   ## nom : {p, lin, lance}
var _buts := {}
var _vite := 0.0    ## vitesse d'extinction demandée par coupe_tout
var _duck := 0.0
var _duck_but := 0.0
var _sourd := 0.0
var _sourd_but := 0.0
var _passe_bas: AudioEffectLowPassFilter
var _attente: Array[String] = []

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for b in ["Monde", "Pres", "Musique"]:
		if AudioServer.get_bus_index(b) < 0:
			AudioServer.add_bus(); AudioServer.set_bus_name(AudioServer.bus_count - 1, b); AudioServer.set_bus_send(AudioServer.bus_count - 1, "Master")
	var m := AudioServer.get_bus_index("Monde")
	var r := AudioEffectReverb.new(); r.room_size = .42; r.damping = .72; r.predelay_msec = 38.0; r.hipass = .25; r.wet = .09; r.dry = .97; r.spread = 1.0
	AudioServer.add_bus_effect(m, r)
	_passe_bas = AudioEffectLowPassFilter.new(); _passe_bas.cutoff_hz = 20000.0; _passe_bas.resonance = .35; _passe_bas.db = AudioEffectFilter.FILTER_12DB
	AudioServer.add_bus_effect(m, _passe_bas); AudioServer.set_bus_effect_enabled(m, 1, false)
	var li := AudioEffectHardLimiter.new(); li.ceiling_db = -1.0; li.release = .12
	AudioServer.add_bus_effect(0, li)
	for k in N3:
		var p := AudioStreamPlayer3D.new()
		p.unit_size = 3.0; p.max_distance = 60.0; p.max_db = 3.0; p.attenuation_filter_cutoff_hz = 7000.0; p.attenuation_filter_db = -16.0; p.bus = "Monde"
		add_child(p); _v3.append(p)
	for k in N2:
		var p := AudioStreamPlayer.new(); add_child(p); _v2.append(p)
	for k in COUPS:
		for i in COUPS[k]: _attente.append("res://son/%s_%d.ogg" % [k, i + 1])
	volumes()
	Etat.change.connect(volumes)

## Relit les réglages du joueur.
func volumes() -> void:
	for e in [["Musique", "musique", .7], ["Monde", "sons", .9], ["Pres", "sons", .9]]:
		var v := clampf(float(Etat.reglages.get(e[1], e[2])), 0.0, 1.0); var i := AudioServer.get_bus_index(e[0])
		AudioServer.set_bus_volume_db(i, linear_to_db(maxf(v, .0001))); AudioServer.set_bus_mute(i, v <= .001)

func _charge(f: String) -> AudioStream:
	if not _s.has(f): _s[f] = load(f) as AudioStream if ResourceLoader.exists(f) else null
	return _s[f]

func _flux(k: String) -> AudioStream:
	if not COUPS.has(k): return Banque.pick(k)
	var n: int = COUPS[k]; var i := randi() % n
	if n > 1 and i == int(_dernier.get(k, -1)): i = (i + 1 + randi() % (n - 1)) % n
	_dernier[k] = i
	return _charge("res://son/%s_%d.ogg" % [k, i + 1])

func _bus(k: String) -> String:
	return "Pres" if k in PRES or k.begins_with("ui_") or k.begins_with("splash") or k in ["objectif", "chapitre"] else "Monde"

## Joue un son une fois. Avec `pos` (Vector3), il vient de cet endroit. `db` et `ton` s'ajoutent aux petites variations naturelles.
func joue(nom: String, pos = null, db := 0.0, ton := 1.0) -> void:
	var t := Time.get_ticks_msec()
	if t - int(_instant.get(nom, -1000)) < 25: return
	var f := _flux(nom)
	if f == null: return
	_instant[nom] = t
	var g := db + (Banque.gain(nom) if not COUPS.has(nom) else 0.0) + (0.0 if nom in JUSTES else randf_range(-1.2, .4))
	var h := maxf(.05, ton * (1.0 if nom in JUSTES else randf_range(.985, 1.015) if nom.begins_with("ui_") else randf_range(.95, 1.05)))
	if pos is Vector3 and pos.is_finite():
		var p: AudioStreamPlayer3D = _libre(_v3)
		p.stream = f; p.volume_db = g; p.pitch_scale = h; p.unit_size = PORTEE.get(nom, 3.0); p.max_distance = maxf(60.0, p.unit_size * 12.0); p.bus = _bus(nom)
		p.global_position = pos; p.play()
	else:
		var p: AudioStreamPlayer = _libre(_v2)
		p.stream = f; p.volume_db = g; p.pitch_scale = h; p.bus = _bus(nom); p.play()

## Une voix au repos ; sinon la plus avancée dans son son.
func _libre(l: Array) -> Node:
	var v: Node = l[0]; var mieux := -1.0
	for p in l:
		if not p.playing: v = p; break
		var a: float = p.get_playback_position()
		if a > mieux: mieux = a; v = p
	_fane.erase(v); v.stop()
	return v

## Fonds et musiques : {nom: volume 0..1}. Tout se fond en douceur ; ce qui n'est pas cité s'éteint.
func ambiance(b: Dictionary) -> void:
	_buts = b.duplicate(); _vite = 0.0
	for k in b:
		if _nappes.has(k) or not NAPPES.has(k): continue
		var s := Banque.pick(k) if Banque.has(k) else _charge("res://son/%s.ogg" % k)
		if s == null: continue
		if s is AudioStreamOggVorbis: s.loop = not k in UNE_FOIS
		var p := AudioStreamPlayer.new(); p.stream = s; p.volume_db = -80.0; p.bus = "Musique" if k.begins_with("m_") else _bus(k)
		add_child(p); _nappes[k] = {"p": p, "lin": 0.0, "lance": false}

## Éteint tout en t secondes. Les sons lancés ensuite s'entendent normalement.
func coupe_tout(t := .5) -> void:
	_buts = {}; _vite = 1.0 / maxf(t, .02)
	for p in _v3 + _v2:
		if p.playing: _fane[p] = 60.0 / maxf(t, .02)

## Étouffement du monde, 0 (plein air) à 1 (dans l'œuf). Ne touche ni la musique ni ce qui est au creux de l'oreille.
func filtre(x: float) -> void: _sourd_but = clampf(x, 0.0, 1.0)

## Fait s'effacer fonds et musiques (0 à 1) pour laisser la place à un bruit.
func etouffe(x: float) -> void: _duck_but = clampf(x, 0.0, 1.0)

func _process(dt: float) -> void:
	if not _attente.is_empty(): _charge(_attente.pop_back())
	if _sourd != _sourd_but:
		_sourd = move_toward(_sourd, _sourd_but, dt * 1.6); _passe_bas.cutoff_hz = 20000.0 * pow(480.0 / 20000.0, _sourd)
		AudioServer.set_bus_effect_enabled(AudioServer.get_bus_index("Monde"), 1, _sourd > .001)
	_duck = move_toward(_duck, _duck_but, dt * (7.0 if _duck_but > _duck else .9))
	for p in _fane.keys():
		p.volume_db -= float(_fane[p]) * dt
		if p.volume_db < -60.0 or not p.playing: p.stop(); _fane.erase(p)
	for k in _nappes:
		var n: Dictionary = _nappes[k]; var p: AudioStreamPlayer = n.p; var but := clampf(float(_buts.get(k, 0.0)), 0.0, 1.5)
		n.lin = move_toward(n.lin, but, dt * (_vite if _vite > 0.0 and but <= 0.0 else .4))
		if n.lin <= .0005 and but <= 0.0:
			if p.playing: p.stop()
			n.lance = false; continue
		p.volume_db = linear_to_db(maxf(n.lin, .0001)) + float(NAPPES[k]) - 26.0 * _duck
		if not p.playing and not (n.lance and k in UNE_FOIS): n.lance = true; p.play()
