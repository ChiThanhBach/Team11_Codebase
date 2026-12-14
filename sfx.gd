extends Node
## Procedural sound. Every effect is synthesized in code when the game starts,
## so there are no audio files to import. Use it from anywhere with:
##   Sfx.play("success")        one-shot effect
##   Sfx.set_tension(0.0..1.0)  quiet low drone that fades in as Credibility drops
##   Sfx.toggle()               mute / unmute (saved between sessions)

signal muted_changed

const RATE := 22050
const POOL := 8
const SETTINGS_PATH := "user://settings.cfg"

static var instance: Node = null
static var muted: bool = false

# Loudness of each effect in dB (0 = full scale).
const LEVELS := {
	"flip": -9.0, "select": -11.0, "click": -13.0, "dice": -7.0, "thud": -5.0,
	"success": -7.0, "fail": -7.0, "exposed": -6.0, "bell": -9.0, "news": -9.0,
	"win": -5.0, "lose": -5.0,
}
# Effects that get a small random pitch change so repeats do not sound identical.
const VARY := ["flip", "select", "click", "dice", "thud"]

var _streams: Dictionary = {}
var _players: Array = []
var _next: int = 0
var _drone: AudioStreamPlayer
var _tension: float = 0.0
var _tension_tween: Tween


func _ready() -> void:
	instance = self
	var cf := ConfigFile.new()
	if cf.load(SETTINGS_PATH) == OK:
		muted = bool(cf.get_value("audio", "muted", false))
	_generate_all()
	for i in POOL:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)
	_drone = AudioStreamPlayer.new()
	_drone.stream = _streams["drone"]
	_drone.volume_db = -80.0
	add_child(_drone)
	_drone.play()


func _exit_tree() -> void:
	if instance == self:
		instance = null


# ----------------------------------------------------------------- public API

static func play(sound: String) -> void:
	if instance != null and not muted:
		instance._play(sound)


static func play_later(sound: String, delay: float) -> void:
	if instance != null and instance.is_inside_tree():
		instance.get_tree().create_timer(delay).timeout.connect(func(): play(sound))


static func set_tension(t: float) -> void:
	if instance != null:
		instance._set_tension(t)


static func toggle() -> void:
	set_muted(not muted)


static func set_muted(m: bool) -> void:
	muted = m
	var cf := ConfigFile.new()
	cf.load(SETTINGS_PATH)
	cf.set_value("audio", "muted", m)
	cf.save(SETTINGS_PATH)
	if instance != null:
		instance._set_tension(instance._tension)
		instance.muted_changed.emit()


# ------------------------------------------------------------------- playback

func _play(sound: String) -> void:
	if not _streams.has(sound):
		return
	var p: AudioStreamPlayer = _players[_next]
	_next = (_next + 1) % POOL
	p.stream = _streams[sound]
	p.volume_db = float(LEVELS.get(sound, -8.0))
	p.pitch_scale = randf_range(0.96, 1.05) if sound in VARY else 1.0
	p.play()


func _set_tension(t: float) -> void:
	_tension = clampf(t, 0.0, 1.0)
	var target: float = -80.0
	if _tension > 0.0 and not muted:
		target = lerpf(-30.0, -13.0, _tension)
	if _tension_tween != null:
		_tension_tween.kill()
	_tension_tween = create_tween()
	_tension_tween.tween_property(_drone, "volume_db", target, 0.8)
	_drone.pitch_scale = lerpf(0.92, 1.12, _tension)


# ------------------------------------------------------------------ synthesis

func _generate_all() -> void:
	_streams["flip"] = _make(_flip())
	_streams["select"] = _make(_select())
	_streams["click"] = _make(_click())
	_streams["dice"] = _make(_dice())
	_streams["thud"] = _make(_thud())
	_streams["success"] = _make(_success())
	_streams["fail"] = _make(_fail())
	_streams["exposed"] = _make(_exposed())
	_streams["bell"] = _make(_bell())
	_streams["news"] = _make(_news())
	_streams["win"] = _make(_win())
	_streams["lose"] = _make(_lose())
	_streams["drone"] = _make(_drone_loop(), true)


func _make(samples: PackedFloat32Array, loop: bool = false) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		bytes.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = bytes
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = samples.size()
	return w


func _buf(seconds: float) -> PackedFloat32Array:
	var b := PackedFloat32Array()
	b.resize(int(seconds * RATE))
	return b


## Adds a decaying tone. `harm` is a list of [frequency multiplier, relative level].
func _tone(buf: PackedFloat32Array, start: float, freq: float, dur: float, amp: float, decay: float, harm: Array = [[1.0, 1.0]]) -> void:
	var s0: int = int(start * RATE)
	var n: int = int(dur * RATE)
	for i in n:
		var idx: int = s0 + i
		if idx >= buf.size():
			break
		var t: float = float(i) / RATE
		var env: float = minf(t / 0.006, 1.0) * exp(-t * decay) * minf((dur - t) / 0.015, 1.0)
		var v: float = 0.0
		for h in harm:
			v += sin(TAU * freq * float(h[0]) * t) * float(h[1])
		buf[idx] += v * amp * env


## Adds a burst of filtered noise. `bright` 0..1: higher is hissier.
func _noise(buf: PackedFloat32Array, start: float, dur: float, amp: float, decay: float, bright: float = 0.4) -> void:
	var s0: int = int(start * RATE)
	var n: int = int(dur * RATE)
	var fast: float = 0.0
	var slow: float = 0.0
	for i in n:
		var idx: int = s0 + i
		if idx >= buf.size():
			break
		var t: float = float(i) / RATE
		var x: float = randf_range(-1.0, 1.0)
		fast += bright * (x - fast)
		slow += 0.04 * (x - slow)
		var env: float = minf(t / 0.002, 1.0) * exp(-t * decay) * minf((dur - t) / 0.01, 1.0)
		buf[idx] += (fast - slow) * amp * env


func _flip() -> PackedFloat32Array:
	var b := _buf(0.12)
	_noise(b, 0.0, 0.1, 1.2, 38.0, 0.55)
	return b


func _select() -> PackedFloat32Array:
	var b := _buf(0.14)
	_tone(b, 0.0, 660.0, 0.06, 0.4, 28.0)
	_tone(b, 0.035, 990.0, 0.09, 0.35, 30.0)
	return b


func _click() -> PackedFloat32Array:
	var b := _buf(0.07)
	_tone(b, 0.0, 420.0, 0.05, 0.45, 55.0)
	_noise(b, 0.0, 0.02, 0.6, 120.0, 0.6)
	return b


func _dice() -> PackedFloat32Array:
	# A rattle: clicks that start fast and spread out as the dice settle.
	var b := _buf(1.0)
	var clicks: int = 11
	for k in clicks:
		var t: float = 0.9 * pow(float(k) / float(clicks), 0.75)
		var amp: float = 0.9 - 0.45 * float(k) / float(clicks)
		_noise(b, t, 0.03, amp * 2.0, 110.0, 0.5)
		_tone(b, t, 170.0 + randf_range(-25.0, 25.0), 0.04, amp * 0.4, 70.0)
	return b


func _thud() -> PackedFloat32Array:
	var b := _buf(0.22)
	_tone(b, 0.0, 95.0, 0.2, 0.8, 22.0, [[1.0, 1.0], [2.0, 0.3]])
	_noise(b, 0.0, 0.03, 0.8, 90.0, 0.3)
	return b


func _success() -> PackedFloat32Array:
	var b := _buf(0.9)
	var notes := [523.25, 659.25, 783.99, 1046.5]
	for i in notes.size():
		_tone(b, 0.09 * i, notes[i], 0.5, 0.26, 6.0, [[1.0, 1.0], [2.0, 0.3], [3.0, 0.1]])
	return b


func _fail() -> PackedFloat32Array:
	var b := _buf(0.9)
	_tone(b, 0.0, 329.63, 0.4, 0.28, 4.5, [[1.0, 1.0], [2.0, 0.5], [3.0, 0.35]])
	_tone(b, 0.2, 261.63, 0.65, 0.28, 3.5, [[1.0, 1.0], [2.0, 0.5], [3.0, 0.35]])
	return b


func _exposed() -> PackedFloat32Array:
	# Two close, buzzy notes beat against each other, plus a low thump.
	var b := _buf(0.6)
	var buzz := [[1.0, 1.0], [3.0, 0.33], [5.0, 0.2]]
	_tone(b, 0.0, 196.0, 0.5, 0.2, 3.0, buzz)
	_tone(b, 0.0, 207.0, 0.5, 0.2, 3.0, buzz)
	_tone(b, 0.0, 70.0, 0.25, 0.7, 18.0)
	return b


func _bell() -> PackedFloat32Array:
	var b := _buf(1.0)
	_tone(b, 0.0, 880.0, 0.9, 0.3, 4.5, [[1.0, 1.0], [2.76, 0.4], [5.4, 0.15]])
	_tone(b, 0.0, 1320.0, 0.6, 0.12, 6.0)
	return b


func _news() -> PackedFloat32Array:
	# Teletype-style beeps over a short burst of radio static.
	var b := _buf(0.4)
	_noise(b, 0.0, 0.3, 0.5, 9.0, 0.7)
	for i in 3:
		_tone(b, 0.07 * i, 1200.0, 0.04, 0.3, 20.0)
	return b


func _win() -> PackedFloat32Array:
	var b := _buf(1.8)
	var chord := [261.63, 329.63, 392.0, 523.25]
	for i in chord.size():
		_tone(b, 0.12 * i, chord[i], 1.3, 0.2, 2.2, [[1.0, 1.0], [2.0, 0.25]])
	return b


func _lose() -> PackedFloat32Array:
	var b := _buf(2.0)
	var notes := [220.0, 174.61, 146.83]
	for i in notes.size():
		_tone(b, 0.38 * i, notes[i], 1.0, 0.26, 2.8, [[1.0, 1.0], [2.0, 0.4], [3.0, 0.2]])
	return b


func _drone_loop() -> PackedFloat32Array:
	# Exactly two seconds, with every frequency a whole number of cycles in that
	# time, so the loop point is seamless.
	var b := _buf(2.0)
	for i in b.size():
		var t: float = float(i) / RATE
		var trem: float = 0.75 + 0.25 * sin(TAU * 3.0 * t)
		b[i] = (sin(TAU * 55.0 * t) * 0.4 + sin(TAU * 82.5 * t) * 0.25 + sin(TAU * 110.5 * t) * 0.1) * trem
	return b
