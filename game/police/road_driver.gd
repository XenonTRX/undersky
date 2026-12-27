class_name RoadDriver
extends RefCounted
## Drives any Car along the roads of an island through CarInput, the way a person would: keeps right, slows for the
## bend it can see, brakes for what is in the way, goes round it, waits its turn at junctions, backs out when stuck.
##
##   var d := RoadDriver.new(car, RoadNav.of(island.roads))
##   d.wander()                      # traffic: goes wherever the road goes
##   d.go(pos, end_speed)            # shortest way to a place
##   d.follow(points, loop)          # a line of your own, e.g. a race track
##   d.tick(delta)                   # every physics tick, on the peer that simulates the car
##
## `finished` = reached the end of go/follow. `lost` = could not free itself; the owner should remove or replace the car.

const G := Tuning.CAR_GRAVITY
const HALF := 0.98                  ## half a car's width
const THINK := 0.1                  ## s between looks at the traffic
const TURN_RADIUS := 5.6            ## what a Car manages at parking speed
const CLAIM_TIME := 7.0

enum Mode { IDLE, WANDER, GO, LINE }

var car: Car
var nav: RoadNav
var mode := Mode.IDLE
# --- character: set freely
var cruise := 14.0                  ## m/s when nothing is in the way
var skill := 0.42                   ## share of the tyres used in bends; 0.42 sedate, 0.9 racer
var nerve := 0.5                    ## how hard it brakes and how small a gap it takes
var lane := 0
var offset := NAN                   ## metres right of the centre line instead of a lane
var restless := 0.0                 ## wandering: 0 goes mostly straight on, 1 turns off whenever it can
var polite := true                  ## waits at junctions and behind stopped cars
var ignore: Car                     ## never avoided: the car being hunted
var nitro := false
var limit := INF                    ## extra speed limit, set by the owner every so often
# --- results
var finished := false
var lost := false
var stuck_for := 0.0
var blocked_by: Car                 ## what we are waiting behind
var hold := INF                     ## speed the traffic ahead allows
var dodge := 0.0                    ## metres right of our line, where we are heading
var dodge_to := 0.0
var off_line := 0.0                 ## metres from the line, right positive
var hops := PackedInt32Array()

var pts := PackedVector3Array()
var caps := PackedFloat32Array()    ## m/s the bends allow at each point, braking distance included
var _road := PackedInt32Array()     ## hop at each point
var seg := 0
var _loop := false
var _end_speed := 0.0
var _gates: Array = []              ## junctions ahead: [first point, last point, node, hop in, hop out, claimed]
var _reverse := 0.0
var _tries := 0
var _freed_at := Vector3.INF
var _think := 0.0
var _wait := 0.0
var _dodge_t := 0.0
var _far_t := 0.0
var _rng := RandomNumberGenerator.new()

static var _claims := {}            ## junction -> Array of [driver id, hop in, hop out, until]
# Every car, sampled a few times a second and shared by all drivers.
static var _f_stamp := -100
static var _f_cars: Array[Car] = []
static var _f_pos := PackedVector3Array()
static var _f_vel := PackedVector3Array()
static var _f_fwd := PackedVector3Array()


func _init(c: Car, n: RoadNav) -> void:
	car = c; nav = n
	_rng.seed = c.entity_id * 7919 + 13
	_think = _rng.randf() * THINK


# ------------------------------------------------------------------ where to
## start: a RoadNav.locate() result if the caller already has one.
func wander(start: Dictionary = {}) -> void:
	mode = Mode.WANDER
	if start.is_empty(): start = nav.locate(car.global_position, -car.global_basis.z)
	if start.is_empty(): lost = true; return
	_begin(PackedInt32Array([start.hop]), start.s, INF)
	_extend()


## Returns the driving distance, or INF if there is no road.
func go(to: Vector3, end_speed: float = 0.0, facing: Vector3 = Vector3.ZERO) -> float:
	return go_to(nav.locate(to, facing if facing != Vector3.ZERO else to - car.global_position), end_speed)


func go_to(goal: Dictionary, end_speed: float = 0.0) -> float:
	var r := nav.route(nav.locate(car.global_position, heading()), goal, 40.0 + car.linear_velocity.length() * 1.5)
	mode = Mode.GO; _end_speed = end_speed
	if r.is_empty(): return INF
	_begin(r.hops, r.s0, r.s1)
	return r.length


## Which way we count as going. Halfway through turning round it is the way we are turning to, or every new plan would
## send us back again.
func heading() -> Vector3:
	var v := car.linear_velocity
	if v.length_squared() > 80.0: return v
	if mode == Mode.GO and pts.size() > 2 and seg < pts.size() - 2: return pts[seg + 2] - pts[seg + 1]
	return v if v.length_squared() > 16.0 else -car.global_basis.z


## A route worked out elsewhere: hops driven in order from s0 into the first to s1 into the last.
func go_route(route_hops: PackedInt32Array, s0: float, s1: float, end_speed: float = 0.0) -> void:
	mode = Mode.GO; _end_speed = end_speed
	_begin(route_hops, s0, s1)


func follow(points: PackedVector3Array, loop: bool = false) -> void:
	mode = Mode.LINE; _loop = loop
	release(); hops.clear()
	pts = points.duplicate(); _road.resize(pts.size()); _road.fill(-1)
	if loop: pts.append(pts[0]); pts.append(pts[1]); _road.append(-1); _road.append(-1)
	seg = 0; finished = false
	var best := INF
	for i in pts.size() - 1:
		var d := Geometry3D.get_closest_point_to_segment(car.global_position, pts[i], pts[i + 1]).distance_squared_to(car.global_position)
		if d < best: best = d; seg = i
	_limits(0)


func stop() -> void:
	mode = Mode.IDLE
	release()


## Let go of any junction we were holding. Call before throwing the driver away.
func release() -> void:
	for g: Array in _gates:
		if g[5]: _unclaim(g[2])
	_gates.clear()


func _begin(h: PackedInt32Array, s0: float, s1: float) -> void:
	release()
	hops = h; finished = false; seg = 0; _loop = false
	pts.clear(); _road.clear()
	pts.append(car.global_position); _road.append(h[0])
	# Meet the lane a little way ahead rather than turning square into it.
	var into := s0 + clampf(car.linear_velocity.length() * 0.5, 7.0, 22.0)
	var tail := nav.length(h[0]) - nav.cut[h[0] ^ 1] if h.size() > 1 else minf(s1, nav.length(h[0]))
	if into < tail - 1.0: _add(h[0], into, tail)
	elif h.size() == 1: pts.append(nav.at(h[0], maxf(tail, minf(s0 + 1.0, nav.length(h[0]))), _u(h[0]))); _road.append(h[0])
	var total := tail - s0
	for i in range(1, h.size()):
		var last := i == h.size() - 1
		var on := _turn(h[i - 1], h[i])
		_add(h[i], on, minf(s1, nav.length(h[i])) if last else nav.length(h[i]) - nav.cut[h[i] ^ 1])
		total += nav.length(h[i])
		if total > 380.0 and mode == Mode.GO:
			hops = h.slice(0, i + 1)       # nobody follows a route further than this before planning again
			break
	if pts.size() < 2: pts.append(pts[0] - car.global_basis.z * 4.0); _road.append(h[0])
	_limits(0)


func _u(hop: int) -> float:
	if not is_nan(offset): return clampf(offset, -nav.width(hop) * 0.5 + 1.2, nav.width(hop) * 0.5 - 1.2)
	return nav.lane_offset(hop, lane)


func _add(hop: int, s0: float, s1: float) -> void:
	var n := pts.size()
	nav.trace(pts, hop, s0, s1, _u(hop))
	if n > 1 and pts.size() > n + 1 and pts[n].distance_squared_to(pts[n - 1]) < 1.0: pts.remove_at(n)
	while _road.size() < pts.size(): _road.append(hop)


## Curve from the end of hop a into hop b. Returns how far into b it ends: past the junction, and where the lane sits elsewhere
## on the new road, far enough along to drift over instead of jumping sideways.
func _turn(a: int, b: int) -> float:
	var first := pts.size() - 1
	var end := nav.length(a) - nav.cut[a ^ 1]
	var on := maxf(nav.cut[b], minf(nav.cut[b] + absf(_u(b) - _u(a)) * 6.0, nav.length(b) * 0.4))
	RoadNav.join(pts, nav.dir_at(a, end - 1.0), nav.at(b, on, _u(b)), nav.dir_at(b, on + 1.0))
	while _road.size() < pts.size(): _road.append(b)
	if nav.exits[nav.start_node(b)].size() > 2:
		_gates.append([first, pts.size(), nav.start_node(b), a, b, false])
	return on


## Traffic picks its next road as the line runs out, and forgets the part behind it.
func _extend() -> void:
	if seg > 24:
		var n := seg - 2
		pts = pts.slice(n); caps = caps.slice(n); _road = _road.slice(n); seg -= n
		for g: Array in _gates: g[0] -= n; g[1] -= n
	var from := maxi(pts.size() - 2, 0)
	var ahead := 0.0
	for i in range(seg, pts.size() - 1): ahead += pts[i].distance_to(pts[i + 1])
	while ahead < 90.0:
		var h := hops[hops.size() - 1]
		var next := _pick(h)
		if next < 0: break
		if hops.size() > 6: hops = hops.slice(hops.size() - 4)
		hops.append(next)
		var on := _turn(h, next)
		_add(next, on, nav.length(next) - nav.cut[next ^ 1])
		ahead += nav.length(next)
	if caps.size() < pts.size(): _limits(from)


func _pick(h: int) -> int:
	var node := nav.end_node(h)
	var d := -nav.way[h ^ 1]
	var total := 0.0; var best := h ^ 1
	for o in nav.exits[node]:
		if o == h ^ 1: continue
		var c := nav.way[o].dot(d)
		var kind := nav.graph.edges[o >> 1].kind
		var w := (lerpf(1.0, 0.35, restless) if c > 0.7 else lerpf(0.4, 1.0, restless) if c > -0.45 else 0.03) * (lerpf(0.15, 1.0, restless) if kind == &"alley" else 1.0)
		if nav.exits[nav.end_node(o)].size() < 2: w *= 0.02     # dead ends are for people who live there
		total += w
		if _rng.randf() * total < w: best = o
	return best


## Speed every point allows: what the bend takes at this skill, then backwards so the braking starts early enough.
func _limits(from: int) -> void:
	var n := pts.size()
	caps.resize(n)
	var a := skill * float(car.stats.grip) * G
	for i in range(from, n):
		caps[i] = 200.0
		if i == 0 or i == n - 1: continue
		var p := pts[i - 1]; var q := pts[i]; var r := pts[i + 1]
		var ax := q.x - p.x; var az := q.z - p.z; var bx := r.x - q.x; var bz := r.z - q.z
		var la := sqrt(ax * ax + az * az); var lb := sqrt(bx * bx + bz * bz)
		if la < 0.5 or lb < 0.5: continue
		var turn := absf(atan2(ax * bz - az * bx, ax * bx + az * bz))
		var k := turn / ((la + lb) * 0.5)
		if k > 0.002: caps[i] = maxf(sqrt(a / k), 4.5)
	if mode == Mode.GO and n > 1: caps[n - 1] = maxf(_end_speed, 0.0)
	var b := 2.0 * float(car.stats.brake) * lerpf(0.3, 0.75, nerve)
	for i in range(n - 2, -1, -1):
		var most := sqrt(caps[i + 1] * caps[i + 1] + b * pts[i].distance_to(pts[i + 1]))
		if caps[i] <= most and i < from: break
		caps[i] = minf(caps[i], most)


# ------------------------------------------------------------------ driving
func tick(dt: float) -> void:
	var c := car
	if mode == Mode.IDLE or c.dead or pts.size() < 2:
		_rest()
		return
	var pos := c.global_position
	var fwd := -c.global_basis.z
	var v := c.linear_velocity
	var vf := v.dot(fwd)
	if _reverse > 0.0:
		_back_out(dt)
		return
	# --- progress along the line
	var n := pts.size()
	var hopped := 0
	while seg < n - 2 and hopped < 6:
		var a := pts[seg]; var b := pts[seg + 1]
		if (pos.x - b.x) * (b.x - a.x) + (pos.z - b.z) * (b.z - a.z) < 0.0: break
		seg += 1; hopped += 1
	var p := pts[seg]; var q := pts[seg + 1]
	var dx := q.x - p.x; var dz := q.z - p.z
	var l := maxf(sqrt(dx * dx + dz * dz), 0.01)
	dx /= l; dz /= l
	var s := (pos.x - p.x) * dx + (pos.z - p.z) * dz
	off_line = (pos.z - p.z) * dx - (pos.x - p.x) * dz
	if seg >= n - 2 and s > l - 2.0: _arrive()
	_think += dt
	if _think >= THINK:
		if mode == Mode.WANDER: _extend()
		_look(pos, maxf(vf, 0.0), Vector3(dx, 0, dz), s)
		n = pts.size(); p = pts[seg]; q = pts[seg + 1]
		# Knocked off our line, or spun round with nowhere in particular to be: carry on from here instead.
		if absf(off_line) > 13.0 + absf(dodge) or mode == Mode.WANDER and fwd.x * dx + fwd.z * dz < -0.35: _far_t += _think
		else: _far_t = 0.0
		if _far_t > 0.9: _far_t = 0.0; _rejoin()
		_think = 0.0
	# --- the point to steer at
	var look := clampf(3.5 + vf * 0.4, 5.5, 26.0) + s
	var i := seg
	while i < n - 2:
		var d := pts[i].distance_to(pts[i + 1])
		if look <= d: break
		look -= d; i += 1
	var a0 := pts[i]; var a1 := pts[i + 1]
	var gap := maxf(a0.distance_to(a1), 0.01)
	dodge = move_toward(dodge, dodge_to, dt * (2.2 + vf * 0.12))
	var aim := a0 + (a1 - a0) * (look / gap)
	if dodge != 0.0:
		aim.x += -(a1.z - a0.z) / gap * dodge; aim.z += (a1.x - a0.x) / gap * dodge
	var cap := minf(lerpf(caps[seg], caps[seg + 1], clampf((s + vf * 0.15) / l, 0.0, 1.0)), minf(cruise, limit))
	steer_at(aim, minf(cap, hold), dt)
	# People in a hurry do not sit behind an obstacle for long: they back off and try another way.
	if not polite and hold < 2.5 and cap > 4.0 and absf(vf) < 0.9 and not c.disabled():
		stuck_for += dt
		if stuck_for > 1.0: _start_reverse(-1.0 if _tries & 1 else 1.0)


## Steer at a point and hold a speed, nothing else. For going at something instead of along the road.
func steer_at(aim: Vector3, want: float, dt: float) -> void:
	if _reverse > 0.0:
		_back_out(dt)
		return
	var c := car
	var bs := c.global_basis
	var v := c.linear_velocity
	var to := aim - c.global_position
	var vf := -v.dot(bs.z)
	var x := to.dot(bs.x); var z := -to.dot(bs.z)
	var d2 := maxf(x * x + z * z, 4.0)
	var angle := atan2(x, z)
	var steer: float
	if absf(angle) > 1.3:
		steer = signf(x)
		want = minf(want, 8.0)
	else:
		var k := 2.0 * x / d2                                 # curvature of the arc through the aim point
		var sp := maxf(absf(vf), 1.0)
		var most := minf(1.0 / TURN_RADIUS, float(c.stats.grip) * G / (sp * sp))
		steer = clampf(k / most, -1.0, 1.0)
		# The bend we are actually in, not the one on the plan: setting off or recovering, the two differ a lot.
		if absf(k) > 0.01: want = minf(want, maxf(sqrt(skill * 1.25 * float(c.stats.grip) * G / absf(k)), 6.0))
	var inp := c.input
	inp.steer = move_toward(inp.steer, steer, dt * 7.0)
	inp.handbrake = absf(angle) > 1.75 and vf > 7.0 and vf < 32.0
	inp.nitro = false
	var e := want - vf
	if want < 0.4:
		inp.throttle = 0.0
		inp.brake = 1.0 if vf > 0.6 else 0.0
	elif e > -0.6:
		inp.throttle = clampf(0.22 + e * 0.35, 0.0, 1.0); inp.brake = 0.0
		if absf(c.slip_angle) > 0.2: inp.throttle = minf(inp.throttle, 0.35)      # power only makes a slide longer
		inp.nitro = nitro and e > 6.0 and absf(steer) < 0.35 and vf > 14.0
	else:
		inp.throttle = 0.0; inp.brake = clampf(-e * 0.16, 0.0, 1.0) if e < -1.6 else 0.0
	# --- stuck?
	# Scraping along a wall at walking pace with the throttle down is stuck too.
	if want > 2.5 and absf(vf) < (2.2 if want > 6.0 and not polite else 0.9) and not c.disabled():
		stuck_for += dt
		if stuck_for > 1.2: _start_reverse(x)
	else:
		if want > 2.5 or polite: stuck_for = maxf(stuck_for - dt * 2.0, 0.0)
		if _tries > 0 and _freed_at.distance_squared_to(c.global_position) > 500.0: _tries = 0


func _rest() -> void:
	var inp := car.input
	inp.throttle = 0.0; inp.steer = 0.0; inp.nitro = false; inp.handbrake = false
	inp.brake = 1.0 if car.linear_velocity.dot(-car.global_basis.z) > 0.6 else 0.0


func _start_reverse(x: float) -> void:
	if _tries == 0: _freed_at = car.global_position
	_tries += 1
	stuck_for = 0.0
	if _tries > 4:
		lost = true
		return
	_reverse = 0.9 + 0.45 * _tries
	# Backwards the wheel works the other way round: this brings the nose to where we want to go.
	car.input.steer = -signf(x) if absf(x) > 1.0 else (1.0 if _tries & 1 else -1.0)


func _back_out(dt: float) -> void:
	_reverse -= dt
	var inp := car.input
	inp.throttle = 0.0; inp.brake = 1.0; inp.handbrake = false; inp.nitro = false
	if _reverse <= 0.0: inp.brake = 0.0


func backing_out() -> bool: return _reverse > 0.0


func _arrive() -> void:
	match mode:
		Mode.GO: finished = true
		Mode.WANDER: _extend()
		Mode.LINE:
			if _loop: seg = 0
			else: finished = true


## Knocked well off our line: start again from wherever we ended up.
func _rejoin() -> void:
	match mode:
		Mode.WANDER: wander()
		Mode.GO, Mode.LINE:
			if mode == Mode.LINE:
				var best := INF
				for i in pts.size() - 1:
					var d := Geometry3D.get_closest_point_to_segment(car.global_position, pts[i], pts[i + 1]).distance_squared_to(car.global_position)
					if d < best: best = d; seg = i


# ------------------------------------------------------------------ looking
static func refresh(tree: SceneTree) -> void:
	var f := Engine.get_physics_frames()
	if f - _f_stamp < 3: return
	_f_stamp = f
	_f_cars.clear(); _f_pos.clear(); _f_vel.clear(); _f_fwd.clear()
	for c: Car in tree.get_nodes_in_group(&"cars"):
		_f_cars.append(c); _f_pos.append(c.global_position); _f_vel.append(c.velocity()); _f_fwd.append(-c.global_basis.z)


## Works out how fast the traffic lets us go and whether to pull round it. Everything is measured along our own line,
## so a car on the far side of a bend is judged by whether it is in our lane, not by whether it is in front of the nose.
func _look(pos: Vector3, vf: float, dir: Vector3, s: float) -> void:
	refresh(car.get_tree())
	hold = INF; blocked_by = null
	var brake := float(car.stats.brake) * lerpf(0.32, 0.8, nerve)
	var reach := 12.0 + vf * 1.1 + vf * vf / (2.0 * brake)
	var near: Array = []            # [along, lateral, half width, its speed along, sideways speed, car]
	for j in _f_cars.size():
		var p := _f_pos[j]
		var ex := p.x - pos.x; var ez := p.z - pos.z
		var ahead := ex * dir.x + ez * dir.z
		if ahead < -7.0 or ahead > reach or absf(p.y - pos.y) > 5.0: continue
		if absf(ez * dir.x - ex * dir.z) > 7.0 + ahead * 0.8: continue
		var o := _f_cars[j]
		if o == car or o == ignore or not is_instance_valid(o): continue
		var i := seg; var run := -s; var best := INF; var along := 0.0; var lat := 0.0; var t := dir
		while i < pts.size() - 1 and run < reach:
			var a := pts[i]; var b := pts[i + 1]
			var bx := b.x - a.x; var bz := b.z - a.z
			var l := maxf(sqrt(bx * bx + bz * bz), 0.01)
			bx /= l; bz /= l
			var k := (p.x - a.x) * bx + (p.z - a.z) * bz
			var u := (p.z - a.z) * bx - (p.x - a.x) * bz
			var over := maxf(maxf(-k if i > seg else 0.0, k - l), 0.0)
			var d := u * u + over * over
			if d < best: best = d; along = run + k; lat = u; t = Vector3(bx, 0, bz)
			run += l; i += 1
		if along < -7.0: continue
		var ov := _f_vel[j]
		var cross := absf(_f_fwd[j].x * t.z - _f_fwd[j].z * t.x)
		near.append([along, lat, lerpf(1.0, 2.3, cross), ov.x * t.x + ov.z * t.z, ov.z * t.x - ov.x * t.z, o])
	var here := _room(near, dodge_to, vf, brake, true)
	hold = here
	_dodge_t -= _think
	if blocked_by and here < 2.5: _wait += _think
	else: _wait = maxf(_wait - 0.1, 0.0)
	var target_speed := minf(cruise, limit)
	var keen := not polite and here < minf(target_speed, 60.0) - 2.0
	if keen or (_wait > 2.2 and (blocked_by == null or blocked_by.velocity().length_squared() < 4.0)):
		_choose_side(near, vf, brake, here)
	elif dodge_to != 0.0 and _dodge_t <= 0.0 and _room(near, 0.0, vf, brake, false) > minf(target_speed, vf + 4.0):
		dodge_to = 0.0
	if polite: _junctions(s, vf, brake)


## Fastest we may drive with our line shifted u metres to the right.
func _room(near: Array, u: float, vf: float, brake: float, note: bool) -> float:
	var out := INF
	var margin := lerpf(0.55, 0.15, nerve)
	for o: Array in near:
		var along: float = o[0]
		if along < 1.5: continue
		var ov: float = o[3]
		var gap := along - 4.4 - float(o[2])
		var t := clampf(gap / maxf(vf - ov, 1.0), 0.0, 1.6)
		var lat: float = o[1]
		var later := lat + float(o[4]) * t
		var need := HALF + float(o[2]) + margin
		if absf(lat - u) > need and absf(later - u) > need and signf(lat - u) == signf(later - u): continue
		var allowed: float
		if ov < -2.0: allowed = sqrt(2.0 * brake * maxf(gap * vf / (vf - ov + 0.1) - 2.0, 0.0))    # coming at us
		else: allowed = sqrt(ov * ov + 2.0 * brake * maxf(gap - 1.5 - vf * 0.12, 0.0)) if gap > 0.0 else minf(ov * 0.8, 3.0)
		if allowed < out:
			out = allowed
			if note: blocked_by = o[5]
	return maxf(out, 0.0)


func _choose_side(near: Array, vf: float, brake: float, here: float) -> void:
	var hop := _road[seg]
	var base := _u(hop) if hop >= 0 else 0.0
	var half := (nav.width(hop) * 0.5 if hop >= 0 else 7.0) + (0.0 if polite else 1.2)
	var best := here + 1.5; var pick := dodge_to
	for u: float in [0.0, 2.3, -2.3, 3.6, -3.6, -5.2, 5.2, -7.5]:
		if base + u > half - 1.1 or base + u < -half + 1.1: continue
		var r := minf(_room(near, u, vf, brake, false), cruise) - absf(u - dodge) * 0.35 - (1.0 if base + u < 0.0 else 0.0)
		if r > best: best = r; pick = u
	if pick != dodge_to:
		dodge_to = pick; _dodge_t = 1.0; _wait = 0.0
		hold = _room(near, pick, vf, brake, true)


## Put the car by the right-hand kerb for a while (sirens).
func pull_over(seconds: float) -> void:
	var hop := _road[mini(seg, _road.size() - 1)]
	if hop < 0: return
	dodge_to = maxf(nav.width(hop) * 0.5 - _u(hop) - 1.1, 0.0)
	_dodge_t = seconds


## Step sideways right now, away from something coming at us.
func swerve(u: float) -> void:
	var hop := _road[mini(seg, _road.size() - 1)]
	var half := nav.width(hop) * 0.5 + 1.5 if hop >= 0 else 6.0
	var base := _u(hop) if hop >= 0 else 0.0
	dodge_to = clampf(base + u, -half + 1.0, half - 1.0) - base
	dodge = lerpf(dodge, dodge_to, 0.4)
	_dodge_t = 1.4


# ------------------------------------------------------------------ junctions
## A car asks for a junction before entering it and gets it unless someone whose path crosses already has it.
func _junctions(s: float, vf: float, brake: float) -> void:
	while not _gates.is_empty() and seg >= int(_gates[0][1]):
		if _gates[0][5]: _unclaim(_gates[0][2])
		_gates.pop_front()
	if _gates.is_empty(): return
	var g: Array = _gates[0]
	if g[5]: return
	var d := -s
	for i in range(seg, mini(g[0], pts.size() - 1)): d += pts[i].distance_to(pts[i + 1])
	if d > 10.0 + vf * 0.8 + vf * vf / (2.0 * brake): return
	if d < -1.0 or _claim(g[2], g[3], g[4]): g[5] = true
	else:
		hold = minf(hold, sqrt(2.0 * brake * maxf(d - 1.5, 0.0)))


func _key(node: int) -> int: return node + 100000 * (nav.get_instance_id() % 100000)


func _claim(node: int, a: int, b: int) -> bool:
	var key := _key(node)
	var now := Engine.get_physics_frames() / 60.0
	var held: Array = _claims.get(key, [])
	for i in range(held.size() - 1, -1, -1):
		if float(held[i][3]) < now: held.remove_at(i)
	for h: Array in held:
		if h[0] != get_instance_id() and _cross(a, b, h[1], h[2]): return false
	held.append([get_instance_id(), a, b, now + CLAIM_TIME])
	_claims[key] = held
	return true


func _unclaim(node: int) -> void:
	var held: Array = _claims.get(_key(node), [])
	for i in range(held.size() - 1, -1, -1):
		if held[i][0] == get_instance_id(): held.remove_at(i)


## Same way in, or both keeping to their own side of the road: no conflict.
func _cross(a: int, b: int, c: int, d: int) -> bool:
	if a == c: return false
	if b == d: return true
	var straight := -nav.way[a ^ 1].dot(nav.way[b]) > 0.8
	var other := -nav.way[c ^ 1].dot(nav.way[d]) > 0.8
	if c == b ^ 1 and d == a ^ 1 and straight and other: return false
	return true
