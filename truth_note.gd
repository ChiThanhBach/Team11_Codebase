extends Control
## "The Truth": a classified file. It is stamped CLASSIFIED until you commit to a lie,
## then the stamp lifts and shows how dangerous the mission really is.

const Style = preload("res://style.gd")
const Glyph = preload("res://glyph.gd")
const Sfx = preload("res://sfx.gd")

var _panel: PanelContainer
var _pips: HBoxContainer
var _line: HBoxContainer
var _seal: PanelContainer
var _sealed: bool = true
var _risk: int = 1


func _init() -> void:
	custom_minimum_size = Vector2(250, 84)
	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", Style.box(Color8(226, 208, 160), 8, Color8(120, 96, 52), 2, 10))
	add_child(_panel)
	_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	_panel.add_child(v)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	v.add_child(head)
	head.add_child(Style.label("THE TRUTH", 13, Color8(120, 40, 30), true))
	head.add_child(Style.spacer())
	_pips = HBoxContainer.new()
	_pips.add_theme_constant_override("separation", 4)
	head.add_child(_pips)
	_line = HBoxContainer.new()
	_line.add_theme_constant_override("separation", 6)
	v.add_child(_line)

	_seal = PanelContainer.new()
	_seal.add_theme_stylebox_override("panel", Style.box(Color8(70, 66, 56), 8, Color8(30, 28, 22), 2, 8))
	_seal.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_seal)
	_seal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var cc := CenterContainer.new()
	_seal.add_child(cc)
	var stamp := PanelContainer.new()
	stamp.add_theme_stylebox_override("panel", Style.box(Color(0.75, 0.2, 0.18, 0.1), 4, Color8(200, 70, 60), 3, 5))
	stamp.add_child(Style.label("CLASSIFIED", 22, Color8(200, 70, 60), true))
	cc.add_child(stamp)
	stamp.pivot_offset = stamp.get_combined_minimum_size() / 2.0
	stamp.rotation = deg_to_rad(-7.0)


## New round: seal the file again.
func set_mission(risk: int) -> void:
	_risk = risk
	for c in _pips.get_children():
		c.queue_free()
	for i in 3:
		var p := Panel.new()
		p.custom_minimum_size = Vector2(14, 14)
		var on: bool = i < risk
		p.add_theme_stylebox_override("panel", Style.box(Color8(170, 48, 40) if on else Color(0, 0, 0, 0.15), 8))
		_pips.add_child(p)
	_set_sealed(true)


## A lie (or the truth) has been chosen: unseal and say what it means.
func reveal(lie: int) -> void:
	for c in _line.get_children():
		c.queue_free()
	var red := Color8(160, 50, 40)
	var ink := Color8(70, 56, 30)
	if lie == 0:
		_line.add_child(Glyph.new("honest", Color8(35, 110, 55), 22.0))
		_line.add_child(Style.label("No lie to catch", 17, Color8(35, 110, 55), true))
	elif _risk >= 3:
		_line.add_child(Glyph.new("caught", red, 22.0))
		_line.add_child(Style.label("Always caught", 17, red, true))
	elif _risk == 2:
		_line.add_child(Glyph.new("caught", Color8(170, 110, 20), 22.0))
		_line.add_child(Style.label("Caught on d6 1-3", 17, Color8(150, 90, 10), true))
	else:
		_line.add_child(Glyph.new("fail", ink, 22.0))
		_line.add_child(Style.label("Caught if you fail", 17, ink, true))
	_set_sealed(false)


func _set_sealed(on: bool) -> void:
	if on == _sealed:
		return
	_sealed = on
	if on:
		_seal.visible = true
		_seal.modulate.a = 1.0
		_seal.position = Vector2.ZERO
		return
	Sfx.play("flip")
	var t := create_tween().set_parallel(true)
	t.tween_property(_seal, "position:y", -22.0, 0.25).set_ease(Tween.EASE_OUT)
	t.tween_property(_seal, "modulate:a", 0.0, 0.25)
	t.chain().tween_callback(func(): _seal.visible = false)
