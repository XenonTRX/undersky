extends Node
## Audio front door. Sounds are looked up by id: res://assets/audio/sfx/<id>.wav|ogg (and <id>_1, _2... variants,
## picked at random). A missing file is silent and logged once, so code can reference sounds before they exist.

const DIR := "res://assets/audio/sfx/"
const MUSIC_DIR := "res://assets/audio/music/"
const POOL_3D := 40
const POOL_2D := 16

var _cache: Dictionary = {}
var _p3: Array[AudioStreamPlayer3D] = []
var _p2: Array[AudioStreamPlayer] = []
var _i3 := 0
var _i2 := 0
var _music: Array[AudioStreamPlayer] = []
var _music_on := 0
var _music_id := &""


func _enter_tree() -> void:
	for b: String in ["Music", "SFX", "Voice"]:
		if AudioServer.get_bus_index(b) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, b)
			AudioServer.set_bus_send(AudioServer.bus_count - 1, &"Master")


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in POOL_3D:
		var p := AudioStreamPlayer3D.new()
		p.bus = &"SFX"; p.unit_size = 14.0; p.max_distance = 1400.0
		add_child(p); _p3.append(p)
	for i in POOL_2D:
		var p := AudioStreamPlayer.new()
		p.bus = &"SFX"
		add_child(p); _p2.append(p)
	for i in 2:
		var p := AudioStreamPlayer.new()
		p.bus = &"Music"; p.volume_db = -60.0
		add_child(p); _music.append(p)


func stream(id: StringName) -> AudioStream:
	if not _cache.has(id):
		var found: Array = []
		for suffix: String in ["", "_1", "_2", "_3", "_4"]:
			for ext: String in [".ogg", ".wav"]:
				var p := DIR + String(id) + suffix + ext
				if ResourceLoader.exists(p):
					found.append(load(p))
					break
		_cache[id] = found
		if found.is_empty() and Dev.active:
			print("[sfx] missing: ", id)
	var list: Array = _cache[id]
	return null if list.is_empty() else list.pick_random()


func play(id: StringName, volume_db: float = 0.0, pitch: float = 1.0, bus: StringName = &"SFX") -> void:
	var s := stream(id)
	if s == null:
		return
	var p := _p2[_i2]
	_i2 = (_i2 + 1) % POOL_2D
	p.stream = s; p.volume_db = volume_db; p.pitch_scale = maxf(pitch, 0.05); p.bus = bus
	p.play()


func play_at(id: StringName, pos: Vector3, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	var s := stream(id)
	if s == null:
		return
	var p := _p3[_i3]
	_i3 = (_i3 + 1) % POOL_3D
	p.stream = s; p.volume_db = volume_db; p.pitch_scale = maxf(pitch, 0.05); p.global_position = pos
	p.play()


## A looping emitter you own and modulate (engines, cruise, sirens). Free it with its parent.
func attach_loop(id: StringName, parent: Node3D, volume_db: float = 0.0) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.bus = &"SFX"; p.unit_size = 12.0; p.max_distance = 900.0; p.volume_db = volume_db
	p.stream = stream(id)
	parent.add_child(p)
	if p.stream:
		p.play()
	return p


## Crossfades to a track in assets/audio/music. Empty id fades out. Same id is a no-op.
func music(id: StringName, fade: float = 1.6) -> void:
	if id == _music_id:
		return
	_music_id = id
	var old := _music[_music_on]
	_music_on = 1 - _music_on
	var new := _music[_music_on]
	var tw := create_tween().set_parallel()
	tw.tween_property(old, "volume_db", -60.0, fade)
	tw.chain().tween_callback(old.stop)
	if id == &"":
		return
	for ext: String in [".ogg", ".wav"]:
		var p := MUSIC_DIR + String(id) + ext
		if ResourceLoader.exists(p):
			new.stream = load(p)
			new.volume_db = -40.0
			new.play()
			create_tween().tween_property(new, "volume_db", 0.0, fade)
			return
