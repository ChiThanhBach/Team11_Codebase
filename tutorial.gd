extends Control
## The guided tutorial: two real rounds on the real table. A spotlight dims everything
## except the thing being explained, a short hint sits next to it, and only the action the
## hint asks for is allowed. Added on top of a Game created with `tutorial = true`.

signal finished(action: String)   # "play", "menu" or "replay"
signal rules_requested

const Style = preload("res://style.gd")
const Stats = preload("res://stats.gd")
const Sfx = preload("res://sfx.gd")

var run_in_progress: bool = false   # set by the screen manager before the final card

var game
var _steps: Array = []
var _i: int = -1
var _dims: Array = []
var _ring: Panel
var _hint: PanelContainer
var _hint_label: Label
var _hint_count: Label
var _hint_next: Button
var _final: Control
var _ring_tween: Tween


func _init(g = null) -> void:
	game = g


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for k in 4:
		var d := ColorRect.new()
		d.color = Color(0, 0, 0, 0.66)
		d.mouse_filter = Control.MOUSE_FILTER_STOP
		add_child(d)
		_dims.append(d)
	_ring = Panel.new()
	_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := Style.box(Color(0, 0, 0, 0), 12, Style.GOLD, 3)
	_ring.add_theme_stylebox_override("panel", sb)
	add_child(_ring)
	_ring_tween = create_tween().set_loops()
	_ring_tween.tween_property(_ring, "modulate:a", 0.35, 0.6)
	_ring_tween.tween_property(_ring, "modulate:a", 1.0, 0.6)
	_build_hint()
	_define_steps()
	game.tutorial_gate = _gate
	game.tutorial_event.connect(_on_event)
	_go(0)


func _exit_tree() -> void:
	if game != null and is_instance_valid(game):
		game.tutorial_gate = Callable()


# ------------------------------------------------------------------- the script

func _define_steps() -> void:
	var g = game
	_steps = [
		{"t": func(): return [g.mission_card], "text": "Your mission. Roll 2d6 plus your bonuses and beat the Target to earn the VP."},
		{"t": func(): return [g.mission_card], "text": "Risk is how dangerous it really is. On Risk 1, a lie is only caught if you fail."},
		{"t": func(): return [g.squad_card], "text": "Each mission has a squad. The icons show how they react: green helps you, red hurts.", "side": "below"},
		{"t": func(): return [g.lie_cards[2]], "text": "The soldiers only know what you tell them. Pick the Big Lie.", "wait": "lie", "arg": 2, "side": "above"},
		{"t": func(): return [g.bubble], "text": "That is what they hear. The boost is added to your roll.", "side": "below"},
		{"t": func(): return [g.dice_a, g.dice_b, g.morale_chip], "text": "Your roll: two dice, plus Morale, plus the boost. Morale rises with wins and falls with losses.", "side": "above"},
		{"t": func(): return [g.action_button], "text": "Send them out.", "wait": "deploy", "side": "above"},
		{"watch": true, "wait": "result"},
		{"t": func(): return [g.roll_panel], "text": _result_text, "side": "left"},
		{"t": func(): return [g.action_button], "text": "On to the next round.", "wait": "round", "side": "above"},
		{"t": func(): return [g.mission_card], "text": "Risk 3. Any lie here is caught, even if you win. Is the boost worth it? Today it is."},
		{"t": func(): return [g.lie_cards[2]], "text": "Tell the Big Lie again. You need the boost to reach Target 11.", "wait": "lie", "arg": 2, "side": "above"},
		{"t": func(): return [g.joker_cards[0]], "text": "Play a Joker. Fake news adds +1 to the roll, but it can be exposed.", "wait": "joker", "arg": 0, "side": "above"},
		{"t": func(): return [g.action_button], "text": "Send them out.", "wait": "deploy", "side": "above"},
		{"watch": true, "wait": "result"},
		{"t": func(): return [g.roll_panel], "text": _result_text, "side": "left"},
		{"t": func(): return [g.cred_meter], "text": "Credibility is your trust. Caught lies cost it, honest wins earn it back, and at 0 you lose.", "side": "right"},
		{"final": true},
	]


func _result_text() -> String:
	var r: Dictionary = game.last_rec
	var s: String = "SUCCESS! You earned the VP and Morale rose." if r.get("success", false) else "FAILED. No VP, and Morale dropped."
	if int(r.get("lie", 0)) > 0:
		if r.get("exposed", false):
			s += " Your lie was caught and cost %d Credibility." % int(r.get("cred_lost", 0))
		else:
			s += " They believed your lie."
	if r.get("news_exposed", false):
		s += " The fake news was exposed too."
	return s


# ----------------------------------------------------------------------- flow

func _gate(kind: String, arg: int) -> bool:
	if _i < 0 or _i >= _steps.size():
		return false
	var s: Dictionary = _steps[_i]
	var w: String = s.get("wait", "next")
	match kind:
		"lie":
			return w == "lie" and int(s.get("arg", -1)) == arg
		"joker":
			return w == "joker" and int(s.get("arg", -1)) == arg
		"action":
			return w == "deploy" or w == "round"
	return false


func _on_event(what: String, _arg: int) -> void:
	if _i < 0 or _i >= _steps.size():
		return
	if what == "round" and _i == 0:
		return            # the first round had already started before we looked
	if _steps[_i].get("wait", "next") == what:
		_go(_i + 1)


func _go(i: int) -> void:
	_i = i
	if _i >= _steps.size():
		return
	var s: Dictionary = _steps[_i]
	_hint.visible = false
	_final_hide()
	if s.get("final", false):
		_show_final()
		return
	if s.get("watch", false):
		_set_dim(false)
		return
	_set_dim(true)
	var text: String = s["text"].call() if s["text"] is Callable else String(s["text"])
	_hint_label.text = text
	_hint_count.text = "TUTORIAL  %d / %d" % [_step_number(), _total_numbers()]
	var needs_click: bool = s.get("wait", "next") == "next"
	_hint_next.visible = needs_click
	_hint.visible = true
	if needs_click:
		_hint_next.grab_focus.call_deferred()
	_hint.modulate.a = 0.0
	create_tween().tween_property(_hint, "modulate:a", 1.0, 0.2)
	if needs_click:
		Sfx.play("flip")


func _step_number() -> int:
	var n: int = 0
	for k in _i + 1:
		if not _steps[k].get("watch", false):
			n += 1
	return n


func _total_numbers() -> int:
	var n: int = 0
	for s in _steps:
		if not s.get("watch", false) and not s.get("final", false):
			n += 1
	return n


func _unhandled_input(event: InputEvent) -> void:
	# Gamepad: B skips the tutorial (A presses the focused "Got it" button)
	if event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_B:
		if _hint.visible and not game.pause_menu.visible:
			get_viewport().set_input_as_handled()
			_skip()


func _unhandled_key_input(event: InputEvent) -> void:
	if not event.pressed or event.echo:
		return
	if event.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER] and _hint.visible and _hint_next.visible:
		get_viewport().set_input_as_handled()
		_advance()


func _advance() -> void:
	Sfx.play("click")
	_go(_i + 1)


# --------------------------------------------------------------------- visuals

func _set_dim(on: bool) -> void:
	for d in _dims:
		d.visible = on
	_ring.visible = on


func _process(_delta: float) -> void:
	if _i < 0 or _i >= _steps.size():
		return
	var s: Dictionary = _steps[_i]
	if s.get("watch", false) or s.get("final", false):
		return
	var hole := _hole(s["t"].call())
	var vs: Vector2 = get_viewport_rect().size
	_dims[0].position = Vector2.ZERO
	_dims[0].size = Vector2(vs.x, maxf(hole.position.y, 0.0))
	_dims[1].position = Vector2(0, hole.end.y)
	_dims[1].size = Vector2(vs.x, maxf(vs.y - hole.end.y, 0.0))
	_dims[2].position = Vector2(0, hole.position.y)
	_dims[2].size = Vector2(maxf(hole.position.x, 0.0), hole.size.y)
	_dims[3].position = Vector2(hole.end.x, hole.position.y)
	_dims[3].size = Vector2(maxf(vs.x - hole.end.x, 0.0), hole.size.y)
	_ring.position = hole.position
	_ring.size = hole.size
	if _hint.visible:
		_place_hint(hole, String(s.get("side", "")))


## The rectangle around one or more controls, with a little breathing room.
func _hole(targets: Array) -> Rect2:
	var r: Rect2 = (targets[0] as Control).get_global_rect()
	for k in range(1, targets.size()):
		r = r.merge((targets[k] as Control).get_global_rect())
	return r.grow(8.0)


func _place_hint(hole: Rect2, side: String) -> void:
	_hint.size = _hint.get_combined_minimum_size()
	var sz: Vector2 = _hint.size
	var vs: Vector2 = get_viewport_rect().size
	var m: float = 14.0
	var c: Vector2 = hole.get_center()
	var spots: Dictionary = {
		"below": Vector2(c.x - sz.x / 2.0, hole.end.y + m),
		"above": Vector2(c.x - sz.x / 2.0, hole.position.y - sz.y - m),
		"left": Vector2(hole.position.x - sz.x - m, c.y - sz.y / 2.0),
		"right": Vector2(hole.end.x + m, c.y - sz.y / 2.0),
	}
	var order: Array = ["below", "above", "left", "right"]
	if side != "":
		order.erase(side)
		order.push_front(side)
	var pos: Vector2 = Vector2((vs.x - sz.x) / 2.0, (vs.y - sz.y) / 2.0)
	for k in order:
		var p: Vector2 = spots[k]
		p.x = clampf(p.x, m, vs.x - sz.x - m)
		p.y = clampf(p.y, m, vs.y - sz.y - m)
		if not Rect2(p, sz).intersects(hole):
			pos = p
			break
	_hint.position = pos


func _build_hint() -> void:
	_hint = PanelContainer.new()
	_hint.add_theme_stylebox_override("panel", Style.box(Style.PANEL, 14, Style.GOLD, 2, 16))
	_hint.visible = false
	add_child(_hint)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	_hint.add_child(v)
	var head := HBoxContainer.new()
	v.add_child(head)
	_hint_count = Style.label("", 12, Style.GOLD, true)
	head.add_child(_hint_count)
	head.add_child(Style.spacer())
	var skip := Button.new()
	skip.text = "Skip"
	skip.flat = true
	skip.add_theme_font_size_override("font_size", 13)
	skip.add_theme_color_override("font_color", Style.MUTED)
	skip.pressed.connect(_skip)
	head.add_child(skip)
	_hint_label = Style.label("", 21, Style.TEXT)
	_hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint_label.custom_minimum_size = Vector2(340, 0)
	v.add_child(_hint_label)
	_hint_next = Button.new()
	_hint_next.text = "Got it"
	_hint_next.custom_minimum_size = Vector2(120, 40)
	Style.style_button(_hint_next, Style.GOLD, Style.INK, 18)
	_hint_next.size_flags_horizontal = Control.SIZE_SHRINK_END
	_hint_next.pressed.connect(_advance)
	v.add_child(_hint_next)


func _skip() -> void:
	Stats.mark_tutorial_done()
	finished.emit("menu")


# ------------------------------------------------------------------- final card

func _show_final() -> void:
	Stats.mark_tutorial_done()
	_set_dim(false)
	_final = Control.new()
	add_child(_final)
	_final.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.72)
	_final.add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var cc := CenterContainer.new()
	_final.add_child(cc)
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Style.box(Style.PANEL, 16, Style.GOLD.darkened(0.2), 3, 34))
	cc.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	panel.add_child(v)
	var h := Style.label("You are ready, Officer", 38, Style.GOLD, true)
	h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(h)
	var sub := Style.label("Six rounds. Eight Victory Points. Lie wisely.", 19, Style.MUTED)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(sub)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 6)
	v.add_child(gap)
	var first: Button
	if run_in_progress:
		first = _btn("Back to menu", Style.GOLD, Style.INK, func(): finished.emit("menu"))
		v.add_child(first)
	else:
		first = _btn("Start playing", Style.GOLD, Style.INK, func(): finished.emit("play"))
		v.add_child(first)
		v.add_child(_btn("Back to menu", Style.PANEL_LIGHT, Style.TEXT, func(): finished.emit("menu")))
	v.add_child(_btn("Replay tutorial", Style.PANEL_LIGHT, Style.TEXT, func(): finished.emit("replay")))
	v.add_child(_btn("Read the full rules", Style.PANEL_LIGHT, Style.TEXT, func(): rules_requested.emit()))
	first.grab_focus.call_deferred()
	Sfx.play("win")


func _final_hide() -> void:
	if _final != null:
		_final.queue_free()
		_final = null


func _btn(text: String, color: Color, text_color: Color, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(320, 52)
	Style.style_button(b, color, text_color, 20)
	b.pressed.connect(cb)
	return b
