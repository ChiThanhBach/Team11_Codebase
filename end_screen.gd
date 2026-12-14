extends Control
## The end-of-game screen: your ending, a field record of the run, and the endings you have found.

signal play_again
signal to_menu

const Style = preload("res://style.gd")
const Rules = preload("res://rules.gd")
const Stats = preload("res://stats.gd")
const Sfx = preload("res://sfx.gd")

var _panel: PanelContainer
var _result_label: Label
var _new_label: Label
var _name_label: Label
var _tag_label: Label
var _text_label: Label
var _quote_label: Label
var _who_label: Label
var _final_label: Label
var _found_label: Label
var _collection: HBoxContainer
var _right: VBoxContainer


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.78)
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var cc := CenterContainer.new()
	add_child(cc)
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", Style.box(Style.PANEL, 20, Style.GOLD, 3, 26))
	cc.add_child(_panel)

	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 28)
	_panel.add_child(cols)

	# ---------------------------------------------------------------- left
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(440, 0)
	left.add_theme_constant_override("separation", 8)
	cols.add_child(left)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	left.add_child(head)
	_result_label = Style.label("", 16, Style.GREEN, true)
	head.add_child(_result_label)
	_new_label = Style.label("NEW ENDING", 12, Style.INK, true)
	_new_label.add_theme_stylebox_override("normal", Style.box(Style.GOLD, 6, Color(0, 0, 0, 0), 0, 4))
	head.add_child(_new_label)

	_name_label = Style.label("", 38, Style.GOLD, true)
	_name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_name_label.custom_minimum_size = Vector2(440, 0)
	left.add_child(_name_label)

	_tag_label = Style.label("", 17, Style.MUTED, true)
	_tag_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tag_label.custom_minimum_size = Vector2(440, 0)
	left.add_child(_tag_label)

	_text_label = Style.label("", 15, Style.TEXT)
	_text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text_label.custom_minimum_size = Vector2(440, 0)
	left.add_child(_text_label)

	var quote := PanelContainer.new()
	quote.add_theme_stylebox_override("panel", Style.box(Color(0, 0, 0, 0.28), 8, Color(0, 0, 0, 0), 0, 12))
	left.add_child(quote)
	var qv := VBoxContainer.new()
	qv.add_theme_constant_override("separation", 2)
	quote.add_child(qv)
	_quote_label = Style.label("", 15, Style.TEXT, true)
	_quote_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_quote_label.custom_minimum_size = Vector2(410, 0)
	qv.add_child(_quote_label)
	_who_label = Style.label("", 12, Style.MUTED)
	qv.add_child(_who_label)

	_final_label = Style.label("", 14, Style.MUTED)
	left.add_child(_final_label)
	left.add_child(Style.spacer(false))

	_found_label = Style.label("", 12, Style.MUTED)
	left.add_child(_found_label)
	_collection = HBoxContainer.new()
	_collection.add_theme_constant_override("separation", 8)
	left.add_child(_collection)

	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 10)
	left.add_child(buttons)
	var again := Button.new()
	_again = again
	again.text = "Play again"
	again.custom_minimum_size = Vector2(200, 52)
	Style.style_button(again, Style.GOLD, Style.INK, 20)
	again.pressed.connect(func(): play_again.emit())
	buttons.add_child(again)
	var menu := Button.new()
	menu.text = "Main menu"
	menu.custom_minimum_size = Vector2(200, 52)
	Style.style_button(menu, Style.PANEL_LIGHT, Style.TEXT, 20)
	menu.pressed.connect(func(): to_menu.emit())
	buttons.add_child(menu)

	# --------------------------------------------------------------- divider
	var line := ColorRect.new()
	line.color = Color(1, 1, 1, 0.08)
	line.custom_minimum_size = Vector2(1, 0)
	cols.add_child(line)

	# ----------------------------------------------------------------- right
	_right = VBoxContainer.new()
	_right.custom_minimum_size = Vector2(500, 0)
	_right.add_theme_constant_override("separation", 8)
	cols.add_child(_right)


var _again: Button


func _unhandled_key_input(event: InputEvent) -> void:
	if visible and event.pressed and not event.echo:
		if event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER or event.keycode == KEY_SPACE or event.keycode == KEY_R:
			get_viewport().set_input_as_handled()
			play_again.emit()


# ------------------------------------------------------------------- showing

## `final` holds the closing numbers: vp, cred, morale.
func present(won: bool, reason: String, stats, ending: int, final: Dictionary) -> void:
	_again.grab_focus.call_deferred()
	var e: Dictionary = Rules.ENDINGS[ending]
	var found_before: Array = Stats.discovered()
	var is_new: bool = not (ending in found_before)
	Stats.mark_discovered(ending)
	var found: Array = Stats.discovered()

	_result_label.text = "VICTORY" if won else "DEFEAT"
	_result_label.add_theme_color_override("font_color", Style.GREEN if won else Style.RED)
	_new_label.visible = is_new
	_name_label.text = e["name"]
	_name_label.add_theme_color_override("font_color", e["color"])
	_tag_label.text = e["tagline"]
	_text_label.text = "%s\n\n%s" % [reason, e["text"]]
	_quote_label.text = e["quote"]
	_who_label.text = "- " + String(e["who"])
	_final_label.text = "Victory Points %d/%d     Credibility %d/%d     Morale %d/%d" % [
		final["vp"], Rules.WIN_VP, final["cred"], Rules.MAX_CRED, final["morale"], Rules.MAX_MORALE]
	_found_label.text = "ENDINGS FOUND  %d / %d" % [found.size(), Rules.ENDINGS.size()]
	_build_collection(ending, found)
	_build_record(stats)

	visible = true
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.4)
	_name_label.pivot_offset = Vector2(0, 24)
	_name_label.scale = Vector2(1.12, 1.12)
	create_tween().tween_property(_name_label, "scale", Vector2.ONE, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	Sfx.play("win" if won else "lose")


func _initials(ending_name: String) -> String:
	var words: PackedStringArray = ending_name.split(" ")
	var out: String = ""
	for i in range(1, words.size()):
		out += words[i].substr(0, 1)
	return out


func _build_collection(current: int, found: Array) -> void:
	for c in _collection.get_children():
		_collection.remove_child(c)
		c.queue_free()
	for i in Rules.ENDINGS.size():
		var e: Dictionary = Rules.ENDINGS[i]
		var seen: bool = i in found
		var col: Color = e["color"] if seen else Color8(32, 44, 38)
		var ring: Color = Style.GOLD if i == current else Color(1, 1, 1, 0.12)
		var p := PanelContainer.new()
		p.custom_minimum_size = Vector2(46, 46)
		p.mouse_filter = Control.MOUSE_FILTER_PASS
		p.tooltip_text = e["name"] if seen else "An ending you have not found yet"
		p.add_theme_stylebox_override("panel", Style.box(col, 23, ring, 3 if i == current else 1))
		var l := Style.label(_initials(e["name"]) if seen else "?", 14, Style.INK if seen else Style.MUTED, true)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.add_child(l)
		_collection.add_child(p)


# -------------------------------------------------------------- field record

func _tile(parent: Control, title: String, value: int, color: Color, suffix: String = "") -> void:
	var p := PanelContainer.new()
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.add_theme_stylebox_override("panel", Style.box(Color(0, 0, 0, 0.28), 10, Color(0, 0, 0, 0), 0, 10))
	parent.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	p.add_child(v)
	var num := Style.label("0" + suffix, 30, color, true)
	num.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(num)
	var cap := Style.label(title, 11, Style.MUTED)
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(cap)
	if value > 0:
		num.create_tween().tween_method(func(x: float): num.text = "%d%s" % [int(round(x)), suffix], 0.0, float(value), 0.7).set_delay(0.3)


func _tile_row(values: Array) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_right.add_child(row)
	for v in values:
		_tile(row, v[0], v[1], v[2], v[3] if v.size() > 3 else "")


func _section(text: String) -> void:
	_right.add_child(Style.label(text, 12, Style.MUTED))


func _build_record(stats) -> void:
	for c in _right.get_children():
		_right.remove_child(c)
		c.queue_free()
	_section("FIELD RECORD")
	_tile_row([
		["LIES TOLD", stats.lies_told(), Style.GOLD],
		["CAUGHT", stats.lies_caught(), Style.RED],
		["UNNOTICED", stats.lies_unnoticed(), Style.GREEN],
	])
	_tile_row([
		["HONEST WINS", stats.honest_wins(), Style.BLUE],
		["CREDIBILITY LOST", stats.cred_lost(), Style.RED],
		["FAKE NEWS USED", stats.news_used(), Style.GOLD],
	])

	_section("LIE SIZES YOU USED")
	var chips := HBoxContainer.new()
	chips.add_theme_constant_override("separation", 6)
	_right.add_child(chips)
	var counts: Array = stats.lie_counts()
	for i in 4:
		var chip := PanelContainer.new()
		chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var base: Color = Style.LIE_COLORS[i]
		var used: bool = counts[i] > 0
		chip.add_theme_stylebox_override("panel", Style.box(base if used else Color(0, 0, 0, 0.3), 8, Color(0, 0, 0, 0), 0, 6))
		var l := Style.label("%s  x%d" % [Rules.LIES[i]["name"], counts[i]], 12, Style.INK if used else Style.MUTED, true)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		chip.add_child(l)
		chips.add_child(chip)

	var worst: Dictionary = stats.hardest_squad()
	var hs := Style.label("", 13, Style.TEXT)
	hs.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hs.custom_minimum_size = Vector2(500, 0)
	if worst.is_empty():
		hs.text = "No squad managed to hurt you."
	else:
		hs.text = "Hardest squad: %s. They cost you %d Credibility and %d Morale." % [worst["name"], worst["cred"], worst["morale"]]
	_right.add_child(hs)

	_section("ROUND BY ROUND")
	for r in stats.rounds:
		_right.add_child(_round_row(r))


func _round_row(r: Dictionary) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var rn := Style.label("R%d" % r["round"], 12, Style.MUTED)
	rn.custom_minimum_size = Vector2(26, 0)
	row.add_child(rn)
	var m := Style.label(r["mission"], 13, Style.TEXT)
	m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m.clip_text = true
	row.add_child(m)

	var chip := PanelContainer.new()
	chip.custom_minimum_size = Vector2(86, 0)
	chip.add_theme_stylebox_override("panel", Style.box(Style.LIE_COLORS[r["lie"]], 6, Color(0, 0, 0, 0), 0, 2))
	var cl := Style.label(Rules.LIES[r["lie"]]["name"], 11, Style.INK, true)
	cl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	chip.add_child(cl)
	row.add_child(chip)

	var res := Style.label("+%d VP" % r["vp"] if r["success"] else "Failed", 13, Style.GREEN if r["success"] else Style.RED, true)
	res.custom_minimum_size = Vector2(58, 0)
	res.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(res)

	var flag_text: String = ""
	var flag_col: Color = Style.MUTED
	if r["exposed"]:
		flag_text = "caught"
		flag_col = Style.RED
	elif r["lie"] > 0:
		flag_text = "unnoticed"
	var flag := Style.label(flag_text, 12, flag_col)
	flag.custom_minimum_size = Vector2(66, 0)
	row.add_child(flag)
	return row
