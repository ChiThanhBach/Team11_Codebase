extends PanelContainer
## "The Roll": the target, a bar that fills as each bonus is added, and the stamps and
## effect chips that show what happened. Replaces the old wall-of-text field report.

const Style = preload("res://style.gd")
const Sfx = preload("res://sfx.gd")
const Glyph = preload("res://glyph.gd")

const ROWS := [
	["dice", "roll", "DICE", Color8(232, 226, 196)],
	["morale", "morale", "MORALE", Color8(224, 178, 82)],
	["boost", "boost", "LIE", Color8(224, 150, 70)],
	["news", "news", "NEWS", Color8(150, 200, 230)],
	["squad", "cred", "SQUAD", Color8(130, 170, 220)],
]
const BAR_MAX := 24.0

var _target_label: Label
var _total_label: Label
var _bar: Control
var _vals: Dictionary = {}
var _names: Dictionary = {}
var _icons: Dictionary = {}
var _rows: Dictionary = {}
var _stamps: VBoxContainer
var _effects: HFlowContainer
var _shown: float = 0.0
var _fill_col: Color = Style.GOLD
var _target: int = 0
var _tween: Tween


func _init() -> void:
	custom_minimum_size = Vector2(270, 0)
	add_theme_stylebox_override("panel", Style.box(Style.PANEL, 14, Color(0, 0, 0, 0), 0, 14))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	add_child(v)
	var th := HBoxContainer.new()
	v.add_child(th)
	var tl := Style.label("TARGET", 13, Style.MUTED)
	tl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	th.add_child(tl)
	th.add_child(Style.spacer())
	_target_label = Style.label("-", 40, Style.GOLD, true)
	th.add_child(_target_label)

	_bar = Control.new()
	_bar.custom_minimum_size = Vector2(0, 26)
	_bar.draw.connect(_draw_bar)
	v.add_child(_bar)

	for r in ROWS:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		v.add_child(row)
		_rows[r[0]] = row
		var g := Glyph.new(r[1], r[3], 20.0)
		row.add_child(g)
		_icons[r[0]] = g
		var n := Style.label(r[2], 13, Style.MUTED)
		row.add_child(n)
		_names[r[0]] = n
		row.add_child(Style.spacer())
		var val := Style.label("", 18, r[3], true)
		row.add_child(val)
		_vals[r[0]] = val

	var line := ColorRect.new()
	line.color = Color(1, 1, 1, 0.1)
	line.custom_minimum_size = Vector2(0, 1)
	v.add_child(line)
	var tr := HBoxContainer.new()
	v.add_child(tr)
	tr.add_child(Style.label("TOTAL", 14, Style.TEXT))
	tr.add_child(Style.spacer())
	_total_label = Style.label("?", 28, Style.TEXT, true)
	tr.add_child(_total_label)

	_stamps = VBoxContainer.new()
	_stamps.add_theme_constant_override("separation", 0)
	v.add_child(_stamps)
	_effects = HFlowContainer.new()
	_effects.add_theme_constant_override("h_separation", 6)
	_effects.add_theme_constant_override("v_separation", 6)
	v.add_child(_effects)


# ------------------------------------------------------------------ drawing

func _set_shown(x: float) -> void:
	_shown = x
	_bar.queue_redraw()


func _draw_bar() -> void:
	var w: float = _bar.size.x
	var h: float = _bar.size.y
	var r := Rect2(0, 3, w, h - 6)
	_bar.draw_style_box(Style.box(Color(0, 0, 0, 0.45), 8, Color(1, 1, 1, 0.1), 1), r)
	var fw: float = clampf(_shown / BAR_MAX, 0.0, 1.0) * (w - 4.0)
	if fw > 2.0:
		_bar.draw_style_box(Style.box(_fill_col, 6), Rect2(2, 5, fw, h - 10))
	if _target > 0:
		var tx: float = 2.0 + clampf(float(_target) / BAR_MAX, 0.0, 1.0) * (w - 4.0)
		_bar.draw_line(Vector2(tx, 0), Vector2(tx, h), Style.GOLD.lightened(0.4), 3.0)


# --------------------------------------------------------------------- API

func reset(target: int) -> void:
	if _tween != null:
		_tween.kill()
	_target = target
	_target_label.text = str(target)
	_fill_col = Style.GOLD
	_set_shown(0.0)
	_total_label.text = "?"
	_total_label.add_theme_color_override("font_color", Style.TEXT)
	for c in _stamps.get_children():
		c.queue_free()
	for c in _effects.get_children():
		c.queue_free()
	_fill_row("dice", "2d6", true)
	preview(0, 0, 0, 0)


## Before the roll: show what you already know.
func preview(morale: int, boost: int, news: int, squad: int) -> void:
	_fill_row("morale", _signed(morale), morale != 0)
	_fill_row("boost", _signed(boost), boost != 0)
	_fill_row("news", _signed(news), news != 0)
	_fill_row("squad", _signed(squad), squad != 0)
	if _tween == null or not _tween.is_running():
		_fill_col = Style.GOLD.darkened(0.45)
		_set_shown(float(morale + boost + news + squad))


## Add up the roll one part at a time. Awaitable.
func reveal(d1: int, d2: int, morale: int, boost: int, news: int, squad: int) -> void:
	_fill_col = Style.GOLD
	var steps := [
		["dice", "%d+%d" % [d1, d2], d1 + d2],
		["morale", _signed(morale), morale],
		["boost", _signed(boost), boost],
		["news", _signed(news), news],
		["squad", _signed(squad), squad],
	]
	var run: int = 0
	_set_shown(0.0)
	_total_label.text = "0"
	for s in steps:
		run += int(s[2])
		_fill_row(s[0], s[1], s[2] != 0 or s[0] in ["dice", "morale", "boost"])
		if s[2] != 0 or s[0] == "dice":
			Sfx.play("click")
			_tween = create_tween()
			_tween.tween_method(_set_shown, _shown, float(run), 0.28)
			_total_label.text = str(run)
			var tl := _total_label
			tl.pivot_offset = Vector2(tl.size.x, tl.size.y / 2.0)
			tl.scale = Vector2(1.3, 1.3)
			create_tween().tween_property(tl, "scale", Vector2.ONE, 0.2)
			await _tween.finished
			await get_tree().create_timer(0.12).timeout
	var ok: bool = run >= _target
	_fill_col = Style.GREEN if ok else Style.RED
	_total_label.add_theme_color_override("font_color", _fill_col)
	_bar.queue_redraw()


func stamp(text: String, color: Color) -> void:
	var holder := CenterContainer.new()
	holder.custom_minimum_size = Vector2(0, 38)
	_stamps.add_child(holder)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Style.box(Color(color.r, color.g, color.b, 0.12), 6, color, 3, 3))
	var l := Style.label(text, 18, color, true)
	p.add_child(l)
	holder.add_child(p)
	p.pivot_offset = p.get_combined_minimum_size() / 2.0
	p.rotation = deg_to_rad(randf_range(-5.0, 5.0))
	p.scale = Vector2(2.2, 2.2)
	p.modulate.a = 0.0
	var t := create_tween().set_parallel(true)
	t.tween_property(p, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(p, "modulate:a", 1.0, 0.12)
	Sfx.play("thud")


func effect(text: String, color: Color) -> void:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Style.box(Color(color.r, color.g, color.b, 0.2), 12, color, 2, 6))
	p.add_child(Style.label(text, 14, color, true))
	_effects.add_child(p)
	p.modulate.a = 0.0
	create_tween().tween_property(p, "modulate:a", 1.0, 0.2)


# ----------------------------------------------------------------- helpers

func _signed(n: int) -> String:
	return "%+d" % n if n != 0 else "-"


func _fill_row(key: String, text: String, active: bool) -> void:
	_vals[key].text = text
	if key == "news" or key == "squad":
		_rows[key].visible = active
	var a: float = 1.0 if active else 0.35
	_vals[key].modulate.a = a
	_names[key].modulate.a = a
	_icons[key].modulate.a = a
