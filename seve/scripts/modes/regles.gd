class_name Regles extends RefCounted
## Règle d'un mode : ce qui fait gagner, ce que voient l'écran et les bots.

var c: Combat
var prolonge := false
var _dix := false

static func creer(mode: String) -> Regles:
	match mode:
		"noix": return ModeNoix.new()
		"escargot": return ModeEscargot.new()
		"cercle": return ModeCercle.new()
		"couronnes": return ModeCouronnes.new()
		"brume": return ModeBrume.new()
	return null

## Ce qu'il faut recopier pour que deux téléphones soient d'accord.
func etat() -> Array: return ["prolonge", "_dix"]
func prepare() -> void: pass
func avance(_dt: float) -> void: pass
## Avance de l'affichage, une fois par image.
func montre(_dt: float) -> void: pass
func sur_ko(_a: Acteur, _de: Acteur) -> void: pass
func revient(_a: Acteur) -> bool: return true
func peut_tirer(_a: Acteur) -> bool: return true
## Le bouton de tir fait autre chose qu'un tir. Vrai si c'est fait.
func geste(_a: Acteur, _dir: Vector2, _dist: float) -> bool: return false
func vitesse(_a: Acteur) -> float: return 1.0
## Un super part, un choc secoue : de quoi lâcher ce qu'on tient.
func secoue(_a: Acteur) -> void: pass
## Un tir passe ici : vrai s'il est arrêté.
func arrete(_t: Combat.Tir) -> bool: return false
func ramasse(_a: Acteur, _g: Combat.Goutte) -> void: pass
## Choix de but d'un bot. Vrai si le mode a décidé.
func bot(_ia: IA) -> bool: return false
## Un bot tire-t-il sur cette cible maintenant ?
func tire_sur(_ia: IA, _b: Acteur) -> bool: return true
func haut(_h: HUD) -> void: pass
func reperes(_h: HUD) -> void: pass
func raison(_gagne: bool) -> String: return ""
func tension() -> float: return 0.0
func regarder_fin() -> Vector2: return Vector2.ZERO
func gagnant_au_temps() -> int: return -1
func annonce_prolongation() -> Array: return ["Prolongation", "Le prochain qui marque gagne"]

## Toujours à égalité au bout de la prolongation : les KO, puis les dégâts.
func _departage() -> int:
	var n := [0.0, 0.0]
	for a in c.acteurs:
		if not a.fixe and not a.sec: n[a.equipe] += a.stats.ko * 100000.0 + a.stats.degats
	return 0 if n[0] >= n[1] else 1

## Le temps descend, sonne à dix secondes, puis désigne un camp ou prolonge.
func _horloge(dt: float) -> void:
	if prolonge: return
	c.temps -= dt
	if c.temps <= 10.0 and not _dix:
		_dix = true
		c.son("dix_secondes")
	if c.temps <= 0.0:
		c.temps = 0.0
		var g := gagnant_au_temps()
		if g >= 0: c.termine(g)
		else:
			prolonge = true
			c.derniere = true
			var t := annonce_prolongation()
			c.annonce.emit(t[0], t[1], Donnees.SEVE)
			c.son("crue")

func _centre() -> Vector2: return Vector2(c.arene.source.x, c.arene.source.z)

func _objet(nom: String) -> Node3D:
	var o := Objet.creer(nom)
	c.add_child(o)
	return o

## Barre du temps, au milieu en haut.
func _temps(h: HUD, sous := "") -> void:
	var x := h.size.x / 2
	var t := ceili(maxf(0.0, c.temps))
	Style.bloc(h, Rect2(x - 66, 12, 132, 62), Color("c2412f") if c.temps < 10.0 and not prolonge else (Color("c07a14") if prolonge else Color("21564e")), 26, 6, 5, false)
	Style.ecrit(h, Vector2(x, 53), "fin !" if prolonge else "%d:%02d" % [t / 60, t % 60], 34, Color.WHITE, 8, null, 1)
	if sous != "": Style.ecrit(h, Vector2(x, 98), sous, 18, Color(1, 1, 1, 0.9), 5, Style.gras(), 1)

## Pastille de score d'un camp, à gauche (0) ou à droite (1) du temps.
func _pastille(h: HUD, e: int, icone: String, txt: String, enfle := 0.0) -> void:
	var s := -1.0 if e == 0 else 1.0
	var o := Vector2(h.size.x / 2 + s * 136, 42)
	var col := Donnees.ALLIE if e == 0 else Donnees.ADVERSE
	Style.bloc(h, Rect2(o.x - 58, 12, 116, 60), col.darkened(0.12).lerp(Color.WHITE, enfle * 0.5), 26, 6, 3 + e, false)
	Style.image(h, icone, o + Vector2(-28, -2), 38 + 12 * enfle)
	Style.ecrit(h, o + Vector2(20, 11), txt, 34, Color.WHITE, 8, null, 1)

func _barres(h: HUD, a: float, b: float, ta: String, tb: String, icone: String) -> void:
	for e in 2:
		var s := -1.0 if e == 0 else 1.0
		var l := minf(330.0, h.size.x * 0.22)
		var x := h.size.x / 2
		var col := Donnees.ALLIE if e == 0 else Donnees.ADVERSE
		var r := Rect2(x + s * 86 - (l if e == 0 else 0.0), 30, l, 24)
		Style.barre(h, r, 0.0, col, Color(0.05, 0.13, 0.13, 0.85), 5)
		var k := clampf(a if e == 0 else b, 0.0, 1.0)
		if k > 0.005:
			var lk := maxf(24.0, l * k)
			Style.barre(h, Rect2(r.end.x - lk if e == 0 else r.position.x, r.position.y, lk, 24), 1.0, col, Color.TRANSPARENT, 0)
		var q := Vector2(x + s * (86 + l + 22), 40)
		h.draw_circle(q, 30, Color(Style.ENCRE, 0.85))
		Style.image(h, icone, q, 46, Color.WHITE if e == 0 else Color(1.0, 0.78, 0.8))
		Style.ecrit(h, Vector2(r.get_center().x, 52), ta if e == 0 else tb, 26, Color.WHITE, 8, null, 1)
