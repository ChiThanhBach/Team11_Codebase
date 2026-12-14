extends Control
## One soldier's face, drawn in code. It has six expressions and a few small animations.
## Emotions: calm, content, cheer, doubt, sad, angry.

const INK := Color8(43, 36, 24)

var emotion: String = "calm"
var skin: Color = Color8(232, 190, 150)
var helmet: Color = Color8(100, 120, 90)
var s: float = 56.0

# Animated offsets (the setters redraw, so tweens can drive them directly).
var bob_y: float = 0.0:
	set(v):
		bob_y = v
		queue_redraw()
var shake_x: float = 0.0:
	set(v):
		shake_x = v
		queue_redraw()

var _anim: Tween


func _init(size_px: float = 56.0, skin_color: Color = Color8(232, 190, 150), helmet_color: Color = Color8(100, 120, 90)) -> void:
	s = size_px
	skin = skin_color
	helmet = helmet_color
	custom_minimum_size = Vector2(s, s)
	pivot_offset = Vector2(s, s) / 2.0
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func set_helmet(c: Color) -> void:
	helmet = c
	queue_redraw()


## Changes expression. `react` plays a small animation that fits the emotion.
func set_emotion(e: String, react: bool = true, delay: float = 0.0) -> void:
	if _anim != null:
		_anim.kill()
	if not is_inside_tree() or not react:
		emotion = e
		bob_y = 0.0
		shake_x = 0.0
		queue_redraw()
		return
	_anim = create_tween()
	_anim.tween_interval(delay)
	_anim.tween_callback(func():
		emotion = e
		queue_redraw())
	match e:
		"cheer":
			_anim.tween_property(self, "bob_y", -7.0, 0.1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			_anim.tween_property(self, "bob_y", 0.0, 0.14).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		"angry":
			for i in 5:
				_anim.tween_property(self, "shake_x", 4.0 if i % 2 == 0 else -4.0, 0.045)
			_anim.tween_property(self, "shake_x", 0.0, 0.045)
		"sad":
			_anim.tween_property(self, "bob_y", 4.0, 0.2)
			_anim.tween_property(self, "bob_y", 0.0, 0.3)
		"doubt":
			_anim.tween_property(self, "shake_x", 3.0, 0.12)
			_anim.tween_property(self, "shake_x", -3.0, 0.2)
			_anim.tween_property(self, "shake_x", 0.0, 0.12)
		_:
			_anim.tween_property(self, "bob_y", 0.0, 0.05)


# ------------------------------------------------------------------- drawing

func _brows() -> Array:
	# [left outer, left inner, right inner, right outer], as multiples of the head radius
	# (negative is higher up).
	match emotion:
		"content":
			return [-0.32, -0.36, -0.36, -0.32]
		"cheer":
			return [-0.44, -0.44, -0.44, -0.44]
		"doubt":
			return [-0.34, -0.55, -0.14, -0.2]
		"sad":
			return [-0.2, -0.42, -0.42, -0.2]
		"angry":
			return [-0.44, -0.14, -0.14, -0.44]
	return [-0.3, -0.3, -0.3, -0.3]


func _half_disc(center: Vector2, radius: float, from_angle: float, to_angle: float, steps: int = 14) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in steps + 1:
		var a: float = lerpf(from_angle, to_angle, float(i) / float(steps))
		pts.append(center + Vector2(cos(a), sin(a)) * radius)
	return pts


func _draw() -> void:
	var o := Vector2(shake_x, bob_y)
	var c := Vector2(s * 0.5, s * 0.6) + o
	var r: float = s * 0.31

	# Soft background disc so the faces read against the dark panel.
	draw_circle(Vector2(s * 0.5, s * 0.5), s * 0.5, Color(1, 1, 1, 0.05))

	# Head, tinted red when angry.
	var face_col: Color = skin
	if emotion == "angry":
		face_col = skin.lerp(Color8(214, 80, 66), 0.35)
	draw_circle(c, r, face_col)
	draw_arc(c, r, 0.0, TAU, 32, INK, 1.5, true)

	# Helmet: a half disc over the top of the head plus a brim and chin strap.
	var hc := c + Vector2(0, -r * 0.46)
	var dome := _half_disc(hc, r * 1.04, PI, TAU)
	draw_colored_polygon(dome, helmet)
	draw_polyline(dome, INK, 1.5, true)
	var brim := Rect2(hc.x - r * 1.2, hc.y - r * 0.02, r * 2.4, r * 0.15)
	draw_rect(brim, helmet.darkened(0.25))
	draw_rect(brim, INK, false, 1.2)
	draw_line(Vector2(c.x - r * 0.96, hc.y + r * 0.15), Vector2(c.x - r * 0.8, c.y + r * 0.62), helmet.darkened(0.4), 1.6)
	draw_line(Vector2(c.x + r * 0.96, hc.y + r * 0.15), Vector2(c.x + r * 0.8, c.y + r * 0.62), helmet.darkened(0.4), 1.6)

	# Eyes.
	var ex: float = r * 0.42
	var ey: float = c.y + r * 0.16
	var er: float = r * 0.2
	for side in [-1.0, 1.0]:
		var ec := Vector2(c.x + side * ex, ey)
		if emotion == "cheer":
			draw_arc(ec + Vector2(0, er * 0.5), er * 1.05, PI * 1.1, PI * 1.9, 8, INK, 2.4, true)
		else:
			draw_circle(ec, er, Color.WHITE)
			var look := Vector2(0, 0)
			if emotion == "doubt":
				look = Vector2(er * 0.45, -er * 0.1)
			elif emotion == "sad":
				look = Vector2(0, er * 0.4)
			draw_circle(ec + look, er * 0.5, INK)
			draw_arc(ec, er, 0.0, TAU, 12, INK, 1.0, true)

	# Brows.
	var br: Array = _brows()
	var by: float = ey - r * 0.2
	var bw: float = r * 0.3
	draw_line(Vector2(c.x - ex - bw, by + r * br[0] * 0.5), Vector2(c.x - ex + bw, by + r * br[1] * 0.5), INK, 2.2, true)
	draw_line(Vector2(c.x + ex - bw, by + r * br[2] * 0.5), Vector2(c.x + ex + bw, by + r * br[3] * 0.5), INK, 2.2, true)

	# Mouth.
	var my: float = c.y + r * 0.55
	match emotion:
		"content":
			draw_arc(Vector2(c.x, my - r * 0.14), r * 0.3, PI * 0.2, PI * 0.8, 10, INK, 2.0, true)
		"cheer":
			var mouth := _half_disc(Vector2(c.x, my - r * 0.1), r * 0.3, 0.0, PI, 10)
			draw_colored_polygon(mouth, Color8(110, 38, 38))
			draw_polyline(mouth, INK, 1.5, true)
		"doubt":
			draw_line(Vector2(c.x - r * 0.24, my + r * 0.05), Vector2(c.x + r * 0.24, my - r * 0.07), INK, 2.0, true)
		"sad":
			draw_arc(Vector2(c.x, my + r * 0.3), r * 0.3, PI * 1.2, PI * 1.8, 10, INK, 2.0, true)
		"angry":
			draw_arc(Vector2(c.x, my + r * 0.22), r * 0.26, PI * 1.2, PI * 1.8, 10, INK, 2.2, true)
			draw_line(Vector2(c.x - r * 0.18, my + r * 0.02), Vector2(c.x + r * 0.18, my + r * 0.02), Color.WHITE, 1.4)
		_:
			draw_line(Vector2(c.x - r * 0.2, my), Vector2(c.x + r * 0.2, my), INK, 2.0, true)
