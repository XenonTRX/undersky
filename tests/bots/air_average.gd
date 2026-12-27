class_name AirAverage
extends RefCounted
## A stand-in for an average human in a dogfight: late, a bit wobbly, holds the trigger too long, panics when
## the shield goes. Used to tune NPC skill tiers; not used by the game.

var ship: Ship
var foes: Callable               ## () -> Array of Ships
var t := 0.0
var target: Ship
var lag := 0.24
var wobble := 0.030              ## rad
var _view: Array = []            ## what they saw, `lag` ago
var _tv := Vector3.ZERO
var _panic := 0.0
var _panic_ok := 0.0
var _dir := Vector3.ZERO
var _pilot: AirPilot
var _lock := 0.0
var _missile_ok := 3.0
var _p := randf() * TAU
var _hull := 1.0
var _flare_roll := {}


## --time alone makes every physics step longer, and pilots who steer fifteen times a second prove nothing.
## This keeps the steps at the game's own 1/60 s and takes more of them.
static func true_steps() -> void:
	Engine.physics_ticks_per_second = int(60.0 * maxf(Engine.time_scale, 1.0))
	Engine.max_physics_steps_per_frame = 16


func _init(s: Ship, sky: AirDirector) -> void:
	ship = s
	_pilot = AirPilot.new(s, sky)
	_hull = s.hull + s.shield


func tick(dt: float) -> void:
	t += dt
	var i := ship.input
	i.fire = false; i.missile = false; i.boost = false; i.flare = false; i.kill = false
	i.strafe = Vector2.ZERO
	if ship.state != Ship.State.FLYING: return
	if not is_instance_valid(target) or target.state != Ship.State.FLYING:
		target = null
		var best := INF
		for f: Variant in foes.call():
			if is_instance_valid(f) and f.state == Ship.State.FLYING and f.global_position.distance_to(ship.global_position) < best:
				best = f.global_position.distance_to(ship.global_position); target = f
		_lock = 0.0
	if target == null:
		i.throttle = 0.5
		return
	_view.append([t, target.global_position, target.velocity()])
	while _view.size() > 2 and t - float(_view[1][0]) > lag: _view.pop_front()
	var p := ship.global_position
	_tv = _tv.lerp(_view[0][2], minf(dt / 0.15, 1.0))
	var tp: Vector3 = _view[0][1] + _view[0][2] * lag * 0.8
	var rel := tp - p
	var d := rel.length()
	var aim := Combat.lead(p, ship.linear_velocity, tp, _tv, 650.0)
	var line := (aim - p).normalized()
	var on := (-ship.global_basis.z).dot(line)
	# hurt: get out of the way for a moment
	var health := ship.hull + ship.shield
	if health < _hull - 40.0 and t > _panic_ok and ship.shield_ratio() < 0.35:
		_panic = randf_range(1.6, 2.8); _panic_ok = t + 7.0
		_dir = (rel.normalized().cross(Vector3.UP) * (1.0 if randf() < 0.5 else -1.0) + Vector3.UP * randf_range(-0.6, 0.6)).normalized()
	if health < _hull: _hull = lerpf(_hull, health, dt)
	else: _hull = health
	for m: Dictionary in Combat.incoming(ship.entity_id, 700.0):
		if not _flare_roll.has(m.uid):
			_flare_roll[m.uid] = true
			if randf() < 0.6: i.flare = true
	if _panic > 0.0:
		_panic -= dt
		i.throttle = 1.0
		i.boost = ship.energy_ratio() > 0.1
		i.strafe = Vector2(sin(t * 3.0), cos(t * 2.0))
		_pilot.steer_to(_dir, 0.9)
		return
	var shake := Vector3(sin(t * 2.1 + _p), sin(t * 2.7 + _p * 2.0), sin(t * 1.7 + _p * 3.0)) * wobble
	_pilot.steer_to((line + shake).normalized(), 0.92)
	i.throttle = 1.0 if d > 260.0 or on > 0.8 and d > 140.0 else 0.55
	i.boost = d > 550.0 and on > 0.8 and ship.energy_ratio() > 0.4
	i.target_id = target.entity_id
	i.aim_point = aim + shake * d
	i.fire = d < 560.0 and on > 0.95 and ship.energy_ratio() > 0.05
	if on > 0.96 and d < 700.0 and d > 180.0: _lock += dt
	else: _lock = 0.0
	if _lock > 1.6 and t > _missile_ok:
		i.missile = true
		_missile_ok = t + 9.0
