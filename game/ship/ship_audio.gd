class_name ShipAudio
extends RefCounted
## Loop sounds for one ship. Emitters are created the first time they are heard and paused when silent, so forty
## distant ships cost nothing.

const HEAR := 900.0

var ship: Ship
var _loops: Dictionary = {} ## id -> AudioStreamPlayer3D, or null when there is no such sound
var _mute := true


func _init(s: Ship) -> void:
	ship = s


func stop() -> void:
	for p: Variant in _loops.values():
		if p: (p as AudioStreamPlayer3D).stream_paused = true
	_mute = true


func tick(_delta: float, distance: float) -> void:
	if distance > HEAR or ship.state == Ship.State.LANDED:
		if not _mute: stop()
		return
	_mute = false
	var power := ship.fx.power
	var fast := clampf(ship.speed() / Tuning.SHIP_SPEED, 0.0, 2.0)
	var size := clampf(13.0 / float(ship.stats.length), 0.45, 1.15) # big ships rumble
	var strain := ship.lift_strain
	_drive(&"ship_engine", 0.18 + 0.5 * minf(power, 1.2), size * (0.7 + 0.35 * minf(power, 1.4) + 0.12 * fast))
	_drive(&"ship_boost", 0.8 if ship.boosting else 0.0, size * (0.95 + 0.1 * fast))
	_drive(&"cruise_charge", 0.7 * smoothstep(0.0, 0.15, ship.cruise_charge) if ship.cruise == Ship.Cruise.CHARGING else 0.0, 0.7 + 0.9 * ship.cruise_charge)
	_drive(&"cruise_loop", 0.85 if ship.cruise == Ship.Cruise.ON else 0.0, size * (0.85 + 0.05 * fast))
	_drive(&"lift_strain", smoothstep(0.12, 0.8, strain) * 0.7 + (0.3 if ship.stalled else 0.0), 0.8 + 0.5 * strain)


func _drive(id: StringName, volume: float, pitch: float) -> void:
	if volume <= 0.01:
		var quiet: AudioStreamPlayer3D = _loops.get(id)
		if quiet and not quiet.stream_paused:
			quiet.volume_db = maxf(quiet.volume_db - 3.0, -60.0) # a short tail, not a click
			quiet.stream_paused = quiet.volume_db <= -50.0
		return
	if not _loops.has(id):
		_loops[id] = Sfx.attach_loop(id, ship, -50.0) if Sfx.stream(id) else null
	var p: AudioStreamPlayer3D = _loops[id]
	if p == null:
		return
	p.stream_paused = false
	p.volume_db = lerpf(p.volume_db, linear_to_db(volume), 0.25)
	p.pitch_scale = pitch
