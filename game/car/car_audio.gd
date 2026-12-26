class_name CarAudio
extends Node3D
## Engine, tyres, nitrous, siren. Loops are made the first time they are needed, and stopped with distance.

const OFF := -60.0
var car: Car
var fx: CarFx
var _low: AudioStreamPlayer3D
var _high: AudioStreamPlayer3D
var _loops := {}
var _voice := 1.0                   ## per-car engine character: small engines sing, big ones grumble
var _load := 0.0
var _dip := 0.0
var _quiet := false
var _was_nitro := false


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_voice = clampf(pow(1250.0 / float(car.stats.mass), 0.35) * lerpf(0.94, 1.08, clampf((float(car.stats.top) - 60.0) / 30.0, 0.0, 1.0)), 0.6, 1.2)
	if _traffic():
		_low = _loop(&"engine_traffic")
	else:
		_low = _loop(&"car_engine_low")
		_high = _loop(&"car_engine_high")


func _traffic() -> bool: return car.ai_role == &"traffic" or car.ai_role == &"truck"


func _loop(id: StringName) -> AudioStreamPlayer3D:
	if not _loops.has(id):
		var p := Sfx.attach_loop(id, self, OFF)
		p.unit_size = 9.0
		p.max_distance = 170.0 if id != &"siren" else 700.0
		if not car.is_local_player():
			p.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_PHYSICS_STEP
		_loops[id] = p
	return _loops[id]


func update(delta: float, _dist: float, sp: float) -> void:
	_quiet = false
	var t := 1.0 - exp(-10.0 * delta)
	var thr := car.input.throttle if car.is_local_player() or car.is_multiplayer_authority() else 0.7
	_load = lerpf(_load, thr, t)
	_dip = maxf(_dip - delta * 6.0, 0.0)
	var dead := car.disabled()
	if _traffic():
		_mix(_low, lerpf(-14.0, -5.0, clampf(sp / 20.0, 0.0, 1.0)) if not dead else OFF, lerpf(0.75, 1.35, clampf(sp / float(car.stats.top), 0.0, 1.0)), t)
	else:
		var r := car.rpm
		# Equal-power crossfade so the middle of the rev range does not sag.
		var x := smoothstep(0.3, 0.72, r)
		var gain := lerpf(-9.0, -2.0, _load) - _dip * 8.0 + (0.0 if car.is_local_player() else -2.0)
		if dead: gain = OFF
		_mix(_low, gain + linear_to_db(maxf(cos(x * PI * 0.5), 0.001)), _voice * lerpf(0.62, 1.55, r) * (1.0 - _dip * 0.08), t)
		_mix(_high, gain + linear_to_db(maxf(sin(x * PI * 0.5), 0.001)), _voice * lerpf(0.5, 1.28, r) * (1.0 - _dip * 0.08), t)
	if fx.screech > 0.08 or _loops.has(&"tire_screech"):
		_mix(_loop(&"tire_screech"), linear_to_db(maxf(fx.screech * 0.75, 0.001)), lerpf(0.82, 1.18, clampf(sp / 45.0, 0.0, 1.0)) * (1.0 - 0.08 * fx.screech), t)
	if fx.scrape > 0.05 or _loops.has(&"car_scrape"):
		_mix(_loop(&"car_scrape"), linear_to_db(maxf(fx.scrape * clampf(sp / 25.0, 0.0, 1.0), 0.001)), lerpf(0.8, 1.25, clampf(sp / 50.0, 0.0, 1.0)), t)
	if car.nitro_active != _was_nitro:
		_was_nitro = car.nitro_active
		if _was_nitro: Sfx.play_at(&"nitro_start", car.global_position, 1.0)
	if car.nitro_active or _loops.has(&"nitro_loop"):
		_mix(_loop(&"nitro_loop"), 0.0 if car.nitro_active else OFF, 1.0, t)
	if car.siren or _loops.has(&"siren"):
		_mix(_loop(&"siren"), 1.0 if car.siren else OFF, 1.0 + 0.03 * sin(car.entity_id * 2.4), t)


func shifted(up: bool) -> void:
	if _traffic():
		return
	_dip = 1.0
	var mine := car.is_local_player()
	Sfx.play_at(&"car_shift", global_position, -6.0 if mine else -14.0, randf_range(0.95, 1.05))
	if up and _load > 0.7 and car.gear > 2:
		Sfx.play_at(&"car_turbo", global_position, -9.0 if mine else -16.0, randf_range(0.92, 1.08) * _voice)


func quiet() -> void:
	if _quiet:
		return
	_quiet = true
	for id: StringName in _loops:
		if id != &"siren" or not car.siren:
			(_loops[id] as AudioStreamPlayer3D).volume_db = OFF
			(_loops[id] as AudioStreamPlayer3D).stream_paused = true


func _mix(p: AudioStreamPlayer3D, db: float, pitch: float, t: float) -> void:
	p.volume_db = maxf(lerpf(p.volume_db, db, t), OFF)
	var on := p.volume_db > OFF + 6.0
	p.stream_paused = not on
	if on: p.pitch_scale = maxf(pitch, 0.05)
