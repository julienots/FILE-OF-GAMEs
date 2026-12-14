class_name UIWidgets
extends RefCounted
## Drawn touch widgets: ship wheel, throttle lever, compass strip, map.

class Wheel extends Control:
	var angle := 0.0 # radians, wheel rotation shown
	var active := false
	var max_angle := 2.4
	func value() -> float:
		return clampf(angle / max_angle, -1.0, 1.0)
	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.5 - 6.0
		var alpha := 0.9 if active else 0.62
		draw_circle(c, r + 4.0, Color(0, 0, 0, 0.18 * alpha))
		var wood := Color(0.55, 0.36, 0.2, alpha)
		var wood_d := Color(0.32, 0.2, 0.1, alpha)
		# spokes with handles
		for k in 8:
			var a := angle + TAU * k / 8.0
			var d := Vector2(cos(a), sin(a))
			draw_line(c + d * r * 0.18, c + d * (r + 14.0), wood_d, 9.0, true)
			draw_line(c + d * r * 0.18, c + d * (r + 14.0), wood, 6.0, true)
			draw_circle(c + d * (r + 16.0), 7.5, wood)
		draw_arc(c, r * 0.82, 0, TAU, 64, wood_d, 16.0, true)
		draw_arc(c, r * 0.82, 0, TAU, 64, wood, 11.0, true)
		draw_circle(c, r * 0.2, wood_d)
		draw_circle(c, r * 0.13, Color(0.78, 0.62, 0.3, alpha))
		# top marker (king spoke)
		var km := Vector2(cos(angle - PI * 0.5), sin(angle - PI * 0.5))
		draw_circle(c + km * r * 0.82, 6.0, Color(0.9, 0.85, 0.7, alpha))

class Throttle extends Control:
	var value := 0.0 # -1..1 (lower part = reverse)
	var active := false
	func _draw() -> void:
		var w := size.x
		var h := size.y
		var slot := Rect2(w * 0.5 - 9, 22, 18, h - 44)
		var a := 0.92 if active else 0.65
		draw_style_box(_sb(Color(0.05, 0.07, 0.08, 0.45 * a), 14), Rect2(w * 0.5 - 38, 0, 76, h))
		draw_style_box(_sb(Color(0.02, 0.02, 0.02, 0.8 * a), 9), slot)
		var zero_y := _y_for(0.0)
		for i in 11:
			var v := -1.0 + i * 0.2
			var y := _y_for(v)
			var len := 16.0 if absf(v) < 0.01 else 8.0
			draw_line(Vector2(w * 0.5 - 22 - len, y), Vector2(w * 0.5 - 22, y), Color(1, 1, 1, 0.5 * a), 2.0)
		var font := ThemeDB.fallback_font
		draw_string(font, Vector2(w * 0.5 + 18, 34), "AV", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(1, 1, 1, 0.7 * a))
		draw_string(font, Vector2(w * 0.5 + 18, zero_y + 5), "0", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(1, 1, 1, 0.7 * a))
		draw_string(font, Vector2(w * 0.5 + 18, h - 24), "AR", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(1, 1, 1, 0.7 * a))
		var hy := _y_for(value)
		var col := Color(0.82, 0.66, 0.32, a) if value >= 0.0 else Color(0.8, 0.35, 0.25, a)
		draw_style_box(_sb(Color(0, 0, 0, 0.35 * a), 16), Rect2(w * 0.5 - 30, hy - 15, 64, 34))
		draw_style_box(_sb(col, 16), Rect2(w * 0.5 - 32, hy - 17, 64, 34))
		draw_line(Vector2(w * 0.5 - 20, hy), Vector2(w * 0.5 + 20, hy), Color(0.3, 0.2, 0.08, a), 3.0)
	func _y_for(v: float) -> float:
		var top := 40.0
		var bottom := size.y - 40.0
		var zero := lerpf(top, bottom, 0.68)
		if v >= 0.0:
			return lerpf(zero, top, v)
		return lerpf(zero, bottom, -v)
	func value_at(y: float) -> float:
		var top := 40.0
		var bottom := size.y - 40.0
		var zero := lerpf(top, bottom, 0.68)
		var v := 0.0
		if y <= zero:
			v = (zero - y) / (zero - top)
		else:
			v = -(y - zero) / (bottom - zero)
		v = clampf(v, -1.0, 1.0)
		if absf(v) < 0.07:
			v = 0.0
		return v
	func _sb(col: Color, r: int) -> StyleBoxFlat:
		var s := StyleBoxFlat.new()
		s.bg_color = col
		s.set_corner_radius_all(r)
		s.anti_aliasing = true
		return s

class Compass extends Control:
	var heading := 0.0 # radians, camera yaw (0 = looking north = -Z)
	var markers: Array = [] # {angle, label, color, dist}
	var font: Font
	func _draw() -> void:
		var w := size.x
		var h := size.y
		var bg := StyleBoxFlat.new()
		bg.bg_color = Color(0.03, 0.05, 0.06, 0.42)
		bg.set_corner_radius_all(int(h * 0.5))
		bg.anti_aliasing = true
		draw_style_box(bg, Rect2(0, 0, w, h))
		var fov := PI * 0.9
		var names := {0: "N", 45: "NE", 90: "E", 135: "SE", 180: "S", 225: "SO", 270: "O", 315: "NO"}
		for deg in range(0, 360, 15):
			var a := deg_to_rad(float(deg))
			var rel := wrapf(a - heading, -PI, PI)
			if absf(rel) > fov * 0.5:
				continue
			var x := w * 0.5 + rel / (fov * 0.5) * (w * 0.5 - 20.0)
			var fade := 1.0 - absf(rel) / (fov * 0.5)
			if names.has(deg):
				var s: String = names[deg]
				var fs := 22 if s.length() == 1 else 15
				var tw := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
				draw_string(font, Vector2(x - tw * 0.5, h * 0.5 + fs * 0.35), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.95, 0.92, 0.85, fade * (1.0 if deg == 0 else 0.8)))
			else:
				draw_line(Vector2(x, h * 0.3), Vector2(x, h * 0.7), Color(1, 1, 1, 0.35 * fade), 1.5)
		for m in markers:
			var rel := wrapf(float(m["angle"]) - heading, -PI, PI)
			var clamped := clampf(rel, -fov * 0.5, fov * 0.5)
			var x := w * 0.5 + clamped / (fov * 0.5) * (w * 0.5 - 20.0)
			var col: Color = m["color"]
			var pts := PackedVector2Array([Vector2(x, h + 2), Vector2(x - 8, h + 14), Vector2(x + 8, h + 14)])
			draw_colored_polygon(pts, col)
			draw_circle(Vector2(x, h * 0.5), 6.0, col)
			if m.has("label"):
				var t := "%s  %d m" % [m["label"], int(m["dist"])]
				var tw := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
				var tx := clampf(x - tw * 0.5, 4, w - tw - 4)
				var pill := StyleBoxFlat.new()
				pill.bg_color = Color(0.02, 0.03, 0.04, 0.55)
				pill.set_corner_radius_all(12)
				pill.anti_aliasing = true
				draw_style_box(pill, Rect2(tx - 10, h + 16, tw + 20, 26))
				draw_string(font, Vector2(tx, h + 35), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, col)
		draw_line(Vector2(w * 0.5, 2), Vector2(w * 0.5, 8), Color(1, 1, 1, 0.8), 2.0)

class MapView extends Control:
	var boat_pos := Vector2.ZERO
	var boat_yaw := 0.0
	var font: Font
	var title_font: Font
	var lit: Array = []
	var discovered: Array = []
	var bottles_found: Array = []
	var objective := ""
	var lighthouse_pos := {}
	const EXTENT := 1450.0
	func _to_map(p: Vector2, rect: Rect2) -> Vector2:
		return rect.position + (p / EXTENT * 0.5 + Vector2(0.5, 0.5)) * rect.size
	func _draw() -> void:
		var side := minf(size.x, size.y) - 40.0
		var rect := Rect2((size.x - side) * 0.5, (size.y - side) * 0.5, side, side)
		# parchment
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.82, 0.76, 0.62)
		sb.set_corner_radius_all(18)
		sb.shadow_color = Color(0, 0, 0, 0.5)
		sb.shadow_size = 18
		sb.anti_aliasing = true
		draw_style_box(sb, rect.grow(10))
		var sea := Color(0.55, 0.62, 0.6, 0.55)
		draw_rect(rect, sea)
		# grid lines
		for i in range(1, 6):
			var t := float(i) / 6.0
			draw_line(Vector2(rect.position.x + rect.size.x * t, rect.position.y), Vector2(rect.position.x + rect.size.x * t, rect.end.y), Color(0.3, 0.25, 0.2, 0.15), 1.0)
			draw_line(Vector2(rect.position.x, rect.position.y + rect.size.y * t), Vector2(rect.end.x, rect.position.y + rect.size.y * t), Color(0.3, 0.25, 0.2, 0.15), 1.0)
		for isl in Terrain.ISLANDS:
			var c: Vector2 = isl["pos"]
			var known: bool = discovered.has(isl["id"])
			var pts := PackedVector2Array()
			for k in 40:
				var a := TAU * k / 40.0
				var rr := float(isl["r"])
				var d := rr * 0.9
				# trace coastline
				var lo := 0.0
				var hi := rr * 1.6
				for _it in 10:
					var mid := (lo + hi) * 0.5
					if Terrain.island_height(isl, c.x + cos(a) * mid, c.y + sin(a) * mid) > 0.0:
						lo = mid
					else:
						hi = mid
				d = lo
				pts.append(_to_map(c + Vector2(cos(a), sin(a)) * d, rect))
			var col := Color(0.55, 0.47, 0.33) if known else Color(0.5, 0.48, 0.42, 0.35)
			draw_colored_polygon(pts, col)
			pts.append(pts[0])
			draw_polyline(pts, Color(0.3, 0.24, 0.16, 0.8 if known else 0.3), 2.0, true)
			if known:
				var tp := _to_map(c, rect) + Vector2(0, -float(isl["r"]) / EXTENT * side * 0.5 - 8.0)
				var s: String = isl["name"]
				var tw := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
				draw_string(font, tp - Vector2(tw * 0.5, 0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.2, 0.15, 0.1))
		for id in lighthouse_pos:
			var p := _to_map(lighthouse_pos[id], rect)
			var on: bool = lit.has(id)
			draw_circle(p, 9.0, Color(0.15, 0.1, 0.05))
			draw_circle(p, 6.5, Color(1.0, 0.8, 0.3) if on else Color(0.35, 0.3, 0.25))
			if id == objective:
				draw_arc(p, 15.0, 0, TAU, 32, Color(0.7, 0.15, 0.1), 2.5, true)
		# boat arrow
		var bp := _to_map(boat_pos, rect)
		var f := Vector2(sin(boat_yaw), cos(boat_yaw))
		var rgt := Vector2(f.y, -f.x)
		draw_colored_polygon(PackedVector2Array([bp + f * 14.0, bp - f * 9.0 + rgt * 8.0, bp - f * 4.0, bp - f * 9.0 - rgt * 8.0]), Color(0.75, 0.12, 0.08))
		# compass rose
		var cr := rect.position + Vector2(rect.size.x - 60, 60)
		draw_line(cr + Vector2(0, -34), cr + Vector2(0, 34), Color(0.25, 0.2, 0.15), 2.0)
		draw_line(cr + Vector2(-34, 0), cr + Vector2(34, 0), Color(0.25, 0.2, 0.15), 2.0)
		draw_string(title_font, cr + Vector2(-7, -40), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(0.25, 0.2, 0.15))
		draw_string(title_font, rect.position + Vector2(24, 46), "Archipel de Vesper", HORIZONTAL_ALIGNMENT_LEFT, -1, 34, Color(0.25, 0.18, 0.1))
		draw_string(font, rect.position + Vector2(26, 74), "Phares : %d / 5     Bouteilles : %d / 10" % [lit.size(), bottles_found.size()], HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color(0.3, 0.22, 0.14))
