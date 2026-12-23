class_name Cadre extends Control
## Panneau : galet épais, sans clic.
var couleur := Color("1d4a43")
var rayon := 34.0
var epais := 8.0
var graine := 3
var reflet := false
var titre := ""

static func neuf(r: Rect2, col := Color("1d4a43"), t := "") -> Cadre:
	var c := Cadre.new()
	c.position = r.position
	c.size = r.size
	c.couleur = col
	c.titre = t
	c.graine = int(r.position.x * 0.7 + r.size.x) % 23
	return c

func _draw() -> void:
	Style.bloc(self, Rect2(Vector2.ZERO, size), couleur, rayon, epais, graine, reflet)
	if titre != "": Style.ecrit(self, Vector2(size.x / 2, 46), titre, 34, Style.CREME, 8, null, 1)
