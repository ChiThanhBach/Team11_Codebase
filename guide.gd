extends Control
## Interactive "How to Play" guide. Each page has text plus a small hands-on demo.

signal closed
signal play_requested

const Style = preload("res://style.gd")
const Rules = preload("res://rules.gd")
const Card = preload("res://card.gd")
const Dice = preload("res://dice.gd")
const Meter = preload("res://meter.gd")
const Sfx = preload("res://sfx.gd")

const TITLES := [
	"Your Job", "The Mission Card", "Write the Briefing", "The Believed Boost",
	"The Roll", "Getting Caught", "Fake News", "The Squads", "How to Win",
]

var from_game: bool = false
var page: int = 0

var step_label: Label
var title_label: Label
var text_label: RichTextLabel
var demo_box: VBoxContainer
var content: HBoxContainer
var back_btn: Button
var next_btn: Button
var dots: Array = []

# demo state (kept as members because lambdas copy local variables)
var _mission_i: int = 0
var _boost_lie: int = 2
var _boost_cred: int = 6
var _boost_out: RichTextLabel
var _boost_cred_label: Label
var _x_lie: int = 2
var _x_risk: int = 3
var _x_ok: bool = false
var _x_out: RichTextLabel
var _roll_a
var _roll_b
var _roll_out: RichTextLabel
var _roll_btn: Button
var _joker_card
var _news_card
var _news_die
var _news_out: Label
var _lie_info: RichTextLabel
var _squad_pick: int = 0


func _init(from_game_: bool = false) -> void:
	from_game = from_game_


func _ready() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.8)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var cc := CenterContainer.new()
	add_child(cc)
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(1060, 600)
	panel.add_theme_stylebox_override("panel", Style.box(Style.PANEL, 18, Style.GOLD.darkened(0.2), 3, 24))
	cc.add_child(panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	panel.add_child(v)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 14)
	v.add_child(head)
	step_label = Style.label("", 15, Style.MUTED)
	head.add_child(step_label)
	title_label = Style.label("", 34, Style.GOLD, true)
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title_label)
	var close := Button.new()
	close.text = "Close"
	Style.style_button(close, Style.PANEL_LIGHT, Style.TEXT, 16)
	close.pressed.connect(func(): closed.emit())
	head.add_child(close)

	content = HBoxContainer.new()
	content.add_theme_constant_override("separation", 26)
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(content)

	text_label = Style.rich(18)
	text_label.fit_content = false
	text_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_label.size_flags_stretch_ratio = 0.85
	text_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(text_label)

	var demo_panel := PanelContainer.new()
	demo_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	demo_panel.size_flags_stretch_ratio = 1.15
	demo_panel.add_theme_stylebox_override("panel", Style.box(Style.FELT, 16, Style.FELT_EDGE, 4, 16))
	content.add_child(demo_panel)
	var dc := CenterContainer.new()
	demo_panel.add_child(dc)
	demo_box = VBoxContainer.new()
	demo_box.add_theme_constant_override("separation", 12)
	dc.add_child(demo_box)

	var nav := HBoxContainer.new()
	nav.add_theme_constant_override("separation", 12)
	v.add_child(nav)
	back_btn = Button.new()
	back_btn.text = "Back"
	back_btn.custom_minimum_size = Vector2(140, 48)
	Style.style_button(back_btn, Style.PANEL_LIGHT, Style.TEXT, 18)
	back_btn.pressed.connect(func(): _show_page(page - 1))
	nav.add_child(back_btn)
	nav.add_child(Style.spacer())
	var dr := HBoxContainer.new()
	dr.add_theme_constant_override("separation", 8)
	dr.alignment = BoxContainer.ALIGNMENT_CENTER
	nav.add_child(dr)
	for i in TITLES.size():
		var d := Panel.new()
		d.custom_minimum_size = Vector2(12, 12)
		d.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		dr.add_child(d)
		dots.append(d)
	nav.add_child(Style.spacer())
	next_btn = Button.new()
	next_btn.custom_minimum_size = Vector2(190, 48)
	Style.style_button(next_btn, Style.GOLD, Style.INK, 18)
	next_btn.pressed.connect(_on_next)
	nav.add_child(next_btn)

	_show_page(0)
	next_btn.grab_focus.call_deferred()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventJoypadButton and event.pressed:
		get_viewport().set_input_as_handled()
		if event.button_index == JOY_BUTTON_B:
			closed.emit()
		elif event.button_index == JOY_BUTTON_RIGHT_SHOULDER:
			_on_next()
		elif event.button_index == JOY_BUTTON_LEFT_SHOULDER and page > 0:
			_show_page(page - 1)


func _unhandled_key_input(event: InputEvent) -> void:
	if event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			closed.emit()
		elif event.keycode == KEY_RIGHT:
			_on_next()
		elif event.keycode == KEY_LEFT and page > 0:
			_show_page(page - 1)


func _on_next() -> void:
	if page < TITLES.size() - 1:
		_show_page(page + 1)
	elif from_game:
		closed.emit()
	else:
		play_requested.emit()


func _ctr(s: String) -> String:
	return "[center]" + s + "[/center]"


func _g(s: String) -> String:
	return "[color=#%s]%s[/color]" % [Style.GOLD.to_html(false), s]


func _show_page(p: int) -> void:
	page = p
	for c in demo_box.get_children():
		demo_box.remove_child(c)
		c.queue_free()
	title_label.text = TITLES[p]
	step_label.text = "%d / %d" % [p + 1, TITLES.size()]
	match p:
		0: _page_job()
		1: _page_mission()
		2: _page_briefing()
		3: _page_boost()
		4: _page_roll()
		5: _page_caught()
		6: _page_news()
		7: _page_squads()
		8: _page_win()
	back_btn.disabled = p == 0
	if p < TITLES.size() - 1:
		next_btn.text = "Next"
	else:
		next_btn.text = "Back to game" if from_game else "Start playing"
	for i in dots.size():
		var cur: bool = i == p
		dots[i].add_theme_stylebox_override("panel", Style.box(Style.GOLD if cur else Color(1, 1, 1, 0.18), 6))
	content.modulate.a = 0.0
	create_tween().tween_property(content, "modulate:a", 1.0, 0.2)


# ----------------------------------------------------------- helpers

func _caption(text: String) -> Label:
	var l := Style.label(text, 14, Style.MUTED)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(420, 0)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


func _toggle_row(labels: Array, selected: int, on_pick: Callable, w: float = 84) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	var group := ButtonGroup.new()
	for i in labels.size():
		var b := Button.new()
		b.text = labels[i]
		b.toggle_mode = true
		b.button_group = group
		b.custom_minimum_size = Vector2(w, 40)
		Style.style_toggle(b, 15)
		b.button_pressed = (i == selected)
		b.pressed.connect(on_pick.bind(i))
		row.add_child(b)
	return row


func _row_label(text: String) -> Label:
	var l := Style.label(text, 13, Style.MUTED)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


func _out_box(min_h: float = 110) -> RichTextLabel:
	var rt := Style.rich(17)
	rt.set_meta("centered", true)
	rt.custom_minimum_size = Vector2(430, min_h)
	rt.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return rt


# ----------------------------------------------------------- pages

func _page_job() -> void:
	text_label.text = "You are the [b]Morale Officer[/b]. Squads march out on missions, and they only know what [i]you[/i] tell them.\n\nLie, and they fight harder. Get caught, and they stop believing you.\n\nYou have [b]6 rounds[/b]. Collect [b]8 Victory Points[/b] without letting your Credibility hit 0."
	var rows := [
		["Morale", 6, Style.GOLD, 2, "Added to every roll. Rises when a mission succeeds, falls when one fails."],
		["Credibility", 8, Style.BLUE, 6, "Caps how much your lies can help. At 0, you lose."],
		["Victory Points", 8, Style.GREEN, 0, "Earned from successful missions. Reach 8 to win."],
	]
	for r in rows:
		var m := Meter.new(r[0], r[1], r[2])
		m.custom_minimum_size = Vector2(430, 0)
		m.set_value(r[3], false)
		demo_box.add_child(m)
		var c := Style.label(r[4], 13, Style.MUTED)
		c.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		c.custom_minimum_size = Vector2(430, 0)
		demo_box.add_child(c)


func _page_mission() -> void:
	text_label.text = "Each round you draw a [b]mission card[/b]. You see its true details. The soldiers never do.\n\n%s  the number your roll must reach.\n%s  how dangerous it really is, from 1 to 3. A lie on Risk 2 is found out on a d6 of 1-3. At Risk 3 it is always found out.\n%s  the Victory Points you earn for succeeding.\n\nEvery mission also comes with a [b]squad[/b] (see page 8).\n\n[i]Click the card to browse all eight missions.[/i]" % [_g("[b]TARGET[/b]"), _g("[b]RISK[/b]"), _g("[b]REWARD[/b]")]
	_mission_i = 0
	var card := Card.new(Vector2(190, 260), true)
	card.build_mission(Rules.MISSIONS[0], 1)
	card.pressed.connect(func():
		_mission_i = (_mission_i + 1) % Rules.MISSIONS.size()
		card.flip_to(func(): card.build_mission(Rules.MISSIONS[_mission_i], _mission_i + 1)))
	card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	demo_box.add_child(card)
	demo_box.add_child(_caption("Click the card for the next mission"))


func _page_briefing() -> void:
	text_label.text = "Before the squad leaves, you [b]write the briefing[/b]. Choose how big a lie to tell:\n\n%s  the plain truth\n%s  a small exaggeration\n%s  a bold falsehood\n%s  an absurd promise\n\nBigger lies boost the mission more, but cost more if they are discovered.\n\n[i]Click a card to hear what the soldiers hear.[/i]" % [_g("[b]0 Honest[/b]"), _g("[b]1 Embellish[/b]"), _g("[b]2 Big Lie[/b]"), _g("[b]3 Outrageous[/b]")]
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	demo_box.add_child(row)
	var cards: Array = []
	for i in 4:
		var c := Card.new(Vector2(116, 164), true, 22)
		c.build_lie(i)
		c.pressed.connect(func():
			for k in cards.size():
				cards[k].set_selected(k == i)
			var d: Dictionary = Rules.LIES[i]
			_lie_info.text = _ctr("[b]%s[/b]\n[i]\"%s\"[/i]\n%s" % [d["name"], d["quote"], d["hint"]]))
		row.add_child(c)
		cards.append(c)
	_lie_info = _out_box(90)
	_lie_info.text = _ctr("[color=#%s]Pick a card above.[/color]" % Style.MUTED.to_html(false))
	demo_box.add_child(_lie_info)


func _page_boost() -> void:
	text_label.text = "A lie only works if they [b]believe[/b] you.\n\nThe boost you get is the Lie Size, but never more than [b]half your Credibility[/b] (rounded up).\n\nThat means an officer who lies constantly eventually can't boost anyone.\n\n[i]Change the Lie Size and Credibility to see the boost.[/i]"
	_boost_lie = 3
	_boost_cred = 4
	demo_box.add_child(_row_label("LIE SIZE"))
	demo_box.add_child(_toggle_row(["0", "1", "2", "3"], 3, func(i): _boost_lie = i; _update_boost()))
	_boost_cred_label = _row_label("")
	demo_box.add_child(_boost_cred_label)
	var s := HSlider.new()
	s.min_value = 1
	s.max_value = 8
	s.step = 1
	s.value = 4
	s.custom_minimum_size = Vector2(360, 24)
	s.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	s.value_changed.connect(func(v): _boost_cred = int(v); _update_boost())
	demo_box.add_child(s)
	_boost_out = _out_box(100)
	demo_box.add_child(_boost_out)
	_update_boost()


func _update_boost() -> void:
	_boost_cred_label.text = "YOUR CREDIBILITY: %d" % _boost_cred
	var half: int = int(ceil(_boost_cred / 2.0))
	var b: int = Rules.boost(_boost_lie, _boost_cred)
	var col: String = Style.GREEN.to_html(false) if b == _boost_lie else Style.GOLD.to_html(false)
	var t := "Lie Size [b]%d[/b], half your Credibility is [b]%d[/b]\nBoost = [color=#%s][font_size=34][b]+%d[/b][/font_size][/color]" % [_boost_lie, half, col, b]
	if b < _boost_lie:
		t += "\n[color=#%s]Capped! They only half believe you.[/color]" % Style.GOLD.to_html(false)
	_boost_out.text = _ctr(t)


func _page_roll() -> void:
	text_label.text = "To resolve a mission, roll [b]2d6[/b] and add your [b]Morale[/b], the [b]believed boost[/b] and any [b]fake news[/b] bonus.\n\nMeet or beat the Target and you succeed: you earn the VP and Morale rises by 1. Fail, and Morale drops by 1.\n\n[i]Roll a practice mission: Morale 2, boost +2, Target 10.[/i]"
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	demo_box.add_child(row)
	_roll_a = Dice.new(80)
	_roll_b = Dice.new(80)
	row.add_child(_roll_a)
	row.add_child(_roll_b)
	_roll_out = _out_box(110)
	_roll_out.text = _ctr("[color=#%s]Press the button to roll.[/color]" % Style.MUTED.to_html(false))
	demo_box.add_child(_roll_out)
	_roll_btn = Button.new()
	_roll_btn.text = "Roll the dice"
	_roll_btn.custom_minimum_size = Vector2(220, 50)
	Style.style_button(_roll_btn, Style.GOLD, Style.INK, 20)
	_roll_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_roll_btn.pressed.connect(_do_practice_roll)
	demo_box.add_child(_roll_btn)


func _do_practice_roll() -> void:
	_roll_btn.disabled = true
	var d1: int = randi_range(1, 6)
	var d2: int = randi_range(1, 6)
	Sfx.play("dice")
	_roll_a.roll(d1, 0.7)
	await _roll_b.roll(d2, 0.9).finished
	Sfx.play("thud")
	var total: int = d1 + d2 + 2 + 2
	var ok: bool = total >= 10
	var col: String = Style.GREEN.to_html(false) if ok else Style.RED.to_html(false)
	_roll_out.text = _ctr("%d + %d + 2 morale + 2 boost = [b]%d[/b]  vs  Target 10\n[color=#%s][font_size=30][b]%s[/b][/font_size][/color]" % [d1, d2, total, col, "SUCCESS" if ok else "FAILURE"])
	_roll_btn.text = "Roll again"
	_roll_btn.disabled = false


func _page_caught() -> void:
	text_label.text = "Lies get found out.\n\nIf you lied, the soldiers may discover the truth:\n- Mission failed: always found out.\n- Risk 3: always found out.\n- Risk 2: roll a d6, found out on 1-3.\n- Risk 1: safe if you succeed.\n\nYou lose Credibility equal to the Lie Size.\n\nTell the truth and succeed, and you [b]earn back 1 Credibility[/b].\n\n[i]Try different combinations.[/i]"
	_x_lie = 2
	_x_risk = 3
	_x_ok = false
	demo_box.add_child(_row_label("LIE SIZE"))
	demo_box.add_child(_toggle_row(["0", "1", "2", "3"], 2, func(i): _x_lie = i; _update_caught(), 70))
	demo_box.add_child(_row_label("MISSION RISK"))
	demo_box.add_child(_toggle_row(["Risk 1", "Risk 2", "Risk 3"], 2, func(i): _x_risk = i + 1; _update_caught(), 100))
	demo_box.add_child(_row_label("MISSION OUTCOME"))
	demo_box.add_child(_toggle_row(["Success", "Failure"], 1, func(i): _x_ok = (i == 0); _update_caught(), 130))
	_x_out = _out_box(120)
	demo_box.add_child(_x_out)
	_update_caught()


func _update_caught() -> void:
	var kind: String = Rules.exposure_kind(_x_lie, _x_risk, _x_ok)
	var exposed: bool = kind == "sure"
	var red: String = Style.RED.to_html(false)
	var t: String = ""
	if exposed:
		t = "[color=#%s][font_size=28][b]EXPOSED[/b][/font_size][/color]\nCredibility -%d" % [red, _x_lie]
	elif kind == "roll":
		t = "[color=#%s][font_size=28][b]COIN FLIP[/b][/font_size][/color]\nRoll a d6: 1-3 exposed (Credibility -%d), 4-6 unnoticed." % [Style.GOLD.to_html(false), _x_lie]
	elif _x_lie > 0:
		t = "[color=#%s][font_size=28][b]UNNOTICED[/b][/font_size][/color]\nThe lie slips by. No Credibility lost." % Style.GOLD.to_html(false)
	elif _x_ok:
		t = "[color=#%s][font_size=28][b]TRUST EARNED[/b][/font_size][/color]\nCredibility +1" % Style.BLUE.to_html(false)
	else:
		t = "[color=#%s][font_size=28][b]HONEST FAILURE[/b][/font_size][/color]\nNo Credibility change." % Style.MUTED.to_html(false)
	if not _x_ok:
		t += "\n[color=#%s]Failed mission: Morale -1[/color]" % red
	else:
		t += "\n[color=#%s]Mission success: Morale +1[/color]" % Style.GOLD.to_html(false)
	_x_out.text = _ctr(t)


func _page_news() -> void:
	text_label.text = "You get two [b]Joker[/b] cards: Propaganda. Play one before a mission to broadcast [b]fake news[/b]. It gives [b]+1[/b] to that mission's roll.\n\nAfter the mission, roll a d6. On a 1 or 2 the news is exposed and you lose [b]1 Credibility[/b].\n\n[i]Click the Joker to play it, then check the news.[/i]"
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 22)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	demo_box.add_child(row)
	_joker_card = Card.new(Vector2(120, 176), true, 0)
	_joker_card.build_joker()
	row.add_child(_joker_card)
	_news_card = Card.new(Vector2(140, 190))
	_news_card.build_back("FAKE NEWS", "Waiting...")
	row.add_child(_news_card)
	_joker_card.pressed.connect(func():
		var on: bool = not _joker_card.selected
		_joker_card.set_selected(on)
		if on:
			var h: String = Rules.NEWS[randi() % Rules.NEWS.size()]
			_news_card.flip_to(func(): _news_card.build_news(h))
		else:
			_news_card.flip_to(func(): _news_card.build_back("FAKE NEWS", "Waiting...")))
	var drow := HBoxContainer.new()
	drow.add_theme_constant_override("separation", 14)
	drow.alignment = BoxContainer.ALIGNMENT_CENTER
	demo_box.add_child(drow)
	_news_die = Dice.new(54, Style.GOLD.lightened(0.5))
	drow.add_child(_news_die)
	var b := Button.new()
	b.text = "Check exposure (d6)"
	b.custom_minimum_size = Vector2(240, 46)
	Style.style_button(b, Style.PANEL_LIGHT, Style.TEXT, 17)
	b.pressed.connect(func(): _do_news_check(b))
	drow.add_child(b)
	_news_out = Style.label("1-2 is exposed", 17, Style.MUTED, true)
	_news_out.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	demo_box.add_child(_news_out)


func _do_news_check(btn: Button) -> void:
	btn.disabled = true
	var n: int = randi_range(1, 6)
	Sfx.play("dice")
	await _news_die.roll(n, 0.7).finished
	Sfx.play("thud")
	if n <= 2:
		_news_out.text = "Rolled %d: EXPOSED. Credibility -1" % n
		_news_out.add_theme_color_override("font_color", Style.RED)
	else:
		_news_out.text = "Rolled %d: the story held up." % n
		_news_out.add_theme_color_override("font_color", Style.GREEN)
	btn.disabled = false


func _page_squads() -> void:
	text_label.text = "Every mission comes with a [b]squad[/b], shown on its own card. Each has quirks that change the numbers:\n\n%s  skilled, but they see through spin\n%s  gullible, but they panic when things go wrong\n%s  they want to believe, but break when betrayed\n%s  hard to fool, but they forgive small lies\n\nThe squad is tied to the mission, so you can plan ahead. The soldiers' faces show who believes you.\n\n[i]Pick a squad to read its card.[/i]" % [_g("[b]Veterans[/b]"), _g("[b]Rookies[/b]"), _g("[b]Zealots[/b]"), _g("[b]Cynics[/b]")]
	var names: Array = []
	for s in Rules.SQUADS:
		names.append(s["name"])
	_squad_pick = 0
	var card := Card.new(Vector2(190, 230))
	card.build_squad(Rules.SQUADS[0])
	card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var rules_lbl := _caption(_squad_rules(0))
	rules_lbl.add_theme_font_size_override("font_size", 15)
	rules_lbl.add_theme_color_override("font_color", Style.TEXT)
	demo_box.add_child(_toggle_row(names, 0, func(i):
		_squad_pick = i
		rules_lbl.text = _squad_rules(i)
		card.flip_to(func(): card.build_squad(Rules.SQUADS[i])), 100))
	demo_box.add_child(card)
	demo_box.add_child(rules_lbl)
	demo_box.add_child(_caption("Green helps you. Red hurts you. On the table, hover a squad card for this list."))


func _squad_rules(i: int) -> String:
	var lines: Array = []
	for r in Rules.SQUADS[i]["rules"]:
		lines.append(r[0])
	return "\n".join(lines)


func _page_win() -> void:
	text_label.text = "%s have 8 or more Victory Points after round 6.\n%s your Credibility hits 0.\n\n[b]Tips[/b]\n- Small lies on Risk 1 missions are almost free.\n- On Risk 2, a lie is a coin flip. On Risk 3, it is always caught.\n- Winning raises Morale, so an early win helps the next mission.\n- Tell the truth now and then to rebuild trust.\n- Check the squad card before you write the briefing.\n- How you play decides your ending. There are six to find.\n- Don't forget the Jokers. You only get two." % [_g("[b]Win:[/b]"), _g("[b]Lose:[/b]")]
	var win := PanelContainer.new()
	win.add_theme_stylebox_override("panel", Style.box(Color8(20, 50, 32), 14, Style.GREEN, 3, 18))
	win.custom_minimum_size = Vector2(420, 0)
	var wv := VBoxContainer.new()
	win.add_child(wv)
	var w1 := Style.label("VICTORY", 38, Style.GREEN, true)
	w1.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	wv.add_child(w1)
	var w2 := Style.label("8+ Victory Points after round 6", 16, Style.TEXT)
	w2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	wv.add_child(w2)
	demo_box.add_child(win)
	var lose := PanelContainer.new()
	lose.add_theme_stylebox_override("panel", Style.box(Color8(56, 24, 22), 14, Style.RED, 3, 18))
	lose.custom_minimum_size = Vector2(420, 0)
	var lv := VBoxContainer.new()
	lose.add_child(lv)
	var l1 := Style.label("DEFEAT", 38, Style.RED, true)
	l1.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lv.add_child(l1)
	var l2 := Style.label("Credibility reaches 0", 16, Style.TEXT)
	l2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lv.add_child(l2)
	demo_box.add_child(lose)
