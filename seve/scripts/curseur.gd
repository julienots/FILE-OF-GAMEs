class_name Curseur extends Control
## Réglage de 0 à 1, au doigt.
var texte := ""
var v := 0.5
var act: Callable
var _tenu := false

static func neuf(t: String, r: Rect2, val: float, f: Callable) -> Curseur:
	var c := Curseur.new()
	c.texte = t
	c.position = r.position
	c.size = r.size
	c.v = val
	c.act = f
	return c

func _x0() -> float: return size.x * 0.36
func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		_tenu = e.pressed
		if e.pressed: _met(e.position.x)
		else:
			Son.jouer("ui_clic")
			Sauve.sauver()
		accept_event()
	elif e is InputEventMouseMotion and _tenu:
		_met(e.position.x)
		accept_event()

func _met(x: float) -> void:
	v = clampf((x - _x0()) / (size.x - _x0() - 20), 0.0, 1.0)
	act.call(v)
	queue_redraw()

func _draw() -> void:
	Style.ecrit(self, Vector2(0, size.y / 2 + 10), texte, 28, Style.CREME, 6)
	var l := size.x - _x0() - 20
	Style.barre(self, Rect2(_x0(), size.y / 2 - 9, l, 18), v, Style.VERT)
	var p := Vector2(_x0() + l * v, size.y / 2)
	draw_circle(p + Vector2(0, 4), 21, Color(0, 0.05, 0.05, 0.35))
	draw_circle(p, 20, Style.VERT.darkened(0.35))
	draw_circle(p + Vector2(0, -2), 17, Style.CREME)
