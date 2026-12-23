extends Node
## Tout le son du jeu : effets, musiques, ambiances. Un son absent = silence, jamais d'erreur.
##
##   Son.jouer("impact", position)          effet placé dans l'arène (stéréo et distance)
##   Son.jouer("ui_clic")                   effet d'interface, au centre
##   Son.jouer("goutte_depot", p, 0, Son.gamme(n))   n-ième note de la gamme
##   Son.musique("combat_a"), Son.tension(0.7), Son.ambiance("marais"), Son.volumes(0.8, 1.0)

const DOSSIER_SFX := "res://son/sfx/"
const DOSSIER_MUS := "res://son/mus/"
const DOSSIER_AMB := "res://son/amb/"
const VOIX_PLACEES := 22        ## effets placés simultanés au plus
const VOIX_PLATES := 8          ## effets d'interface simultanés au plus
const PAR_NOM := 4              ## exemplaires simultanés d'un même son
const ECART_MIN := 0.035        ## secondes entre deux départs du même son
const PRES := 6.0               ## en dessous de cette distance (m), plein volume
const LOIN := 26.0              ## au-delà, inaudible
const MUET := -60.0
## Sons accordés : jamais de variation aléatoire de hauteur.
const ACCORDES := ["goutte_depot", "goutte_prise", "arbre_stade", "arbre_fleur", "compte", "partez",
	"super_pret", "crue", "dix_secondes", "ui_petales", "ui_compteur", "ui_deblocage", "ui_achat", "ui_refus", "vague"]
## Sons importants : ils passent même quand toutes les voix sont prises.
const PRIORITAIRES := ["ko", "arbre_fleur", "arbre_stade", "crue", "vague", "super_pret", "partez", "compte"]
const PENTA := [0, 2, 4, 7, 9]
const JINGLES := ["victoire", "defaite", "egalite"]

## Point d'écoute dans l'arène : le héros du joueur, en général.
var oreille := Vector3.ZERO

var _flux := {}                 ## nom -> Array[AudioStream] (variantes)
var _chemins := {}              ## nom -> Array[String]
var _a_charger: Array[String] = []
var _places: Array[AudioStreamPlayer2D] = []
var _plats: Array[AudioStreamPlayer] = []
var _dernier := {}              ## nom -> instant du dernier départ
var _dernier_choix := {}
var _alea := RandomNumberGenerator.new()

var _mus: Array[AudioStreamPlayer] = []
var _mus_cible := [MUET, MUET]
var _mus_vitesse := [40.0, 40.0]
var _mus_active := 0
var _mus_nom := ""
var _tension := 0.0
var _tension_vue := 0.0
var _amb: Array[AudioStreamPlayer] = []
var _amb_active := 0
var _amb_nom := ""
var _retrait := 0.0             ## baisse passagère de la musique (dB)
var _filtre: AudioEffectLowPassFilter
var _etouffe := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_alea.randomize()
	_bus("Musique")
	_bus("Ambiance")
	_bus("Effets")
	volumes(1.0, 1.0)
	if AudioServer.get_bus_effect_count(0) == 0:
		var lim := AudioEffectHardLimiter.new()
		lim.ceiling_db = -1.0
		AudioServer.add_bus_effect(0, lim)
	_filtre = AudioEffectLowPassFilter.new()
	_filtre.cutoff_hz = 20000.0
	var im := AudioServer.get_bus_index("Musique")
	AudioServer.add_bus_effect(im, _filtre)
	AudioServer.set_bus_effect_enabled(im, 0, false)
	for i in VOIX_PLACEES:
		var p := AudioStreamPlayer2D.new()
		p.bus = "Effets"
		p.max_distance = 100000.0
		p.attenuation = 0.0001
		p.panning_strength = 0.75
		add_child(p)
		_places.append(p)
	for i in VOIX_PLATES:
		var p := AudioStreamPlayer.new()
		p.bus = "Effets"
		add_child(p)
		_plats.append(p)
	for i in 2:
		var m := AudioStreamPlayer.new()
		m.bus = "Musique"
		m.volume_db = MUET
		add_child(m)
		_mus.append(m)
		var a := AudioStreamPlayer.new()
		a.bus = "Ambiance"
		a.volume_db = MUET
		add_child(a)
		_amb.append(a)
	_repertorier()


func _bus(nom: String) -> void:
	if AudioServer.get_bus_index(nom) >= 0:
		return
	AudioServer.add_bus()
	var i := AudioServer.bus_count - 1
	AudioServer.set_bus_name(i, nom)
	AudioServer.set_bus_send(i, "Master")


## Liste les effets : « nom.wav » ou variantes « nom_v1.wav », « nom_v2.wav »…
func _repertorier() -> void:
	for f in ResourceLoader.list_directory(DOSSIER_SFX):
		if not (f.ends_with(".wav") or f.ends_with(".ogg")):
			continue
		var base := f.get_basename()
		var k := base.rfind("_v")
		if k > 0 and base.substr(k + 2).is_valid_int():
			base = base.substr(0, k)
		if not _chemins.has(base):
			_chemins[base] = []
		_chemins[base].append(DOSSIER_SFX + f)
	for n in _chemins:
		_a_charger.append(n)


func _variantes(nom: String) -> Array:
	if _flux.has(nom):
		return _flux[nom]
	var l := []
	for c in _chemins.get(nom, []):
		var s = load(c)
		if s is AudioStream:
			l.append(s)
	_flux[nom] = l
	return l


## Vrai si l'effet existe.
func existe(nom: String) -> bool:
	return _chemins.has(nom)


## Rapport de hauteur de la n-ième note de la gamme pentatonique (0 = note de base).
func gamme(n: int) -> float:
	n = clampi(n, 0, 14)
	@warning_ignore("integer_division")
	return pow(2.0, (PENTA[n % 5] + 12 * (n / 5)) / 12.0)


## Joue un effet. pos : null (interface) ou Vector3 dans l'arène.
func jouer(nom: String, pos = null, volume_db := 0.0, hauteur := 1.0) -> void:
	var l := _variantes(nom)
	if l.is_empty():
		return
	var t := Time.get_ticks_msec() / 1000.0
	if t - _dernier.get(nom, -10.0) < ECART_MIN:
		return
	var vol := volume_db
	var dx := 0.0
	if pos is Vector3:
		var d: Vector3 = pos - oreille
		var dist := Vector2(d.x, d.z).length()
		if dist > LOIN:
			return
		var r := clampf((dist - PRES) / (LOIN - PRES), 0.0, 1.0)
		vol -= 26.0 * r * r + 5.0 * r
		dx = clampf(d.x / 13.0, -1.0, 1.0)
	_dernier[nom] = t
	var k := 0
	if l.size() > 1:
		k = _alea.randi() % l.size()
		if k == _dernier_choix.get(nom, -1):
			k = (k + 1) % l.size()
		_dernier_choix[nom] = k
	if not nom in ACCORDES:
		hauteur *= _alea.randf_range(0.955, 1.045)
		vol += _alea.randf_range(-1.2, 0.4)
	hauteur = clampf(hauteur, 0.1, 4.0)
	if pos is Vector3:
		var p: AudioStreamPlayer2D = _voix(_places, nom, vol)
		if p == null:
			return
		var vp := get_viewport().get_visible_rect().size
		p.position = Vector2(vp.x * (0.5 + 0.5 * dx), vp.y * 0.5)
		_lancer(p, l[k], nom, vol, hauteur)
	else:
		var p: AudioStreamPlayer = _voix(_plats, nom, vol)
		if p != null:
			_lancer(p, l[k], nom, vol, hauteur)


func _lancer(p: Node, s: AudioStream, nom: String, vol: float, h: float) -> void:
	p.stream = s
	p.volume_db = vol
	p.pitch_scale = h
	p.set_meta("nom", nom)
	p.set_meta("t", Time.get_ticks_msec())
	p.play()


## Choisit une voix libre ; sinon reprend la plus faible, si le nouveau son le mérite.
func _voix(liste: Array, nom: String, vol: float) -> Node:
	var libre: Node = null
	var pareils := 0
	var vieux: Node = null
	var faible: Node = null
	for p in liste:
		if not p.playing:
			if libre == null:
				libre = p
			continue
		if p.get_meta("nom", "") == nom:
			pareils += 1
			if vieux == null or p.get_meta("t", 0) < vieux.get_meta("t", 0):
				vieux = p
		if faible == null or p.volume_db < faible.volume_db:
			faible = p
	if pareils >= PAR_NOM:
		return vieux
	if libre != null:
		return libre
	if faible != null and (nom in PRIORITAIRES or vol >= faible.volume_db):
		return faible
	return null


## Coupe tous les exemplaires d'un effet.
func arreter(nom: String) -> void:
	for p in _places + _plats:
		if p.playing and p.get_meta("nom", "") == nom:
			p.stop()


## Coupe tous les effets en cours (changement d'écran).
func silence_effets() -> void:
	for p in _places + _plats:
		p.stop()


func _charger_musique(dossier: String, nom: String, boucle: bool) -> AudioStream:
	var c := dossier + nom + ".ogg"
	if not ResourceLoader.exists(c):
		return null
	var s = load(c)
	if s is AudioStreamOggVorbis:
		s.loop = boucle
	return s if s is AudioStream else null


## Musique en fondu enchaîné. "" = silence. Rejouer la même ne la relance pas (sauf jingles).
func musique(nom: String, fondu := 0.9) -> void:
	var jingle := nom in JINGLES
	if nom == _mus_nom and not jingle:
		return
	var s: AudioStream = null
	if nom != "":
		s = _charger_musique(DOSSIER_MUS, nom, not jingle)
	_mus_nom = nom
	_mus_cible[_mus_active] = MUET
	_mus_vitesse[_mus_active] = 60.0 / maxf(0.35 if jingle else fondu, 0.05)
	_mus_active = 1 - _mus_active
	var p := _mus[_mus_active]
	p.stop()
	if s == null:
		_mus_cible[_mus_active] = MUET
		return
	var t := _charger_musique(DOSSIER_MUS, nom + "_tension", true)
	if t != null:
		var y := AudioStreamSynchronized.new()
		y.stream_count = 2
		y.set_sync_stream(0, s)
		y.set_sync_stream(1, t)
		y.set_sync_stream_volume(1, _db_tension())
		s = y
	p.stream = s
	p.volume_db = 0.0 if jingle or fondu <= 0.05 else -18.0
	_mus_cible[_mus_active] = 0.0
	_mus_vitesse[_mus_active] = 30.0
	p.play()


## Nom de la musique en cours ("" si aucune).
func musique_en_cours() -> String:
	return _mus_nom


func _db_tension() -> float:
	return MUET if _tension_vue < 0.01 else linear_to_db(_tension_vue)


## 0 = calme, 1 = percussions de tension au complet (combat_a et combat_b).
func tension(x: float) -> void:
	_tension = clampf(x, 0.0, 1.0)


## Ambiance en boucle : clairiere, automne, marais, givre, chene. "" = aucune.
func ambiance(id: String) -> void:
	if id == _amb_nom:
		return
	_amb_nom = id
	_amb_active = 1 - _amb_active
	var p := _amb[_amb_active]
	p.stop()
	if id == "":
		return
	var s := _charger_musique(DOSSIER_AMB, id, true)
	if s != null:
		p.stream = s
		p.volume_db = -30.0
		p.play()


## Réglages 0..1.
func volumes(musiques: float, effets: float) -> void:
	_regler("Musique", musiques, -3.0)
	_regler("Ambiance", effets, -4.0)
	_regler("Effets", effets, 0.0)


func _regler(nom: String, v: float, base: float) -> void:
	var i := AudioServer.get_bus_index(nom)
	if i < 0:
		return
	v = clampf(v, 0.0, 1.0)
	AudioServer.set_bus_mute(i, v < 0.005)
	AudioServer.set_bus_volume_db(i, base + (linear_to_db(v * v) if v > 0.005 else MUET))


## Musique étouffée, pour l'écran de pause.
func etouffer(oui: bool) -> void:
	_etouffe = oui


## Baisse brièvement la musique pour laisser passer un moment fort.
func effacer_musique(db := 8.0) -> void:
	_retrait = maxf(_retrait, db)


func _process(dt: float) -> void:
	dt = minf(dt, 0.1) / maxf(Engine.time_scale, 0.05)
	if not _a_charger.is_empty():
		var fin := Time.get_ticks_usec() + 2500
		while not _a_charger.is_empty() and Time.get_ticks_usec() < fin:
			_variantes(_a_charger.pop_back())
	_retrait = move_toward(_retrait, 0.0, dt * 5.0)
	for i in 2:
		var p := _mus[i]
		if not p.playing:
			continue
		var c: float = _mus_cible[i]
		if c > MUET:
			c -= _retrait
			p.volume_db = move_toward(p.volume_db, c, _mus_vitesse[i] * dt)
		else:
			p.volume_db = move_toward(p.volume_db, MUET, _mus_vitesse[i] * dt)
			if p.volume_db <= MUET + 0.5:
				p.stop()
				p.stream = null
	for i in 2:
		var a := _amb[i]
		if a.playing:
			var vise := 0.0 if (i == _amb_active and _amb_nom != "") else MUET
			a.volume_db = move_toward(a.volume_db, vise, 28.0 * dt)
			if vise == MUET and a.volume_db <= MUET + 0.5:
				a.stop()
				a.stream = null
	if not is_equal_approx(_tension_vue, _tension):
		_tension_vue = move_toward(_tension_vue, _tension, dt * 0.8)
		var s := _mus[_mus_active].stream
		if s is AudioStreamSynchronized:
			s.set_sync_stream_volume(1, _db_tension())
	if _filtre != null:
		var but := 700.0 if _etouffe else 20000.0
		if _etouffe or _filtre.cutoff_hz < 19000.0:
			var im := AudioServer.get_bus_index("Musique")
			if im >= 0 and AudioServer.get_bus_effect_count(im) > 0:
				AudioServer.set_bus_effect_enabled(im, 0, true)
				_filtre.cutoff_hz = lerpf(_filtre.cutoff_hz, but, 1.0 - exp(-7.0 * dt))
				if not _etouffe and _filtre.cutoff_hz >= 19000.0:
					_filtre.cutoff_hz = 20000.0
					AudioServer.set_bus_effect_enabled(im, 0, false)
