class_name Metal extends RefCounted
## Objet métallique du décor (lampadaire, voiture garée, conteneur, grue, cargo…) : immobile tant qu'Iskar ne le prend pas.
var genre := ""
var xf := Transform3D()
var masse := 1.0
var rayon := 1.0
var haut := 1.0
var ech := 1.0
var couleur := Color(0.5, 0.5, 0.5)
var noeud: Node3D
var mm: MultiMesh
var i := -1
var corps: Array = []
var lies: Array = []        # câbles, voiles : disparaissent avec lui
var tenu := false
var hostile := false
var vivant := false
var epave := false
var pris := false
var global_position: Vector3:
	get: return xf.origin + xf.basis.y * haut * 0.5
static func creer(g: String, x: Transform3D, c: Array, col := Color(0.5, 0.5, 0.5), k := 1.0) -> Metal:
	var m := Metal.new(); m.genre = g; m.xf = x; m.corps = c; m.couleur = col; m.ech = k; var t: Dictionary = Engin.T[g]; m.masse = t["m"] * k * k * k; m.haut = t["b"].y * k; m.rayon = maxf(t["b"].x, t["b"].z) * 0.42 * k if t["b"].y < 5 * maxf(t["b"].x, t["b"].z) else t["b"].y * 0.3 * k; return m
func centre() -> Vector3: return global_position
func nom_() -> String: return Engin.T[genre]["n"]
func texte_masse() -> String: return Engin.texte_t(masse)
## Arraché au décor : devient un vrai corps physique.
func eveiller() -> Engin:
	pris = true; _montrer(false); var j := Jeu.moi; var e := Engin.creer(genre, global_position, 0.0, "", couleur); e.ech = ech; j.scene.add_child(e); e.global_transform = Transform3D(xf.basis.orthonormalized(), global_position); e.freeze = true; return e
func _montrer(b: bool) -> void:
	if noeud: noeud.visible = b
	for l in lies: if is_instance_valid(l): l.visible = b
	if mm: mm.set_instance_transform(i, xf if b else Transform3D(Basis.from_scale(Vector3.ONE * 0.001), Vector3(0, -80, 0)))
	for c in corps: if is_instance_valid(c): c.collision_layer = 1 if b else 0
func revenir() -> void: if pris: pris = false; _montrer(true)
