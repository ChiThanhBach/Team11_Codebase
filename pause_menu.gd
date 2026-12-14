extends Control
## Pause menu shown over the game: Resume, How to Play, Main Menu.

signal resume_pressed
signal guide_pressed
signal menu_pressed

const Style = preload("res://style.gd")

var _first: Button


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.72)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var cc := CenterContainer.new()
	add_child(cc)
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Style.box(Style.PANEL, 16, Style.GOLD.darkened(0.2), 3, 36))
	cc.add_child(panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	panel.add_child(v)

	var title := Style.label("PAUSED", 48, Style.GOLD, true)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(title)
	var sub := Style.label("The briefing room is quiet.", 18, Style.MUTED, true)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(sub)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 8)
	v.add_child(gap)

	_first = _button("Resume", Style.GOLD, Style.INK, func(): resume_pressed.emit())
	v.add_child(_first)
	v.add_child(_button("How to Play", Style.PANEL_LIGHT, Style.TEXT, func(): guide_pressed.emit()))
	v.add_child(_button("Main Menu", Color8(158, 48, 44), Color8(250, 234, 226), func(): menu_pressed.emit()))
	var hint := Style.label("Esc to resume. Main Menu keeps your run.", 14, Style.MUTED)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(hint)
	for line in ["Mouse / keys: click cards, 0-3 lie, J Joker, Space send, Esc pause", "Gamepad: D-pad pick lie, X Joker, A send, Start pause, Y sound, Back music"]:
		var l := Style.label(line, 13, Style.MUTED)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(l)
	visibility_changed.connect(func(): if visible: focus_first.call_deferred())


func focus_first() -> void:
	if _first != null and is_inside_tree() and visible:
		_first.grab_focus()


func _button(text: String, color: Color, text_color: Color, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(320, 56)
	Style.style_button(b, color, text_color, 22)
	b.pressed.connect(cb)
	return b
