extends Button
## Square military-style icon button: olive plate, rivets, hand-drawn icon.
## kind: "sound" (megaphone, slashed when muted), "music" (note, slashed when music is off) or "menu" (camp tent, pause button).

const Style = preload("res://style.gd")
const Sfx = preload("res://sfx.gd")
const Music = preload("res://music.gd")

var kind := "sound"
var _icon: Control


func _init(k: String = "sound", tip: String = "") -> void:
	kind = k
	tooltip_text = tip
	custom_minimum_size = Vector2(46, 46)


func _ready() -> void:
	var plate := Color8(74, 84, 52)  # olive drab
	var sb := func(c: Color, border: Color) -> StyleBoxFlat:
		var s := Style.box(c, 6, border, 2, 0)
		return s
	add_theme_stylebox_override("normal", sb.call(plate, Color8(40, 46, 28)))
	add_theme_stylebox_override("hover", sb.call(plate.lightened(0.16), Color8(224, 178, 82)))
	add_theme_stylebox_override("pressed", sb.call(plate.darkened(0.2), Color8(40, 46, 28)))
	add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	focus_mode = Control.FOCUS_NONE     # the game screen is driven by its own keys / gamepad mapping
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	pressed.connect(func(): Sfx.play("click"))
	_icon = Control.new()
	_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_icon)
	_icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_icon.draw.connect(_draw_icon)
	resized.connect(_icon.queue_redraw)
	if kind == "sound":
		tooltip_text = "Sound (M)"
		pressed.connect(func(): Sfx.toggle())
		if Sfx.instance != null:
			Sfx.instance.muted_changed.connect(func(): _icon.queue_redraw())
	if kind == "music":
		tooltip_text = "Music (N)"
		pressed.connect(func(): Music.toggle())
		if Music.instance != null:
			Music.instance.music_changed.connect(func(): _icon.queue_redraw())
	_icon.queue_redraw()


func _draw_icon() -> void:
	var s := minf(size.x, size.y)
	var o := (size - Vector2(s, s)) / 2.0
	var ink := Color8(232, 226, 196)
	var P := func(x: float, y: float) -> Vector2: return o + Vector2(x, y) * s
	# rivets
	for c in [Vector2(0.12, 0.12), Vector2(0.88, 0.12), Vector2(0.12, 0.88), Vector2(0.88, 0.88)]:
		_icon.draw_circle(P.call(c.x, c.y), s * 0.035, Color8(30, 34, 20))
	if kind == "sound":
		var col := ink
		var muted := Sfx.muted
		if muted:
			col = Color8(150, 150, 130)
		# megaphone: handle, body, bell
		_icon.draw_rect(Rect2(P.call(0.2, 0.44), Vector2(0.10, 0.12) * s), col)
		_icon.draw_colored_polygon(PackedVector2Array([P.call(0.3, 0.42), P.call(0.54, 0.28), P.call(0.54, 0.72), P.call(0.3, 0.58)]), col)
		_icon.draw_rect(Rect2(P.call(0.54, 0.26), Vector2(0.06, 0.48) * s), col)
		if muted:
			_icon.draw_line(P.call(0.2, 0.8), P.call(0.8, 0.2), Style.RED, s * 0.09, true)
		else:
			for i in 2:
				var r := s * (0.16 + 0.12 * i)
				_icon.draw_arc(P.call(0.6, 0.5), r, -0.7, 0.7, 12, col, s * 0.05, true)
	elif kind == "music":
		var col: Color = ink if Music.enabled else Color8(150, 150, 130)
		# beamed pair of eighth notes
		_icon.draw_circle(P.call(0.36, 0.7), s * 0.09, col)
		_icon.draw_circle(P.call(0.66, 0.62), s * 0.09, col)
		_icon.draw_line(P.call(0.43, 0.7), P.call(0.43, 0.26), col, s * 0.05)
		_icon.draw_line(P.call(0.73, 0.62), P.call(0.73, 0.18), col, s * 0.05)
		_icon.draw_line(P.call(0.43, 0.26), P.call(0.73, 0.18), col, s * 0.09)
		if not Music.enabled:
			_icon.draw_line(P.call(0.2, 0.8), P.call(0.8, 0.2), Style.RED, s * 0.09, true)
	else:
		# camp tent with open flap and a pole flag
		_icon.draw_colored_polygon(PackedVector2Array([P.call(0.5, 0.24), P.call(0.84, 0.74), P.call(0.16, 0.74)]), ink)
		_icon.draw_colored_polygon(PackedVector2Array([P.call(0.5, 0.46), P.call(0.62, 0.74), P.call(0.38, 0.74)]), Color8(52, 60, 36))
		_icon.draw_line(P.call(0.5, 0.24), P.call(0.5, 0.12), ink, s * 0.04)
		_icon.draw_rect(Rect2(P.call(0.5, 0.12), Vector2(0.13, 0.08) * s), Style.RED)
		_icon.draw_line(P.call(0.12, 0.78), P.call(0.88, 0.78), ink, s * 0.05)
