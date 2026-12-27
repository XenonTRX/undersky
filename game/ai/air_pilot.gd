class_name AirPilot
extends RefCounted
## Hands on the stick of one NPC ship. fly() runs every tick and only writes ship.input, so NPCs obey exactly
## the physics players do. think() runs a few times a second, staggered, and does everything expensive.

const CALM := 0.06             ## metres per second of engine order that is not worth twitching the throttle for
const MAX_CLIMB := 1.05        ## rad: nobody flies steeper than this, so nobody ends up on their back

var ship: Ship
var sky: AirDirector
var squad: AirSquad
var clock := 0.0
var think_in := 0.0
var skip := 0                  ## ticks to sit out; ships nobody can see steer less often
var lagged := 0.0              ## time gathered while sitting out
var want := Vector3.FORWARD    ## where the nose should go
var detour := Vector3.ZERO     ## ...unless there is something in the way
var detour_until := -1.0
var brake_now := false
var dodge := Vector2.ZERO      ## thrusters: sidestep other ships

var _a := 3.0                  ## the hull's angular response, 1/s
var _rate := 1.0               ## its turn rate, rad/s
var _len := 12.0


func _init(s: Ship, director: AirDirector) -> void:
	ship = s
	sky = director
	_a = s.stats.agility
	_rate = deg_to_rad(s.stats.turn)
	_len = s.stats.length
	want = -s.global_basis.z
	think_in = randf() * 0.3


func fly(_dt: float) -> void: pass
func think(_dt: float) -> void: pass
func on_hurt(_amount: float, _source: Ship) -> void: pass


# ------------------------------------------------------------------ the stick
## Turn the nose to a world direction like an aeroplane: heading and climb, never through the vertical.
## Damped so it settles without wagging. lead is how fast the thing we follow is swinging round us (rad/s, world).
func steer_to(dir: Vector3, authority: float = 1.0, lead: Vector3 = Vector3.ZERO) -> void:
	var b := ship.global_basis
	var fwd := -b.z
	var climb := asin(clampf(fwd.y, -1.0, 1.0))
	var turn_err := wrapf(atan2(dir.x, -dir.z) - atan2(fwd.x, -fwd.z), -PI, PI)
	var climb_err := clampf(asin(clampf(dir.y, -1.0, 1.0)), -MAX_CLIMB, MAX_CLIMB) - climb
	var right := fwd.cross(Vector3.UP)
	right = right.normalized() if right.length_squared() > 0.001 else b.x
	var kp := _a * 0.64
	var w := (right * climb_err - Vector3.UP * (turn_err * cos(climb))) * kp + lead * 1.6 - ship.angular_velocity * 0.6
	# The ship takes orders about axes with its automatic bank taken out.
	var bank := clampf(atan2(-b.x.y, b.y.y), -ShipFlight.BANK_BODY, ShipFlight.BANK_BODY)
	var c := cos(bank); var s := sin(bank)
	ship.input.steer = (Vector2(-(b.y * c - b.x * s).dot(w), (b.x * c + b.y * s).dot(w)) / _rate).limit_length(authority)


func set_speed(v: float, burn: bool = false) -> void:
	ship.input.throttle = clampf(v / Tuning.SHIP_SPEED, 0.0, 1.0)
	ship.input.boost = burn


## Follow a moving spot in the air, gently once close.
func keep_station(at: Vector3, vel: Vector3, hurry: bool) -> void:
	var i := ship.input
	var e := at - ship.global_position
	var d := e.length()
	if d > 220.0:
		var dir := e / d
		if hurry and i.cruise: i.cruise = d > 900.0
		elif hurry: i.cruise = d > 2200.0
		want = dir
		set_speed(vel.dot(dir) + 20.0 + d * 0.2, hurry and d > 420.0 and ship.energy_ratio() > 0.4 and not i.cruise)
		return
	i.cruise = false
	var dir := vel + e * 0.22
	want = dir.normalized() if dir.length() > 6.0 else want
	set_speed(vel.dot(want) + e.dot(want) * 0.5)
	var side := e * 0.035
	i.strafe += Vector2(side.dot(ship.global_basis.x), side.y).limit_length(0.7)


# ------------------------------------------------------------------ not hitting things
## Look down the way we are going and the way we want to go; pick the nearest clear heading if either is shut.
func look_ahead() -> void:
	var p := ship.global_position
	var v := ship.linear_velocity
	var sp := v.length()
	var fwd := v / sp if sp > 12.0 else -ship.global_basis.z
	var fast := ship.cruise == Ship.Cruise.ON
	var radius := sp / (_rate * (0.3 if fast else 0.85))
	var reach := clampf(radius * 1.15 + sp * 0.5 + _len * 2.0 + 40.0, 130.0, 1700.0)
	var room := 10.0 + _len * 0.6
	var ahead := sky.map.probe(p, fwd, reach, room)
	brake_now = ahead < sp * 1.1
	if fast and ahead < 900.0:
		ship.drop_cruise()
	var goal := want
	if ahead == INF and (goal.dot(fwd) > 0.97 or sky.map.probe(p, goal, reach, room) == INF):
		return
	if sky.map.blocked(p): # already too close to an island: up and out, or down and out from under it
		for h in sky.map.hulls:
			var out := Vector3(p.x - h.mid.x, 0, p.z - h.mid.z)
			if out.length() < h.size * 0.71:
				detour = (out.normalized() * 0.7 + (Vector3.UP if p.y > h.mid.y - 30.0 else Vector3.DOWN)).normalized()
				detour_until = clock + 0.4
		return
	var best := -INF
	var pick := fwd
	var flat := Vector3(fwd.x, 0, fwd.z).normalized() if absf(fwd.y) < 0.98 else want
	var right := flat.cross(Vector3.UP)
	for k: Vector2 in LOOKS:
		var dir := (flat.rotated(Vector3.UP, k.x) * cos(k.y) + Vector3.UP * sin(k.y)) if k != Vector2.ZERO else goal
		var free := sky.map.probe(p, dir, reach, room)
		var score := dir.dot(goal) * 1.2 + dir.dot(fwd) * 0.5 + (2.5 if free == INF else free / reach)
		if clock < detour_until + 0.5: score += dir.dot(detour) * 0.6 # stick with the choice already made
		if score > best:
			best = score; pick = dir
	detour = pick
	detour_until = clock + 0.35

const LOOKS: Array[Vector2] = [Vector2.ZERO, Vector2(0.45, 0.1), Vector2(-0.45, 0.1), Vector2(0, 0.6), Vector2(0.95, 0.0), Vector2(-0.95, 0.0),
	Vector2(0, 1.0), Vector2(0, -0.6), Vector2(0.7, 0.75), Vector2(-0.7, 0.75), Vector2(1.7, 0.2), Vector2(-1.7, 0.2), Vector2(2.6, 0.3)]


## Sidestep whoever we are about to rub shoulders with. Thrusters only, so the guns stay where they point.
func mind_traffic() -> void:
	dodge = Vector2.ZERO
	var p := ship.global_position
	var v := ship.linear_velocity
	var soonest := 1.9
	for k in sky.seen.size():
		var rel := sky.seen_pos[k] - p
		var d2 := rel.length_squared()
		if d2 > 250000.0 or sky.seen[k] == ship:
			continue
		var rv := sky.seen_vel[k] - v
		var t := clampf(-rel.dot(rv) / maxf(rv.length_squared(), 1.0), 0.0, 1.9)
		var need := (sky.seen_len[k] + _len) * 0.55 + 9.0
		var miss := rel + rv * t
		if t < soonest and miss.length_squared() < need * need:
			soonest = t
			var b := ship.global_basis
			var side := Vector2(-miss.dot(b.x), -miss.y)
			if side.length() < 2.0: side = Vector2(1.0, 0.35) # dead ahead: everybody passes on the right
			dodge = side.normalized()
