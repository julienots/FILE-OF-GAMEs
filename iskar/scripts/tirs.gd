class_name Tirs extends Node3D
## Projectiles des deux camps. Les balles, obus et roquettes sont en métal : le bouclier les renvoie. Les lames de verre, non.
const G := {
	"balle": {"v": 95.0, "r": 0.5, "zone": 0.0, "metal": true}, "obus": {"v": 80.0, "r": 0.9, "zone": 6.0, "metal": true}, "roquette": {"v": 46.0, "r": 0.9, "zone": 5.0, "metal": true},
	"roche": {"v": 42.0, "r": 1.0, "zone": 5.0, "metal": false}, "orbe": {"v": 34.0, "r": 0.9, "zone": 0.0, "metal": false},
	"lame": {"v": 44.0, "r": 0.7, "zone": 0.0, "metal": false}, "eclat": {"v": 88.0, "r": 0.9, "zone": 0.0, "metal": true}}
var l := []
var _mm := {}
func _ready() -> void:
	for k in ["eclat", "lame"]:
		var o := Objets.foule("eclat" if k == "eclat" else "lameverre", [], [], 0, false); var m := o.multimesh; m.instance_count = 90; m.visible_instance_count = 0; o.custom_aabb = AABB(Vector3.ONE * -4000, Vector3.ONE * 8000)
		for i in 90: m.set_instance_custom_data(i, Color(0.5, 0.5, 0.5)); m.set_instance_color(i, Color.WHITE)
		add_child(o); _mm[k] = m
## camp 0 : Iskar ; camp 1 : ennemis.
func tirer(genre: String, pos: Vector3, dir: Vector3, deg: float, camp: int, vise = null, auteur = null) -> void:
	if l.size() > 160: return
	l.append({"g": genre, "p": pos, "v": dir.normalized() * G[genre]["v"] * (1.0 if camp == 0 else 0.8), "deg": deg, "camp": camp, "t": 0.0, "vise": vise, "auteur": auteur, "tour": randf() * TAU})
func _physics_process(dt: float) -> void:
	var j := Jeu.moi; if j == null or j.joueur == null: return
	var jo := j.joueur; var es := get_world_3d().direct_space_state; var garde := []; var cj := jo.centre()
	for t in l:
		t["t"] += dt; var inf: Dictionary = G[t["g"]]; var p: Vector3 = t["p"]; var v: Vector3 = t["v"]; var fini := false; var touche = null
		if t["camp"] == 0 and is_instance_valid(t["vise"]) and t["vise"].vivant:
			var d: Vector3 = (t["vise"].centre() - p); if d.dot(v) > 0: v = v.lerp(d.normalized() * v.length(), minf(1, dt * 9.0)).normalized() * v.length(); t["v"] = v
		elif t["g"] in ["roquette", "orbe"] and t["camp"] == 1 and t["t"] < 1.6: v = v.lerp((cj - p).normalized() * v.length(), dt * 1.5).normalized() * v.length(); t["v"] = v
		var q := p + v * dt; var seg := v * dt; var L2 := seg.length_squared()
		if t["camp"] == 1:
			var k := clampf((cj - p).dot(seg) / L2, 0, 1); var dm := (p + seg * k).distance_to(cj)
			if jo.bouclier > 0.5 and dm < 3.0 and inf["metal"]:
				t["camp"] = 0; var a = t["auteur"]; t["vise"] = a if is_instance_valid(a) else null; t["deg"] *= 1.6 + 0.12 * Etat.niveau; t["v"] = ((a.centre() - p).normalized() if t["vise"] else -v.normalized()) * v.length() * 1.15; t["p"] = p; t["t"] = 0.0
				Son.la("ricochet", p, -4); FX.gerbe("etincelles", p, 0.5); jo.bouclier_choc(p); garde.append(t); continue
			if jo.tempete > 0 and dm < 9.0 and inf["metal"]: FX.gerbe("etincelles", p, 0.4); continue
			if dm < 0.75 + inf["r"] * 0.4: jo.blesser(t["deg"] * (0.5 if jo.bouclier > 0.5 else 1.0), v.normalized()); fini = true; q = p + seg * k
		else:
			for c in j.cibles:
				if not is_instance_valid(c) or not c.vivant: continue
				var cc: Vector3 = c.centre(); var k := clampf((cc - p).dot(seg) / L2, 0, 1)
				if (p + seg * k).distance_to(cc) < c.rayon + inf["r"]: touche = c; q = p + seg * k; fini = true; break
			if touche: touche.blesser(t["deg"], v.normalized(), "eclat"); FX.gerbe("etincelles", q, 0.55); Son.la("eclat", q, -5)
		if not fini:
			var r := PhysicsRayQueryParameters3D.create(p, q, 1); var h := es.intersect_ray(r)
			if h:
				q = h["position"]; fini = true; FX.gerbe("etincelles", q, 0.35)
				if h["collider"].has_meta("bat") and t["camp"] == 0: j.monde.frapper(h["collider"].get_meta("bat"), t["deg"] * 0.12)
				if t["g"] != "balle" and inf["zone"] == 0: Son.la("ricochet" if inf["metal"] else "verre", q, -9)
				elif h["collider"].has_method("blesser"): h["collider"].blesser(t["deg"], v.normalized(), "eclat")
		if fini and inf["zone"] > 0: FX.explosion(q, inf["zone"]); j.zone(q, inf["zone"], t["deg"], t["camp"])
		if fini or t["t"] > 3.2: continue
		match t["g"]:
			"balle": FX.trait_(p, q + v * 0.012, Color(1.0, 0.72, 0.35) if t["camp"] == 1 else Color(1, 0.5, 0.2), 0.05, 0.05)
			"obus": FX.trait_(p - v * 0.03, q, Color(1.0, 0.5, 0.2), 0.16, 0.14)
			"roquette":
				FX.trait_(p - v * 0.01, q, Color(1.0, 0.6, 0.25), 0.14, 0.35)
				if randf() < 0.12: FX.gerbe("poussiere", q, 0.3)
			"eclat": FX.trait_(p - v * 0.02, q, Color(1.0, 0.45, 0.15), 0.05, 0.09)
			"roche": FX.trait_(p - v * 0.02, q, Color(0.55, 0.42, 0.3), 0.55, 0.16)
			"orbe": FX.trait_(p - v * 0.05, q, Color(1.0, 0.86, 0.5), 0.32, 0.10); if randf() < 0.08: FX.gerbe("lumiere", q, 0.35, Color(1, 0.86, 0.5))
			"lame": FX.trait_(p - v * 0.03, q, Color(0.5, 0.95, 0.9), 0.06, 0.12)
		t["p"] = q; garde.append(t)
	l = garde; var n := {"eclat": 0, "lame": 0}
	for t in l:
		if t["g"] in n and n[t["g"]] < 90: var b := Basis.looking_at(t["v"].normalized(), Vector3.UP if absf(t["v"].normalized().y) < 0.95 else Vector3.RIGHT) * Basis(Vector3.FORWARD, t["tour"] + t["t"] * 9.0); _mm[t["g"]].set_instance_transform(n[t["g"]], Transform3D(b.scaled(Vector3.ONE * 1.5), t["p"])); n[t["g"]] += 1
	for k in n: _mm[k].visible_instance_count = n[k]
