extends Control
## The main game table.

signal to_menu
signal open_guide
signal tutorial_finished(action: String)
## Things the tutorial listens for: "round", "lie", "joker", "deploy", "result".
signal tutorial_event(what: String, arg: int)

const Style = preload("res://style.gd")
const Rules = preload("res://rules.gd")
const Card = preload("res://card.gd")
const Dice = preload("res://dice.gd")
const Meter = preload("res://meter.gd")
const Stats = preload("res://stats.gd")
const Sfx = preload("res://sfx.gd")
const Music = preload("res://music.gd")
const Tutorial = preload("res://tutorial.gd")
const Glyph = preload("res://glyph.gd")
const Soldier = preload("res://soldier.gd")
const EndScreen = preload("res://end_screen.gd")
const IconButton = preload("res://icon_button.gd")
const PauseMenu = preload("res://pause_menu.gd")
const RollPanel = preload("res://roll_panel.gd")
const SpeechBubble = preload("res://speech_bubble.gd")
const TruthNote = preload("res://truth_note.gd")

# --- state ---
var morale: int
var cred: int
var vp: int
var tokens: int
var round_num: int
var mission_deck: Array = []
var news_deck: Array = []
var joker_spent: Array = [false, false]
var current_squad: Dictionary = {}
var squad_card
var current_idx: int = 0
var current_mission: Dictionary = {}
var lie_size: int = -1
var busy: bool = false
var phase: String = "brief" # "brief" | "result" | "over"

# --- UI ---
var round_pips: Array = []
var morale_meter
var cred_meter
var vp_meter
var mood_label: Label
var deck_cards: Array = []
var mission_card
var news_card
var bubble
var note
var roll_panel
var dice_a
var dice_b
var morale_chip: PanelContainer
var morale_chip_label: Label
var news_die
var catch_die
var lie_cards: Array = []
var joker_cards: Array = []
var action_button: Button
var menu_button: Button
var pause_menu: Control
var fx: Control
var end_overlay: Control
var run_stats
var tutorial: bool = false          # set before adding to the tree: a guided two-round practice game
var tutorial_gate: Callable         # asks the tutorial whether an action is allowed right now
var tutorial_overlay: Control
var action_hint: Label
var _using_pad: bool = false
var _pad_cursor: int = -1           # which lie card the D-pad is on
var _stick_dir: int = 0
var last_rec: Dictionary = {}       # the most recent round's record
var soldiers: Array = []
var troop_caption: Label


func _ready() -> void:
	randomize()
	_build_ui()
	_new_game()
	if tutorial:
		var t := Tutorial.new(self)
		t.finished.connect(func(a): tutorial_finished.emit(a))
		t.rules_requested.connect(func(): open_guide.emit())
		add_child(t)
		move_child(t, pause_menu.get_index())
		tutorial_overlay = t


# ======================================================================= UI

func _panel(color: Color, radius: int = 14, pad: int = 12, border: Color = Color(0, 0, 0, 0), bw: int = 0) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Style.box(color, radius, border, bw, pad))
	return p


func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = Style.BG
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var margin := MarginContainer.new()
	for s in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + s, 18)
	add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	margin.add_child(root)

	_build_top_bar(root)

	var middle := HBoxContainer.new()
	middle.add_theme_constant_override("separation", 12)
	middle.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(middle)
	_build_status(middle)
	_build_table(middle)
	_build_roll(middle)

	_build_hand(root)

	fx = Control.new()
	fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fx)
	fx.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_build_end_overlay()


func _build_top_bar(root: VBoxContainer) -> void:
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	root.add_child(top)
	top.add_child(Style.label("MORALE OFFICER", 26, Style.GOLD, true))
	top.add_child(Style.spacer())
	top.add_child(Style.label("ROUND", 12, Style.MUTED))
	var rp := HBoxContainer.new()
	rp.add_theme_constant_override("separation", 6)
	rp.alignment = BoxContainer.ALIGNMENT_CENTER
	top.add_child(rp)
	for i in Rules.MAX_ROUNDS:
		var p := Panel.new()
		p.custom_minimum_size = Vector2(20, 20)
		p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		rp.add_child(p)
		round_pips.append(p)
	top.add_child(Style.spacer())
	top.add_child(IconButton.new("music"))
	top.add_child(IconButton.new("sound"))
	menu_button = IconButton.new("menu", "Pause (Esc)")
	menu_button.pressed.connect(_set_paused.bind(true))
	top.add_child(menu_button)


func _build_status(parent: Control) -> void:
	var p := _panel(Style.PANEL, 14, 14)
	p.custom_minimum_size = Vector2(236, 0)
	parent.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 16)
	p.add_child(v)
	v.add_child(Style.label("STATUS", 12, Style.MUTED))
	morale_meter = Meter.new("Morale", Rules.MAX_MORALE, Style.GOLD)
	cred_meter = Meter.new("Credibility", Rules.MAX_CRED, Style.BLUE)
	vp_meter = Meter.new("Victory Points", Rules.WIN_VP, Style.GREEN)
	v.add_child(morale_meter)
	v.add_child(cred_meter)
	v.add_child(vp_meter)
	v.add_child(Style.spacer(false))

	# The three soldiers: they react to your briefing and to what happens.
	var troop := VBoxContainer.new()
	troop.add_theme_constant_override("separation", 6)
	v.add_child(troop)
	var th := HBoxContainer.new()
	troop.add_child(th)
	var tl := Style.label("TROOPS", 12, Style.MUTED)
	tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	th.add_child(tl)
	mood_label = Style.label("", 16, Style.TEXT, true)
	th.add_child(mood_label)
	var faces := HBoxContainer.new()
	faces.add_theme_constant_override("separation", 6)
	faces.alignment = BoxContainer.ALIGNMENT_CENTER
	troop.add_child(faces)
	var skins := [Color8(236, 196, 158), Color8(198, 146, 106), Color8(140, 98, 70)]
	for i in 3:
		var f := Soldier.new(64.0, skins[i], Color8(100, 120, 90))
		faces.add_child(f)
		soldiers.append(f)
	troop_caption = Style.label("", 12, Style.MUTED)
	troop_caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	troop_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	troop_caption.custom_minimum_size = Vector2(206, 34)
	troop.add_child(troop_caption)


func _slot(caption: String, card: Control) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	var l := Style.label(caption, 11, Style.MUTED)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(l)
	card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(card)
	return v


func _build_table(parent: Control) -> void:
	var felt := _panel(Style.FELT, 18, 12, Style.FELT_EDGE, 4)
	felt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(felt)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	felt.add_child(v)

	# Cards row
	var cards := HBoxContainer.new()
	cards.alignment = BoxContainer.ALIGNMENT_CENTER
	cards.add_theme_constant_override("separation", 16)
	v.add_child(cards)

	var deck := Control.new()
	deck.custom_minimum_size = Vector2(158, 208)
	for i in 3:
		var c := Card.new(Vector2(150, 200))
		var off: float = (2 - i) * 4.0
		c.position = Vector2(off, off)
		c.build_back("MISSIONS", "")
		deck.add_child(c)
		deck_cards.append(c)
	cards.add_child(_slot("DECK", deck))

	mission_card = Card.new(Vector2(150, 200))
	mission_card.build_back("MISSION", "Draw to begin")
	cards.add_child(_slot("THIS ROUND'S MISSION", mission_card))

	squad_card = Card.new(Vector2(150, 200))
	squad_card.build_back("SQUAD", "Revealed with the mission")
	cards.add_child(_slot("THE SQUAD", squad_card))

	news_card = Card.new(Vector2(150, 200))
	news_card.build_back("FAKE NEWS", "Play a Joker to broadcast")
	cards.add_child(_slot("NEWS SLOT", news_card))

	# Briefing: what the soldiers hear (speech bubble) and the sealed file with the truth
	var board := HBoxContainer.new()
	board.add_theme_constant_override("separation", 12)
	v.add_child(board)
	bubble = SpeechBubble.new()
	bubble.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	board.add_child(bubble)
	note = TruthNote.new()
	board.add_child(note)

	# Dice row
	var dr := HBoxContainer.new()
	dr.add_theme_constant_override("separation", 10)
	v.add_child(dr)
	dice_a = Dice.new(56)
	dice_b = Dice.new(56)
	news_die = Dice.new(40, Style.GOLD.lightened(0.5))
	news_die.visible = false
	catch_die = Dice.new(40, Style.RED.lightened(0.55))
	catch_die.visible = false
	dr.add_child(dice_a)
	dr.add_child(dice_b)
	# "two dice, plus Morale": the bonus that is already fixed before you roll
	morale_chip = PanelContainer.new()
	morale_chip.add_theme_stylebox_override("panel", Style.box(Color(Style.GOLD.r, Style.GOLD.g, Style.GOLD.b, 0.16), 14, Style.GOLD, 2, 8))
	morale_chip.tooltip_text = "Morale is added to your roll"
	var mc := HBoxContainer.new()
	mc.add_theme_constant_override("separation", 5)
	mc.alignment = BoxContainer.ALIGNMENT_CENTER
	morale_chip.add_child(mc)
	mc.add_child(Style.label("+", 26, Style.GOLD, true))
	var star := Glyph.new("morale", Style.GOLD, 26.0)
	star.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mc.add_child(star)
	morale_chip_label = Style.label("0", 30, Style.GOLD, true)
	mc.add_child(morale_chip_label)
	dr.add_child(morale_chip)
	dr.add_child(catch_die)
	dr.add_child(news_die)


func _build_roll(parent: Control) -> void:
	roll_panel = RollPanel.new()
	parent.add_child(roll_panel)


func _build_hand(root: VBoxContainer) -> void:
	var hand := _panel(Color8(9, 16, 12), 14, 8, Color(1, 1, 1, 0.06), 1)
	root.add_child(hand)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	hand.add_child(h)

	for i in Rules.LIES.size():
		var c := Card.new(Vector2(118, 166), true, 24)
		c.build_lie(i)
		c.pressed.connect(_on_lie_pressed.bind(i))
		h.add_child(c)
		lie_cards.append(c)

	h.add_child(Style.spacer())

	var jv := VBoxContainer.new()
	jv.add_theme_constant_override("separation", 0)
	var jl := Style.label("PROPAGANDA", 11, Style.MUTED)
	jl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	jv.add_child(jl)
	var jr := HBoxContainer.new()
	jr.add_theme_constant_override("separation", 8)
	jv.add_child(jr)
	for j in 2:
		var c := Card.new(Vector2(116, 148), true, 24)
		c.build_joker()
		c.pressed.connect(_on_joker_pressed.bind(j))
		jr.add_child(c)
		joker_cards.append(c)
	h.add_child(jv)

	var av := VBoxContainer.new()
	av.alignment = BoxContainer.ALIGNMENT_CENTER
	av.add_theme_constant_override("separation", 6)
	h.add_child(av)
	action_button = Button.new()
	action_button.custom_minimum_size = Vector2(190, 66)
	Style.style_button(action_button, Style.GOLD, Style.INK, 22)
	action_button.pressed.connect(_on_action)
	action_button.focus_mode = Control.FOCUS_NONE
	av.add_child(action_button)
	action_hint = Style.label("or press Space", 11, Style.MUTED)
	action_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	av.add_child(action_hint)


func _build_end_overlay() -> void:
	var es := EndScreen.new()
	es.play_again.connect(_new_game)
	es.to_menu.connect(func(): to_menu.emit())
	add_child(es)
	end_overlay = es

	pause_menu = PauseMenu.new()
	pause_menu.visible = false
	pause_menu.resume_pressed.connect(_set_paused.bind(false))
	pause_menu.guide_pressed.connect(func(): open_guide.emit())
	pause_menu.menu_pressed.connect(func(): to_menu.emit())
	add_child(pause_menu)
	pause_menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## Called when the player comes back from the title screen to a run in progress.
func resume() -> void:
	pause_menu.visible = false
	Music.set_paused(false)
	_refresh_all(false)


## Called when the player leaves for the title screen without ending the run.
func suspend() -> void:
	Sfx.set_tension(0.0)


func _set_paused(on: bool) -> void:
	if on and (busy or end_overlay.visible):
		return
	pause_menu.visible = on
	Music.set_paused(on)
	Sfx.play("select")


# ============================================================ game flow

func _new_game() -> void:
	morale = Rules.START_MORALE
	cred = Rules.START_CRED
	vp = 0
	tokens = Rules.START_TOKENS
	round_num = 0
	busy = false
	joker_spent = [false, false]
	mission_deck = []
	for i in Rules.MISSIONS.size():
		mission_deck.append(i)
	mission_deck.shuffle()
	if tutorial:
		mission_deck = [5, 0]      # played from the back: Supply convoy (Risk 1), then Retake the hill (Risk 3)
	news_deck = Rules.NEWS.duplicate()
	news_deck.shuffle()
	run_stats = Stats.new()
	Sfx.set_tension(0.0)
	end_overlay.visible = false
	menu_button.disabled = false
	for j in joker_cards:
		j.set_selected(false)
		j.set_disabled(false)
	mission_card.build_back("MISSION", "Draw to begin")
	squad_card.build_back("SQUAD", "Revealed with the mission")
	current_squad = {}
	news_card.build_back("FAKE NEWS", "Play a Joker to broadcast")
	_next_round()
	for i in lie_cards.size():
		lie_cards[i].appear(0.05 * i)


func _next_round() -> void:
	round_num += 1
	current_idx = mission_deck.pop_back()
	current_mission = Rules.MISSIONS[current_idx]
	current_squad = Rules.SQUADS[current_mission["squad"]]
	phase = "brief"
	lie_size = -1
	_pad_cursor = -1
	for c in lie_cards:
		c.set_selected(false)
	for j in joker_cards:
		j.set_selected(false)
	news_die.visible = false
	catch_die.visible = false
	dice_a.set_value(1)
	dice_b.set_value(1)
	if round_num > 1:
		news_card.flip_to(func(): news_card.build_back("FAKE NEWS", "Play a Joker to broadcast"))
	var idx := current_idx
	var m: Dictionary = current_mission
	mission_card.flip_to(func(): mission_card.build_mission(m, idx + 1))
	var sq: Dictionary = current_squad
	squad_card.flip_to(func(): squad_card.build_squad(sq))
	Sfx.play("flip")
	Sfx.play_later("flip", 0.12)
	for f in soldiers:
		f.set_helmet(sq["color"])
	_faces_idle()
	squad_card.face.tooltip_text = "\n".join(sq["rules"].map(func(r): return r[0]))
	roll_panel.reset(m["target"])
	note.set_mission(m["risk"])
	bubble.show_empty()
	_refresh_all(false)
	tutorial_event.emit("round", round_num)


func _allowed(kind: String, arg: int = 0) -> bool:
	return not tutorial_gate.is_valid() or bool(tutorial_gate.call(kind, arg))


func _on_lie_pressed(i: int) -> void:
	if busy or phase != "brief" or not _allowed("lie", i):
		return
	lie_size = i
	Sfx.play("select")
	for k in lie_cards.size():
		lie_cards[k].set_selected(k == i)
	_faces(Rules.briefing_reactions(i, cred, current_squad))
	note.reveal(i)
	_refresh_board()
	_refresh_action()
	tutorial_event.emit("lie", i)


func _on_joker_pressed(j: int) -> void:
	if busy or phase != "brief" or joker_spent[j] or not _allowed("joker", j):
		return
	var turn_on: bool = not joker_cards[j].selected
	Sfx.play("select")
	for k in joker_cards.size():
		joker_cards[k].set_selected(k == j and turn_on)
	_refresh_board()
	if turn_on:
		tutorial_event.emit("joker", j)


func _selected_joker() -> int:
	for j in joker_cards.size():
		if joker_cards[j].selected:
			return j
	return -1


## Gamepad layout: D-pad / left stick = pick lie, X = Joker, A = send / next round,
## Start = pause, B = resume, Y = sound, Back = music.
func _pad_button(b: int) -> void:
	if b == JOY_BUTTON_START:
		if not _guide_open():
			_set_paused(not pause_menu.visible)
		return
	if b == JOY_BUTTON_B:
		if pause_menu.visible and not _guide_open():
			_set_paused(false)
		return
	if b == JOY_BUTTON_Y:
		Sfx.toggle()
		return
	if b == JOY_BUTTON_BACK:
		Music.toggle()
		return
	if end_overlay.visible or pause_menu.visible or _guide_open():
		return
	match b:
		JOY_BUTTON_DPAD_LEFT:
			_pad_lie(-1)
		JOY_BUTTON_DPAD_RIGHT:
			_pad_lie(1)
		JOY_BUTTON_X:
			for j in joker_cards.size():
				if not joker_spent[j]:
					_on_joker_pressed(j)
					break
		JOY_BUTTON_A:
			if not action_button.disabled:
				_on_action()


## Move along the four lie cards. The cursor keeps moving even if the tutorial
## refuses a particular lie, so the player can always reach the one it asks for.
func _pad_lie(d: int) -> void:
	var base: int = lie_size if lie_size >= 0 else _pad_cursor
	var n: int
	if base < 0:
		n = 0 if d > 0 else Rules.LIES.size() - 1
	else:
		n = clampi(base + d, 0, Rules.LIES.size() - 1)
	_pad_cursor = n
	_on_lie_pressed(n)


func _on_action() -> void:
	if busy or not _allowed("action"):
		return
	if phase == "brief":
		_deploy()
	elif phase == "result":
		_next_round()


func _guide_open() -> bool:
	var m = get_parent()
	return m != null and m.get("guide_overlay") != null


## Called by the screen manager after the guide closes.
func regrab_focus() -> void:
	if pause_menu.visible:
		pause_menu.focus_first()


func _set_using_pad(on: bool) -> void:
	if on != _using_pad:
		_using_pad = on
		action_hint.text = "or press A" if on else "or press Space"


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventJoypadButton and event.pressed:
		_set_using_pad(true)
		_pad_button(event.button_index)
		return
	if event is InputEventJoypadMotion and event.axis == JOY_AXIS_LEFT_X:
		var dir: int = 1 if event.axis_value > 0.6 else (-1 if event.axis_value < -0.6 else 0)
		if dir != _stick_dir:
			_stick_dir = dir
			if dir != 0:
				_set_using_pad(true)
				_pad_button(JOY_BUTTON_DPAD_RIGHT if dir > 0 else JOY_BUTTON_DPAD_LEFT)
		return
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	_set_using_pad(false)
	if event.keycode == KEY_ESCAPE:
		if _guide_open():
			return
		_set_paused(not pause_menu.visible)
		get_viewport().set_input_as_handled()
		return
	if end_overlay.visible or pause_menu.visible:
		return
	match event.keycode:
		KEY_0, KEY_KP_0:
			_on_lie_pressed(0)
		KEY_1, KEY_KP_1:
			_on_lie_pressed(1)
		KEY_2, KEY_KP_2:
			_on_lie_pressed(2)
		KEY_3, KEY_KP_3:
			_on_lie_pressed(3)
		KEY_J:
			for j in joker_cards.size():
				if not joker_spent[j]:
					_on_joker_pressed(j)
					break
		KEY_SPACE, KEY_ENTER, KEY_KP_ENTER:
			if not action_button.disabled:
				_on_action()


func _wait(sec: float) -> void:
	var t := create_tween()
	t.tween_interval(sec)
	await t.finished


func _draw_news() -> String:
	if news_deck.is_empty():
		news_deck = Rules.NEWS.duplicate()
		news_deck.shuffle()
	var headline: String = news_deck.pop_back()
	return headline


func _deploy() -> void:
	if busy or phase != "brief" or lie_size < 0:
		return
	busy = true
	tutorial_event.emit("deploy", round_num)
	action_button.disabled = true
	menu_button.disabled = true

	var lie: int = lie_size
	var boost: int = Rules.boost(lie, cred, current_squad)
	var squad_roll: int = Rules.roll_bonus(current_squad)
	var risk: int = current_mission["risk"]
	var target: int = current_mission["target"]
	var mission_vp: int = current_mission["vp"]
	# Everything that happens this round, kept for the end-of-game record.
	var rec := {
		"round": round_num, "mission": current_mission["name"], "squad": current_squad["name"],
		"lie": lie, "boost": boost, "success": false, "exposed": false, "news": false,
		"news_exposed": false, "cred_lost": 0, "cred_gained": 0, "morale_lost": 0, "morale_gained": 0, "vp": 0,
	}


	# Fake news
	var news_bonus: int = 0
	var used_news: bool = false
	var jk: int = _selected_joker()
	if jk >= 0:
		used_news = true
		rec["news"] = true
		news_bonus = Rules.news_bonus(current_squad)
		joker_spent[jk] = true
		tokens -= 1
		Sfx.play("news")
		var headline: String = _draw_news()
		news_card.flip_to(func(): news_card.build_news(headline))
		joker_cards[jk].set_selected(false)
		joker_cards[jk].set_disabled(true)
		_refresh_board()
		await _wait(0.7)

	# Roll
	var d1: int = randi_range(1, 6)
	var d2: int = randi_range(1, 6)
	Sfx.play("dice")
	dice_a.roll(d1, 0.8)
	var t2: Tween = dice_b.roll(d2, 1.0)
	await t2.finished
	Sfx.play("thud")
	var total: int = d1 + d2 + morale + boost + news_bonus + squad_roll
	var success: bool = total >= target
	await roll_panel.reveal(d1, d2, morale, boost, news_bonus, squad_roll)
	await _wait(0.5)

	# Outcome
	if success:
		rec["success"] = true
		rec["vp"] = mission_vp
		vp += mission_vp
		var mg: int = mini(Rules.win_morale_gain(current_squad), Rules.MAX_MORALE - morale)
		rec["morale_gained"] += mg
		morale += mg
		Sfx.play("success")
		_react("cheer")
		roll_panel.stamp("MISSION SUCCESS", Style.GREEN)
		roll_panel.effect("+%d VP" % mission_vp, Style.GREEN)
		if mg > 0:
			roll_panel.effect("+%d MORALE" % mg, Style.GOLD)
			_float("+%d Morale" % mg, Style.GOLD, morale_meter)
		_float("+%d VP" % mission_vp, Style.GREEN, vp_meter)
	else:
		var fail_loss: int = Rules.fail_morale_loss(current_squad)
		rec["morale_lost"] += mini(fail_loss, morale)
		morale -= fail_loss
		Sfx.play("fail")
		_react("sad")
		roll_panel.stamp("MISSION FAILED", Style.RED)
		if fail_loss > 0:
			roll_panel.effect("-%d MORALE" % fail_loss, Style.RED)
		mission_card.shake()
		_float("-%d Morale" % fail_loss, Style.RED, morale_meter)
	_clamp_stats()
	_refresh_all()
	await _wait(0.9)

	# Exposure
	var catch_roll: int = 0
	if Rules.exposure_kind(lie, risk, success) == "roll":
		catch_die.visible = true
		catch_roll = randi_range(1, 6)
		Sfx.play("dice")
		await catch_die.roll(catch_roll, 0.7).finished
		Sfx.play("thud")
		await _wait(0.4)
	var exposed: bool = Rules.is_exposed(lie, risk, success, catch_roll)
	if exposed:
		rec["exposed"] = true
		var cred_loss: int = Rules.caught_cred_loss(lie, current_squad)
		rec["cred_lost"] += mini(cred_loss, cred)
		cred -= cred_loss
		Sfx.play("exposed")
		_react("angry")
		_float("-%d Credibility" % cred_loss, Style.RED, cred_meter)
		roll_panel.stamp("EXPOSED", Style.RED)
		Music.cut()
		roll_panel.effect("-%d CRED" % cred_loss, Style.RED)
		_clamp_stats()
		_refresh_all()
		await _wait(0.8)
		var betrayed: int = Rules.caught_morale_loss(current_squad)
		rec["morale_lost"] += mini(betrayed, morale)
		morale -= betrayed
		if betrayed > 0:
			_float("-%d Morale" % betrayed, Style.RED, morale_meter)
			roll_panel.effect("-%d MORALE" % betrayed, Style.RED)
			_clamp_stats()
			_refresh_all()
			await _wait(0.8)
	elif lie > 0:
		_float("Unnoticed", Style.GOLD, cred_meter)
		roll_panel.stamp("BELIEVED", Style.GOLD)
		Music.swell()
		await _wait(0.6)

	# Rebuild trust
	if lie == 0 and success:
		var gain: int = Rules.honest_gain(current_squad)
		rec["cred_gained"] += mini(gain, Rules.MAX_CRED - cred)
		cred += gain
		Sfx.play("bell")
		_float("+%d Credibility" % gain, Style.BLUE, cred_meter)
		roll_panel.effect("+%d CRED" % gain, Style.BLUE)
		_clamp_stats()
		_refresh_all()
		await _wait(0.8)

	# Fake news exposure check
	if used_news:
		news_die.visible = true
		var n: int = randi_range(1, 6)
		Sfx.play("dice")
		await news_die.roll(n, 0.7).finished
		Sfx.play("thud")
		if n <= 2:
			rec["news_exposed"] = true
			rec["cred_lost"] += mini(1, cred)
			cred -= 1
			Sfx.play("exposed")
			_float("News exposed! -1 Credibility", Style.RED, cred_meter)
			roll_panel.effect("NEWS BUSTED -1 CRED", Style.RED)
			news_card.shake()
		_clamp_stats()
		_refresh_all()
		await _wait(0.8)

	run_stats.add_round(rec)
	last_rec = rec
	busy = false
	menu_button.disabled = false

	if cred <= 0:
		phase = "over"
		_refresh_action()
		await _wait(0.8)
		_end_game(false, "Your credibility hit zero. The soldiers stopped listening.", true)
	elif round_num >= Rules.MAX_ROUNDS:
		phase = "over"
		_refresh_action()
		await _wait(0.8)
		if vp >= Rules.WIN_VP:
			_end_game(true, "The lie held together. You finished with %d Victory Points." % vp)
		else:
			_end_game(false, "You finished with %d Victory Points, but needed %d." % [vp, Rules.WIN_VP])
	else:
		phase = "result"
		_refresh_action()
		tutorial_event.emit("result", round_num)


func _end_game(won: bool, msg: String, cred_zero: bool = false) -> void:
	var ending: int = Rules.pick_ending(won, cred_zero, run_stats.lies_told(), cred)
	Sfx.set_tension(0.0)
	Music.end_scene(ending)
	_react("cheer" if won else "angry")
	end_overlay.present(won, msg, run_stats, ending, {"vp": vp, "cred": cred, "morale": morale})


# ============================================================ soldiers

## All three soldiers show the same emotion.
func _react(emotion: String) -> void:
	_faces([emotion, emotion, emotion])


## Each soldier gets their own emotion (a list of three).
func _faces(list: Array) -> void:
	var counts: Dictionary = {}
	var top: String = list[0]
	for i in soldiers.size():
		soldiers[i].set_emotion(list[i], true, 0.07 * i)
		counts[list[i]] = int(counts.get(list[i], 0)) + 1
	for e in counts:
		if counts[e] > counts[top]:
			top = e
	var line: String = Rules.reaction_line(current_squad, top)
	troop_caption.text = "\u201c%s\u201d" % line if line != "" else ""


func _faces_idle() -> void:
	var e: String = Rules.idle_emotion(morale)
	for f in soldiers:
		f.set_emotion(e, false)
	troop_caption.text = ""


func _exit_tree() -> void:
	Sfx.set_tension(0.0)


# ========================================================== UI updates

func _clamp_stats() -> void:
	morale = clampi(morale, 0, Rules.MAX_MORALE)
	cred = clampi(cred, 0, Rules.MAX_CRED)


func _float(text: String, color: Color, anchor: Control) -> void:
	var l := Style.label(text, 24, color, true)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 8)
	fx.add_child(l)
	l.global_position = anchor.global_position + Vector2(10, 14)
	var t := create_tween()
	t.set_parallel(true)
	t.tween_property(l, "position:y", l.position.y - 54.0, 1.1)
	t.tween_property(l, "modulate:a", 0.0, 0.7).set_delay(0.5)
	t.chain().tween_callback(l.queue_free)


func _refresh_all(animate: bool = true) -> void:
	morale_meter.set_value(morale, animate)
	cred_meter.set_value(cred, animate)
	vp_meter.set_value(mini(vp, Rules.WIN_VP), animate, "%d/%d" % [vp, Rules.WIN_VP])
	mood_label.text = Rules.mood(morale)
	if phase == "brief" and not busy and morale_chip_label.text != str(morale):
		morale_chip_label.text = str(morale)
		morale_chip.pivot_offset = morale_chip.size / 2.0
		morale_chip.scale = Vector2(1.25, 1.25)
		create_tween().tween_property(morale_chip, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	mood_label.add_theme_color_override("font_color", Style.RED if morale <= 1 else (Style.GREEN if morale >= 5 else Style.TEXT))
	if phase != "over":
		Sfx.set_tension(Rules.tension(cred))
		Music.set_state(morale, cred, round_num)
	for i in lie_cards.size():
		var b: int = Rules.boost(i, cred, current_squad)
		lie_cards[i].set_boost(b, Rules.is_capped(i, cred, current_squad))
	for i in round_pips.size():
		var done: bool = i < round_num - 1 or (i == round_num - 1 and phase != "brief")
		var current: bool = i == round_num - 1 and phase == "brief"
		var col: Color = Style.GOLD if (done or current) else Color(0, 0, 0, 0.4)
		var sb := Style.box(col, 10, Style.GOLD.lightened(0.5) if current else Color(1, 1, 1, 0.1), 2 if current else 1)
		round_pips[i].add_theme_stylebox_override("panel", sb)
	_refresh_board()
	_refresh_action()


func _refresh_board() -> void:
	if current_mission.is_empty():
		return
	var news: int = 0
	var news_ignored: bool = false
	if _selected_joker() >= 0:
		news = Rules.news_bonus(current_squad)
		news_ignored = news <= 0
	var boost: int = 0
	if lie_size < 0:
		bubble.show_empty()
	else:
		boost = Rules.boost(lie_size, cred, current_squad)
		bubble.show_lie(Rules.LIES[lie_size]["quote"], boost, Rules.is_capped(lie_size, cred, current_squad), news, news_ignored)
	if phase == "brief" and not busy:
		roll_panel.preview(morale, boost, news, Rules.roll_bonus(current_squad))


func _refresh_action() -> void:
	match phase:
		"brief":
			action_button.text = "Send them out"
			action_button.disabled = lie_size < 0 or busy
		"result":
			action_button.text = "Next round"
			action_button.disabled = busy
		_:
			action_button.text = "..."
			action_button.disabled = true
