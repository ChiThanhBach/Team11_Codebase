extends Control
## Screen manager: title -> game, with the guide as an overlay.

const Style = preload("res://style.gd")
const TitleScreen = preload("res://title.gd")
const GameScreen = preload("res://game.gd")
const GuideScreen = preload("res://guide.gd")
const Sfx = preload("res://sfx.gd")
const Music = preload("res://music.gd")

var current: Control
var guide_overlay: Control
var game: Control        # the run in progress while the title screen is showing


func _ready() -> void:
	_map_gamepad_ui()
	var bg := ColorRect.new()
	bg.color = Style.BG
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(Sfx.new())
	add_child(Music.new())
	_show_title()


## Make sure the gamepad can drive menus: A presses the focused button, B cancels,
## and the D-pad moves between buttons (Godot normally provides these; this guarantees them).
func _map_gamepad_ui() -> void:
	var wanted := {
		"ui_accept": [JOY_BUTTON_A],
		"ui_cancel": [JOY_BUTTON_B],
		"ui_up": [JOY_BUTTON_DPAD_UP],
		"ui_down": [JOY_BUTTON_DPAD_DOWN],
		"ui_left": [JOY_BUTTON_DPAD_LEFT],
		"ui_right": [JOY_BUTTON_DPAD_RIGHT],
	}
	for action in wanted:
		for b in wanted[action]:
			var has := false
			for e in InputMap.action_get_events(action):
				if e is InputEventJoypadButton and e.button_index == b:
					has = true
			if not has:
				var ev := InputEventJoypadButton.new()
				ev.button_index = b
				InputMap.action_add_event(action, ev)


func _unhandled_key_input(event: InputEvent) -> void:
	if event.pressed and not event.echo and event.keycode == KEY_M:
		Sfx.toggle()
	elif event.pressed and not event.echo and event.keycode == KEY_N:
		Music.toggle()


func _show(screen: Control) -> void:
	_close_guide()
	if current != null:
		if current == game:
			current.visible = false
			current.process_mode = Node.PROCESS_MODE_DISABLED
		else:
			current.queue_free()
	current = screen
	if screen.get_parent() != self:
		add_child(screen)
		screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen.visible = true
	screen.process_mode = Node.PROCESS_MODE_INHERIT
	screen.modulate.a = 0.0
	create_tween().tween_property(screen, "modulate:a", 1.0, 0.25)


func _show_title() -> void:
	var t := TitleScreen.new(game != null)
	t.play_pressed.connect(_start_game)
	t.resume_pressed.connect(_resume_game)
	t.new_run_pressed.connect(_start_game)
	t.guide_pressed.connect(_start_tutorial)
	t.quit_pressed.connect(func(): get_tree().quit())
	Music.set_scene("title")
	_show(t)


## How to Play on the title screen: a guided two-round practice game.
func _start_tutorial() -> void:
	var g := GameScreen.new()
	g.tutorial = true
	g.to_menu.connect(_show_title)          # leaving a tutorial never keeps it
	g.open_guide.connect(_open_guide.bind(true))
	g.tutorial_finished.connect(_on_tutorial_finished)
	Music.set_scene("game")
	_show(g)
	g.tutorial_overlay.run_in_progress = game != null


func _on_tutorial_finished(action: String) -> void:
	match action:
		"play":
			_start_game()
		"replay":
			_start_tutorial()
		_:
			_show_title()


## The game asked for the menu: keep the run unless it is over.
func _on_game_menu() -> void:
	if game != null and game.phase == "over":
		game = null      # _show() frees the finished game
	elif game != null:
		game.suspend()
	_show_title()


func _start_game() -> void:
	var old: Control = game
	var g := GameScreen.new()
	g.to_menu.connect(_on_game_menu)
	g.open_guide.connect(_open_guide.bind(true))
	game = g
	Music.set_scene("game")
	_show(g)
	if old != null and old != current and is_instance_valid(old):
		old.queue_free()


func _resume_game() -> void:
	if game == null:
		_start_game()
		return
	if current == game:
		_close_guide()
		return
	Music.set_scene("game")
	_show(game)
	game.resume()


## "Start playing" at the end of the guide: pick the run back up if there is one.
func _play_from_guide() -> void:
	if game != null:
		_resume_game()
	else:
		_start_game()


func _open_guide(from_game: bool) -> void:
	if guide_overlay != null:
		return
	guide_overlay = GuideScreen.new(from_game)
	guide_overlay.closed.connect(_close_guide)
	guide_overlay.play_requested.connect(_play_from_guide)
	add_child(guide_overlay)
	guide_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _close_guide() -> void:
	if guide_overlay != null:
		guide_overlay.queue_free()
		guide_overlay = null
		if current != null and current.has_method("regrab_focus"):
			current.regrab_focus.call_deferred()
