class_name Essai extends Node
## Le pré d'essai : on prend un héros qu'on n'a pas encore, on tape sur des volontaires.
var p: Partie
var c: Combat
var t := 0.0
var _places := {}

func commence(partie: Partie) -> void:
	p = partie
	c = p.c
	c.t_source = 1e9
	var o := c.joueur.pos
	var i := 0
	for a in c.acteurs:
		if a == c.joueur: continue
		a.ia = null
		var q: Vector2 = [Vector2(4.2, -2.6), Vector2(6.4, 0.4), Vector2(4.6, 3.0), Vector2(8.6, -1.6)][i % 4] if a.equipe == 1 else Vector2(1.4, 2.4)
		if a.equipe == 1: i += 1
		_places[a] = c.libre(o + q)
		a.pos = _places[a]
		a.regard = -PI / 2

func _process(dt: float) -> void:
	if c == null or c.phase != "jeu": return
	t += dt
	var j := c.joueur
	if t < 0.3: j.charge = 1.0
	j.charge = minf(1.0, j.charge + dt / 5.0)
	p.hud.aide = "Tu essaies %s. Personne ne riposte, l'éclair revient tout seul." % Donnees.nom(j.id) if t < 7.0 else ""
	if t < 0.1: p.hud.aide_t = 0.0
	var i := 0
	for a: Acteur in _places:
		if not a.vivant: continue
		if a.calme > 1.6: a.pv = minf(a.pv_max, a.pv + a.pv_max * dt * 0.9)
		# un sur deux fait les cent pas, pour s'entraîner à viser devant
		var but: Vector2 = _places[a] + (Vector2(0, 1.7 * sin(t * 0.9 + i)) if i % 2 else Vector2.ZERO)
		var q := but - a.pos
		if a.pos.distance_to(_places[a]) > 14.0:
			a.pos = c.libre(but)
			c.fx.retour(a)
		a.veut = q.limit_length(1.0) * 0.75 if q.length() > 0.25 else Vector2.ZERO
		i += 1
