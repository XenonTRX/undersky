extends Node
## User settings (video, audio, controls). Saved separately from game progress.
signal changed(key: StringName)

const PATH := "user://settings.cfg"
const DEFAULTS := {
	&"quality": 2, &"render_scale": 0.75, &"fullscreen": false, &"vsync": true, &"fov": 75.0, &"shake": 1.0,
	&"vol_master": 0.8, &"vol_music": 0.6, &"vol_sfx": 0.85, &"vol_voice": 0.9,
	&"mouse_sens": 1.0, &"invert_y": false, &"auto_target": true, &"car_view": 0, &"subtitles": true, &"callsign": "",
}
var _v: Dictionary = DEFAULTS.duplicate()


func _ready() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(PATH) == OK:
		for k: StringName in DEFAULTS:
			_v[k] = cfg.get_value("s", k, DEFAULTS[k])
	apply_all.call_deferred()


func get_v(key: StringName) -> Variant: return _v.get(key, DEFAULTS.get(key))


func set_v(key: StringName, value: Variant) -> void:
	_v[key] = value
	_apply(key)
	changed.emit(key)
	if Dev.active: return # a test tries things out; the file is the player's
	var cfg := ConfigFile.new()
	for k: StringName in _v:
		cfg.set_value("s", k, _v[k])
	cfg.save(PATH)


func apply_all() -> void:
	for k: StringName in DEFAULTS:
		_apply(k)


func _apply(key: StringName) -> void:
	match key:
		&"fullscreen":
			if DisplayServer.get_name() != "headless" and not Dev.active:
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if _v[key] else DisplayServer.WINDOW_MODE_WINDOWED)
		&"vsync":
			DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if _v[key] else DisplayServer.VSYNC_DISABLED)
		&"render_scale":
			get_viewport().scaling_3d_scale = clampf(_v[key], 0.4, 1.0)
		&"vol_master": _vol("Master", _v[key])
		&"vol_music": _vol("Music", _v[key])
		&"vol_sfx": _vol("SFX", _v[key])
		&"vol_voice": _vol("Voice", _v[key])


func _vol(bus: String, linear: float) -> void:
	var i := AudioServer.get_bus_index(bus)
	if i >= 0:
		AudioServer.set_bus_volume_db(i, linear_to_db(maxf(linear, 0.0001)))
