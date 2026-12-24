extends Node
## Sans rendu : toute l'API du lot, dans l'ordre, dans le désordre, répétée. Sort en 0 si tout va bien.
var _ko := 0
func _dis(ok: bool, quoi: String) -> void:
	print("  %s %s" % ["ok" if ok else "RATÉ", quoi]); if not ok: _ko += 1
func _charge(n: String) -> Node3D:
	var s: Node3D = load("res://cosmos/%s.gd" % n).new(); add_child(s); s.bouche = func(): return Vector3(0, 0, 300)
	var k := 0
	while not s.pret and k < 900: k += 1; await get_tree().process_frame
	_dis(s.pret and s.progres >= 1.0, "%s prêt en %d images" % [n, k]); return s
func _images(n: int) -> void: for i in n: await get_tree().process_frame
func _ready() -> void:
	var c := Node3D.new(); add_child(c); c.position = Vector3(0, 0, 130)
	# --- Terre
	var t := await _charge("terre"); t.cible = c; var touches := [0]; t.touche.connect(func(_f): touches[0] += 1)
	_dis(absf(t.faible().length() - 1.0) < .001, "faible() est une direction"); t.coup(Vector3.ZERO, 1.0); t.coup(Vector3.UP, 0.0); t.coup(Vector3.UP, -3.0); t.coup(Vector3(5, 3, 1), 99.0)
	var n := 0; var av: float = t.avancement
	while t.avancement < 1.0 and n < 80: n += 1; var a: float = t.coup(t.faible(), 1.0 if n % 2 else .5); _dis_si(a < av, "avancement recule"); av = a; await get_tree().process_frame
	_dis(t.avancement >= 1.0, "coquille cassée en %d coups" % n); for i in 20: t.coup(t.faible(), 1.0)
	t.salve(0); t.salve(5); t.salve(999); _dis(t.missiles() > 0, "missiles en vol : %d" % t.missiles()); t.salve(-2)
	for x in [0.0, .5, 1.0, .2, 1.0, 1.7, -1.0, 1.0]: t.ouvre(x); t.boit(x); await get_tree().process_frame
	for i in 5: t.qualite(i - 1)
	Engine.time_scale = 6.0; var k := 0
	while t.missiles() > 0 and k < 4000: k += 1; await get_tree().process_frame
	_dis(t.missiles() == 0, "plus aucun missile en l'air, %d touches" % touches[0]); t.cible = null; t.salve(3); t.boit(1.0); await _images(5); t.eclaire(null); t.queue_free(); await _images(2)
	# --- Espace
	var e := await _charge("espace"); e.cible = c; e.soleil.global_position; var tt := [0]; e.touche.connect(func(_f): tt[0] += 1); e.avale(-1, .5); e.avale(99, .5)
	for i in range(e.astres.size() - 1, -1, -1):
		for x in [0.0, .3, .1, .8, 1.0, 1.0]: e.avale(i, x); await get_tree().process_frame
	var tous := true; for a in e.astres: tous = tous and a.avale and not a.noeud.visible
	_dis(tous, "%d astres avalés" % e.astres.size()); e.avale(0, 0.0); _dis(not e.astres[0].avale and e.astres[0].noeud.visible, "retour en arrière possible"); e.avale(0, 1.0)
	c.position = e.soleil.global_position + Vector3(0, 0, 420); e.eruption(); e.eruption(); k = 0
	while tt[0] == 0 and k < 3000: k += 1; await get_tree().process_frame
	_dis(tt[0] > 0, "éruption : touche"); for x in [0.0, .5, 1.0, .3, 2.0, -1.0, 1.0]: e.avale_soleil(x); await get_tree().process_frame
	e.eruption(); for i in 5: e.qualite(i - 1)
	await _images(5); e.queue_free(); await _images(2)
	# --- Vide
	var v := await _charge("vide"); v.avale(-1, 1); v.avale(500, 1); v.oeil(.5); v.naissance(.5); v.oeil(0.0); v.naissance(0.0)
	for i in v.galaxies.size():
		for x in [.4, .0, 1.0]: v.avale(i, x)
	tous = true; for a in v.galaxies: tous = tous and a.avale and not a.noeud.visible
	_dis(tous and v.galaxies.size() >= 18, "%d galaxies avalées" % v.galaxies.size())
	for x in [0.0, .5, 1.0, .5, 3.0, -1.0, 1.0]: v.eteint(x); v.oeil(x); v.naissance(x); await get_tree().process_frame
	_dis(v.derniere is Node3D and v.oeuf is Node3D, "dernière étoile et oeuf"); for i in 5: v.qualite(i - 1)
	await _images(5); v.queue_free(); await _images(2)
	print("ESSAI COSMOS : ", "tout passe" if _ko == 0 else "%d ratés" % _ko); Engine.time_scale = 1.0; get_tree().quit(1 if _ko else 0)
func _dis_si(mal: bool, quoi: String) -> void: if mal: _dis(false, quoi)
