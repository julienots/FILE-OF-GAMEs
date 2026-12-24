class_name Galet extends Control
## Bouton organique. S'enfonce sous le doigt, rebondit en sortant.

signal presse
var texte := ""
var sous := ""
var icone := ""
var couleur := Style.VERT
var taille_txt := 30
var taille_ico := 46.0
var rayon := 28.0
var graine := 0
var pastille := 0 ## petit rond rouge
var actif := true
var son := "ui_clic"
var align := 1 ## 0 gauche, 1 centre
var marge := 22.0
var prix := -1
var monnaie := "graine"
var _bas := false
var _depart := Vector2.ZERO
var _k := 0.0
var _v := 0.0
var pulse := false
var _t := 0.0

static func neuf(t: String, ic: String, col: Color, r: Rect2, act: Callable, tt := 30) -> Galet:
	var g := Galet.new()
	g.texte = t
	g.icone = ic
	g.couleur = col
	g.position = r.position
	g.size = r.size
	g.taille_txt = tt
	g.graine = int(r.position.x + r.position.y * 3.0) % 17
	g.taille_ico = minf(46.0, r.size.y * 0.62)
	if act.is_valid(): g.presse.connect(act)
	return g

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS if _dans_defilement() else Control.MOUSE_FILTER_STOP
	set_process(true)

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			_bas = true
			_depart = e.global_position
		elif _bas:
			_bas = false
			if Rect2(Vector2(-18, -18), size + Vector2(36, 36)).has_point(e.position) and _depart.distance_to(e.global_position) < 26.0:
				_v = 9.0
				if actif:
					Son.jouer(son)
					Sauve.vibre(8)
					presse.emit()
				else: Son.jouer("ui_refus")
		if mouse_filter == Control.MOUSE_FILTER_STOP: accept_event()

func _dans_defilement() -> bool:
	var p := get_parent()
	while p:
		if p is ScrollContainer: return true
		p = p.get_parent()
	return false

func _process(dt: float) -> void:
	_t += dt
	var but := -0.075 if _bas else 0.0
	_v += ((but - _k) * 520.0 - _v * 22.0) * minf(dt, 0.03)
	_k += _v * minf(dt, 0.03)
	if absf(_v) > 0.001 or absf(_k - but) > 0.0005 or pulse:
		pivot_offset = size / 2
		var p := 0.022 * sin(_t * 4.2) if pulse else 0.0
		scale = Vector2(1.0 + _k + p, 1.0 + _k * 1.25 + p)

func _draw() -> void:
	var c := couleur if actif else Color(0.42, 0.5, 0.5)
	Style.bloc(self, Rect2(Vector2.ZERO, size), c, rayon, 8.0 if size.y > 50 else 5.0, graine)
	var m := Vector2(size.x / 2, size.y / 2 - 3)
	var lt := Style.largeur(texte, taille_txt) if texte != "" else 0.0
	var ec := 12.0 if texte != "" and icone != "" else 0.0
	var li := taille_ico if icone != "" else 0.0
	var x := m.x - (lt + ec + li) / 2 if align == 1 else marge
	if icone != "": Style.image(self, icone, Vector2(x + li / 2, m.y), taille_ico, Color.WHITE if actif else Color(1, 1, 1, 0.6))
	if texte != "":
		var y := m.y + taille_txt * 0.35
		if sous != "": y -= taille_txt * 0.34
		Style.ecrit(self, Vector2(x + li + ec, y), texte, taille_txt, Color.WHITE, maxi(5, taille_txt / 4))
		if sous != "": Style.ecrit(self, Vector2(x + li + ec, y + taille_txt * 0.82), sous, int(taille_txt * 0.6), Color(1, 1, 1, 0.92), 4, Style.gras())
	if prix >= 0:
		var t := str(prix)
		var l := Style.largeur(t, 24)
		Style.image(self, monnaie, Vector2(size.x / 2 - l / 2 - 6, size.y / 2 + 12), 28)
		Style.ecrit(self, Vector2(size.x / 2 - l / 2 + 14, size.y / 2 + 21), t, 24)
	if pastille > 0:
		draw_circle(Vector2(size.x - 8, 8), 15, Style.ENCRE)
		draw_circle(Vector2(size.x - 8, 8), 12, Style.CORAIL)
		Style.ecrit(self, Vector2(size.x - 8, 15), str(pastille), 18, Color.WHITE, 0, null, 1)
