extends Node3D
## La riposte : barrages de police, soldats, chars, hélicoptères, avions. Peu d'unités (moins de 40), des objets légers, dessinés par la foule et le trafic.
## Tout ce qui peut faire mal est annoncé : la tourelle s'arrête, un cercle se resserre au sol, l'obus se voit venir. Jamais plus de deux ou trois menaces à la fois.
enum {ARRIVE, POSTE, REPLI, VOL, CHUTE, FINI}
enum {IDLE, MARCHE, COURSE, PANIQUE, OEIL, SURSAUT, BLOTTI, CRIE, TOMBER, MARCHE_F, COURSE_F, VISE, TIRE, IDLE_B}
const POLICE := 4
const CAMION := 9
const CHAR := 10
const HELICO := 11
const AVION := 12
const TAILLE := {4: 2.0, 9: 3.4, 10: 4.6, 11: 3.0, 12: 4.0}
const EFFECTIF := [{}, {4: 3}, {4: 2, 9: 2, 10: 2}, {9: 2, 10: 3, 11: 2, 12: 1}]     # par niveau d'alerte
const LOURDS := [0, 0, 2, 3]
const KAKI := Color(.30, .31, .20)

class Engin:
	var g := 4; var p := Vector3.ZERO; var cap := 0.0; var etat := 0; var route := PackedVector3Array(); var k := 0; var vite := 0.0; var roue := 0.0; var tour := 0.0; var t := 0.0; var pv := 1.0; var froisse := 0.0; var hommes := 0
	var penche := 0.0; var roulis := 0.0; var v := Vector3.ZERO; var vol: Array = []; var phase := 0.0; var fini := 0.0; var vise := -1; var rai := 0.0
class Homme:
	var c := 12; var p := Vector3.ZERO; var but := Vector3.ZERO; var cap := 0.0; var a := 0; var ph := 0.0; var t := 0.0; var etat := 0; var vol: Array = []; var v := Vector3.ZERO; var chef: Engin; var arrive := false
class Coup:       # obus, roquette, bombe : [départ, arrivée, durée, avancée, flèche]
	var a := Vector3.ZERO; var b := Vector3.ZERO; var d := 1.0; var t := 0.0; var fl := 0.0; var g := "obus"; var r := 3.0; var avant := 0.0; var de: Engin; var trace := 0.0; var p := Vector3.ZERO

var ville: Node3D
var niveau := 0
var engins: Array[Engin] = []
var hommes: Array[Homme] = []
var coups: Array[Coup] = []
var _balles: Array = []                           # traçantes : [départ, arrivée, début, durée]
var _astar := AStar3D.new()
var _naitre := 0.0
var _lourd := 2.0
var _petit := .5
var _avion := 6.0
var _mire: MultiMeshInstance3D
var _av := Vector3.ZERO                           # vitesse de la poule, lissée
var _dp := Vector3.ZERO
var _nuit := 0.0
var _touche_t := 0.0
var _feux := 0.0                                  # projecteurs : montent et s'éteignent en une seconde
var touches := 0

func batit() -> void:
	name = "Armee"; var f: Node3D = ville.foule
	for i in f.noeuds.size(): _astar.add_point(i, f.noeuds[i])
	for k: Vector2i in f.liens: _astar.connect_points(k.x, k.y)
	var q := PlaneMesh.new(); q.size = Vector2(2, 2); var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.use_custom_data = true; mm.mesh = q; mm.instance_count = 8; mm.visible_instance_count = 0
	_mire = MultiMeshInstance3D.new(); _mire.multimesh = mm; var m := ShaderMaterial.new(); m.shader = load("res://ville/mire.gdshader"); m.render_priority = 2; _mire.material_override = m; _mire.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _mire.custom_aabb = AABB(Vector3(-700, -20, -700), Vector3(1400, 300, 1400)); _mire.visible = false; add_child(_mire)
func nuit(x: float) -> void: _nuit = x
func alerte(n: int) -> void:
	n = clampi(n, 0, 3)
	if n == niveau: return
	niveau = n; _naitre = .3; _lourd = 3.5; _avion = 7.0
	if n == 0:
		coups.clear(); _balles.clear()
		for e in engins: if e.etat <= POSTE: _repli(e)
		for h in hommes: if h.etat <= POSTE: h.etat = REPLI
func _poule() -> Vector3: return ville.cible.global_position if is_instance_valid(ville.cible) else Vector3(1e6, 0, 0)
func _stop(g: int) -> float: return (24.0 if g == POLICE else (30.0 if g == CAMION else 38.0)) + ville.taille * (1.5 if g != CHAR else 2.0)

func _process(dt: float) -> void:
	if not ville.pret: return
	if niveau == 0 and engins.is_empty() and hommes.is_empty() and coups.is_empty(): _mire.visible = false; return
	var h := _poule(); _naitre -= dt; _touche_t -= dt; _feux = move_toward(_feux, 1.0 if niveau > 0 else 0.0, dt * 1.2)
	if dt > 0.0: _av = _av.lerp((h - _dp) / dt if h.distance_to(_dp) < 12.0 + ville.taille else Vector3.ZERO, minf(dt * 4.0, 1.0))
	_dp = h
	if niveau > 0 and _naitre < 0.0: _naitre = .8; _renfort(h)
	for i in range(engins.size() - 1, -1, -1):
		var e := engins[i]
		if e.g == HELICO: _helico(e, dt, h)
		elif e.g == AVION: _pique(e, dt, h)
		else: _roule(e, dt, h)
		if e.etat == FINI: engins.remove_at(i)
	for i in range(hommes.size() - 1, -1, -1):
		_homme(hommes[i], dt, h)
		if hommes[i].etat == FINI: hommes.remove_at(i)
	if niveau > 0: _feu(dt, h)
	_coups(dt, h)

# --- Arrivées
func _compte(g: int) -> int:
	var n := 0
	for e in engins: if e.g == g and e.etat <= POSTE: n += 1
	return n
func _renfort(h: Vector3) -> void:
	for g: int in EFFECTIF[niveau]:
		if _compte(g) >= EFFECTIF[niveau][g]: continue
		if g == AVION and _avion > 0.0: continue
		if g == HELICO or g == AVION: _decolle(g, h); return
		var f: Node3D = ville.foule; var m := -1; var s := -1e9; var dev: Vector3 = -ville.cible.global_basis.z if is_instance_valid(ville.cible) else Vector3.FORWARD; var loin: float = 105.0 + ville.taille * 3.0
		for k in 26:       # un carrefour ni trop près, ni trop loin, plutôt devant, hors du champ si possible
			var i: int = randi() % f.noeuds.size(); var v: Vector3 = f.noeuds[i] - h; var d := v.length()
			if d < loin * .7 or d > loin * 1.9 or f.voisins[i].size() < 2 or absf(f.noeuds[i].x) > 420.0: continue
			var w: Vector3 = f.noeuds[i] - ville.vue_o; var q: float = v.normalized().dot(dev) * .8 - d / loin + randf() * .5 - (1.0 if w.normalized().dot(ville.vue_d) > .8 and d < loin else 0.0)
			if q > s: s = q; m = i
		if m < 0: return
		var e := Engin.new(); e.g = g; e.p = f.noeuds[m]; e.hommes = 2 if g == POLICE else (6 if g == CAMION else 0); e.t = randf_range(.5, 1.5); _trace(e, m, h)
		if e.route.size() < 2: return
		var d2 := e.route[1] - e.route[0]; e.cap = atan2(-d2.x, -d2.z); engins.append(e); return
func _trace(e: Engin, de: int, h: Vector3) -> void:
	var f: Node3D = ville.foule; e.route = _astar.get_point_path(de, f._pres(h)); e.k = 1; e.etat = ARRIVE
func _decolle(g: int, h: Vector3) -> void:
	var e := Engin.new(); e.g = g; var a := randf() * TAU; e.phase = a; e.t = randf_range(2.0, 4.0)
	if g == HELICO: e.p = h + Vector3(cos(a), 0, sin(a)) * (170.0 + ville.taille * 2.0) + Vector3.UP * (30.0 + ville.taille)
	else:       # l'avion arrive droit sur elle, de loin, et repart au-delà
		var u := Vector3(cos(a), 0, sin(a)); e.p = h - u * 420.0 + Vector3.UP * (110.0 + ville.taille); e.v = u; _avion = randf_range(11.0, 16.0)
	engins.append(e)
func _repli(e: Engin) -> void: e.etat = REPLI; e.fini = 7.0

# --- Au sol
func _roule(e: Engin, dt: float, h: Vector3) -> void:
	if e.etat == VOL: return
	if e.etat == CHUTE:       # épave qui retombe, puis reste
		if e.v.length() > .1: e.v.y -= 12.0 * dt; e.p += e.v * dt; e.roulis += dt * 2.0; var y: float = ville.hauteur(e.p.x, e.p.z); if e.p.y < y: e.p.y = y; e.v = Vector3.ZERO; e.roulis = 0.0; ville.tombe.emit(e.p, 2.0)
		e.fini -= dt
		if e.fini < 0.0 and e.p.distance_to(h) > 90.0 + ville.taille * 3.0: e.etat = FINI
		return
	var dh := Vector2(e.p.x - h.x, e.p.z - h.z).length()
	if e.etat == ARRIVE:
		var but := e.route[mini(e.k, e.route.size() - 1)]; var v := but - e.p; v.y = 0.0; var d := v.length()
		var voulu := (8.0 if e.g == CHAR else 15.0) * (1.0 if d > 10.0 or e.k < e.route.size() - 1 else .4); e.vite = move_toward(e.vite, voulu if dh > _stop(e.g) else 0.0, dt * 9.0)
		if d < 4.0: e.k += 1
		if d > .1: _tourne(e, v / d, dt, 2.4 if e.g != CHAR else 1.4)
		_avance(e, dt)
		if dh < _stop(e.g) and e.vite < .4 or e.k >= e.route.size(): e.etat = POSTE; e.vite = 0.0; _debarque(e, h)
	elif e.etat == POSTE:
		if e.g == POLICE: var v := h - e.p; _tourne(e, Vector3(-v.z, 0, v.x).normalized() * (1.0 if e.phase == 0.0 else -1.0), dt * .5, 1.2)      # en travers de la rue
		if dh < ville.taille * 1.1 + 9.0 and e.g != CHAR and e.hommes == 0: e.vite = move_toward(e.vite, -7.0, dt * 6.0); _avance(e, dt)       # elle approche : on recule
		elif dh > _stop(e.g) * 2.4 + 30.0: _trace(e, ville.foule._pres(e.p), h); e.hommes = 0
		else: e.vite = move_toward(e.vite, 0.0, dt * 9.0)
	elif e.etat == REPLI:
		e.fini -= dt; e.vite = move_toward(e.vite, 11.0, dt * 6.0); var u := (e.p - h); u.y = 0.0; _tourne(e, u.normalized(), dt, 1.6); _avance(e, dt)
		if e.fini < 0.0: e.etat = FINI
	if e.g == CHAR:
		var v: Vector3 = h + Vector3.UP * ville.taille * .5 - e.p; var b := wrapf(atan2(-v.x, -v.z) - e.cap - e.tour, -PI, PI); e.tour = wrapf(e.tour + clampf(b, -dt * .9, dt * .9), -PI, PI)
func _tourne(e: Engin, u: Vector3, dt: float, w: float) -> void: var a := wrapf(atan2(-u.x, -u.z) - e.cap, -PI, PI); e.cap += clampf(a, -dt * w, dt * w); e.phase = signf(a) * minf(absf(a), .5)
func _avance(e: Engin, dt: float) -> void:
	var av := Vector3(-sin(e.cap), 0, -cos(e.cap)); var q := e.p + av * e.vite * dt; var pas := absf(e.vite * dt)
	if pas > 0.0 and e.etat != ARRIVE and _dedans(q): e.vite = 0.0; return
	e.p = q; e.roue = fposmod(e.roue + e.vite * dt / (2.1 if e.g != CHAR else 1.6), 1.0); var a: float = ville.hauteur(q.x + av.x * 1.8, q.z + av.z * 1.8); var b: float = ville.hauteur(q.x - av.x * 1.8, q.z - av.z * 1.8); e.p.y = lerpf(e.p.y, (a + b) * .5, minf(dt * 12.0, 1.0)); e.penche = lerpf(e.penche, clampf(atan2(a - b, 3.6), -.3, .3), minf(dt * 8.0, 1.0))
func _dedans(q: Vector3) -> bool:
	for i: int in ville.bati.autour(q, 1.0): if Geometry2D.is_point_in_polygon(Vector2(q.x, q.z), ville.bati.contour[i]): return true
	return false
func _debarque(e: Engin, h: Vector3) -> void:
	var u := (e.p - h); u.y = 0.0; u = u.normalized(); var c := Vector3(-u.z, 0, u.x)
	for i in e.hommes:
		if hommes.size() >= 24: break
		var m := Homme.new(); m.c = 9 if e.g == POLICE else 12; m.chef = e; m.p = e.p + c * randf_range(-1.5, 1.5) + u * 2.0; var s := float(i) - (e.hommes - 1) * .5; m.but = e.p + (c * s * 1.7 + u * (1.6 if e.g == POLICE else 1.9 + absf(s) * .4)); m.t = randf_range(.8, 2.5); m.ph = randf(); hommes.append(m)
	e.hommes = 0
func _anime(m: Homme, a: int) -> void: if m.a != a: m.a = a; m.ph = 0.0
func _homme(m: Homme, dt: float, h: Vector3) -> void:
	var pi_: Vector2 = ville.foule._pi[m.a]; m.ph = fposmod(m.ph + dt / pi_.x, 1.0) if pi_.y > .5 else minf(m.ph + dt / pi_.x, 1.0)
	if m.etat == VOL: return
	if m.etat == CHUTE:
		m.v.y -= 12.0 * dt; m.p += m.v * dt; var y: float = ville.hauteur(m.p.x, m.p.z)
		if m.p.y < y and m.v.y < 0.0: m.p.y = y; m.v = Vector3.ZERO; m.t -= dt
		if m.t < 0.0: m.etat = REPLI
		return
	var dh := m.p.distance_to(h)
	if m.etat != REPLI and (dh < ville.taille * 1.2 + 4.0 or m.chef and m.chef.etat >= VOL and randf() < dt * .3): m.etat = REPLI; m.t = randf_range(5.0, 9.0)
	var v := m.but - m.p
	if m.etat == REPLI:
		v = m.p - h; m.t -= dt
		if niveau > 0 and m.t < 0.0 and dh > ville.taille * 2.0 + 14.0: m.etat = POSTE; m.but = m.p; m.t = 1.0
		elif dh > 80.0 + ville.taille * 4.0 or niveau == 0 and m.t < -9.0: m.etat = FINI; return
	v.y = 0.0; var d := v.length()
	if m.etat == REPLI or d > .5: _anime(m, (COURSE_F if m.c == 12 else COURSE)); m.p += v / maxf(d, .01) * dt * (4.4 if m.etat == REPLI else 3.6); m.cap = lerp_angle(m.cap, atan2(-v.x, -v.z), minf(dt * 9.0, 1.0)); m.p.y = ville.hauteur(m.p.x, m.p.z); m.arrive = false
	else:
		m.arrive = true; m.cap = lerp_angle(m.cap, atan2(m.p.x - h.x, m.p.z - h.z), minf(dt * 7.0, 1.0))
		if m.a != TIRE or m.ph > .9: _anime(m, VISE)
		if dh > 75.0 + ville.taille * 3.5: m.etat = REPLI; m.t = 99.0

# --- En l'air
func _helico(e: Engin, dt: float, h: Vector3) -> void:
	if e.etat == VOL: return
	if e.etat == CHUTE:
		e.v.y -= 9.0 * dt; e.p += e.v * dt; e.cap += dt * 6.0; e.roulis += dt * .8; e.t -= dt
		if e.t < 0.0 and ville.effets: e.t = .07; ville.effets.bouffee(e.p, Vector3.UP, .8, 3.2, 2.2, .5, 1, 1.0)
		if e.p.y < ville.hauteur(e.p.x, e.p.z) + 1.0: _eclate(e.p, 6.0, null); e.etat = FINI
		return
	if e.etat == REPLI: e.fini -= dt; e.p += ((e.p - h).normalized() * Vector3(1, 0, 1) + Vector3.UP * .4) * 22.0 * dt; e.etat = FINI if e.fini < 0.0 else REPLI
	else:       # il tourne autour d'elle, s'approche à portée de bec, s'écarte
		var t: float = ville.taille; e.phase += dt * clampf(16.0 / (t * 1.7 + 12.0), .16, .8); var r := t * (1.20 + .50 * sin(ville.temps * .55 + e.phase * .3)) + 6.0; var but := h + Vector3(cos(e.phase) * r, t * (.62 + .16 * sin(ville.temps * .8 + e.phase)) + 4.0, sin(e.phase) * r)
		but.y = maxf(but.y, ville.hauteur(but.x, but.z) + 7.0)
		for i: int in ville.bati.autour(e.p, 9.0): but.y = maxf(but.y, ville.bati.centre[i].y + ville.bati.haut[i] + 5.0)
		for o in engins: if o != e and o.g == HELICO and o.p.distance_to(e.p) < 13.0: but += (e.p - o.p).normalized() * 9.0
		var a := (but - e.p) * .9; e.v = e.v.lerp(a.limit_length(26.0 + t * .3), minf(dt * 1.5, 1.0)); e.p += e.v * dt; e.etat = POSTE if e.p.distance_to(h) < r * 1.8 + 20.0 else ARRIVE
	var w := h - e.p; e.cap = lerp_angle(e.cap, atan2(-w.x, -w.z), minf(dt * 2.2, 1.0)); var loc := Basis(Vector3.UP, e.cap).inverse() * e.v; e.penche = lerpf(e.penche, clampf(loc.z * .016, -.35, .35), minf(dt * 3.0, 1.0)); e.roulis = lerpf(e.roulis, clampf(-loc.x * .018, -.4, .4), minf(dt * 3.0, 1.0))
func _pique(e: Engin, dt: float, h: Vector3) -> void:
	if e.etat == VOL: return
	if e.etat == CHUTE:
		e.v.y -= .25 * dt; e.p += e.v * 62.0 * dt; e.roulis += dt * 3.0; e.t -= dt
		if e.t < 0.0 and ville.effets: e.t = .05; ville.effets.bouffee(e.p, Vector3.ZERO, .8, 3.6, 2.4, .5, 1, .8)
		if e.p.y < ville.hauteur(e.p.x, e.p.z) + 1.0: _eclate(e.p, 8.0, null); e.etat = FINI
		return
	var v := h - e.p; var av := Vector3(v.x, 0, v.z); var d := av.dot(e.v * Vector3(1, 0, 1)); var bas: float = h.y + ville.taille * .75 + 6.0; var haut: float = 110.0 + ville.taille
	var y := lerpf(bas, haut, smoothstep(20.0, 330.0, d)) if d > 0.0 else lerpf(bas, haut, smoothstep(0.0, 260.0, -d))
	if d > 150.0 and e.etat == ARRIVE: var u := av.normalized(); e.v = (e.v * Vector3(1, 0, 1)).normalized().slerp(u, minf(dt * .8, 1.0)) if u.dot(e.v) > 0.0 else e.v
	var vy := clampf((y - e.p.y) * 1.6, -46.0, 46.0); var a0 := e.cap; e.cap = atan2(-e.v.x, -e.v.z); e.p += Vector3(e.v.x, 0, e.v.z).normalized() * 74.0 * dt + Vector3.UP * vy * dt; e.penche = lerpf(e.penche, atan2(vy, 74.0), minf(dt * 3.0, 1.0)); e.roulis = lerpf(e.roulis, clampf(wrapf(e.cap - a0, -PI, PI) * 20.0, -.8, .8), minf(dt * 2.0, 1.0))
	if e.etat == ARRIVE and d < 230.0:       # deux roquettes, puis la mitrailleuse
		e.etat = POSTE
		if _lourds() < LOURDS[niveau]: for k in 2: _tire(e, "missile", 1.1 + k * .25)
	if e.etat == POSTE and d < 130.0 and d > 10.0: e.t -= dt; if e.t < 0.0: e.t = .11; _balle(e.p, h, "rafale", .3)
	if d < -460.0: e.etat = FINI; _avion = randf_range(9.0, 15.0) if niveau == 3 else 1e9

# --- Feu
func _lourds() -> int: return coups.size()
func _feu(dt: float, h: Vector3) -> void:
	_lourd -= dt; _petit -= dt; _avion -= dt
	if _petit < 0.0:
		_petit = randf_range(.18, .42); var l: Array[Homme] = []
		for m in hommes: if m.etat < REPLI and m.arrive and m.p.distance_to(h) < 70.0 + ville.taille * 3.0: l.append(m)
		if not l.is_empty():
			var m: Homme = l[randi() % l.size()]; m.a = TIRE; m.ph = 0.0; var o := m.p + Vector3.UP * 1.35 + Vector3(-sin(m.cap), 0, -cos(m.cap)) * .7; _balle(o, h, "rafale" if m.c == 12 and randf() < .35 else "balle", .45)
		for e in engins: if e.g == HELICO and e.etat == POSTE and randf() < .22: _balle(e.p - Vector3.UP * .5, h, "rafale", .4)
	if _lourd < 0.0 and _lourds() < LOURDS[niveau]:
		var l: Array[Engin] = []
		for e in engins: if e.etat == POSTE and e.vise < 0 and (e.g == HELICO or e.g == CHAR and absf(wrapf(atan2(e.p.x - h.x, e.p.z - h.z) - e.cap - e.tour, -PI, PI)) < .12): l.append(e)
		if l.is_empty(): _lourd = .4; return
		var e: Engin = l[randi() % l.size()]; _tire(e, "obus" if e.g == CHAR else "missile", 1.0); _lourd = randf_range(2.6, 4.2) if niveau == 2 else randf_range(1.8, 3.2)
func _bouche(e: Engin) -> Vector3:
	if e.g != CHAR: return e.p + Basis(Vector3.UP, e.cap) * Vector3(0, -.6, -2.0)
	return e.p + Basis(Vector3.UP, e.cap + e.tour) * Vector3(0, 2.0, -4.6)
## Un tir lourd : `avant` secondes d'annonce (le cercle se resserre), puis le projectile part vers l'endroit où elle sera si elle ne change pas d'avis.
func _tire(e: Engin, g: String, avant: float) -> void:
	var c := Coup.new(); c.g = g; c.de = e; c.avant = avant; c.r = (2.6 if g == "obus" else 2.2) + ville.taille * .15; e.vise = 1; var h := _poule(); var j := randf() * TAU; var ec: float = randf_range(0.0, .5) * ville.taille
	c.b = h + _av * Vector3(1, 0, 1) * (avant + 1.0) * .8 + Vector3(cos(j), 0, sin(j)) * ec; c.b.y = ville.hauteur(c.b.x, c.b.z); coups.append(c)
func _balle(a: Vector3, h: Vector3, g: String, chance: float) -> void:
	var t: float = ville.taille; var b: Vector3 = h + Vector3(randf_range(-.3, .3) * t, t * randf_range(.25, .85), randf_range(-.3, .3) * t); var touche := randf() < chance
	if not touche: b += Vector3(randf_range(-1, 1), randf_range(.2, 1), randf_range(-1, 1)).normalized() * t * .7 + (b - a).normalized() * 40.0
	_balles.append([a, b, ville.temps, clampf(a.distance_to(b) / 260.0, .06, .4)]); ville.tir.emit(a, b, g); ville.eclair(a, 7.0, Color(1.6, 1.0, .4), .06)
	if ville.effets: ville.effets.bouffee(a, (b - a).normalized() * 3.0, .12, .35, .09, .9, 3, 0.0)
	if touche and _touche_t < 0.0:
		_touche_t = .35; touches += 1; ville.touche.emit(.012 if g == "rafale" else .007)
		if ville.effets: ville.effets.bouffee(b, Vector3.UP, .05 * t, .16 * t, .4, .5, 0)
func _coups(dt: float, h: Vector3) -> void:
	var tr: Array = ville.effets.traits if ville.effets else []; var o: Vector3 = ville.vue_o
	for i in range(_balles.size() - 1, -1, -1):
		var b: Array = _balles[i]; var t: float = (ville.temps - b[2]) / b[3]
		if t > 1.0: _balles.remove_at(i); continue
		var p: Vector3 = b[0].lerp(b[1], t); var l := .02 + p.distance_to(o) * .0016; tr.append([b[0].lerp(b[1], maxf(0.0, t - .35)), p, Color(1.0, .72, .30), l * .4, l, 1.6, 1.0])
	var mi := PackedFloat32Array(); mi.resize(160); var nm := 0
	for i in range(coups.size() - 1, -1, -1):
		var c := coups[i]
		if c.avant > 0.0:
			if c.de.etat >= VOL: coups.remove_at(i); continue       # le tireur a été croqué avant
			c.avant -= dt
			if c.avant <= 0.0:
				c.a = _bouche(c.de); c.d = clampf(c.a.distance_to(c.b) / (62.0 if c.g == "obus" else 55.0), .75, 2.4); c.fl = c.a.distance_to(c.b) * (.13 if c.g == "obus" else .02); c.de.vise = -1; c.p = c.a; ville.tir.emit(c.a, c.b, c.g); ville.eclair(c.a, 16.0, Color(2.2, 1.3, .5), .14)
				if ville.effets: for k in 4: ville.effets.bouffee(c.a, (c.b - c.a).normalized() * randf_range(3, 9), .5, 2.4, 1.4, .5, 3 if k == 0 else 0, .3)
		else:
			c.t += dt / c.d; var p := c.a.lerp(c.b, c.t) + Vector3.UP * 4.0 * c.fl * c.t * (1.0 - c.t); var l := maxf(.16, p.distance_to(o) * .004); var u := (p - c.p).normalized(); tr.append([p - u * minf(1.8 + c.r * .45, p.distance_to(c.a)), p, Color(1.0, .50, .16), l * .4, l * 1.05, 2.0, 1.0]); c.trace -= dt
			if c.trace < 0.0 and ville.effets: c.trace = .045; ville.effets.bouffee(p, Vector3.ZERO, .25 + c.r * .05, .8 + c.r * .22, 1.6, .55, 0 if c.g == "obus" else 1, .3, 1.6, 1.4)
			c.p = p; var cor: Vector3 = h + Vector3.UP * ville.taille * .5; var pris: bool = p.distance_to(cor) < ville.taille * .42
			if pris or c.t >= 1.0:
				coups.remove_at(i); _eclate(p, c.r, c)
				if pris or Vector2(p.x - h.x, p.z - h.z).length() < c.r + ville.taille * .22 and absf(p.y - h.y) < ville.taille + c.r: touches += 1; ville.touche.emit(.10 if pris else .05)
				continue
		if nm < 8:
			var av := clampf(1.0 - c.avant, 0.0, 1.0) * .55 + c.t * .45; var q := nm * 20; nm += 1; mi[q] = c.r; mi[q + 3] = c.b.x; mi[q + 5] = 1.0; mi[q + 7] = c.b.y; mi[q + 10] = c.r; mi[q + 11] = c.b.z; mi[q + 16] = av; mi[q + 17] = .9
	_mire.visible = nm > 0
	if nm > 0: _mire.multimesh.buffer = mi; _mire.multimesh.visible_instance_count = nm
	if _nuit > .1 and _feux > 0.0:       # projecteurs tenus sur elle ; un mur sur le trajet raccourcit le faisceau
		var np := 0; var esp := get_world_3d().direct_space_state
		for e in engins:
			if e.etat > REPLI or e.etat == ARRIVE or e.g == AVION or e.g == CAMION or np >= 4: continue
			np += 1; var a := e.p + Vector3.UP * (-.8 if e.g == HELICO else 2.2); var b: Vector3 = h + Vector3.UP * ville.taille * (.5 + .12 * sin(ville.temps * .7 + e.phase)); var d := b - a; var l: float = d.length(); var u := d / maxf(l, .1); var lo := minf(l * 1.02, 90.0 + ville.taille)
			var q := PhysicsRayQueryParameters3D.create(a + u * 3.0, a + u * lo, 1); var z := esp.intersect_ray(q)
			if not z.is_empty(): lo = minf(lo, a.distance_to(z.position))
			e.rai = lo if e.rai <= 0.0 else lerpf(e.rai, lo, minf(dt * 6.0, 1.0)); lo = minf(e.rai, lo); tr.append([a, a + u * lo, Color(.80, .88, 1.0), .22, .3 + lo * .11, .15 * _nuit * _feux, 0.0])
func _eclate(p: Vector3, r: float, c: Coup) -> void:
	if ville.effets: ville.effets.explosion(p, r)
	else: ville.explose.emit(p, r)
	ville.bati.frappe(p, r * .9, 7.0 + ville.taille * .15, 1.0, {})
	if ville.semis: ville.semis.ecrase(p, r * .7, 5.6, {})
	if c == null: ville.foule.ecrase(p, r * .8, 3.0, {})
	else: ville.foule.alarme(p, r + 14.0, 2.0)

# --- Dessin, demandé par la foule et le trafic au milieu de leur propre image
func troupe(f: Node3D, oeil: Vector3, dir: Vector3, p2: Vector3) -> void:
	for m in hommes:
		if m.etat == VOL: _aspire_h(f, m, get_process_delta_time()); continue
		var v := m.p - oeil; var d := v.length_squared()
		if v.dot(dir) < -2.0 or d > 90000.0: continue
		var c := cos(m.cap); var s := sin(m.cap); f.dessine(m.c, 0 if d < p2.x else 1, m.p, c, s, KAKI * 2.2 if m.c == 12 else Color(.9, .95, 1.1), m.a, m.ph); f._ombres.ajoute(m.p, c, s, .24, .22, 1.6)
func _aspire_h(f: Node3D, m: Homme, dt: float) -> void:
	m.vol[1] += dt / m.vol[2]; var b: Vector3 = m.vol[3].call() if (m.vol[3] as Callable).is_valid() else m.vol[0]
	if m.vol[1] >= 1.0: m.etat = FINI; ville.avale.emit("gens", b); return
	f._dessine_x(m.c, f.courbe(m.vol[0], b, m.vol[1], 1.7, m.vol[4], .9), KAKI * 2.2 if m.c == 12 else Color.WHITE, PANIQUE, fposmod(m.vol[1] * 2.0, 1.0))
func materiel(t: Node3D, oeil: Vector3, dir: Vector3, v2: float) -> void:
	for e in engins:
		if e.etat == VOL:
			e.vol[1] += get_process_delta_time() / e.vol[2]; var b: Vector3 = e.vol[3].call() if (e.vol[3] as Callable).is_valid() else e.vol[0]
			if e.vol[1] >= 1.0: e.etat = FINI; ville.avale.emit("voitures", b); continue
			var y: Transform3D = ville.foule.courbe(e.vol[0], b, e.vol[1], 1.8, e.vol[4], .8); y.basis = y.basis * Basis(Vector3.UP, e.cap); t._pose(e.g, 0, y, _peinture(e.g), 0.0, 0.0, 0.0, 0.0); continue
		var v := e.p - oeil; var d := v.length_squared()
		if v.dot(dir) < -8.0 or d > 640000.0: continue
		var x := Transform3D(Basis(Vector3.UP, e.cap) * Basis(Vector3.RIGHT, e.penche) * Basis(Vector3.BACK, e.roulis), e.p); var an := e.tour if e.g == CHAR else clampf(e.phase, -.5, .5) if e.g < HELICO else 0.0
		t._pose(e.g, 0 if d < v2 * 1.6 else 1, x, _peinture(e.g), e.roue, an, e.froisse, _nuit if e.etat <= REPLI else 0.0)
		if d < 60000.0: var q := e.p; q.y = ville.hauteur(q.x, q.z); t._ombres.ajoute(q, cos(e.cap), sin(e.cap), t.LARGE[e.g] * .5, t.LONG[e.g] * .5, t.HAUT[e.g] + e.p.y - q.y, 1.0 if e.g < HELICO else .6)
static func _peinture(g: int) -> Color: return Color(.05, .055, .065) if g == POLICE else (KAKI if g != AVION else Color(.42, .45, .44))
## Lumières de la troupe : gyrophares et projecteurs.
func lueurs(_oeil: Vector3) -> Array:
	var o := []; if _nuit < .1: return o
	var h := _poule()
	for e in engins:
		if e.g == POLICE and e.etat <= REPLI: var b := fposmod(ville.temps * 1.6 + e.p.x, 1.0); o.append([e.p + Vector3.UP * 1.9, 16.0, Vector3(.10, .22, 1.3) * smoothstep(.0, .2, b) * smoothstep(.55, .35, b) * _nuit * _feux])
		elif e.g == HELICO and (e.etat == POSTE or e.etat == REPLI): o.append([h + (e.p - h).normalized() * ville.taille * .8 + Vector3.UP * ville.taille * .2, 14.0 + ville.taille * 1.3, Vector3(.50, .55, .62) * _nuit * _feux])
	return o

# --- Ce que la poule leur fait
func _touchables(p: Vector3, r: float) -> Array: return engins.filter(func(e): return e.etat < VOL and e.p.distance_to(p) < r + (2.0 if e.g < HELICO else 3.0))
func mange(p: Vector3, r: float, force: float, bouche: Callable, c: Dictionary) -> void:
	for e: Engin in _touchables(p, r):
		if TAILLE[e.g] > force: continue
		e.vol = [e.p, 0.0, clampf(.36 + e.p.distance_to(p) * .02, .36, .95), bouche, Vector3(randf_range(-1, 1), randf_range(-.4, .4), randf_range(-1, 1)).normalized()]; e.etat = VOL; c["voitures"] += 1
	for m in hommes:
		if m.etat >= VOL and m.etat != CHUTE or force < 1.1 or (m.p + Vector3.UP * .8).distance_to(p) > r + .4: continue
		m.vol = [m.p, 0.0, clampf(.26 + m.p.distance_to(p) * .02, .26, .8), bouche, Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)).normalized()]; m.etat = VOL; c["gens"] += 1
func ecrase(p: Vector3, r: float, force: float, c: Dictionary) -> void:
	for e: Engin in _touchables(p, r):
		if e.g < HELICO and TAILLE[e.g] * 1.1 < force:
			e.etat = CHUTE; e.froisse = 1.0; e.v = Vector3.ZERO; e.fini = 6.0; ville.tombe.emit(e.p, 1.5)
			if e.g == CHAR: _eclate(e.p + Vector3.UP, 4.0, null)
			elif ville.effets: ville.effets.accident(e.p)
			if not c.is_empty(): c["voitures"] += 1
	for m in hommes: if m.etat < VOL and m.p.distance_to(p) < r * 1.3: _lance(m, (m.p - p).normalized() * 3.0 + Vector3.UP * 2.5)
func _lance(m: Homme, v: Vector3) -> void: m.etat = CHUTE; m.v = v; m.t = randf_range(1.2, 2.5); m.a = TOMBER; m.ph = 0.0
## Coup de bec : ce qui vole explose et tombe, ce qui roule est mis hors de combat.
func frappe(p: Vector3, r: float) -> Dictionary:
	var n := 0; var g := {}
	for e: Engin in _touchables(p, r):
		if TAILLE[e.g] > ville.taille * 1.4: continue
		n += 1; g[e.g] = g.get(e.g, 0) + 1; e.etat = CHUTE; e.fini = 6.0; e.t = 0.0
		if e.g == AVION: _eclate(e.p, 4.0, null)
		elif e.g == HELICO: e.v += (e.p - p).normalized() * 6.0; _eclate(e.p, 3.0, null)
		else: e.froisse = .7; e.v = (e.p - p).normalized() * Vector3(5, 0, 5) + Vector3.UP * 5.0; e.roulis = .01; _eclate(e.p + Vector3.UP, 3.5, null)
	return {"n": n, "genres": g}
func souffle(p: Vector3, dir: Vector3, r: float, force: float) -> void:
	var u := dir.normalized()
	for m in hommes: var v := m.p - p; if m.etat < VOL and v.length() < r and v.dot(u) > v.length() * .4: _lance(m, u * 5.0 + Vector3.UP * 4.0)
	for e: Engin in _touchables(p, r):
		var v := e.p - p
		if v.dot(u) < v.length() * .4: continue
		if e.g >= HELICO: e.v += u * 24.0 * clampf(force / 8.0, .3, 1.5)
		elif force > TAILLE[e.g] * .9: e.etat = CHUTE; e.fini = 6.0; e.froisse = .5; e.v = u * 7.0 + Vector3.UP * 5.0
func cri(p: Vector3, r: float) -> void:
	for m in hommes: if m.etat < REPLI and m.p.distance_to(p) < r: m.etat = REPLI; m.t = randf_range(2.0, 5.0)
	for i in range(coups.size() - 1, -1, -1): if coups[i].avant > 0.0 and coups[i].de.p.distance_to(p) < r: coups[i].de.vise = -1; coups.remove_at(i)       # le cri coupe un tir en préparation
func proche(p: Vector3, force: float, _g: String):
	var m = null; var d := 1e18
	for e in engins:
		if e.etat >= REPLI or TAILLE[e.g] > force or e.g == AVION: continue
		var k := e.p.distance_squared_to(p)
		if k < d: d = k; m = Vector3(e.p.x, ville.hauteur(e.p.x, e.p.z), e.p.z)
	return m
