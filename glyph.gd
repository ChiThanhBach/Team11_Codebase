extends Control
## A small hand-drawn icon used on squad cards and the roll panel.
## kinds: roll, boost, cred, morale, news, nocap, lie, caught, fail, honest, arrow

var kind: String = "roll"
var color: Color = Color8(40, 34, 24)


func _init(k: String = "roll", c: Color = Color8(40, 34, 24), s: float = 22.0) -> void:
	kind = k
	color = c
	custom_minimum_size = Vector2(s, s)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var s: float = minf(size.x, size.y)
	var P := func(x: float, y: float) -> Vector2: return Vector2(x, y) * s
	var w: float = maxf(1.5, s * 0.1)
	match kind:
		"roll":
			draw_rect(Rect2(P.call(0.14, 0.14), Vector2(0.72, 0.72) * s), color, false, w)
			for p in [Vector2(0.32, 0.32), Vector2(0.68, 0.68), Vector2(0.5, 0.5)]:
				draw_circle(P.call(p.x, p.y), s * 0.07, color)
		"boost":
			draw_colored_polygon(PackedVector2Array([P.call(0.5, 0.1), P.call(0.88, 0.5), P.call(0.64, 0.5), P.call(0.64, 0.9), P.call(0.36, 0.9), P.call(0.36, 0.5), P.call(0.12, 0.5)]), color)
		"cred":
			draw_colored_polygon(PackedVector2Array([P.call(0.14, 0.14), P.call(0.86, 0.14), P.call(0.86, 0.5), P.call(0.5, 0.92), P.call(0.14, 0.5)]), color)
		"morale":
			var pts := PackedVector2Array()
			for i in 10:
				var r: float = 0.44 if i % 2 == 0 else 0.19
				var a: float = -PI / 2.0 + i * PI / 5.0
				pts.append(P.call(0.5 + cos(a) * r, 0.54 + sin(a) * r))
			draw_colored_polygon(pts, color)
		"news":
			draw_rect(Rect2(P.call(0.14, 0.16), Vector2(0.72, 0.68) * s), color, false, w)
			draw_rect(Rect2(P.call(0.26, 0.28), Vector2(0.48, 0.14) * s), color)
			for y in [0.56, 0.7]:
				draw_line(P.call(0.26, y), P.call(0.74, y), color, w * 0.7)
		"nocap":
			var f := ThemeDB.fallback_font
			draw_string(f, P.call(0.0, 0.8), "∞", HORIZONTAL_ALIGNMENT_CENTER, s, int(s * 0.95), color)
		"lie":
			draw_rect(Rect2(P.call(0.1, 0.16), Vector2(0.8, 0.5) * s), color)
			draw_colored_polygon(PackedVector2Array([P.call(0.26, 0.64), P.call(0.26, 0.9), P.call(0.5, 0.64)]), color)
		"caught":
			draw_colored_polygon(PackedVector2Array([P.call(0.5, 0.08), P.call(0.94, 0.88), P.call(0.06, 0.88)]), color)
			draw_line(P.call(0.5, 0.36), P.call(0.5, 0.62), Color(1, 1, 1, 0.95), w)
			draw_circle(P.call(0.5, 0.74), s * 0.05, Color(1, 1, 1, 0.95))
		"fail":
			draw_line(P.call(0.2, 0.2), P.call(0.8, 0.8), color, w * 1.4)
			draw_line(P.call(0.8, 0.2), P.call(0.2, 0.8), color, w * 1.4)
		"honest":
			draw_polyline(PackedVector2Array([P.call(0.16, 0.54), P.call(0.4, 0.78), P.call(0.86, 0.24)]), color, w * 1.4)
		"arrow":
			draw_line(P.call(0.2, 0.5), P.call(0.78, 0.5), color, w)
			draw_colored_polygon(PackedVector2Array([P.call(0.9, 0.5), P.call(0.66, 0.3), P.call(0.66, 0.7)]), color)
