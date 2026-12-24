extends Node
## Robot : essai:robot <étape de départ> <durée max en s de jeu> [mortel] [films]. Joue par les mêmes entrées que le doigt.
var m: Node; var j: Jeu; var et := ""; var T := 0.0; var fin := 600.0; var mortel := false; var films := false; var n := 0; var pire := 0.0; var bloque := 0.0; var pp := Vector3.ZERO; var pris := 0.0; var vexp := 0.0; var morts := 0; var carte := ""; var _dv := 0.0; var trou := 0
func _ready() -> void:
	var a := OS.get_cmdline_user_args(); m = load("res://main.tscn").instantiate(); add_child(m); j = m.jeu; Etat.r.dyn = false; Etat.r.qualite = 1; Etat.r.vib = 0.0; fin = float(a[2]); mortel = a.has("mortel"); films = a.has("films"); Etat.nouvelle(3, 1, false)
	if a[1] != "reveil":
		var e: String = a[1]; var c: int = Jeu.ETAPES[e][0]; Etat.s.etape = e; Etat.s.chap = c; Etat.s.carte = Jeu.CARTE_CH[c]; Etat.s.formes = {1: 1, 2: 2, 3: 2, 4: 3, 5: 3, 6: 4, 7: 5}[c]; Etat.s.niv = 1 + c * 2; Etat.s.pos = []; if e == "bateaux": Etat.s.pos = [-420.0, 10.0, -690.0]
		if e == "coeurs": Etat.s.pos = [-600.0, 20.0, 300.0]
		if e == "cornes": Etat.s.pos = [340.0, 135.0, -190.0]
		if e == "boss_hrungnir": Etat.s.pos = [600.0, 235.0, -400.0]
		if e == "ygg": Etat.s.carte = "monde"; Etat.s.pos = [-60.0, 48.0, 70.0]
		Etat.sauver()
	m._lancer()
func dire(t: String) -> void: print("[%5.0f s] %s" % [T, t])
func _physics_process(dt: float) -> void:
	if OS.has_environment("TRACE") and j.pret and j.thor and Engine.get_physics_frames() % 60 == 0: print("T%.0f %s etat %d vit %s" % [T, j.thor.global_position.round(), j.thor.etat, j.thor.velocity.round()])
	if j.pret: T += dt
	if T > fin: dire("FIN DU TEMPS étape " + str(Etat.s.etape) + " " + j.but_texte() + (" pos " + str(j.thor.global_position.round()) if j.thor else "")); get_tree().quit(); set_physics_process(false); return
	if not j.pret or j.thor == null: return
	var t := j.thor; n += 1; if j.monde.nom != carte: carte = j.monde.nom; dire("carte " + carte); vexp = t.vie
	if Etat.s.etape != et or (n % 1200 == 0): dire("étape %s | %s | forme %d/%d niv %d vie %.0f pris %.0f défaites %d ennemis %d etat %d %s film %s marques %d pos %s" % [Etat.s.etape, j.but_texte(), t.forme, Etat.s.formes, Etat.s.niv, t.vie, pris, Etat.s.morts, j.ennemis.size(), t.etat, t.act.keys(), j.film.actif, j.marques.size(), t.global_position.round()]); et = Etat.s.etape
	if et == "fin" and not j.film.actif: dire("HISTOIRE TERMINÉE"); get_tree().quit(); set_physics_process(false); return
	if t.vie < vexp: pris += vexp - t.vie; _coup = T
	if not mortel: t.vie = Etat.vie_max()
	vexp = t.vie; if t.global_position.y < -500 or is_nan(t.global_position.x): trou += 1; if trou == 1: dire("!! hors du monde " + str(t.global_position))
	if j.film.actif: if not films and j.film._tenue > 0.7: j.film.passer()
	if j.film.actif or t.etat in [Thor.MORT, Thor.CINE]: t.stick = Vector2.ZERO; t.tenu.clear(); return
	if n % 6 != 0: return
	if et == "marteau":
		if not t.mj.en_main(): _app("marteau")
		return
	if t.forme < Etat.s.formes and Etat.s.formes < 6 and randf() < 0.05 and t.etat in [Thor.SOL, Thor.AIR]: t.transformer(Etat.s.formes); return
	var L := j.proches(t.global_position, 34.0); L = L.filter(func(e): return not e.cache() and e.etat != Ennemi.EMBUSCADE)
	if j.boss and is_instance_valid(j.boss) and not j.boss.mort: L = [j.boss]
	if L.size() > 0 and (j.boss or L[0].global_position.distance_to(t.global_position) < 26.0): _combat(t, L[0]); return
	if L.is_empty() and T - _coup < 4.0 and j.ennemis.size() > 0 and randf() < 0.3: t.pv.lancer(randi() % 2); return # frappé par ce qu'il ne voit pas
	_aller(t)
var _coup := -99.0
func _app(k: String) -> void: j.thor.appui(k); get_tree().create_timer(0.07).timeout.connect(func(): if j.thor: j.thor.relache(k))
func _vers(t: Thor, p: Vector3) -> void: var d := p - t.global_position; j.cam.lac = lerp_angle(j.cam.lac, atan2(d.x, d.z), 0.5); t.stick = Vector2(0, -1)
func _combat(t: Thor, e: Ennemi) -> void:
	if n % 300 == 0: dire("  .. combat %s etat %d à %.1f m vie %.0f en %s ; moi %s" % [e.genre, e.etat, e.proche(t.centre()), e.vie, e.global_position.round(), t.global_position.round()])
	bloque = 0.0; t.sprint = false; if t.etat == Thor.VOL and not e.chef: t.voler(false)
	_vers(t, e.centre()); var l: float = e.proche(t.centre()); j.cam.tan_ = clampf(atan2(e.centre().y - t.centre().y, maxf(2.0, t.global_position.distance_to(e.global_position))), -0.6, 0.7)
	var c := j._contexte(); if c.get("k", "") == "exec": _app("inter"); return
	if t.ulti >= 100.0 and j.boss and (Etat.s.formes < 6 or j.boss.final_) and randf() < 0.3: dire("ultime"); _app("ulti"); return
	if l < 2.6: t.stick = Vector2(0, -0.3)
	var r := randf(); if e.etat == Ennemi.ATTAQUE and r < 0.22: _app("parade" if randf() < 0.6 else "esquive")
	elif l < 3.2: _app("leg" if r < 0.72 else "lourd")
	elif r < 0.25: t.pv.lancer(randi() % 2)
	elif r < 0.4: _app("marteau")
	elif r < 0.5 and l > 14.0: t.sprint = true
	if j.boss and e.centre().y - t.centre().y > 9.0 and r > 0.93: t.pv.lancer_id("eclair")
var gr: AStarGrid2D; var ch: PackedVector2Array; var chb := Vector3.INF; const CE := 5.0
func _grille() -> void: # grottes : cases où le héros tient debout ou vole
	var M := j.monde; var n2 := int(M.demi / CE); gr = AStarGrid2D.new(); gr.region = Rect2i(-n2, -n2, n2 * 2, n2 * 2); gr.cell_size = Vector2(CE, CE); gr.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES; gr.update()
	for x in range(-n2, n2): for z in range(-n2, n2):
		var q := Vector3(x * CE, 0, z * CE); var lib := 99.0; for d in [Vector3.ZERO, Vector3(2.5, 0, 0), Vector3(-2.5, 0, 0), Vector3(0, 0, 2.5), Vector3(0, 0, -2.5)]: lib = minf(lib, M.haut(q + d) - M.hp(q + d))
		if lib < 4.5 or not M.dans(q): gr.set_point_solid(Vector2i(x, z))
		else: gr.set_point_weight_scale(Vector2i(x, z), 1.0 + 6.0 / lib + absf(M.normale(q, 2.5).y - 1.0) * 4.0)
func _case(p: Vector3) -> Vector2i:
	var c := Vector2i(roundi(p.x / CE), roundi(p.z / CE)); if not gr.is_point_solid(c): return c
	for r in range(1, 5): for x in range(-r, r + 1): for z in range(-r, r + 1): if gr.is_in_boundsv(c + Vector2i(x, z)) and not gr.is_point_solid(c + Vector2i(x, z)): return c + Vector2i(x, z)
	return c
func _guide(t: Thor, p: Vector3) -> Vector3:
	if not j.monde.plaf or j.monde.dessous: return p
	if gr == null: _grille()
	if n % 60 == 0 or chb != p: chb = p; ch = gr.get_point_path(_case(t.global_position), _case(p)); if ch.is_empty(): dire("!! aucun chemin vers %s depuis %s" % [p.round(), t.global_position.round()])
	var me := Vector2(t.global_position.x, t.global_position.z); var k := 0; var bd := 1e9
	for i in ch.size(): if me.distance_to(ch[i]) < bd: bd = me.distance_to(ch[i]); k = i
	if k + 2 >= ch.size(): return p
	var q := ch[k + 2]; return Vector3(q.x, j.monde.h(q.x, q.y), q.y)
func _aller(t: Thor) -> void:
	var b := {}; var bd := 1e9
	for id in j.marques:
		var q: Dictionary = j.marques[id]; if q.g != "obj" and not (q.g == "boss" and et.begins_with("boss_")): continue
		var d: float = t.global_position.distance_to(q.p); if d < bd: bd = d; b = q
	if b.is_empty():
		if j.vagues.size() > 0 and j.ennemis.size() > 0: _vers(t, j.ennemis[0].global_position)
		else: bloque += 0.1; if bloque > 25.0: dire("!! rien à faire : vagues %s ennemis %d camps %s" % [j.vagues.keys(), j.ennemis.size(), j.ennemis.map(func(e): return [e.genre, e.etat, e.camp, e.global_position.round()])]); bloque = 0.0
		return
	var p: Vector3 = b.p; var h := Vector2(p.x - t.global_position.x, p.z - t.global_position.z).length(); var gu := _guide(t, p); _vers(t, gu); var gro := j.monde.plaf and not j.monde.dessous
	if t.etat == Thor.SOL and (h > 45.0 and not gro or absf(p.y - t.global_position.y) > 6.0 and h > 6.0 and not gro or gro and gu.y - t.global_position.y > 2.5): t.voler(true)
	if t.etat == Thor.VOL:
		j.cam.tan_ = 0.0; t.sprint = h > 160.0; var av := t.av(); var haut := -1e9; if gro: t.sprint = false; t.stick *= 0.5
		for k in ([0.0, 3.0, 7.0] if gro else [0.0, 6.0, 12.0, 30.0, 60.0]): haut = maxf(haut, j.monde.hp(t.global_position + av * k))
		if t.global_position.y < (haut + (2.0 if gro else 12.0) if h > 26.0 or gro else p.y + 3.0) and h > 6.0: t.tenu["saut"] = true
		else: t.tenu.erase("saut")
		if h < 26.0 and not gro: t.tenu.erase("saut"); t.sprint = false; t.stick = Vector2(0, -clampf((h - 2.0) / 26.0, 0.0, 1.0))
		if h < 6.0 and t.global_position.y > p.y - 1.0: t.tenu.erase("saut"); t.voler(false)
	if bloque > 1.5: t.stick = Vector2(signf(sin(T * 0.7)), -0.6); if t.etat == Thor.VOL: t.tenu["saut"] = true
	if h < 3.0 and t.au_sol: t.stick = Vector2.ZERO; j.interagir()
	elif j.contexte.get("k", "") == "obj": j.interagir()
	if t.global_position.distance_to(pp) > 6.0: bloque = 0.0; pp = t.global_position
	else: bloque += 0.1
	if bloque > 8.0: dire("!! coincé à %s vers %s (%.0f m) état %d contexte %s" % [t.global_position.round(), p.round(), h, t.etat, j.contexte.get("t", "")]); bloque = 0.0; _app("saut")
	if n % 600 == 0: dire("  .. vers %s à %.1f m h %.1f, haut %.0f, contexte %s, stick %s v %s pause %s ts %.2f temps %s" % [b.g, t.global_position.distance_to(p), h, p.y, j.contexte, t.stick, t.velocity.round(), get_tree().paused, Engine.time_scale, t.temps_vol])
