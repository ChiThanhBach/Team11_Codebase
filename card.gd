extends Control
## A reusable, interactive playing card (mission, lie, joker, news, or card back).

signal pressed

const Style = preload("res://style.gd")
const Rules = preload("res://rules.gd")
const Glyph = preload("res://glyph.gd")

var card_size: Vector2 = Vector2(130, 180)
var selectable: bool = false
var selected: bool = false
var disabled: bool = false
var face: PanelContainer
var body: VBoxContainer
var boost_label: Label
var _lift: int = 0
var _hover: bool = false
var _dark: bool = false
var _pose_tween: Tween


func _init(csize: Vector2 = Vector2(130, 180), is_selectable: bool = false, lift: int = 0) -> void:
	card_size = csize
	selectable = is_selectable
	_lift = lift
	custom_minimum_size = Vector2(csize.x, csize.y + lift)
	pivot_offset = custom_minimum_size / 2.0
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	face = PanelContainer.new()
	face.position = Vector2(0, lift)
	face.custom_minimum_size = csize
	face.size = csize
	face.pivot_offset = csize / 2.0
	if selectable:
		face.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	add_child(face)
	body = VBoxContainer.new()
	body.add_theme_constant_override("separation", 0)
	face.add_child(body)
	face.mouse_entered.connect(_on_enter)
	face.mouse_exited.connect(_on_exit)
	face.gui_input.connect(_on_gui_input)
	_apply_style()


# ------------------------------------------------------------ interaction

func _on_enter() -> void:
	_hover = true
	_update_pose()


func _on_exit() -> void:
	_hover = false
	_update_pose()


func _on_gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and ev.pressed:
		if selectable and not disabled:
			pressed.emit()


func set_selected(v: bool) -> void:
	selected = v
	_update_pose()


func set_disabled(v: bool) -> void:
	disabled = v
	modulate = Color(1, 1, 1, 0.35) if v else Color.WHITE
	_update_pose()


func _update_pose() -> void:
	var y: float = float(_lift)
	if selected:
		y = float(_lift) - 22.0 if _lift > 0 else -12.0
	elif _hover and selectable and not disabled:
		y = float(_lift) - 10.0 if _lift > 0 else -6.0
	_apply_style()
	if not is_inside_tree():
		face.position.y = y
		return
	if _pose_tween != null:
		_pose_tween.kill()
	_pose_tween = create_tween()
	_pose_tween.tween_property(face, "position:y", y, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _apply_style() -> void:
	var bg: Color = Style.CARD_DARK if _dark else Style.PAPER
	var border: Color = Style.GOLD if _dark else Style.INK
	var sb := Style.box(bg, 12, border, 2)
	sb.shadow_color = Color(0, 0, 0, 0.45)
	sb.shadow_size = 8
	sb.shadow_offset = Vector2(0, 5)
	if selected:
		sb.border_color = Style.GOLD
		sb.set_border_width_all(4)
		sb.shadow_color = Color(Style.GOLD, 0.55)
		sb.shadow_size = 18
		sb.shadow_offset = Vector2.ZERO
	elif _hover and selectable and not disabled:
		sb.border_color = Style.GOLD.darkened(0.15)
		sb.set_border_width_all(3)
	face.add_theme_stylebox_override("panel", sb)


# ------------------------------------------------------------ animations

func flip_to(builder: Callable, dur: float = 0.16) -> void:
	if not is_inside_tree():
		builder.call()
		return
	face.pivot_offset = card_size / 2.0
	var t := create_tween()
	t.tween_property(face, "scale:x", 0.0, dur)
	t.tween_callback(builder)
	t.tween_property(face, "scale:x", 1.0, dur)


func shake() -> void:
	if not is_inside_tree():
		return
	var t := create_tween()
	var x0: float = face.position.x
	for i in 4:
		var dx: float = 9.0 if i % 2 == 0 else -9.0
		t.tween_property(face, "position:x", x0 + dx, 0.04)
	t.tween_property(face, "position:x", x0, 0.04)


func appear(delay: float = 0.0) -> void:
	if not is_inside_tree():
		return
	face.modulate.a = 0.0
	var y: float = face.position.y
	face.position.y = y + 40.0
	var t := create_tween()
	t.set_parallel(true)
	t.tween_property(face, "modulate:a", 1.0, 0.3).set_delay(delay)
	t.tween_property(face, "position:y", y, 0.3).set_delay(delay).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


# ------------------------------------------------------------ content builders

func _clear() -> void:
	boost_label = null
	for c in body.get_children():
		body.remove_child(c)
		c.queue_free()


func _ignore_mouse(n: Node) -> void:
	for c in n.get_children():
		if c is Control:
			c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_ignore_mouse(c)


func _header(text: String, color: Color, text_color: Color) -> VBoxContainer:
	var h := PanelContainer.new()
	var sb := Style.box(color, 10)
	sb.corner_radius_bottom_left = 0
	sb.corner_radius_bottom_right = 0
	sb.set_content_margin_all(5)
	h.add_theme_stylebox_override("panel", sb)
	var l := Style.label(text, 12, text_color, true)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	h.add_child(l)
	body.add_child(h)
	var m := MarginContainer.new()
	for s in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + s, 8)
	m.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(m)
	var inner := VBoxContainer.new()
	inner.add_theme_constant_override("separation", 3)
	m.add_child(inner)
	return inner


func _center(l: Label, wrap: bool = false, margin: float = 24.0) -> Label:
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		# Give wrapped text a known width so the card never stretches while laying out.
		l.custom_minimum_size.x = card_size.x - margin
	return l


func _fit() -> void:
	face.size = card_size


func build_mission(m: Dictionary, number: int) -> void:
	_clear()
	_dark = false
	_apply_style()
	var risk: int = m["risk"]
	var col: Color = Style.RISK_COLORS[risk]
	var inner := _header("MISSION %d" % number, col, Color.WHITE if risk == 3 else Style.INK)

	var name_size: int = 13 if String(m["name"]).length() > 18 else 15
	var title := _center(Style.label(m["name"], name_size, Style.INK, true), true)
	title.custom_minimum_size.y = 38
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	inner.add_child(title)

	inner.add_child(_center(Style.label("TARGET", 11, Style.INK.lightened(0.35))))
	var tgt := _center(Style.label(str(m["target"]), 44, Style.INK, true))
	inner.add_child(tgt)

	var risk_row := HBoxContainer.new()
	risk_row.alignment = BoxContainer.ALIGNMENT_CENTER
	risk_row.add_theme_constant_override("separation", 5)
	risk_row.add_child(Style.label("RISK", 11, Style.INK.lightened(0.35)))
	for i in 3:
		var p := Panel.new()
		p.custom_minimum_size = Vector2(14, 14)
		var filled: bool = i < risk
		var sb := Style.box(col.darkened(0.1) if filled else Color(0, 0, 0, 0.12), 7, Style.INK if filled else Color(0, 0, 0, 0.25), 1)
		p.add_theme_stylebox_override("panel", sb)
		risk_row.add_child(p)
	inner.add_child(risk_row)

	var badge := PanelContainer.new()
	badge.add_theme_stylebox_override("panel", Style.box(Style.GOLD, 8, Style.GOLD.darkened(0.35), 1, 3))
	badge.add_child(_center(Style.label("+%d VP" % m["vp"], 14, Style.INK, true)))
	inner.add_child(badge)
	_ignore_mouse(body)
	_fit.call_deferred()


func build_lie(i: int) -> void:
	_clear()
	_dark = false
	_apply_style()
	var lie: Dictionary = Rules.LIES[i]
	var col: Color = Style.LIE_COLORS[i]
	var inner := _header(String(lie["name"]).to_upper(), col, Color.WHITE if i == 3 else Style.INK)
	inner.add_theme_constant_override("separation", 2)
	inner.add_child(_center(Style.label(str(i), 36, Style.INK, true)))
	var q := _center(Style.label("\u201c%s\u201d" % lie["quote"], 11, Style.INK.lightened(0.15)), true)
	q.custom_minimum_size.y = 44
	q.size_flags_vertical = Control.SIZE_EXPAND_FILL
	inner.add_child(q)
	boost_label = _center(Style.label("", 15, col.darkened(0.3), true))
	inner.add_child(boost_label)
	set_boost(i, 0)
	_ignore_mouse(body)
	_fit.call_deferred()


## delta < 0: the boost is weaker than the Lie Size (amber). delta > 0: stronger (green).
func set_boost(b: int, delta: int = 0) -> void:
	if boost_label == null:
		return
	boost_label.clip_text = true
	boost_label.text = "BOOST +%d" % b
	var col: Color = Style.INK.lightened(0.1)
	if delta < 0:
		col = Color8(190, 110, 20)
	elif delta > 0:
		col = Color8(35, 120, 55)
	boost_label.add_theme_color_override("font_color", col)


func build_joker() -> void:
	_clear()
	_dark = true
	_apply_style()
	var inner := _header("JOKER", Style.RED, Color.WHITE)
	var t := _center(Style.label("PROPAGANDA", 11, Style.GOLD, true), true, 16.0)
	t.size_flags_vertical = Control.SIZE_EXPAND_FILL
	t.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	inner.add_child(t)
	inner.add_child(_center(Style.label("+1 to the roll", 11, Style.TEXT), true))
	inner.add_child(_center(Style.label("d6 1-2: exposed", 10, Style.MUTED), true))
	_ignore_mouse(body)
	_fit.call_deferred()


func build_back(title: String, sub: String = "") -> void:
	_clear()
	_dark = true
	_apply_style()
	var m := MarginContainer.new()
	for s in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + s, 8)
	m.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(m)
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", Style.box(Color(0, 0, 0, 0), 8, Style.GOLD.darkened(0.35), 2, 6))
	m.add_child(frame)
	var c := CenterContainer.new()
	frame.add_child(c)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	c.add_child(v)
	v.add_child(_center(Style.label(title, 17, Style.GOLD, true), true, 48.0))
	if sub != "":
		v.add_child(_center(Style.label(sub, 12, Style.MUTED), true, 48.0))
	_ignore_mouse(body)
	_fit.call_deferred()


func build_news(text: String) -> void:
	_clear()
	_dark = false
	_apply_style()
	var inner := _header("BREAKING NEWS", Style.RED, Color.WHITE)
	var l := _center(Style.label("\u201c%s\u201d" % text, 15, Style.INK, true), true)
	l.size_flags_vertical = Control.SIZE_EXPAND_FILL
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	inner.add_child(l)
	inner.add_child(_center(Style.label("(unverified)", 11, Style.INK.lightened(0.35))))
	_ignore_mouse(body)
	_fit.call_deferred()


func build_squad(sq: Dictionary) -> void:
	_clear()
	_dark = false
	_apply_style()
	var col: Color = sq["color"]
	var inner := _header("SQUAD", col, Style.INK)
	inner.add_theme_constant_override("separation", 3)
	inner.add_child(_center(Style.label(String(sq["name"]).to_upper(), 19, Style.INK, true)))
	inner.add_child(_center(Style.label("\u201c%s\u201d" % sq["tagline"], 11, Style.INK.lightened(0.3)), true))
	var line := ColorRect.new()
	line.color = Color(0, 0, 0, 0.18)
	line.custom_minimum_size = Vector2(0, 1)
	inner.add_child(line)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 7)
	rows.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rows.alignment = BoxContainer.ALIGNMENT_CENTER
	inner.add_child(rows)
	for ch in sq["chips"]:
		var tint: Color = Color8(35, 110, 55) if ch[3] else Color8(160, 50, 40)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 4)
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		if ch[0] != "":
			row.add_child(Glyph.new(ch[0], Style.INK.lightened(0.15), 22.0))
			row.add_child(Glyph.new("arrow", Style.INK.lightened(0.45), 16.0))
		row.add_child(Glyph.new(ch[1], tint, 24.0))
		if ch[2] != "":
			row.add_child(Style.label(ch[2], 20, tint, true))
		rows.add_child(row)
	_ignore_mouse(body)
	_fit.call_deferred()
