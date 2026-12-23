class_name IARejeton extends RefCounted
## La tourelle champignon d'Aman.
var a: Acteur
var t := 0.7

func _init(x: Acteur) -> void: a = x

func pense(dt: float) -> void:
	t -= dt
	if t > 0.0: return
	var c := a.c
	var mieux: Acteur = null
	var dm: float = a.s.portee
	for b in c.ennemis(a.equipe):
		var d := b.pos.distance_to(a.pos)
		if d < dm and b.ciblable() and c.visible_pour(b, a.equipe) and c.vue(a.pos, b.pos): dm = d; mieux = b
	if mieux == null:
		t = 0.2
		return
	t = a.s.cadence
	var dir := (mieux.pos + mieux.vit * dm / 14.0 - a.pos).normalized()
	a.regard = atan2(dir.x, dir.y)
	c._tir(a, "crachat", dir, 14.0, a.s.portee, 0.22, a.s.degats)
	if c.visuel:
		c.fx.rebond(a.corps, 1.18, 1.0)
		c.son("rejeton_tir", a.p3(), -6.0)
