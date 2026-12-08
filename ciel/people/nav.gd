extends RefCounted
## Graphe de marche des habitants (A* sur les repères du quartier).

var astar := AStar3D.new()
var ids := {}            # nom -> id
var names := {}          # id -> nom

func build(points: Dictionary, edges: Array) -> void:
	var i := 0
	for k in points:
		if not String(k).begins_with("nav_"):
			continue
		astar.add_point(i, points[k])
		ids[k] = i
		names[i] = k
		i += 1
	for e in edges:
		if ids.has(e[0]) and ids.has(e[1]):
			astar.connect_points(ids[e[0]], ids[e[1]])

func nearest(p: Vector3) -> int:
	return astar.get_closest_point(p)

## Chemin de `from` à `to` (positions), en passant par le graphe.
func path(from: Vector3, to: Vector3) -> PackedVector3Array:
	var a := nearest(from)
	var b := nearest(to)
	var out := PackedVector3Array()
	if a == -1 or b == -1:
		out.append(to)
		return out
	for p in astar.get_point_path(a, b):
		out.append(p)
	out.append(to)
	return out
