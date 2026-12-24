class_name Objet extends Node3D
## Provisoire : remplacé par la livraison des objets.
static func creer(nom: String) -> Objet:
	var o := Objet.new()
	var m := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = {"escargot": 1.0, "noix": 0.42}.get(nom, 0.3)
	s.height = s.radius * 2
	m.mesh = s
	o.add_child(m)
	return o
func jouer(_a: String) -> void: pass
