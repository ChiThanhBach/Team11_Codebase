extends Node
## Adaptive background music, synthesized in code (no audio files).
##
## One slow minor-key march is built as five layers that all loop together:
##   0 pad     soft strings, always there
##   1 bass    slow low notes
##   2 drums   marching snare and kick (enter from round 2)
##   3 brass   the heroic melody, louder when Morale is high
##   4 "off"   a thin, slightly out-of-tune copy of the melody that creeps in
##             as Credibility drops, so the march starts to sound wrong
## Use from anywhere:
##   Music.set_scene("title" | "game")   Music.set_state(morale, cred, round)
##   Music.swell()  a believed lie      Music.cut()  an exposed lie
##   Music.end_scene(ending_index)      Music.set_paused(bool)
##   Music.toggle()                     separate from the M (mute all) key

const Sfx = preload("res://sfx.gd")

signal music_changed

const RATE := 22050
const BEAT := 14700          # samples per beat (90 BPM at 22050 Hz)
const LEN := BEAT * 16       # four bars of 4/4, so every layer loops seamlessly
const SILENT := -80.0
const MASTER_DB := -4.0
const SETTINGS_PATH := "user://settings.cfg"

static var instance: Node = null
static var enabled: bool = true

# Chords per bar: A minor, F, D minor, E (root MIDI note, triad intervals)
const CHORDS := [[45, [0, 3, 7]], [41, [0, 4, 7]], [38, [0, 3, 7]], [40, [0, 4, 7]]]
# Melody as [start beat, length in beats, MIDI note]
const MELODY := [
	[0.0, 1.5, 69], [1.5, 0.5, 72], [2.0, 2.0, 76],
	[4.0, 1.0, 72], [5.0, 1.0, 69], [6.0, 2.0, 77],
	[8.0, 1.0, 74], [9.0, 1.0, 77], [10.0, 2.0, 74],
	[12.0, 1.5, 71], [13.5, 0.5, 68], [14.0, 2.0, 69],
]
# Layer loudness (dB) for each ending screen: pad, bass, drums, brass, off, pitch
const END_MIX := {
	0: [-14.0, -18.0, SILENT, -9.0, SILENT, 1.0],     # Honest Commander: warm, plain brass
	1: [-14.0, -16.0, -14.0, -9.0, -17.0, 1.0],       # Beloved Liar: triumphant, one wrong note
	2: [-16.0, -20.0, SILENT, -20.0, -18.0, 0.98],    # Hollow Victory
	3: [-24.0, -12.0, SILENT, SILENT, -14.0, 0.9],    # Exposed Fraud: low pulse and the wrong note
	4: [-16.0, -20.0, SILENT, -18.0, SILENT, 0.97],   # Straight Talker
	5: [-20.0, -18.0, -24.0, SILENT, -22.0, 0.95],    # Lost Gamble
}

var _players: Array = []
var _thread: Thread
var _ready_to_play: bool = false
var _from: Array = [SILENT, SILENT, SILENT, SILENT, SILENT]
var _to: Array = [-13.0, SILENT, SILENT, -20.0, SILENT]
var _pitch_from: float = 1.0
var _pitch_to: float = 1.0
var _blend: float = 1.0
var _blend_tween: Tween
var _duck: float = 0.0
var _swell: float = 0.0
var _paused_db: float = 0.0
var _scene: String = "title"
var use_thread: bool = not OS.has_feature("web")   # web exports may be single-threaded, so build step by step there


func _ready() -> void:
	instance = self
	var cf := ConfigFile.new()
	if cf.load(SETTINGS_PATH) == OK:
		enabled = bool(cf.get_value("audio", "music", true))
	if Sfx.instance != null:
		Sfx.instance.muted_changed.connect(_apply)
	if use_thread:
		_thread = Thread.new()
		_thread.start(_build)
	else:
		_build_stepwise()     # no threads (web): one layer per frame so the page never freezes


func _exit_tree() -> void:
	if _thread != null and _thread.is_started():
		_thread.wait_to_finish()
	if instance == self:
		instance = null


# ----------------------------------------------------------------- public API

static func toggle() -> void:
	enabled = not enabled
	var cf := ConfigFile.new()
	cf.load(SETTINGS_PATH)
	cf.set_value("audio", "music", enabled)
	cf.save(SETTINGS_PATH)
	if instance != null:
		instance._apply()
		instance.music_changed.emit()


static func set_scene(scene: String) -> void:
	if instance != null:
		instance._set_scene(scene)


## Call whenever Morale, Credibility or the round changes during a game.
static func set_state(morale: int, cred: int, round_num: int) -> void:
	if instance != null and instance._scene == "game":
		instance._set_state(morale, cred, round_num)


static func end_scene(ending: int) -> void:
	if instance != null:
		instance._scene = "end"
		var m: Array = END_MIX.get(ending, END_MIX[4])
		instance._retarget(m.slice(0, 5), float(m[5]))


static func swell() -> void:
	if instance != null:
		instance._swell_tween()


static func cut() -> void:
	if instance != null:
		instance._cut_tween()


static func set_paused(on: bool) -> void:
	if instance != null:
		instance._pause_tween(-9.0 if on else 0.0)


# -------------------------------------------------------------------- mixing

func _set_scene(scene: String) -> void:
	_scene = scene
	_pause_tween(0.0)
	if scene == "title":
		_retarget([-13.0, SILENT, SILENT, -20.0, SILENT], 1.0)
	else:
		_set_state(2, 6, 1)


func _set_state(morale: int, cred: int, round_num: int) -> void:
	var t: float = clampf((5.0 - float(cred)) / 4.0, 0.0, 1.0)
	var drums: float = SILENT
	if round_num >= 2:
		drums = lerpf(-24.0, -13.0, clampf(float(round_num - 2) / 4.0, 0.0, 1.0))
	var brass: float = SILENT
	if morale >= 2:
		brass = lerpf(-30.0, -12.0, clampf(float(morale - 1) / 5.0, 0.0, 1.0))
	var off: float = SILENT
	if t >= 0.1:
		off = lerpf(-30.0, -12.0, t)
	var bass: float = -22.0 if round_num < 2 else -14.0
	_retarget([-15.0, bass, drums, brass, off], lerpf(1.0, 0.96, t))


func _current() -> Array:
	var cur: Array = []
	for i in 5:
		cur.append(lerpf(float(_from[i]), float(_to[i]), _blend))
	return cur


func _retarget(to: Array, pitch: float) -> void:
	var same := true
	for i in 5:
		if absf(float(to[i]) - float(_to[i])) > 0.5:
			same = false
	if same and absf(pitch - _pitch_to) < 0.002:
		return
	_from = _current()
	_pitch_from = lerpf(_pitch_from, _pitch_to, _blend)
	_to = to
	_pitch_to = pitch
	_blend = 0.0
	if _blend_tween != null:
		_blend_tween.kill()
	if not is_inside_tree():
		return
	_blend_tween = create_tween()
	_blend_tween.tween_method(_set_blend, 0.0, 1.0, 1.4)


func _set_blend(b: float) -> void:
	_blend = b
	_apply()


func _set_duck(v: float) -> void:
	_duck = v
	_apply()


func _set_swell(v: float) -> void:
	_swell = v
	_apply()


func _set_paused_db(v: float) -> void:
	_paused_db = v
	_apply()


func _cut_tween() -> void:
	var t := create_tween()
	t.tween_method(_set_duck, _duck, -45.0, 0.1)
	t.tween_interval(0.4)
	t.tween_method(_set_duck, -45.0, 0.0, 1.6)


func _swell_tween() -> void:
	var t := create_tween()
	t.tween_method(_set_swell, _swell, 6.0, 0.35)
	t.tween_interval(0.5)
	t.tween_method(_set_swell, 6.0, 0.0, 1.8)


func _pause_tween(target: float) -> void:
	create_tween().tween_method(_set_paused_db, _paused_db, target, 0.3)


func _apply() -> void:
	if not _ready_to_play:
		return
	var cur: Array = _current()
	var silent: bool = Sfx.muted or not enabled
	for i in 5:
		var db: float = float(cur[i])
		if db <= SILENT + 1.0 or silent:
			_players[i].volume_db = SILENT
			continue
		db += MASTER_DB + _duck + _paused_db + (_swell if i == 3 else 0.0)
		_players[i].volume_db = maxf(db, SILENT)
	var pitch: float = lerpf(_pitch_from, _pitch_to, _blend)
	for p in _players:
		p.pitch_scale = pitch


# ------------------------------------------------------------------ synthesis
# Runs on a background thread so the game starts instantly.

func _build() -> void:
	var streams: Array = []
	for i in 5:
		streams.append(_to_stream(_layer(i)))
	_on_built.call_deferred(streams)


func _build_stepwise() -> void:
	var streams: Array = []
	for i in 5:
		await get_tree().process_frame
		streams.append(_to_stream(_layer(i)))
	_on_built(streams)


func _layer(i: int) -> PackedFloat32Array:
	match i:
		0:
			return _pad()
		1:
			return _bass()
		2:
			var rng := RandomNumberGenerator.new()
			rng.seed = 7
			return _drums(rng)
		3:
			return _brass(1.0, 1.0, 0.5)
	return _brass(2.0, 1.03, 0.22)


func _on_built(streams: Array) -> void:
	for s in streams:
		var p := AudioStreamPlayer.new()
		p.stream = s
		p.volume_db = SILENT
		add_child(p)
		_players.append(p)
	_ready_to_play = true
	_apply()
	for p in _players:
		p.play()


func _midi(n: float) -> float:
	return 440.0 * pow(2.0, (n - 69.0) / 12.0)


## Add one note into a looping buffer (it wraps around the end, so the loop has no seam).
func _note(buf: PackedFloat32Array, start_beat: float, beats: float, freq: float, amp: float,
		harmonics: Array, attack: float, release: float, vibrato: float = 0.0, pluck: float = 0.0) -> void:
	var dur: float = beats * float(BEAT) / float(RATE)
	var total: int = int((dur + release) * RATE)
	var s0: int = int(start_beat * BEAT)
	for i in total:
		var t: float = float(i) / float(RATE)
		var env: float = minf(t / attack, 1.0)
		if t > dur:
			env *= maxf((dur + release - t) / release, 0.0)
		if pluck > 0.0:
			env *= exp(-t * pluck)
		var ph: float = TAU * freq * t
		if vibrato > 0.0 and t > 0.25:
			ph += vibrato * sin(TAU * 5.3 * t)
		var v: float = 0.0
		for h in harmonics:
			v += float(h[1]) * sin(ph * float(h[0]))
		buf[(s0 + i) % LEN] += v * env * amp


func _blank() -> PackedFloat32Array:
	var b := PackedFloat32Array()
	b.resize(LEN)
	return b


func _pad() -> PackedFloat32Array:
	var b := _blank()
	for bar in 4:
		var ch: Array = CHORDS[bar]
		for iv in ch[1]:
			var f: float = _midi(float(ch[0] + 12 + iv))
			_note(b, bar * 4.0, 4.0, f, 0.3, [[1.0, 1.0], [2.0, 0.22]], 0.9, 1.4)
			_note(b, bar * 4.0, 4.0, f * 1.004, 0.3, [[1.0, 1.0], [2.0, 0.22]], 0.9, 1.4)
	return b


func _bass() -> PackedFloat32Array:
	var b := _blank()
	for bar in 4:
		var f: float = _midi(float(CHORDS[bar][0]))
		_note(b, bar * 4.0, 1.8, f, 0.7, [[1.0, 1.0], [2.0, 0.35]], 0.02, 0.6, 0.0, 1.3)
		_note(b, bar * 4.0 + 2.0, 1.8, f * 1.5, 0.45, [[1.0, 1.0], [2.0, 0.25]], 0.02, 0.6, 0.0, 1.6)
	return b


func _drums(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := _blank()
	# A steady march: kick on 1 and 3, snare on every beat with a quick ruff before beat 1 and beat 4.
	var hits: Array = []
	for bar in 4:
		var o: float = bar * 4.0
		hits.append([o, "kick", 1.0])
		hits.append([o + 1.0, "snare", 0.8])
		hits.append([o + 2.0, "kick", 0.9])
		hits.append([o + 3.0, "snare", 0.8])
		hits.append([o + 3.5, "snare", 0.5])
		hits.append([o + 3.75, "snare", 0.45])
	for h in hits:
		var s0: int = int(float(h[0]) * BEAT)
		if h[1] == "kick":
			for i in int(0.22 * RATE):
				var t: float = float(i) / RATE
				var f: float = 48.0 + 70.0 * exp(-t * 28.0)
				b[(s0 + i) % LEN] += sin(TAU * f * t) * exp(-t * 14.0) * 0.9 * float(h[2])
		else:
			var lp: float = 0.0
			for i in int(0.16 * RATE):
				var t: float = float(i) / RATE
				var n: float = rng.randf_range(-1.0, 1.0)
				lp += (n - lp) * 0.55        # keep the brighter half of the noise
				var hp: float = n - lp
				var v: float = (hp * 0.9 + sin(TAU * 185.0 * t) * 0.35) * exp(-t * 30.0)
				b[(s0 + i) % LEN] += v * 0.7 * float(h[2])
	return b


## The heroic melody. `octave` shifts it up, `detune` makes the "off" copy slightly sharp.
func _brass(octave: float, detune: float, amp: float) -> PackedFloat32Array:
	var b := _blank()
	var harm: Array = [[1.0, 1.0], [2.0, 0.5], [3.0, 0.3], [4.0, 0.15]]
	for n in MELODY:
		var f: float = _midi(float(n[2]) - 12.0) * octave * detune
		_note(b, float(n[0]), float(n[1]), f, amp, harm, 0.12, 0.3, 1.6)
	return b


func _to_stream(samples: PackedFloat32Array) -> AudioStreamWAV:
	var peak: float = 0.0
	for s in samples:
		peak = maxf(peak, absf(s))
	var g: float = 0.85 / maxf(peak, 0.001)
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		bytes.encode_s16(i * 2, int(clampf(samples[i] * g, -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = bytes
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	w.loop_begin = 0
	w.loop_end = samples.size()
	return w
