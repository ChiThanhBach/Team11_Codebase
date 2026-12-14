extends RefCounted
## Colors, fonts and small UI helpers.

const Sfx = preload("res://sfx.gd")

const BG := Color8(13, 22, 17)
const FELT := Color8(30, 62, 46)
const FELT_EDGE := Color8(18, 38, 28)
const PANEL := Color8(24, 38, 31)
const PANEL_LIGHT := Color8(44, 64, 52)
const PAPER := Color8(243, 234, 210)
const CARD_DARK := Color8(30, 26, 40)
const INK := Color8(43, 36, 24)
const GOLD := Color8(224, 178, 82)
const RED := Color8(196, 74, 64)
const GREEN := Color8(98, 178, 110)
const BLUE := Color8(94, 158, 214)
const TEXT := Color8(233, 228, 210)
const MUTED := Color8(150, 176, 156)

const LIE_COLORS := [Color8(98, 178, 110), Color8(176, 188, 84), Color8(228, 152, 62), Color8(196, 74, 64)]
const RISK_COLORS := [Color8(0, 0, 0), Color8(98, 178, 110), Color8(228, 168, 62), Color8(196, 74, 64)]

static var _display_font: Font = null


static func display_font() -> Font:
	if _display_font == null:
		var f := SystemFont.new()
		f.font_names = PackedStringArray(["Georgia", "Palatino Linotype", "Palatino", "Times New Roman", "serif"])
		f.font_weight = 700
		_display_font = f
	return _display_font


static func box(color: Color, radius: int = 10, border_color: Color = Color(0, 0, 0, 0), border: int = 0, pad: int = -1) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(radius)
	if border > 0:
		sb.border_color = border_color
		sb.set_border_width_all(border)
	if pad >= 0:
		sb.set_content_margin_all(pad)
	return sb


static func label(text: String, size: int = 16, color: Color = TEXT, display: bool = false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if display:
		l.add_theme_font_override("font", display_font())
	return l


static func rich(size: int = 16) -> RichTextLabel:
	var rt := RichTextLabel.new()
	rt.bbcode_enabled = true
	rt.fit_content = true
	rt.scroll_active = false
	rt.add_theme_color_override("default_color", TEXT)
	for k in ["normal_font_size", "bold_font_size", "italics_font_size", "bold_italics_font_size"]:
		rt.add_theme_font_size_override(k, size)
	return rt


static func style_button(b: Button, color: Color = GOLD, text_color: Color = INK, font_size: int = 20) -> void:
	b.add_theme_stylebox_override("normal", box(color, 10, color.darkened(0.35), 2, 12))
	b.add_theme_stylebox_override("hover", box(color.lightened(0.16), 10, color.darkened(0.2), 2, 12))
	b.add_theme_stylebox_override("pressed", box(color.darkened(0.15), 10, color.darkened(0.4), 2, 12))
	b.add_theme_stylebox_override("disabled", box(Color8(60, 70, 62), 10, Color8(40, 48, 42), 2, 12))
	b.add_theme_stylebox_override("focus", box(Color(0, 0, 0, 0), 10, Color(1, 1, 1, 0.95), 3, 12))
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(k, text_color)
	b.add_theme_color_override("font_disabled_color", Color8(120, 134, 124))
	b.add_theme_font_override("font", display_font())
	b.add_theme_font_size_override("font_size", font_size)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.pressed.connect(func(): Sfx.play("click"))


static func style_toggle(b: Button, font_size: int = 16) -> void:
	b.add_theme_stylebox_override("normal", box(PANEL_LIGHT, 8, Color(1, 1, 1, 0.08), 1, 8))
	b.add_theme_stylebox_override("hover", box(PANEL_LIGHT.lightened(0.15), 8, Color(1, 1, 1, 0.15), 1, 8))
	b.add_theme_stylebox_override("pressed", box(GOLD, 8, GOLD.darkened(0.3), 2, 8))
	b.add_theme_stylebox_override("hover_pressed", box(GOLD.lightened(0.1), 8, GOLD.darkened(0.3), 2, 8))
	b.add_theme_stylebox_override("focus", box(Color(0, 0, 0, 0), 8, Color(1, 1, 1, 0.95), 3, 8))
	b.add_theme_color_override("font_color", TEXT)
	b.add_theme_color_override("font_hover_color", TEXT)
	b.add_theme_color_override("font_pressed_color", INK)
	b.add_theme_color_override("font_hover_pressed_color", INK)
	b.add_theme_font_override("font", display_font())
	b.add_theme_font_size_override("font_size", font_size)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.pressed.connect(func(): Sfx.play("select"))


static func spacer(horizontal: bool = true) -> Control:
	var c := Control.new()
	if horizontal:
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	else:
		c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return c
