extends Node
## Banc sans image : essai:banc <pouvoirs|gestes|ennemis|boss:nom>. Accéléré ; signale ce qui ne fait aucun effet.
var m: Node; var j: Jeu; var t: Thor
func att(x: float) -> void: await get_tree().create_timer(x).timeout
func _ready() -> void:
	var a := OS.get_cmdline_user_args(); m = load("res://main.tscn").instantiate(); add_child(m); Etat.place = -1; Etat.s = Etat.S0.duplicate(true); Etat.s.libre = true; Etat.s.formes = 6; Etat.s.etape = "libre"; Etat.s.chap = 6; Etat.r.dyn = false; Etat.r.qualite = 1; Etat.r.vib = 0.0; j = m.jeu; var carte := "monde"
	if a[1].begins_with("boss:"): carte = {"nidhogg": "racines", "imitateur": "vide", "regard": "sanctuaire"}.get(a[1].substr(5), "monde")
	await j.charger(carte); m.menu.charge = -1.0; m.hud.cache_ = false; t = j.thor
	if a[1].begins_with("boss:"): await boss(a[1].substr(5))
	else: t.global_position = Vector3(0, j.monde.h(0, 850), 850); j.cam.placer(); await att(0.3); await call(a[1])
	print("FIN ", a[1]); get_tree().quit()
func vider() -> void:
	for e in j.ennemis: e.queue_free()
	j.ennemis.clear(); j._jet.clear(); j._camps.clear(); j._camps["x"] = 1
func pouvoirs() -> void:
	for id in Pouvoirs.P:
		vider(); t.pv.tout_arreter(); t.vie = 9999; t.foudre = 999; t.pv.rech.clear(); t.inv = 99.0; var f: int = Pouvoirs.P[id][1]
		if t.etat == Thor.VOL: t.voler(false)
		t.relever(Vector3(0, j.monde.h(0, 850), 850), PI); t.forme_net(f); j.cam.lac = PI; j.cam.tan_ = -0.1; j.cam.placer(); await att(0.15); var v0 := 0.0
		for k in 4: var e := j.creer("draugr", t.global_position + Vector3(k * 1.6 - 2.4, 0, -6.0 - k), "", false); if e: v0 += e.vie; e.etat = Ennemi.TRAQUE
		await att(0.2); t.foudre = 999; var ok: bool = t.pv.lancer_id(id); await att(4.0); var v1 := 0.0; for e in j.ennemis: v1 += e.vie
		print("%-16s f%d lancé=%s dégâts=%d restants=%d état=%d" % [id, f, ok, v0 - v1, j.ennemis.size(), t.etat])
func gestes() -> void:
	vider(); for f in range(1, 7):
		t.transformer(f); await att(2.6); print("forme ", t.forme, " état ", t.etat)
		for q in [["leg"], ["leg", "leg", "leg", "lourd"], ["lourd", "lourd"], ["marteau", "marteau"], ["saut", "saut", "leg", "leg"], ["saut", "lourd"], ["esquive"], ["parade"], ["vol"], ["lourd"], ["ulti"]]:
			t.foudre = 100; for b in q: t.appui(b); await att(0.12); t.relache(b); await att(0.35)
			await att(0.8)
		print("  position ", t.global_position.snapped(Vector3.ONE * 0.1), " sol ", snappedf(j.monde.hp(t.global_position), 0.1), " état ", t.etat, " marteau ", t.mj.etat); if j.film.actif: j.film._saut = true
		await att(1.5); if j.film.actif: await att(20.0)
		if t.etat == Thor.VOL: t.voler(false); await att(1.0)
	var e := j.creer("draugr", t.global_position + Vector3(0, 0, -1.2), "", false); await att(0.2); t.saisir(e); await att(0.8); print("saisi ", t.saisi != null, " état ", t.etat); t.appui("vol"); await att(1.5); print("haut ", snappedf(t.global_position.y - j.monde.hp(t.global_position), 0.1)); t.appui("lourd"); await att(3.0); print("après chute état ", t.etat, " vie ennemi ", e.vie if is_instance_valid(e) else -1.0)
	e = j.creer("draugr", t.global_position + Vector3(0, 0, -1.4), "", false); await att(0.1); e.vie = 5.0; t.executer(e); await att(3.0); print("exécuté ", not is_instance_valid(e) or e.mort)
func ennemis() -> void:
	for g in Ennemi.T:
		vider(); t.forme_net(1); t.vie = 9999; t.relever(Vector3(0, j.monde.h(0, 850), 850), PI); t.vie = 9999.0; var e := j.creer(g, t.global_position + Vector3(0, 0, -9), "", true); var perdu := 0.0; for k in 36: t.vie = 9999.0; t.combat = maxf(t.combat, 1.0); await att(0.25); perdu += maxf(0.0, 9999.0 - t.vie)
		var et := e.etat if is_instance_valid(e) else -1; if is_instance_valid(e): e.degats(1e6, t.global_position, {})
		await att(2.0); print("%-12s a infligé %.0f en 9 s, état %d, mort=%s, reste %d" % [g, perdu, et, not is_instance_valid(e) or e.mort, j.ennemis.size()])
func boss(g: String) -> void:
	vider(); var id := ""; for q in j.pts: if j.pts[q].genre == "boss" and j.pts[q].boss == g: id = q
	var p := Jeu._p(j.pts[id]); t.relever(Vector3(p.x, j.monde.hp(p), p.z), PI); j.cam.placer(); await att(0.2); j.lancer_boss(id); await att(1.0); j.film._saut = true; await att(1.5); print("combat ", j.boss != null and j.boss.pret, " film ", j.film.actif); var b := j.boss; if b == null: return
	for ph in 3:
		t.vie = 99999.0; t.inv = 0.0; var vus := {}; for k in 60: await att(0.25); t.vie = maxf(t.vie, 5000.0); if is_instance_valid(b) and b.act.has("m"): vus[b.act.m] = 1
		if j.film.actif: j.film._saut = true; await att(4.0)
		print("phase ", b.phase, " motifs ", vus.keys(), " infligé ", roundi(99999.0 - t.vie), " vie ", snappedf(b.vie / b.vie_max, 0.01)); b.degats(b.vie_max * 0.36, t.global_position, {})
		if b.mort: break
	await att(0.5); if is_instance_valid(b) and not b.mort: b.final_ = false; b.degats(1e9, t.global_position, {"type": "fin"})
	await att(1.0); print("mort ", not is_instance_valid(b) or b.mort, " boss ", j.boss)
