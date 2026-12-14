extends Control
## Title screen.

signal play_pressed
signal resume_pressed
signal new_run_pressed
signal guide_pressed
signal quit_pressed

const Style = preload("res://style.gd")
const Card = preload("res://card.gd")
const IconButton = preload("res://icon_button.gd")
const Stats = preload("res://stats.gd")

var _fan_cards: Array = []
var can_resume: bool = false     # a run is in progress and can be picked up again
var _confirm: Control
var _first_button: Button


func _init(resume_available: bool = false) -> void:
	can_resume = resume_available


func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = Style.BG
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var cc := CenterContainer.new()
	add_child(cc)
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	cc.add_child(v)

	# Fan of lie cards
	var fan := Control.new()
	fan.custom_minimum_size = Vector2(620, 215)
	v.add_child(fan)
	var offsets := [26, 4, 4, 26]
	for i in 4:
		var c := Card.new(Vector2(126, 178))
		c.build_lie(i)
		c.position = Vector2(66 + i * 122, offsets[i])
		c.rotation = deg_to_rad(-14.0 + i * 9.3)
		fan.add_child(c)
		_fan_cards.append(c)

	var title := Style.label("MORALE OFFICER", 68, Style.GOLD, true)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	title.add_theme_constant_override("outline_size", 10)
	v.add_child(title)

	var tag := Style.label("The best part of \u201cbelieve\u201d is the lie.", 22, Style.MUTED, true)
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(tag)

	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 18)
	v.add_child(gap)

	var bv := VBoxContainer.new()
	bv.add_theme_constant_override("separation", 10)
	bv.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(bv)
	if can_resume:
		_first_button = _button("Resume", Style.GOLD, Style.INK, func(): resume_pressed.emit())
		bv.add_child(_first_button)
		bv.add_child(_button("New Run", Style.PANEL_LIGHT, Style.TEXT, _ask_new_run))
	else:
		_first_button = _button("Play", Style.GOLD, Style.INK, func(): play_pressed.emit())
		bv.add_child(_first_button)
	var htp := _button("How to Play", Style.PANEL_LIGHT, Style.TEXT, func(): guide_pressed.emit())
	bv.add_child(htp)
	htp.tooltip_text = "A short guided practice game"
	if not Stats.tutorial_done():
		# new players: gently draw the eye to the tutorial until it has been played once
		var pulse := create_tween().set_loops()
		pulse.tween_property(htp, "modulate", Color(1.4, 1.3, 0.8), 0.8)
		pulse.tween_property(htp, "modulate", Color.WHITE, 0.8)
	if not OS.has_feature("web"):
		bv.add_child(_button("Quit", Color8(158, 48, 44), Color8(250, 234, 226), func(): quit_pressed.emit()))

	var mb := IconButton.new("music")
	add_child(mb)
	mb.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	mb.offset_right = -76
	mb.offset_bottom = -20
	mb.offset_left = -122
	mb.offset_top = -66
	var sb := IconButton.new("sound")
	add_child(sb)
	sb.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	sb.offset_right = -20
	sb.offset_bottom = -20
	sb.offset_left = -66
	sb.offset_top = -66

	for i in _fan_cards.size():
		_fan_cards[i].appear(0.08 * i)
	regrab_focus.call_deferred()


func _button(text: String, color: Color, text_color: Color, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(320, 56)
	Style.style_button(b, color, text_color, 22)
	b.pressed.connect(cb)
	return b


## "Abandon this run?" so a misclick does not wipe the game.
func _ask_new_run() -> void:
	if _confirm != null:
		return
	_confirm = Control.new()
	add_child(_confirm)
	_confirm.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.72)
	_confirm.add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var cc := CenterContainer.new()
	_confirm.add_child(cc)
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Style.box(Style.PANEL, 16, Style.GOLD.darkened(0.2), 3, 32))
	cc.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	panel.add_child(v)
	var q := Style.label("Abandon this run?", 34, Style.GOLD, true)
	q.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(q)
	var sub := Style.label("Your current progress will be lost.", 18, Style.MUTED)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(sub)
	var keep := _button("Keep my run", Style.GOLD, Style.INK, _close_confirm)
	v.add_child(keep)
	keep.grab_focus.call_deferred()
	v.add_child(_button("Start new run", Color8(158, 48, 44), Color8(250, 234, 226), func(): new_run_pressed.emit()))


func _close_confirm() -> void:
	if _confirm != null:
		_confirm.queue_free()
		_confirm = null
		regrab_focus()


## Put the keyboard / gamepad cursor on the main button (the title is driven by focus).
func regrab_focus() -> void:
	if _first_button != null and is_inside_tree() and _confirm == null:
		_first_button.grab_focus()
