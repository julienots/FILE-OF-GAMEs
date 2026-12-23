extends Node3D
## Corps d'une volaille (poule, poussin ou monstre), animé entièrement par le code.
## Réglages avant add_child : modele, robe, propre. En jeu : vitesse (m/s vers -Z local), etat, regard, sol, ouvre, gueule.
## La tête reste fixe dans l'espace puis se projette en avant ; les pattes sont posées au sol par cinématique inverse.
signal pas(cote: int)                 # une patte se pose
signal bec                            # le bec touche le sol
signal battement                      # en vol, les ailes s’abaissent
signal griffe                         # coup de patte en arrière
const M = preload("res://scripts/matieres.gd")
const ETATS := ["auto", "picore", "gratte", "couve", "dort", "poussiere", "vol", "toilette", "alerte", "chante", "peur", "porte", "mort", "boit"]
var modele := "poule"
var robe := "rousse"
var propre := false
var vitesse := 0.0
var virage := 0.0
var etat := "auto":
	set(v):
		if v != etat: etat = v; _te = 0.0; _coup = false
var regard = null                     # Vector3 du monde, ou null : la tête choisit seule
var sol: Callable                     # func(x, z) -> hauteur ; par défaut le plan du corps
var en_air := 0.0                     # 0 au sol, 1 pattes pendantes
var bat := 0.0                        # 0 ailes repliées, 1 ailes ouvertes qui battent
var ouvre := 0.0                      # bec
var gueule := 0.0                     # 0 cachée, 1 surgie
var gueule_ouvre := 1.0               # écartement des mâchoires
var plane := 0.0                      # en vol : 0 elle bat, 1 ailes tendues, elle glisse
var envergure := 1.0                  # ailes du monstre : plus grandes que celles d’une poule
var lourd := 1.0                      # cadence des battements : 1 poule, .2 géante
var pique := 0.0                      # en vol : -1 elle monte, 1 elle plonge
var fixe := false                     # vrai : _process ne fait rien, appeler anime(dt)
var sk: Skeleton3D
var mats: Array = []
var ech := 1.0                        # taille du squelette par rapport à la poule adulte
var _b := {}
var _r := {}
var _t := 0.0
var _te := 0.0
var _ph := 0.0
var _coup := false
var _wt := 0.0; var _wn := 0.0; var _pl := 0.0
var _due := 0.0
var _hasard := RandomNumberGenerator.new()
# Paramètres de pose lissés
var _y := 0.0; var _tang := 0.0; var _roul := 0.0; var _lac := 0.0; var _gonfle := 0.0
var _tete := Vector3.ZERO; var _tp := 0.0; var _ty := 0.0; var _tr := 0.0
var _v := 0.0; var _air := 0.0; var _bat := 0.0; var _q := 0.0; var _cligne := 0.0; var _pro := 3.0
var _sacc := Vector2.ZERO; var _sac_c := Vector2.ZERO; var _sac_t := 0.0
var _crie := 0.0
var _g: Node3D; var _gs: Skeleton3D
var _pose := {"d": true, "g": true}
var _pres: MeshInstance3D; var _loin: MeshInstance3D; var _ombre: MeshInstance3D
## Distance (m) où l’on passe au modèle allégé ; réglée par la qualité.
static var portee := 5.0
static var _n := 0

func _ready() -> void:
	_n += 1; _hasard.seed = _n * 977 + 5; _t = _hasard.randf() * 30.0; _ph = _hasard.randf()
	var s: Node3D = load("res://modeles/%s.glb" % modele).instantiate(); add_child(s)
	sk = s.find_children("*", "Skeleton3D", true, false)[0]
	for i in sk.get_bone_count(): _b[sk.get_bone_name(i)] = i; _r[sk.get_bone_name(i)] = sk.get_bone_global_rest(i).origin
	ech = _r["corps"].y / .215
	mats = M.habille(s, robe, propre)
	_pres = s.find_child("pres", true, false); _loin = s.find_child("loin", true, false)
	for m in [_pres, _loin]: m.extra_cull_margin = .5
	# L'ombre vient du modèle allégé : la même silhouette pour cinq fois moins de triangles.
	_ombre = _loin.duplicate(); _loin.get_parent().add_child(_ombre); _ombre.name = "ombre"; _ombre.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY; _pres.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _loin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _ombre.visibility_range_end = 26.0 * maxf(ech, .4)
	if propre: _loin.visible = false
	else:
		_pres.visibility_range_end = portee * maxf(ech, .5); _loin.visibility_range_begin = portee * maxf(ech, .5); _loin.visibility_range_end = 70.0 * maxf(ech, .4)
	_y = _r["corps"].y; _tete = _r["tete"]
	anime(.02)

## Change la distance du modèle allégé (réglage de qualité).
func regle_portee() -> void:
	if propre or _pres == null: return
	_pres.visibility_range_end = portee * maxf(ech, .5); _loin.visibility_range_begin = portee * maxf(ech, .5)

func _process(dt: float) -> void:
	if fixe or not is_visible_in_tree(): return
	_due += dt
	if not propre:
		var cam := get_viewport().get_camera_3d()
		if cam:
			var d := cam.global_position.distance_to(global_position)
			if d > 1.5 and not cam.is_position_in_frustum(global_position + Vector3.UP * .2 * ech): return
			if _due < (0.0 if d < 8.0 else (.04 if d < 18.0 else .1)): return
	anime(minf(_due, .1)); _due = 0.0

## Ouvre le bec un moment (cri, gloussement).
func crie(duree := .25) -> void: _crie = maxf(_crie, duree)

func tete_monde() -> Vector3: return sk.global_transform * sk.get_bone_global_pose(_b["tete"]).origin
func oeil() -> Transform3D: return sk.global_transform * sk.get_bone_global_pose(_b["tete"])
func bec_monde() -> Vector3: return sk.global_transform * (sk.get_bone_global_pose(_b["tete"]) * (Vector3(0, -.004, -.055) * ech))

func _l(a: float, b: float, v: float, dt: float) -> float: return lerpf(a, b, 1.0 - exp(-v * dt))
func _h(p: Vector3) -> float:
	if not sol.is_valid(): return 0.0
	var w := global_transform * p
	return (sol.call(w.x, w.z) - global_position.y) / maxf(global_basis.get_scale().y, .01)
func _rot(nom: String, q: Quaternion) -> void: sk.set_bone_pose_rotation(_b[nom], q)

func anime(dt: float) -> void:
	_t += dt; _te += dt; _crie = maxf(0.0, _crie - dt)
	var e := ech; var R := _r
	var va := absf(vitesse) / e
	_v = _l(_v, va, 14.0, dt); _air = _l(_air, en_air, 14.0, dt); _bat = move_toward(_bat, bat if etat != "vol" else 1.0, dt * 9.0)
	# --- Cibles de pose selon l'état (unités : poule adulte, puis fois e)
	var y := .215; var tang := 0.0; var roul := 0.0; var lac := 0.0; var gonfle := .05; var tete := Vector3(0, .392, -.146); var tp := 0.0; var ty := 0.0; var tr := 0.0; var vl := 10.0; var cl := 0.0; var bo := ouvre; var tarse_plus := 0.0; var gd := Vector3.ZERO; var vif := 16.0
	var marche := clampf(_v / .12, 0.0, 1.0); var course := smoothstep(.9, 1.7, _v)
	_saccade(dt)
	var et := etat
	if et == "auto" and _v > .06: et = "marche"
	match et:
		"marche":
			tang = -.05 * marche - .16 * course; tete += Vector3(0, .008 - .055 * course, -.012 - .055 * course); ty = _sac_c.x * .35 * (1.0 - course); tp = _sac_c.y * .3
		"auto":
			tete += Vector3(_sac_c.x * -.012, .010 * _sac_c.y, 0); ty = _sac_c.x; tp = _sac_c.y * .5; tr = _sac_c.x * .12; y += .0012 * sin(_t * 2.1)
		"alerte":
			tang = .16; tete = Vector3(-_sac_c.x * .01, .432, -.118); ty = _sac_c.x * 1.2; gonfle = -.02; vif = 26.0
		"picore", "boit":
			var c := fmod(_te, .62 if et == "picore" else 1.9); var n := int(_te / .62)
			var bas: float
			if et == "picore": bas = _pic(c, .0, .16) * .85 + .15 if n % 4 != 3 else .2
			else: bas = smoothstep(0.0, .3, c) * (1.0 - smoothstep(.75, 1.05, c)); tp += .75 * smoothstep(1.05, 1.3, c) * (1.0 - smoothstep(1.6, 1.85, c))
			var k := smoothstep(0.0, .25, _te); tang = lerpf(-.30, -.78, bas) * k; y = .215 - .022 * bas * k
			var hs := _h(Vector3(0, 0, -.24 * e)) / e
			tete = tete.lerp(Vector3(.012 * sin(n * 2.4), lerpf(.17, .052 + hs, bas), lerpf(-.225, -.232, bas)), k); tp += lerpf(-.5, -1.12, bas) * k; vif = 42.0; ty = .25 * sin(n * 1.7) * (1.0 - bas)
			if bas > .97 and not _coup: _coup = true; bec.emit()
			if bas < .5: _coup = false
			bo = maxf(bo, .35 * bas) if et == "picore" else .2
		"gratte":
			var c := fmod(_te, 1.7); tang = -.34; y = .205 + .006 * sin(_te * 22.0) * float(c < 1.0); roul = .10 * (1.0 if c < .5 else -1.0) * float(c < 1.0); tete = Vector3(0, .30 if c < 1.05 else .20, -.205 if c < 1.05 else -.215); tp = -.75; ty = .3 * sin(_te * 3.0)
			gd = Vector3(c, 1, 0)
		"couve", "dort":
			y = .100; tang = .02; gonfle = .55 if et == "couve" else .75; vl = 4.0
			if et == "couve": tete = Vector3(-_sac_c.x * .01, .262, -.128); ty = _sac_c.x; tp = _sac_c.y * .4
			else: tete = Vector3(.052, .198 + .003 * sin(_t * 1.6), -.030); ty = -2.45; tp = -.45; cl = 1.0; vif = 3.0
			y += .002 * sin(_t * 1.6)
		"poussiere":
			var s := sin(_te * 1.1); y = .085 + .008 * sin(_te * 17.0); roul = .55 * s + .10 * sin(_te * 15.0); tang = .05 * sin(_te * 9.0); lac = .16 * sin(_te * 2.3); gonfle = 1.4; tete = Vector3(-.05 * s, .16 + .02 * sin(_te * 7.0), -.150); tr = -.5 * s; ty = .5 * sin(_te * 2.9); cl = .55 + .45 * sin(_te * .9); vl = 6.0
		"toilette":
			var k := int(_te / 2.6) % 3; var f := sin(_te * 24.0) * .006
			tete = [Vector3(.066, .272 + f, -.030), Vector3(.02, .262 + f, -.150), Vector3(-.070, .270, .005 + f)][k]; ty = [-2.3, -.5, 2.5][k]; tp = [-.7, -1.35, -.75][k]; tang = .05; gonfle = .35; vif = 9.0; cl = .3
		"chante":
			var k := .5 + .5 * sin(_te * 9.0); tete = Vector3(0, .418 + .008 * k, -.145 - .012 * k); tp = .22; tang = .08; bo = maxf(bo, .35 + .65 * k); vif = 24.0
		"peur":
			y = .150; tang = -.12; tete = Vector3(0, .235, -.165); ty = _sac_c.x * .6; gonfle = -.05
		"vol":
			tang = -.30 - .34 * pique + .05 * sin(_wt) * (1.0 - plane); tete = Vector3(0, .315 - .05 * pique, -.235); y = .215 + .022 * sin(_wt - .7) * (1.0 - plane); roul = virage * -.32; vl = 6.0
		"porte":
			tete = Vector3(.05 * sin(_te * 5.0), .30 + .02 * sin(_te * 6.0), -.155); roul = .3 * sin(_te * 4.1); lac = .25 * sin(_te * 5.3); bo = maxf(bo, .5 + .5 * sin(_te * 11.0)); vif = 20.0; tr = .4 * sin(_te * 6.0)
		"mort":
			y = .070; roul = 1.45; tete = Vector3(.06, .07, -.150); tr = .9; cl = 1.0; vl = 7.0; vif = 7.0
	tete += Vector3(0, 0, -.05) * gueule; tang -= .10 * gueule
	if regard != null and et in ["auto", "marche", "alerte", "couve", "vol"]:
		var p: Vector3 = sk.global_transform.affine_inverse() * (regard as Vector3); var d := p / e - tete; var a := atan2(-d.x, -d.z)
		ty = clampf(a, -1.9, 1.9) + _sac_c.x * .12; tp = clampf(atan2(d.y, Vector2(d.x, d.z).length()), -1.0, .7)
	# --- Lissage
	_y = _l(_y, y * e, vl, dt); _tang = _l(_tang, tang, vl, dt); _roul = _l(_roul, roul + clampf(virage, -3, 3) * -.05 * marche, vl * 1.2, dt); _lac = _l(_lac, lac, vl, dt); _gonfle = _l(_gonfle, gonfle, 5.0, dt)
	_tete = _tete.lerp(tete * e, 1.0 - exp(-vif * dt)); _tp = _l(_tp, tp, vif, dt); _ty = _l(_ty, ty, vif, dt); _tr = _l(_tr, tr, vif, dt)
	# --- Allure
	var foulee := (.13 + .30 * _v - .035 * _v * _v if _v < 3.0 else .72 + .1 * (_v - 3.0)); var appui := lerpf(.64, .40, course)
	var au_sol := (1.0 - _air) * (1.0 if not et in ["vol", "porte", "mort"] else 0.0)
	var ph0 := _ph; _ph += _v * dt / maxf(foulee, .05) * signf(vitesse if vitesse != 0.0 else 1.0)
	if marche < .5 and _v < .05: _ph = lerpf(_ph, roundf(_ph * 2.0) * .5, minf(1.0, dt * 6.0))
	var saut := absf(sin(TAU * _ph)) ; var dy := (.006 * (saut - .5) * marche * (1.0 - course) + .020 * course * absf(sin(TAU * _ph + .6))) * e
	var bal := sin(TAU * _ph) * marche
	# Tang positif = se redresse. Corps.
	var pente := 0.0
	if sol.is_valid() and au_sol > .5: pente = clampf((_h(Vector3(0, 0, -.1 * e)) - _h(Vector3(0, 0, .1 * e))) / (.2 * e), -.7, .7)
	var qc := Quaternion(Vector3.UP, _lac + .05 * bal) * Quaternion(Vector3.RIGHT, _tang + pente * .5) * Quaternion(Vector3.BACK, _roul - .045 * bal)
	var pc := Vector3(.007 * e * -bal, _y + dy + (_h(Vector3.ZERO) if au_sol > .5 else 0.0) * .8, R["corps"].z)
	sk.set_bone_pose_position(_b["corps"], pc - R["racine"]); _rot("corps", qc)
	var Tc := Transform3D(Basis(qc), pc)
	# --- Pattes
	for c: String in ["d", "g"]:
		var x := 1.0 if c == "d" else -1.0; var f := fposmod(_ph + (0.0 if c == "d" else .5), 1.0); var A := foulee * appui * .5 * e
		var hanche: Vector3 = Tc * (R["cuisse_" + c] - R["corps"]); var pied: Vector3 = R["pied_" + c]; var th := .40; var doigts := 0.0; var leve := 0.0
		if f < appui: var u := f / appui; pied.z += lerpf(-A, A, u) * marche; th = lerpf(.18, .95, u * u); doigts = -.45 * smoothstep(.82, 1.0, u)
		else: var u := (f - appui) / (1.0 - appui); var s := u * u * (3.0 - 2.0 * u); pied.z += lerpf(A, -A, s) * marche; leve = sin(PI * u) * (.030 + .035 * course) * e; th = lerpf(.95, 1.35, sin(PI * minf(u * 1.4, 1.0))) if u < .7 else lerpf(1.1, .18, (u - .7) / .3); doigts = -1.15 * sin(PI * clampf(u * 1.15, 0, 1))
		th = lerpf(.40, th, marche); doigts *= marche; leve *= marche
		pied.x += (-.010 * e * x) * marche
		if gd.y > 0.0 and gd.x < 1.0:   # gratter : deux coups par patte
			var k := fmod(gd.x, .5) / .5; var mien: bool = (c == "d") == (gd.x < .5); if mien: var w := fmod(k * 2.0, 1.0); pied.z += lerpf(-.075, .085, smoothstep(.25, .75, w)) * e * (1.0 if w < .8 else 1.0 - (w - .8) * 5.0); leve = (.045 * sin(PI * clampf(w / .3, 0, 1)) + .03 * smoothstep(.75, .95, w)) * e; doigts = -.3 + .8 * smoothstep(.3, .7, w); th = lerpf(.1, 1.2, smoothstep(.2, .8, w))
			if mien and k > .5 != _coup and k > .02: _coup = k > .5; griffe.emit()
		var h := _h(Vector3(pied.x, 0, pied.z)) if au_sol > .5 else 0.0
		pied.y += h + leve
		if au_sol < 1.0:
			var pend: Vector3 = hanche + Vector3(.004 * x, -.128 - .012 * sin(_t * 9.0 + x), .105 if et == "vol" else .030) * e; if et == "vol": pend.y += .035 * e
			if et == "porte": pend += Vector3(0, .02 * sin(_te * 13.0 + x), .04 * sin(_te * 13.0 + x)) * e
			if et == "mort": pend = hanche + Vector3(-.03, -.03 + .02 * x, .10) * e
			pied = pied.lerp(pend, 1.0 - au_sol); th = lerpf(th, 1.0, 1.0 - au_sol); doigts = lerpf(doigts, -.9, 1.0 - au_sol)
		if _y < .15 * e: th = lerpf(1.45, th, clampf((_y / e - .09) / .06, 0, 1))
		_patte(c, Tc, hanche, pied, th, doigts, h, dt, au_sol)
		var pose: bool = f < appui and marche > .3 and au_sol > .5
		if pose and not _pose[c]: pas.emit(0 if c == "d" else 1)
		_pose[c] = pose or marche < .3
	# --- Cou et tête
	var hs2 := fposmod(_ph * 2.0 + .15, 1.0); var hold := .58; var Ah := foulee * .5 * hold * .5 * e * (1.0 - course * .75) * marche * (1.0 if et == "marche" else 0.0)
	var dz := lerpf(-Ah, Ah, hs2 / hold) if hs2 < hold else lerpf(Ah, -Ah, smoothstep(0.0, 1.0, (hs2 - hold) / (1.0 - hold)))
	var ct := _tete + Vector3(0, (pc.y - _y) * .35 - dy * .5, dz)
	if et in ["porte", "mort", "vol"]: ct = Tc * (ct - R["corps"])
	var racine_cou: Vector3 = Tc * (R["cou1"] - R["corps"]); var P := [racine_cou, Tc * (R["cou2"] - R["corps"]), Tc * (R["cou3"] - R["corps"]), ct]
	var L := [R["cou1"].distance_to(R["cou2"]), R["cou2"].distance_to(R["cou3"]), R["cou3"].distance_to(R["tete"])]; var tot: float = L[0] + L[1] + L[2]
	var etire := maxf(1.0, racine_cou.distance_to(ct) / (tot * .995)); if etire > 1.0: ct = racine_cou + (ct - racine_cou) / etire * minf(etire, 1.12)
	# Le cou garde un S : on part d'une courbe avant de fermer la chaîne.
	P[3] = ct; P[1] = racine_cou.lerp(ct, .30) + Tc.basis * Vector3(0, .012, -.020) * e; P[2] = racine_cou.lerp(ct, .66) + Tc.basis * Vector3(0, .008, .010) * e
	var al := minf(etire, 1.12)
	for it in 5:
		P[3] = ct; P[2] = P[3] + (P[2] - P[3]).normalized() * L[2] * al; P[1] = P[2] + (P[1] - P[2]).normalized() * L[1] * al
		P[1] = racine_cou + (P[1] - racine_cou).normalized() * L[0] * al; P[2] = P[1] + (P[2] - P[1]).normalized() * L[1] * al; P[3] = P[2] + (P[3] - P[2]).normalized() * L[2] * al
	var gp := qc; var noms := ["cou1", "cou2", "cou3"]; var suiv := ["cou2", "cou3", "tete"]; var dos := Quaternion(Vector3.UP, clampf(_ty, -1.4, 1.4))
	for i in 3:
		var d0: Vector3 = (R[suiv[i]] - R[noms[i]]).normalized(); var tw := Quaternion.IDENTITY.slerp(dos, [.1, .3, .6][i]); var d1: Vector3 = (P[i + 1] - P[i]).normalized()
		var g := (Quaternion(tw * d0, d1) if (tw * d0).dot(d1) > -.999 else Quaternion.IDENTITY) * tw
		_rot(noms[i], gp.inverse() * g); sk.set_bone_pose_position(_b[noms[i]], R["cou1"] - R["corps"] if i == 0 else (R[noms[i]] - R[noms[i - 1]]) * al); gp = g
	sk.set_bone_pose_position(_b["tete"], (R["tete"] - R["cou3"]) * al)
	var qt := Quaternion(Vector3.UP, _ty) * Quaternion(Vector3.RIGHT, _tp + gueule * .75) * Quaternion(Vector3.BACK, _tr)
	if et in ["porte", "mort"]: qt = qc * qt
	_rot("tete", gp.inverse() * qt)
	var cr := (.55 + .45 * sin(_t * 26.0)) * smoothstep(0.0, .08, _crie)
	_rot("bec", Quaternion(Vector3.RIGHT, -.50 * clampf(maxf(bo, cr) + gueule, 0, 1.6)))
	# --- Queue et ailes
	_q = _l(_q, -.10 * bal + _tang * -.35 + (.25 if et in ["alerte", "chante"] else 0.0) - .35 * float(et in ["couve", "dort", "peur"]), 7.0, dt)
	_rot("queue", Quaternion(Vector3.RIGHT, _q * -1.0) * Quaternion(Vector3.UP, .06 * sin(_t * 1.3)))
	var vo := smoothstep(.0, .5, _bat); var am := .95; var gl := 0.0
	if et == "vol": _pl = _l(_pl, plane, 5.0, dt); gl = _pl; am = lerpf(.86, .035, gl)
	_wt += dt * lerpf(34.0 if et != "vol" else 17.0, 2.2, gl) * lourd; var w := sin(_wt); var w2 := sin(_wt - .9)
	if et == "vol" and gl < .6 and floorf((_wt - PI * .5) / TAU) != _wn: _wn = floorf((_wt - PI * .5) / TAU); battement.emit()
	for c: String in ["d", "g"]:
		var x := 1.0 if c == "d" else -1.0
		sk.set_bone_pose_scale(_b["aile_" + c], Vector3.ONE * maxf(1.0 - vo * 1.15, .001)); sk.set_bone_pose_scale(_b["bras_" + c], Vector3.ONE * maxf(vo * envergure, .001))
		var ecart := 0.0
		if et == "poussiere": ecart = .35 + .30 * sin(_te * 15.0 + x)
		elif et == "porte": ecart = .3
		_rot("aile_" + c, Quaternion(Vector3.BACK, x * (ecart + .03 * bal * x)) * Quaternion(Vector3.UP, -x * ecart * .5))
		_rot("bras_" + c, Quaternion(Vector3.BACK, x * (.18 - .06 * gl + am * w * vo)) * Quaternion(Vector3.RIGHT, -.35 * cos(_wt) * vo * (1.0 - gl) - .06 * gl))
		_rot("coude_" + c, Quaternion(Vector3.BACK, x * ((.25 * w2 - .10) * (1.0 - gl) - .05 * gl)) * Quaternion(Vector3.UP, x * .35 * maxf(0.0, w2) * (1.0 - gl))); _rot("main_" + c, Quaternion(Vector3.BACK, x * (.42 * sin(_wt - 1.6) * (1.0 - gl) + .10 * gl)) * Quaternion(Vector3.UP, -x * .55 * maxf(0.0, w2) * (1.0 - gl)))
	# --- Yeux et plumes
	_pro -= dt; if _pro < -.10: _pro = _hasard.randf_range(1.2, 4.5)
	_cligne = _l(_cligne, maxf(cl, 1.0 if _pro < 0.0 else 0.0), 30.0, dt)
	if propre:
		mats[1].set_shader_parameter("cligne", _cligne); mats[0].set_shader_parameter("gonfle", (_gonfle + gueule * 1.6) * e)
	_gueule(dt, qt)

func _pic(c: float, a: float, b: float) -> float: return smoothstep(a, b * .75, c) * (1.0 - smoothstep(b, b + .22, c))

func _saccade(dt: float) -> void:
	_sac_t -= dt
	if _sac_t < 0.0:
		_sac_t = _hasard.randf_range(.25, 1.5) if etat != "alerte" else _hasard.randf_range(.18, .6)
		_sacc = Vector2(_hasard.randf_range(-1.0, 1.0), _hasard.randf_range(-.6, .5)) if _hasard.randf() < .75 else Vector2(_hasard.randf_range(-.2, .2), 0)
	_sac_c = _sac_c.move_toward(_sacc, dt * 11.0)

func _patte(c: String, Tc: Transform3D, hanche: Vector3, pied: Vector3, th: float, doigts: float, _hs: float, _dt: float, au_sol: float) -> void:
	var R := _r; var a: Vector3 = R["cuisse_" + c]; var b: Vector3 = R["jambe_" + c]; var t: Vector3 = R["tarse_" + c]; var p: Vector3 = R["pied_" + c]
	var l1 := a.distance_to(b); var l2 := b.distance_to(t); var l3 := t.distance_to(p)
	var jarret := pied + Vector3((hanche.x - pied.x) * .25, cos(th), sin(th)).normalized() * l3
	var d := jarret - hanche; var D := d.length(); var mx := (l1 + l2) * .985
	if D > mx:   # trop loin : le jarret remonte, la patte s'étire vers le pied
		jarret = hanche + d / D * mx; var r := pied - jarret; if r.length() > l3 and au_sol < .5: pied = jarret + r.normalized() * l3
		elif r.length() > l3 * 1.02: jarret = pied - r.normalized() * l3
		d = jarret - hanche; D = d.length()
	D = clampf(D, absf(l1 - l2) * 1.05 + .001, (l1 + l2) * .999); var u := d.normalized()
	var ca := clampf((l1 * l1 + D * D - l2 * l2) / (2.0 * l1 * D), -1.0, 1.0); var av := Vector3(.12 * signf(a.x), .1, -1); av = (av - u * av.dot(u)).normalized()
	var genou := hanche + u * l1 * ca + av * l1 * sqrt(1.0 - ca * ca)
	var qc := Tc.basis.get_rotation_quaternion()
	var g1 := _arc(b - a, genou - hanche); var g2 := _arc(t - b, jarret - genou); var g3 := _arc(p - t, pied - jarret)
	_rot("cuisse_" + c, qc.inverse() * g1); _rot("jambe_" + c, g1.inverse() * g2); _rot("tarse_" + c, g2.inverse() * g3); _rot("pied_" + c, g3.inverse() * Quaternion(Vector3.RIGHT, doigts))

func _arc(a: Vector3, b: Vector3) -> Quaternion:
	a = a.normalized(); b = b.normalized()
	return Quaternion(a, b) if a.dot(b) > -.9995 else Quaternion(Vector3.RIGHT, PI)

## La gueule : jaillit sous la tête, plus grande que la poule.
func _gueule(_dt: float, qt: Quaternion) -> void:
	if gueule <= .001:
		if _g: _g.visible = false
		return
	if _g == null:
		_g = load("res://modeles/gueule.glb").instantiate(); add_child(_g); _gs = _g.find_children("*", "Skeleton3D", true, false)[0]
		for m: MeshInstance3D in _g.find_children("*", "MeshInstance3D", true, false):
			m.extra_cull_margin = 2.0
			for i in m.mesh.get_surface_count(): m.set_surface_override_material(i, mats[0] if m.mesh.surface_get_material(i).resource_name == "plumage" else mats[1])
	_g.visible = true
	var c := sk.get_bone_global_pose(_b["cou3"]).origin; var q := Quaternion(Vector3.UP, _ty) * Quaternion(Vector3.RIGHT, _tang * .3)
	_g.transform = Transform3D(Basis(q).scaled(Vector3(1, 1, 1) * .46 * ech * gueule * Vector3(lerpf(.6, 1.0, gueule), 1, lerpf(1.25, 1.0, gueule)).x), c + q * Vector3(0, -.018, .050) * ech)
	var o := .78 * gueule_ouvre + .02 * sin(_t * 31.0) * gueule_ouvre
	_gs.set_bone_pose_rotation(_gs.find_bone("haut"), Quaternion(Vector3.RIGHT, o * .85)); _gs.set_bone_pose_rotation(_gs.find_bone("bas"), Quaternion(Vector3.RIGHT, -o * .95))
	for i in 3: _gs.set_bone_pose_rotation(_gs.find_bone("langue%d" % (i + 1)), Quaternion(Vector3.RIGHT, .22 * sin(_t * 9.0 - i * 1.1) * gueule_ouvre + .1) * Quaternion(Vector3.UP, .15 * sin(_t * 6.3 - i)))
	# La vraie tête reste perchée sur la mâchoire du haut, yeux grands ouverts.
	var ht := _g.transform * _gs.get_bone_global_pose(_gs.find_bone("haut"))
	var but := ht * Vector3(0, .285, -.52); var qh := ht.basis.get_rotation_quaternion() * Quaternion(Vector3.RIGHT, -.35)
	var pc3 := sk.get_bone_global_pose(_b["cou3"]); var g := smoothstep(.15, .8, gueule); var av := sk.get_bone_global_pose(_b["tete"])
	var np := av.origin.lerp(but, g); sk.set_bone_pose_position(_b["tete"], pc3.affine_inverse() * np)
	_rot("tete", pc3.basis.get_rotation_quaternion().inverse() * av.basis.get_rotation_quaternion().slerp(qh, g))
