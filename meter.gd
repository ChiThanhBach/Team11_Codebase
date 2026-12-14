extends VBoxContainer
## A labelled row of pips (Morale, Credibility, VP).

const Style = preload("res://style.gd")

var max_value: int = 6
var value: int = 0
var color: Color = Color.WHITE
var value_label: Label
var pips: Array = []


func _init(title: String = "", max_v: int = 6, col: Color = Color.WHITE) -> void:
	max_value = max_v
	color = col
	add_theme_constant_override("separation", 4)
	var head := HBoxContainer.new()
	add_child(head)
	var tl := Style.label(title.to_upper(), 12, Style.MUTED)
	tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(tl)
	value_label = Style.label("", 17, Style.TEXT, true)
	head.add_child(value_label)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	add_child(row)
	for i in max_v:
		var p := Panel.new()
		p.custom_minimum_size = Vector2(0, 16)
		p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		p.add_theme_stylebox_override("panel", _pip_box(false))
		row.add_child(p)
		pips.append(p)
	set_value(0, false)


func _pip_box(filled: bool) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.set_corner_radius_all(5)
	sb.set_border_width_all(1)
	if filled:
		sb.bg_color = color
		sb.border_color = color.lightened(0.35)
	else:
		sb.bg_color = Color(0, 0, 0, 0.35)
		sb.border_color = Color(1, 1, 1, 0.08)
	return sb


func set_value(v: int, animate: bool = true, text: String = "") -> void:
	var old: int = value
	value = v
	value_label.text = text if text != "" else "%d/%d" % [v, max_value]
	for i in max_value:
		var filled: bool = i < v
		pips[i].add_theme_stylebox_override("panel", _pip_box(filled))
		if animate and is_inside_tree() and filled != (i < old):
			var p: Panel = pips[i]
			p.pivot_offset = p.size / 2.0
			p.scale = Vector2(1.5, 1.5)
			create_tween().tween_property(p, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if animate and is_inside_tree() and v != old:
		value_label.modulate = Color(1.8, 1.8, 1.8)
		create_tween().tween_property(value_label, "modulate", Color.WHITE, 0.5)
