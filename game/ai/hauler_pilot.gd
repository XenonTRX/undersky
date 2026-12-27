class_name HaulerPilot
extends AirPilot
## Flies a ferry or freighter along its trip's curve from one berth to another: slows for bends, slides in beside
## the island and stops dead level. Freighters whose engines are shot out drift and shed their crates.

const DISABLED_BELOW := 0.25   ## hull fraction at which a freighter's engines give up

var trip: SkyTraffic.Trip
var disabled := false
var crates := 0                ## how many pods break loose
var loot := 0                  ## credits, split between them
var waiting := 0.0             ## s spent giving way
var _dir := Vector3.FORWARD
var _spot := Vector3.ZERO
var _limit := 80.0
var _hold := 1.0               ## throttle factor while something is in the way


func fly(dt: float) -> void:
	var i := ship.input
	i.fire = false
	if disabled:
		i.throttle = 0.0; i.strafe = Vector2.ZERO; i.steer = i.steer * 0.98
		return
	if trip == null:
		i.throttle = 0.0
		return
	var v := ship.linear_velocity
	var e := _spot - ship.global_position
	var along := e.dot(_dir)
	trip.s = clampf(trip.s + (v.dot(_dir) - along * 0.4) * dt, 0.0, trip.length)
	_spot += v.dot(_dir) * _dir * dt
	var b := ship.global_basis
	var target := minf(_limit, trip.speed_at_end(trip.s)) * _hold
	set_speed(target + along * 0.3 if target > 1.0 or along > 1.0 else 0.0)
	var side := e - _dir * along
	i.strafe = (Vector2(side.dot(b.x), side.y) * 0.022).limit_length(0.8)
	steer_to(want)


func think(_dt: float) -> void:
	if disabled or trip == null or ship.state != Ship.State.FLYING:
		return
	_spot = trip.curve.sample_baked(trip.s, true)
	_dir = trip.heading(trip.s)
	var sp := ship.speed()
	var ahead := trip.heading(minf(trip.s + 30.0 + sp * 2.0, trip.length))
	want = ahead if ahead.dot(_dir) > 0.0 else _dir
	# A bend is taken at whatever speed the hull can turn it.
	var bend := trip.heading(minf(trip.s + 20.0 + sp * 1.5, trip.length)).angle_to(trip.heading(minf(trip.s + 140.0 + sp * 1.5, trip.length)))
	_limit = clampf(_rate * 0.75 * 120.0 / maxf(bend, 0.001), 14.0, trip.speed)
	_hold = 1.0
	for k in sky.seen.size(): # give way to whatever big is in front of us
		var s := sky.seen[k]
		if s == ship or not is_instance_valid(s) or sky.seen_len[k] < 45.0: continue
		var rel := sky.seen_pos[k] - ship.global_position
		var fwd := rel.dot(_dir)
		if fwd > 0.0 and fwd < 170.0 + sp * 1.5 and (rel - _dir * fwd).length() < (sky.seen_len[k] + _len) * 0.35:
			_hold = clampf((fwd - 140.0) / 200.0, 0.0, 1.0)
	waiting = waiting + _dt if _hold < 0.1 else 0.0
	if waiting > 12.0: _hold = 0.5 # two of them being polite at each other


func on_hurt(_amount: float, _source: Ship) -> void:
	if not disabled and ship.build.id == &"freighter" and ship.hull_ratio() < DISABLED_BELOW:
		disabled = true
		sky.on_disabled(self)
