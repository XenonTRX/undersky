class_name RadioPanel
extends Control
## The comm window. Drop the scene anywhere in a HUD and anchor it: it listens to Events.radio_started / radio_finished
## and hides itself between calls. Speech is one timeline (reveal_times): text, mouth and babble all follow it.

const PORTRAITS := "res://assets/portraits/%s_%s.png"
const FRAMES := ["idle", "talk", "blink", "happy", "happy_talk", "angry", "angry_talk", "worried", "worried_talk"]
const TILE := Rect2(6, 46, 184, 156)     ## must match the shader
const SKEW := 16.0
const PLATE := Rect2(208, 88, 424, 112)
const CUT := 20.0
const LETTERS_PER_SYLLABLE := 4
const OPEN_TIME := 0.34
const CLOSE_TIME := 0.20
const LINGER := 0.30                      ## stay up this long after a line, in case the next one follows
const CACHED_CASTS := 3                   ## portraits are about 1 MB each, so only keep recent callers

var density_override := -1.0              ## >= 0 fakes danger cloud density (tests, demo)

var _line: Dictionary = {}
var _who: StringName = &""
var _mood := "neutral"
var _color := Color.WHITE
var _pitch := 1.0
var _text := ""
var _times := PackedFloat32Array()
var _t := 0.0                             ## seconds into the line
var _shown := 0
var _letters := 0
var _mouth := 0.0
var _voice := 0.0                         ## 0..1 loudness envelope, drives the waveform and the head bob
var _blink_in := 2.0
var _blink := 0.0
var _open := 0.0                          ## 0 shut .. 1 open
var _want_open := false
var _linger := 0.0
var _burst := 0.0                         ## static from tuning in, decays
var _glitch := 0.0
var _glitch_in := 3.0
var _density := 0.0
var _density_in := 0.0
var _in_cloud := false
var _clouds: Script = null
var _cache: Dictionary = {}               ## who -> {frame: Texture2D}
var _recent: Array[StringName] = []
var _wave := PackedFloat32Array()
var _mat: ShaderMaterial
var _rng := RandomNumberGenerator.new()

@onready var _screen: ColorRect = $Screen
@onready var _frame: Control = $Frame
@onready var _name: Label = $Name
@onready var _role: Label = $Role
@onready var _words: Label = $Words
@onready var _initial: Label = $Screen/Initial


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS   # the Radio queue keeps talking while paused
	_mat = _screen.material as ShaderMaterial
	_wave.resize(40)
	_frame.draw.connect(_draw_frame)
	Events.radio_started.connect(_on_started)
	Events.radio_finished.connect(_on_finished)
	Events.danger_cloud_entered.connect(func(_id: StringName) -> void: _in_cloud = true)
	Events.danger_cloud_exited.connect(func(_id: StringName) -> void: _in_cloud = false)
	Settings.changed.connect(func(key: StringName) -> void:
		if key == &"subtitles":
			_apply_subtitles())
	for c: Dictionary in ProjectSettings.get_global_class_list():
		if c["class"] == &"DangerClouds":
			_clouds = load(c.path)
	visible = false
	set_process(false)
	if not Radio.current.is_empty():
		_on_started(Radio.current)


func is_open() -> bool: return _want_open


## When each character appears, in seconds. Punctuation breathes; the whole line is squeezed to finish well before `duration`.
static func reveal_times(text: String, duration: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(text.length())
	var t := 0.0
	for i in text.length():
		out[i] = t
		var next := text[i + 1] if i + 1 < text.length() else " "
		t += 0.031
		if text[i] in ".!?…" and next == " ":
			t += 0.24
		elif text[i] in ",;:—" and next == " ":
			t += 0.12
	var limit := maxf(duration - 0.85, duration * 0.55)
	if t > limit:
		for i in out.size():
			out[i] *= limit / t
	return out


static func frame_for(mood: String, talking: bool, blinking: bool) -> String:
	if mood in ["happy", "angry", "worried"]:
		return mood + ("_talk" if talking else "")
	return "talk" if talking else ("blink" if blinking else "idle")


func _on_started(line: Dictionary) -> void:
	var was := _who
	var fresh := not _want_open
	_line = line
	_who = StringName(line.get("who", &""))
	_mood = String(line.get("mood", "neutral"))
	var c := Db.character(_who)
	_color = c.color
	_pitch = c.pitch
	_text = String(line.get("text", ""))
	_times = reveal_times(_text, float(line.get("duration", 4.0)))
	_t = -0.16 if fresh else -0.06            # let the picture settle before the first word
	_shown = 0; _letters = 0; _mouth = 0.0
	_blink_in = _rng.randf_range(1.2, 3.0); _blink = 0.0
	_words.text = _text
	_words.visible_characters = 0
	_name.text = String(c.name).to_upper()
	_role.text = String(c.role).to_upper()
	_name.add_theme_color_override(&"font_color", _color.lerp(Color.WHITE, 0.25))
	_role.add_theme_color_override(&"font_color", Color(_color.lerp(Color.WHITE, 0.45), 0.85))
	_initial.text = String(c.name).left(1)
	_load_cast(_who)
	_want_open = true
	_linger = 0.0
	visible = true
	set_process(true)
	_apply_subtitles()
	if fresh:
		_burst = 1.0
		Sfx.play(&"radio_open", -4.0)
	elif was != _who:
		_burst = 0.9; _glitch = 1.0
		Sfx.play(&"radio_open", -12.0, 1.15)
	if int(line.get("prio", 1)) >= 3:
		_glitch = 1.0
	_process(0.0)


func _on_finished() -> void:
	_words.visible_characters = -1
	_shown = _text.length()
	_mouth = 0.0
	_linger = LINGER


func _process(delta: float) -> void:
	_t += delta
	if _linger > 0.0:
		_linger -= delta
		if _linger <= 0.0:
			_want_open = false
			_glitch = 0.8
			Sfx.play(&"radio_close", -4.0)
	_open = move_toward(_open, 1.0 if _want_open else 0.0, delta / (OPEN_TIME if _want_open else CLOSE_TIME))
	if _open <= 0.0 and not _want_open:
		visible = false
		set_process(false)
		return
	_speak(delta)
	_signal(delta)
	_picture()
	queue_redraw()
	_frame.queue_redraw()


func _speak(delta: float) -> void:
	while _shown < _text.length() and _linger <= 0.0 and _times[_shown] <= _t:
		var ch := _text[_shown]
		_shown += 1
		if ch == " " or not (ch.to_lower() != ch.to_upper() or ch.is_valid_int()):
			_letters = 0                      # a new word always starts a new syllable
			continue
		if _letters % LETTERS_PER_SYLLABLE == 0:
			_syllable(ch)
		_letters += 1
	_words.visible_characters = _shown
	_mouth = maxf(_mouth - delta, 0.0)
	_voice = move_toward(_voice, 1.0 if _mouth > 0.0 else 0.0, delta * (14.0 if _mouth > 0.0 else 7.0))
	if _blink > 0.0:
		_blink -= delta
	else:
		_blink_in -= delta
		if _blink_in <= 0.0:
			_blink = 0.13
			_blink_in = 0.22 if _rng.randf() < 0.2 else _rng.randf_range(1.6, 4.2)


func _syllable(ch: String) -> void:
	_mouth = 0.105 if ch.to_lower() in "aeiou" else 0.075
	if _rng.randf() < _density * 0.45:
		_glitch = maxf(_glitch, 0.5)          # the cloud eats a syllable
		return
	var lilt := 1.0
	if _text.ends_with("?") and _shown > _text.length() * 0.6:
		lilt = 1.0 + 0.16 * float(_shown) / _text.length()
	match _mood:
		"happy": lilt *= 1.05
		"angry": lilt *= 0.95
		"worried": lilt *= 1.03
	Sfx.play(StringName("voice_%s" % _who), (2.0 if _mood == "angry" else 0.0) - _density * 6.0, _pitch * lilt * _rng.randf_range(0.93, 1.07), &"Voice")


func _signal(delta: float) -> void:
	_density_in -= delta
	if _density_in <= 0.0:
		_density_in = 0.2
		_density = _read_density()
	_burst = move_toward(_burst, 0.0, delta * 2.6)
	_glitch = move_toward(_glitch, 0.0, delta * 3.2)
	_glitch_in -= delta
	if _glitch_in <= 0.0:
		_glitch_in = _rng.randf_range(1.8, 5.0) * lerpf(1.0, 0.12, _density)
		_glitch = maxf(_glitch, _rng.randf_range(0.15, 0.35) + _density * 0.6)
	for i in _wave.size() - 1:
		_wave[i] = _wave[i + 1]
	_wave[_wave.size() - 1] = _voice * _rng.randf_range(-1.0, 1.0) + _rng.randf_range(-0.5, 0.5) * _density + _burst * _rng.randf_range(-0.8, 0.8)


## Danger cloud density at the player, 0..1. The class is looked up by name so this scene works without it.
func _read_density() -> float:
	if density_override >= 0.0:
		return clampf(density_override, 0.0, 1.0)
	var v := Game.vehicle()
	if v and _clouds and _clouds.has_method(&"density_at"):
		return clampf(float(_clouds.call(&"density_at", v.global_position)), 0.0, 1.0)
	return 0.55 if _in_cloud else 0.0


func _picture() -> void:
	var talking := _mouth > 0.0
	var cast: Dictionary = _cache.get(_who, {})
	var tex: Texture2D = cast.get(frame_for(_mood, talking, _blink > 0.0), cast.get("idle"))
	_mat.set_shader_parameter(&"has_portrait", 1.0 if tex else 0.0)
	if tex:
		_mat.set_shader_parameter(&"portrait", tex)
	_initial.visible = tex == null and _open > 0.8
	var now := Time.get_ticks_msec() / 1000.0
	var shake := _density * 1.4 + _glitch * 1.2
	_mat.set_shader_parameter(&"offset", Vector2(sin(now * 0.9) * 0.8 + _rng.randf_range(-shake, shake), sin(now * 1.7) * 1.0 - _voice * 2.4 + _rng.randf_range(-shake, shake) * 0.5))
	_mat.set_shader_parameter(&"opened", _open)
	_mat.set_shader_parameter(&"static_amount", clampf(0.035 + _burst + _density * (0.34 + 0.12 * sin(now * 5.0)) + (1.0 - _open) * 0.5, 0.0, 1.0))
	_mat.set_shader_parameter(&"glitch", _glitch)
	_mat.set_shader_parameter(&"voice", _voice)
	_mat.set_shader_parameter(&"tint", _color)
	_mat.set_shader_parameter(&"clock", fmod(now, 600.0))
	var text_in := smoothstep(0.55, 1.0, _open)
	for l: Label in [_name, _role, _words]:
		l.modulate.a = text_in
	_name.position.x = 222.0 + _glitch * _rng.randf_range(-3.0, 3.0)


func _apply_subtitles() -> void:
	_words.visible = Settings.get_v(&"subtitles")
	queue_redraw()


# ---------------------------------------------------------------- portraits
func _load_cast(who: StringName) -> void:
	_recent.erase(who)
	_recent.append(who)
	if not _cache.has(who):
		var set_: Dictionary = {}
		for f: String in FRAMES:
			var p := PORTRAITS % [who, f]
			if ResourceLoader.exists(p):
				set_[f] = load(p)
		_cache[who] = set_
	while _recent.size() > CACHED_CASTS:
		_cache.erase(_recent.pop_front())


# ---------------------------------------------------------------- line art
func _draw() -> void:
	var a := smoothstep(0.4, 1.0, _open)
	if a <= 0.0:
		return
	var dark := Color(0.035, 0.024, 0.075, 0.82 * a)
	var line := Color(_color, 0.9 * a)
	var w := PLATE.size.x * smoothstep(0.35, 1.0, _open)
	if _words.visible and w > CUT * 2.0: # any narrower and the outline crosses itself
		var p := PLATE.position; var h := PLATE.size.y
		var lean := SKEW * h / TILE.size.y     # the same angle as the tile
		var poly := PackedVector2Array([p + Vector2(lean, 0), p + Vector2(w, 0), p + Vector2(w, h - CUT), p + Vector2(w - CUT, h), p + Vector2(0, h)])
		draw_colored_polygon(poly, dark)
		_glow(PackedVector2Array([poly[4], poly[0]]), line, 3.0)
		draw_polyline(PackedVector2Array([poly[0], poly[1], poly[2], poly[3], poly[4]]), Color(_color, 0.28 * a), 1.0, true)
		draw_line(poly[2] + Vector2(-0.5, 1), poly[3] + Vector2(1, -0.5), Color(_color, 0.8 * a), 2.0, true)
	# signal strength, and the voice as a trace running out from the role
	var bars := clampi(roundi(5.0 * (1.0 - _density * 0.9 - _burst * 0.5) + _rng.randf_range(-0.5, 0.5) * _density * 2.0), 0, 5)
	for i in 5:
		var top := 5.0 + 3.5 * i
		var x := 600.0 + 7.0 * i - 3.0
		draw_colored_polygon(PackedVector2Array([Vector2(x + top * 0.10, 80 - top), Vector2(x + 4 + top * 0.10, 80 - top), Vector2(x + 4, 80), Vector2(x, 80)]), Color(_color, a) if i < bars else Color(_color, 0.18 * a))
	var from := _role.position.x + _role.get_minimum_size().x + 14.0
	var span := 584.0 - from
	if span > 40.0:
		var pts := PackedVector2Array()
		for i in _wave.size():
			var u := float(i) / (_wave.size() - 1)
			pts.append(Vector2(from + span * u, 71.0 + _wave[i] * 9.0 * sin(u * PI)))
		_glow(pts, Color(_color, 0.75 * a), 1.5)
	# the tile's top edge sits behind the caller, the rest of its outline in front (see _draw_frame)
	_glow(_tile_line([7, 0, 1, 2]), line, 2.0)


func _draw_frame() -> void:
	var a := smoothstep(0.6, 1.0, _open)
	if a <= 0.0:
		return
	var line := Color(_color, 0.95 * a)
	_glow_on(_frame, _tile_line([2, 3, 4, 5, 6, 7]), line, 2.0)
	# altitude ticks up the outer edge
	for i in 9:
		var v := 0.18 + 0.09 * i
		var x := TILE.position.x + SKEW * (1.0 - v) - 4.0
		var y := TILE.position.y + TILE.size.y * v
		_frame.draw_line(Vector2(x, y), Vector2(x - (6.0 if i % 4 == 0 else 3.0), y), Color(_color, 0.6 * a), 1.0)
	if int(_line.get("prio", 1)) >= 3 and fmod(Time.get_ticks_msec() / 1000.0, 0.5) < 0.28:
		var c := TILE.position + Vector2(TILE.size.x - 6.0, 12.0)
		_frame.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -8), c + Vector2(8, 6), c + Vector2(-8, 6)]), Color(1.0, 0.85, 0.3, a))


## Corners of the leaning, two-corner-cut tile, clockwise from the top-left cut.
func _tile_line(ids: Array) -> PackedVector2Array:
	var p := TILE.position; var s := TILE.size; var k := SKEW / s.y
	var at := func(x: float, y: float) -> Vector2: return p + Vector2(x + SKEW - y * k, y)
	var c: Array[Vector2] = [at.call(CUT, 0.0), at.call(s.x * 0.5, 0.0), at.call(s.x, 0.0), at.call(s.x, s.y - CUT), at.call(s.x - CUT, s.y), at.call(s.x * 0.4, s.y), at.call(0.0, s.y), at.call(0.0, CUT)]
	var out := PackedVector2Array()
	for i: int in ids:
		out.append(c[i])
	return out


func _glow(pts: PackedVector2Array, c: Color, w: float) -> void: _glow_on(self, pts, c, w)
func _glow_on(ci: CanvasItem, pts: PackedVector2Array, c: Color, w: float) -> void:
	ci.draw_polyline(pts, Color(c, c.a * 0.10), w * 5.0, true)
	ci.draw_polyline(pts, Color(c, c.a * 0.22), w * 2.6, true)
	ci.draw_polyline(pts, c, w, true)
