class_name ShipLanding
extends RefCounted
## The last few seconds onto a pad: pick a clear arc once, then fly it. Position is a function of time,
## so it always ends exactly on the pad however awkwardly it began.

const TOUCH_FROM := 0.62 ## fraction of the time after which the ship sinks from the hover to the pad

var pose: Transform3D
var time := 0.0
var total := 3.0
var _p0: Vector3
var _v0: Vector3
var _over: Vector3       ## hover point above the pad
var _end: Transform3D
var _bulge := Vector3.ZERO
var _rot: Basis          ## heading, before leaning
var _spin: Vector3
var _lean := Vector2.ZERO
var _prev_v: Vector3


func _init(ship: Ship, pad: LandingPad) -> void:
	pose = ship.global_transform.orthonormalized()
	_rot = pose.basis
	_spin = ship.angular_velocity.limit_length(1.5)
	_p0 = pose.origin
	_v0 = ship.velocity().limit_length(LandingPad.CAPTURE_SPEED + 10.0)
	_prev_v = _v0
	var up := pad.global_basis.y.normalized()
	_end = pad.global_transform.orthonormalized()
	_end.origin += up * ship.rest_height()
	var l: float = ship.stats.length
	_over = _end.origin + up * maxf(l * 0.7, 9.0)
	var away := maxf(-_v0.dot(_p0.direction_to(_over)), 0.0)
	total = clampf(1.9 + _p0.distance_to(_over) / 72.0 + away / 70.0, 2.2, 4.0)
	_pick_arc(ship, pad, l)


## Try gentle arcs first, then taller and wider ones, until a ship-sized ball fits down the whole path.
func _pick_arc(ship: Ship, pad: LandingPad, l: float) -> void:
	var space := ship.get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	var ball := SphereShape3D.new()
	ball.radius = maxf(l * 0.3, 3.0)
	q.shape = ball
	q.collision_mask = Tuning.LAYER_WORLD
	var side := (_over - _p0).cross(Vector3.UP)
	side = side.normalized() if side.length_squared() > 1.0 else ship.global_basis.x
	var out := Vector3.ZERO # away from the middle of the island: the way round a rim when we start below it
	if pad.get_parent() is Node3D:
		out = _over - (pad.get_parent() as Node3D).global_position
		out.y = 0.0
		out = out.normalized()
	var best := INF
	var pick := Vector3.ZERO
	for o: Vector3 in [Vector3.ZERO, Vector3.UP * 25.0, Vector3.UP * 60.0, Vector3.UP * 25.0 + side * 50.0, Vector3.UP * 25.0 - side * 50.0,
			out * 60.0, out * 90.0, out * 150.0 + Vector3.UP * 20.0, Vector3.UP * 130.0]:
		_bulge = o
		var hits := 0.0
		for i in range(1, 25):
			var t := total * 0.82 * i / 24.0
			q.transform = Transform3D(Basis.IDENTITY, _at(t))
			if not space.intersect_shape(q, 1).is_empty():
				hits += 1.0
		if hits < best:
			best = hits
			pick = o
			if hits == 0.0:
				break
	_bulge = pick


func _at(t: float) -> Vector3:
	var span := total * 0.76
	var s := clampf(t / span, 0.0, 1.0)
	var s3 := s * s * s
	var ease_in := s3 * (10.0 - 15.0 * s + 6.0 * s * s)
	var carry := s - s3 * (6.0 - 8.0 * s + 3.0 * s * s) # lets go of the entry velocity smoothly
	var p := _p0 + _v0 * (span * carry) + (_over - _p0) * ease_in + _bulge * (64.0 * s3 * (1.0 - s) * (1.0 - s) * (1.0 - s))
	var d := clampf((t / total - TOUCH_FROM) / (1.0 - TOUCH_FROM), 0.0, 1.0)
	return p + (_end.origin - _over) * (d * d * d * (10.0 - 15.0 * d + 6.0 * d * d))


## Advances the approach; true once parked.
func step(delta: float) -> bool:
	time += delta
	var p := _at(time)
	var v := (p - pose.origin) / delta
	var acc := (v - _prev_v) / delta
	_prev_v = v
	# Slide in like a heavy helicopter: heading eases round to the pad's on a spring, body leans against the braking.
	var k := 8.5 / total
	var err := (_end.basis * _rot.transposed()).get_rotation_quaternion()
	if err.w < 0.0: err = -err
	_spin += (Vector3(err.x, err.y, err.z) * 2.0 * k * k - _spin * 2.0 * k) * delta
	if _spin.length_squared() > 0.000001:
		_rot = (Basis(_spin.normalized(), _spin.length() * delta) * _rot).orthonormalized()
	var push := Vector2(acc.dot(_rot.x), acc.dot(_rot.z)) / 90.0
	_lean = _lean.lerp(push.limit_length(0.42), 1.0 - exp(-5.0 * delta))
	var hold := 1.0 - smoothstep(0.72, 0.96, time / total)
	pose = Transform3D(_rot * Basis.from_euler(Vector3(_lean.y * hold, 0.0, -_lean.x * hold)), p)
	if time < total:
		return false
	pose = _end
	return true
