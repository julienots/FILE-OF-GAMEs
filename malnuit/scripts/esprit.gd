class_name Esprit extends Node3D
## Le joueur : la Malnuit, sa caméra, son essence, ce qu'elle vise et ce qu'elle fait.
const PORTEE := 2.7
var monde: Node
var corps: Ombre
var cam: Camera3D
var lueur: OmniLight3D
var maison: Maison
var piece := -1
var essence := 100.0
var entree := Vector2.ZERO      # manette, y vers le bas
var montee := 0.0
var lacet := 0.0
var tangage := -0.16
var dist := 3.1
var cible = null                # Objet ou Habitant
var dort_cible: Habitant
var v := Vector3.ZERO
var recharge := {"apparition": 0.0, "murmure": 0.0, "fracas": 0.0, "hanter": 0.0}
var brule := 0.0                # 0..1, pour l'écran
var disperse := 0.0
var bloque := false
var secousse := 0.0
var _scan := 0.0
var _trou := 0.0
var _d := 3.1
var _dc := 3.1
var _pied := 0.0
var _bruit := 0.0
var _colere := 0.0
var _vue := 0.0                 # plan par les yeux de la victime
var _victime: Habitant
var _repos := 0.0
var _oeil := Transform3D.IDENTITY

func _ready() -> void:
	corps = Ombre.new()
	add_child(corps)
	cam = Camera3D.new()
	cam.fov = 62; cam.near = 0.06; cam.far = 190
	cam.top_level = true
	add_child(cam)
	cam.current = true
	lueur = OmniLight3D.new()
	lueur.light_color = Color("7f9fe0"); lueur.light_energy = 0.85; lueur.omni_range = 6.5; lueur.omni_attenuation = 1.0; lueur.light_specular = 0.15
	lueur.position = Vector3(0, 1.9, 0)
	add_child(lueur)

func maxi_() -> float: return 150.0 if Etat.a("ampleur") else 100.0
func portee() -> float: return PORTEE + (1.4 if Etat.a("main") else 0.0)
func coeur() -> Vector3: return global_position + Vector3.UP * 1.25

func placer(p: Vector3, l := 0.0) -> void:
	global_position = p; v = Vector3.ZERO
	lacet = l; rotation.y = l
	_situer()
	_camera(1.0)

func regarder(d: Vector2) -> void:
	var s: float = Etat.reglages["sensibilite"] * 0.0048
	lacet -= d.x * s
	tangage = clampf(tangage - d.y * s * (-1.0 if Etat.reglages["inverser"] else 1.0), -1.05, 0.55)

func _situer() -> void:
	var m := village().maison_de(global_position + Vector3.UP * 0.3)
	var p := m.piece_de(global_position + Vector3.UP * 0.3) if m else -1
	if m != maison or p != piece:
		if (m != null or maison != null) and monde.etat == "jeu":
			Son.joue("passe_mur", global_position + Vector3.UP, -5.0)
			Etat.vibrer(12)
			Fx.bouffee(monde, coeur(), Color(0.01, 0.012, 0.02, 0.4), 10, 0.8, 0.9, 0.7, true)
		maison = m; piece = p
		lueur.light_cull_mask = Maison.COUCHES[p] if m else 1

func village() -> Village: return monde.village

func _process(dt: float) -> void:
	if monde.etat != "jeu": return
	dt = minf(dt, 0.05)
	for k in recharge: recharge[k] = maxf(0.0, recharge[k] - dt)
	_colere = maxf(0.0, _colere - dt)
	corps.colere = lerpf(corps.colere, 1.0 if _colere > 0.0 else 0.0, 1.0 - exp(-(16.0 if _colere > 0.0 else 4.0) * dt))
	secousse = maxf(0.0, secousse - dt * 1.6)
	if disperse > 0.0:
		disperse -= dt
		corps.voile = clampf(corps.voile + dt * 1.6, 0.0, 1.0)
		if disperse <= 0.0: monde.revenir()
		_camera(dt)
		return
	corps.voile = move_toward(corps.voile, 0.0, dt * 0.9)
	# Déplacement : inertie douce, les murs ne comptent pas, seulement les étages et le bord du bois.
	var e := entree.limit_length() if not bloque else Vector2.ZERO
	var vm := (5.6 if Etat.a("courant") else 4.2) * (0.72 if maison else 1.0)
	var dir := Basis(Vector3.UP, lacet) * Vector3(e.x, 0, e.y)
	var but := dir * vm
	v.x = lerpf(v.x, but.x, 1.0 - exp(-5.0 * dt))
	v.z = lerpf(v.z, but.z, 1.0 - exp(-5.0 * dt))
	var y := global_position.y
	var vy := montee * 3.0
	if absf(montee) < 0.1:
		if maison:
			var sol: float = 0.0 if y < 1.7 else Maison.Y1
			vy = clampf((sol - y) * 5.0, -2.5, 2.5)
		else: vy = clampf((0.0 - y) * 0.9, -1.6, 1.6)
	v.y = lerpf(v.y, vy, 1.0 - exp(-7.0 * dt))
	var p := global_position + v * dt
	p.y = clampf(p.y, 0.0, 3.9 if maison else 6.5)
	p.x = clampf(p.x, -Village.BORD.x + 4, Village.BORD.x - 2)
	p.z = clampf(p.z, -Village.BORD.y + 6, Village.BORD.y - 6)
	global_position = p
	if e.length() > 0.08: rotation.y = lerp_angle(rotation.y, atan2(-dir.x, -dir.z), 1.0 - exp(-7.0 * dt))
	elif cible and is_instance_valid(cible):
		var q: Vector3 = (cible.point() if cible is Objet else cible.global_position) - p
		if Vector2(q.x, q.z).length() > 0.4: rotation.y = lerp_angle(rotation.y, atan2(-q.x, -q.z), 1.0 - exp(-3.0 * dt))
	corps.vitesse = v
	_situer()
	_essence(dt)
	_scan -= dt
	if _scan <= 0.0:
		_scan = 0.1
		_viser()
	_camera(dt)

func _essence(dt: float) -> void:
	var g := 0.0
	var resist := 0.5 if Etat.a("voile") else 1.0
	var b := 0.0
	if monde.phase == "jour" and maison == null: b = 9.0
	var a: Habitant = monde.abbe
	if a and a.voit(self): b = maxf(b, 17.0)
	b *= resist
	if b > 0.0: g = -b
	else:
		g = 4.5 if monde.phase == "nuit" else 2.8
		if maison and not maison.eclairee(piece) and monde.phase == "nuit": g += 3.0
		if maison == monde.village.repaire: g += 12.0
	essence = clampf(essence + g * dt, 0.0, maxi_())
	brule = move_toward(brule, clampf(b / 9.0, 0.0, 1.0), dt * 3.0)
	_bruit -= dt
	if b > 0.0 and _bruit <= 0.0:
		_bruit = 1.4
		Son.joue("brule", coeur(), -4.0)
		Etat.vibrer(30)
		Fx.bouffee(monde, coeur(), Color(0.9, 0.55, 0.25, 0.25), 8, 0.5, 0.8, 1.2)
	if essence <= 0.0 and disperse <= 0.0:
		disperse = 1.3
		cible = null
		Son.joue("coeur_noir", null, 0.0)
		Son.joue("howlscream", coeur(), -6.0, 1.3)
		Fx.bouffee(monde, coeur(), Color(0.01, 0.012, 0.02, 0.8), 34, 1.5, 1.8, 2.2, true)
		Etat.vibrer(200)

func gagner(n: float) -> void: essence = minf(maxi_(), essence + n)

func _viser() -> void:
	var o := coeur()
	var av := -(Basis(Vector3.UP, lacet)).z
	var meilleur = null
	var note := 1e9
	var r := portee()
	var candidats := []
	if maison:
		for ob in maison.objets:
			if ob.piece == piece or ob.genre == "porte": candidats.append(ob)
	else:
		candidats.append_array(monde.village.reverberes)
		var pm: Maison = monde.village.maison_proche(global_position)
		if pm:
			for po in pm.portes:
				if po.entree: candidats.append(po)
	for ob: Objet in candidats:
		if not ob.dispo(): continue
		var q := ob.point() - o
		var dd := q.length()
		if ob in monde.village.reverberes: dd = maxf(0.0, dd - 1.6)
		if dd > r: continue
		var c := q.normalized().dot(av)
		var n := dd * 0.8 - c * 1.5 - (0.8 if ob.aime != "" else 0.0) + (0.35 if ob.genre == "porte" else 0.0) - (0.5 if ob == cible else 0.0) - (0.2 if ob.genre in ["lampe", "feu"] else 0.0)
		if n < note: note = n; meilleur = ob
	dort_cible = null
	for h: Habitant in monde.habitants:
		if h.parti or h.maison == null: continue
		var q := h.buste() - o
		var dd := q.length()
		if h.ici != maison or (maison and h.piece != piece): continue
		if h.dort() and dd < r and not h.brise():
			var n := dd * 0.8 - q.normalized().dot(av) * 1.5 - 1.2
			if n < note: note = n; meilleur = h
		elif h.porte_flamme() and dd < 6.0:
			note = -5.0; meilleur = h
	if monde.noeud_visible and monde.noeud_visible.global_position.distance_to(o) < 2.4: meilleur = monde.noeud_visible
	if monde.rose_puits and monde.rose_puits.global_position.distance_to(global_position) < 3.4: meilleur = monde.rose_puits
	if meilleur != cible:
		if cible and is_instance_valid(cible) and cible is Objet: cible.cibler(false)
		cible = meilleur
		if cible is Objet: cible.cibler(true)
		corps.regard = cible if cible is Node3D else null

func verbe() -> String:
	if cible == null or not is_instance_valid(cible): return ""
	if cible is Objet: return cible.verbe()
	if cible is Habitant: return "Entrer dans le rêve" if cible.dort() else "Souffler sa lanterne"
	return "Dénouer" if cible == monde.noeud_visible else "Écouter Rose"

func nom_cible() -> String:
	if cible is Objet and cible.aime != "": return Donnees.personne(cible.aime)["aime_nom"].capitalize().substr(0, 1) + Donnees.personne(cible.aime)["aime_nom"].substr(1)
	if cible is Habitant: return cible.d["nom"]
	return ""

func cout(k: String) -> float:
	match k:
		"apparition": return 32.0
		"murmure": return 10.0
		"fracas": return 48.0
	if cible is Objet:
		if cible.genre in ["lampe", "feu"]: return 3.0
		return 11.0 if cible.taille.y > 1.2 else 6.0
	if cible is Habitant: return 0.0 if cible.dort() else 18.0
	return 0.0

func peut(k: String) -> bool:
	if disperse > 0.0 or bloque or recharge[k] > 0.0 or essence < cout(k): return false
	if k == "hanter": return cible != null and is_instance_valid(cible)
	return true

func agir(k: String) -> bool:
	if not peut(k):
		if disperse <= 0.0 and not bloque and essence < cout(k): monde.hud.manque(); Son.joue("bouton", null, -8.0, 0.6)
		return false
	match k:
		"hanter": return _hanter()
		"apparition":
			essence -= cout(k); recharge[k] = 5.0
			_colere = 1.5; secousse = 0.8
			Son.joue("apparition", coeur(), 4.0)
			Etat.vibrer(140)
			Etat.stats["apparitions"] += 1
			Fx.bouffee(monde, coeur(), Color(0.01, 0.012, 0.02, 0.7), 26, 1.3, 1.5, 1.8, true)
			for h in monde.habitants:
				if h.ici != maison or (maison and h.piece != piece) or h.parti: continue
				var d: float = h.global_position.distance_to(global_position)
				if d > 8.0: continue
				if h.dort():
					if d < 4.0: h.reveiller(global_position, maison, piece); h.peur = maxf(h.peur, 40.0)
					continue
				var f := (62.0 if Etat.a("visage") else 34.0) * (1.0 - d / 14.0)
				monde.compter(h, h.effrayer(f, "apparition", global_position))
				if h.etat == "hurle": voir_par(h)
				if h.etat in ["vaque", "regarde", "dehors", "veille", "va", "cherche"]:
					h.h.startle()
					h._ch.clear(); h._lacher()
					h._cap = atan2(-(global_position.x - h.global_position.x), -(global_position.z - h.global_position.z))
					h._attendre("regarde", 2.4)
					h.dire("peur")
			monde.bruit(global_position, 9.0, 10.0, "cri", maison, piece)
		"murmure":
			essence -= cout(k); recharge[k] = 2.6
			corps.agir("tendre")
			Son.joue("chuchote", coeur(), 3.0)
			var proche: Habitant = null
			var dd := 13.0
			for h in monde.habitants:
				if h.parti or h.brise(): continue
				var d: float = h.global_position.distance_to(global_position)
				if h.ici != maison: d += 6.0
				elif h.piece != piece: d += 2.5
				if d < dd: dd = d; proche = h
			if proche == null: return true
			if Etat.a("discorde") and not proche.dort() and not proche.dispute_faite and not proche.d.get("rose", false):
				for q in monde.habitants:
					if q != proche and q.ici == proche.ici and q.piece == proche.piece and q.eveille() and not q.brise() and not q.d.get("rose", false) and q.global_position.distance_to(proche.global_position) < 6.5 and not q.etat in ["hurle", "fuit"] and not proche.etat in ["hurle", "fuit"]:
						proche.se_disputer(q, true); q.se_disputer(proche, false)
						monde.gain(14, "Discorde")
						return true
			proche.appeler(global_position)
		"fracas":
			essence -= cout(k); recharge[k] = 9.0
			corps.agir("griffer"); secousse = 1.0; _colere = 0.6
			Son.joue("effroi", coeur(), 2.0)
			Etat.vibrer(220)
			var n := 0
			var l: Array = maison.objets.duplicate() if maison else []
			l.shuffle()
			for ob in l:
				if ob.piece != piece or not ob.dispo() or ob.aime != "" or n >= 7: continue
				n += 1
				Etat.stats["objets"] += 1
				var par := global_position
				get_tree().create_timer(n * 0.09).timeout.connect(func(): if is_instance_valid(ob) and ob.dispo(): ob.hanter(par))
			monde.bruit(global_position, 18.0, 58.0, "fracas", maison, piece)
	return true

func _hanter() -> bool:
	var c := cout("hanter")
	if cible is Objet:
		var ob: Objet = cible
		essence -= c; recharge["hanter"] = 0.45
		corps.agir("griffer" if ob.genre != "secouer" else "peser")
		ob.cibler(false)
		var r := ob.hanter(global_position)
		cible = null; _scan = 0.35
		Etat.stats["objets"] += 1
		Etat.vibrer(40)
		secousse = maxf(secousse, 0.25)
		var m: Maison = ob.maison
		monde.bruit(r["pos"], r["bruit"], r["peur"], r["type"], m, ob.piece if m else -1)
		if r["aime"] != "": monde.sur_aime(r["aime"], ob)
		return true
	if cible is Habitant:
		var h: Habitant = cible
		if h.dort(): monde.entrer_reve.call_deferred(h); recharge["hanter"] = 0.6; return true
		essence -= c; recharge["hanter"] = 0.8
		corps.agir("tendre")
		h.souffle = 13.0
		h.lum.visible = false
		Son.joue("souffle_flamme", h.tete(), 3.0)
		h._habitude.clear()
		monde.compter(h, h.effrayer(26.0, "lanterne", global_position))
		return true
	if cible == monde.noeud_visible: monde.denouer.call_deferred(); recharge["hanter"] = 0.6; return true
	monde.parler_rose.call_deferred(); recharge["hanter"] = 0.6
	return true

func voir_par(h: Habitant) -> void:
	## Un instant, on est à la place de celui qui regarde.
	if _repos > 0.0 or h.global_position.distance_to(global_position) > 6.0 or h.global_position.distance_to(global_position) < 1.0: return
	_repos = 18.0; _vue = 1.05; _victime = h
	var de := h.tete() + Vector3(0, 0.02, 0)
	var vers := global_position + Vector3(0, 1.95, 0)
	var d := vers - de
	d.y = 0
	if d.length() > 2.3: de = vers - d.normalized() * 2.3; de.y = h.tete().y
	_oeil = Transform3D(Basis.looking_at(vers - de), de)
	rotation.y = atan2(d.x, d.z)
	h.h.visible = false

func _camera(dt: float) -> void:
	_repos -= dt
	if _vue > 0.0:
		_vue -= dt
		var t := Time.get_ticks_msec() * 0.001
		var k := 1.05 - _vue
		cam.global_transform = _oeil * Transform3D(Basis.from_euler(Vector3(sin(t * 53) * 0.012, cos(t * 47) * 0.012, sin(t * 31) * 0.02)), Vector3(0, 0, -0.75 * k))
		cam.fov = 58.0 - 14.0 * k
		RenderingServer.global_shader_parameter_set("spectre", Vector4(0, -99, 0, 0))
		_tranche()
		if _vue <= 0.0 and is_instance_valid(_victime): _victime.h.visible = true
		return
	var pivot := global_position + Vector3(0, 1.72, 0)
	_d = lerpf(_d, (2.75 if maison else 3.7), 1.0 - exp(-3.0 * dt)) if dt < 1.0 else 3.2
	var b := Basis(Vector3.UP, lacet) * Basis(Vector3.RIGHT, tangage)
	var recul := _d
	if maison:
		# Sous le plafond de la pièce : on se rapproche plutôt que de le traverser.
		var q := maison.pieces[piece]
		var libre: float = maison.global_position.y + q["y"] + q["h"] - 0.16 - pivot.y - 0.14
		if b.z.y > 0.01: recul = clampf(libre / b.z.y, 1.15, _d)
		# Entre les murs aussi, tant qu'il reste un pas et demi de recul. Au-delà, le mur s'efface.
		var pl := maison.to_local(pivot + b * Vector3(0.62, 0.14, 0.0))
		var dl := maison.global_basis.inverse() * b.z
		var bx := [minf(maison.X(q["x0"]), maison.X(q["x1"])) + 0.22, maxf(maison.X(q["x0"]), maison.X(q["x1"])) - 0.22]
		for c in [[pl.x, dl.x, bx[0], bx[1]], [pl.z, dl.z, q["z0"] + 0.22, q["z1"] - 0.22]]:
			if absf(c[1]) > 0.02: recul = minf(recul, maxf(1.55, ((c[3] if c[1] > 0.0 else c[2]) - c[0]) / c[1]))
	_dc = lerpf(_dc, recul, 1.0 - exp(-10.0 * dt)) if dt < 1.0 else recul
	var o := pivot + b * Vector3(0.62, 0.14, _dc)
	o.y = maxf(o.y, 0.25)
	if secousse > 0.0:
		var t := Time.get_ticks_msec() * 0.001
		o += b * Vector3(sin(t * 61), cos(t * 73), 0) * 0.05 * secousse * secousse
	cam.global_transform = Transform3D(b, o)
	cam.near = 0.06
	if maison:
		# Ce qui traîne dehors, contre le mur, ne passe pas devant l'objectif.
		var q := maison.pieces[piece]
		var l := maison.to_local(o)
		var x0 := minf(maison.X(q["x0"]), maison.X(q["x1"]))
		var x1 := maxf(maison.X(q["x0"]), maison.X(q["x1"]))
		var dehors := maxf(maxf(x0 - l.x, l.x - x1), maxf(q["z0"] - l.z, l.z - q["z1"]))
		if dehors > 0.0: cam.near = clampf(dehors + 0.12, 0.06, 0.95)
	cam.fov = 62.0 + 5.0 * clampf(Vector2(v.x, v.z).length() / 6.0, 0, 1) + 7.0 * corps.colere
	var mur := 0.0
	if maison or village().maison_de(o) != null or village().maison_proche(global_position) != null: mur = 1.25
	_trou = lerpf(_trou, mur, 1.0 - exp(-8.0 * dt))
	var g := coeur()
	RenderingServer.global_shader_parameter_set("spectre", Vector4(g.x, g.y, g.z, _trou))
	_tranche()

func _tranche() -> void:
	if maison:
		var q := maison.pieces[piece]
		var haut_: float = q["h"] - (0.24 if cam.global_position.y > maison.global_position.y + q["y"] + q["h"] - 0.3 else 0.0)
		var c := maison.to_global(maison.V((q["x0"] + q["x1"]) / 2, q["y"] + haut_ / 2, (q["z0"] + q["z1"]) / 2))
		RenderingServer.global_shader_parameter_set("tranche_c", Vector4(c.x, c.y, c.z, maison.global_rotation.y))
		RenderingServer.global_shader_parameter_set("tranche_d", Vector4((q["x1"] - q["x0"]) / 2 - 0.01, haut_ / 2 - 0.01, (q["z1"] - q["z0"]) / 2 - 0.01, 1.0))
	else: RenderingServer.global_shader_parameter_set("tranche_d", Vector4(1, 1, 1, 0))
