class_name EdIcons
extends RefCounted
## Line icons for the editor, drawn as vectors so they stay crisp at any size. r = icon square.


static func draw(ci: CanvasItem, name: String, r: Rect2, col: Color, w := 1.6) -> void:
	var s := minf(r.size.x, r.size.y) / 16.0
	var o := r.position + (r.size - Vector2(16, 16) * s) * 0.5
	var P := func(x: float, y: float) -> Vector2: return o + Vector2(x, y) * s
	var L := func(pts: Array) -> void:
		var arr := PackedVector2Array()
		for q: Vector2 in pts:
			arr.append(P.call(q.x, q.y))
		ci.draw_polyline(arr, col, w * s, true)
	match name:
		"select":
			ci.draw_colored_polygon(PackedVector2Array([P.call(3, 2), P.call(12, 8), P.call(8, 9), P.call(6, 13)]), col)
		"rotate":
			ci.draw_arc(P.call(8, 8), 5 * s, deg_to_rad(-60), deg_to_rad(240), 20, col, w * s, true)
			L.call([Vector2(11, 1.5), Vector2(11, 4.2), Vector2(13.6, 4.2)])
		"room":
			for i in 8:
				var t0 := i / 8.0
				var t1 := t0 + 0.07
				var per := func(t: float) -> Vector2:
					var d := t * 40.0
					if d < 11: return Vector2(2.5 + d, 3.5)
					if d < 20: return Vector2(13.5, 3.5 + d - 11)
					if d < 31: return Vector2(13.5 - (d - 20), 12.5)
					return Vector2(2.5, 12.5 - (d - 31))
				L.call([per.call(t0), per.call(t1)])
			L.call([Vector2(2.5, 3.5), Vector2(13.5, 3.5), Vector2(13.5, 12.5), Vector2(2.5, 12.5), Vector2(2.5, 3.5)])
		"paint":
			L.call([Vector2(2, 14), Vector2(5, 11), Vector2(12, 4), Vector2(14, 6), Vector2(7, 13), Vector2(5, 11)])
		"path":
			L.call([Vector2(2, 13), Vector2(6, 7), Vector2(10, 10), Vector2(14, 3)])
			for q: Vector2 in [Vector2(2, 13), Vector2(14, 3)]:
				ci.draw_circle(P.call(q.x, q.y), 1.4 * s, col)
		"scatter":
			for q2: Vector2 in [Vector2(4, 5), Vector2(10, 3.5), Vector2(7, 9), Vector2(12.5, 10), Vector2(4.5, 13)]:
				ci.draw_arc(P.call(q2.x, q2.y), 1.5 * s, 0, TAU, 10, col, w * s, true)
		"array":
			for i2 in 3:
				var x0 := 1.5 + i2 * 4.8
				L.call([Vector2(x0, 5), Vector2(x0 + 3.5, 5), Vector2(x0 + 3.5, 11), Vector2(x0, 11), Vector2(x0, 5)])
		"magnet":
			L.call([Vector2(4, 2), Vector2(4, 8), Vector2(12, 8), Vector2(12, 2)])
			ci.draw_arc(P.call(8, 8), 4 * s, 0, PI, 12, col, w * s, true)
		"eye":
			ci.draw_arc(P.call(8, 11), 7 * s, deg_to_rad(-150), deg_to_rad(-30), 14, col, w * s, true)
			ci.draw_arc(P.call(8, 5), 7 * s, deg_to_rad(30), deg_to_rad(150), 14, col, w * s, true)
			ci.draw_circle(P.call(8, 8), 2 * s, col)
		"undo":
			L.call([Vector2(5, 3), Vector2(2, 6), Vector2(5, 9)])
			L.call([Vector2(2, 6), Vector2(10, 6), Vector2(13, 9), Vector2(10, 13), Vector2(6, 13)])
		"redo":
			L.call([Vector2(11, 3), Vector2(14, 6), Vector2(11, 9)])
			L.call([Vector2(14, 6), Vector2(6, 6), Vector2(3, 9), Vector2(6, 13), Vector2(10, 13)])
		"play":
			ci.draw_colored_polygon(PackedVector2Array([P.call(4, 2.5), P.call(13, 8), P.call(4, 13.5)]), col)
		"more":
			for x in [3.5, 8, 12.5]:
				ci.draw_circle(P.call(x, 8), 1.1 * s, col)
		"search":
			ci.draw_arc(P.call(7, 7), 4.5 * s, 0, TAU, 18, col, w * s, true)
			L.call([Vector2(10.5, 10.5), Vector2(14, 14)])
		"anchor":
			ci.draw_arc(P.call(8, 3.5), 1.8 * s, 0, TAU, 10, col, w * s, true)
			L.call([Vector2(8, 5.3), Vector2(8, 14)])
			L.call([Vector2(5.5, 7.5), Vector2(10.5, 7.5)])
			ci.draw_arc(P.call(8, 9), 5 * s, 0, PI, 12, col, w * s, true)
		"child":
			L.call([Vector2(4, 2), Vector2(4, 9), Vector2(7, 12), Vector2(13, 12)])
			L.call([Vector2(10, 9), Vector2(13, 12), Vector2(10, 15)])
		"top":
			L.call([Vector2(2, 12), Vector2(14, 12)])
			L.call([Vector2(5, 6), Vector2(11, 6), Vector2(11, 12), Vector2(5, 12), Vector2(5, 6)])
			L.call([Vector2(8, 2), Vector2(8, 4)])
		"warn":
			L.call([Vector2(8, 2), Vector2(14.5, 13.5), Vector2(1.5, 13.5), Vector2(8, 2)])
			L.call([Vector2(8, 6.5), Vector2(8, 10)])
			ci.draw_circle(P.call(8, 12), 0.9 * s, col)
		"history":
			ci.draw_arc(P.call(8, 8), 6 * s, 0, TAU, 24, col, w * s, true)
			L.call([Vector2(8, 4.5), Vector2(8, 8), Vector2(10.5, 9.5)])
		"close":
			L.call([Vector2(4, 4), Vector2(12, 12)])
			L.call([Vector2(12, 4), Vector2(4, 12)])
		"layers":
			L.call([Vector2(8, 2), Vector2(14, 5), Vector2(8, 8), Vector2(2, 5), Vector2(8, 2)])
			L.call([Vector2(2, 8), Vector2(8, 11), Vector2(14, 8)])
			L.call([Vector2(2, 11), Vector2(8, 14), Vector2(14, 11)])
		"focus":
			for c: Vector2 in [Vector2(2, 2), Vector2(14, 2), Vector2(14, 14), Vector2(2, 14)]:
				var dx := 3.0 if c.x < 8 else -3.0
				var dy := 3.0 if c.y < 8 else -3.0
				L.call([c + Vector2(dx, 0), c, c + Vector2(0, dy)])
		"save":
			L.call([Vector2(2.5, 2.5), Vector2(11, 2.5), Vector2(13.5, 5), Vector2(13.5, 13.5), Vector2(2.5, 13.5), Vector2(2.5, 2.5)])
			L.call([Vector2(5, 2.5), Vector2(5, 6), Vector2(10, 6), Vector2(10, 2.5)])
		_:
			ci.draw_rect(Rect2(P.call(3, 3), Vector2(10, 10) * s), col, false, w * s)
