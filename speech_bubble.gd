extends Control
## A speech bubble that points at the soldiers: the lie they will hear.

const Style = preload("res://style.gd")
const Glyph = preload("res://glyph.gd")

var _quote: Label
var _chips: HBoxContainer
var _panel: PanelContainer
const TAIL := 16.0


func _init() -> void:
	custom_minimum_size = Vector2(0, 84)
	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", Style.box(Style.PAPER, 16, Style.INK.lightened(0.2), 2, 12))
	add_child(_panel)
	_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel.offset_left = TAIL
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	_panel.add_child(h)
	_quote = Style.label("", 22, Style.INK, true)
	_quote.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_quote.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_quote.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(_quote)
	_chips = HBoxContainer.new()
	_chips.add_theme_constant_override("separation", 6)
	_chips.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(_chips)


func _draw() -> void:
	var cy: float = size.y * 0.5
	draw_colored_polygon(PackedVector2Array([Vector2(TAIL + 2.0, cy - 12.0), Vector2(0, cy + 6.0), Vector2(TAIL + 2.0, cy + 14.0)]), Style.PAPER)
	draw_polyline(PackedVector2Array([Vector2(TAIL + 1.0, cy - 12.0), Vector2(0, cy + 6.0), Vector2(TAIL + 1.0, cy + 14.0)]), Style.INK.lightened(0.2), 2.0)


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		queue_redraw()


## No lie chosen yet.
func show_empty() -> void:
	_quote.text = "…"
	_quote.add_theme_color_override("font_color", Style.INK.lightened(0.5))
	_clear_chips()


func show_lie(quote: String, boost: int, capped: bool, news: int, news_ignored: bool) -> void:
	_quote.text = "“%s”" % quote
	_quote.add_theme_color_override("font_color", Style.INK)
	_clear_chips()
	if boost > 0 or not capped:
		_chip("boost", "%+d" % boost if boost != 0 else "0", Color8(35, 110, 55) if boost > 0 else Color8(110, 100, 80))
	if capped:
		_chip("cred", "capped", Color8(170, 110, 20))
	if news > 0:
		_chip("news", "%+d" % news, Color8(35, 110, 55))
	elif news_ignored:
		_chip("news", "0", Color8(160, 50, 40))
	_pop()


func _chip(kind: String, text: String, col: Color) -> void:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Style.box(Color(col.r, col.g, col.b, 0.14), 10, col, 2, 6))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 4)
	p.add_child(h)
	h.add_child(Glyph.new(kind, col, 20.0))
	h.add_child(Style.label(text, 18, col, true))
	_chips.add_child(p)


func _clear_chips() -> void:
	for c in _chips.get_children():
		c.queue_free()


func _pop() -> void:
	_panel.pivot_offset = Vector2(0, size.y / 2.0)
	_panel.scale = Vector2(0.94, 0.94)
	create_tween().tween_property(_panel, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
