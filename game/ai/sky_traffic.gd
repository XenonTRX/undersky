class_name SkyTraffic
extends RefCounted
## The regular business of the lanes: ferries, freighters and patrols going back and forth all evening. A trip is
## just a number moving along a curve until some crew comes near; then it becomes real ships, and turns back into
## a number when they leave. Host only.

const FERRIES := 7
const FREIGHTERS := 4
const PATROLS := 3
const NEAR_BIG := 4600.0       ## m from a crew vehicle at which haulers become real
const NEAR_SMALL := 3300.0
const KEEP := 900.0            ## and this much further before they stop being so
const LANE_OFFSET := 34.0      ## keep right of the centre line
const DWELL := Vector2(14.0, 30.0)
const BERTHS := 5
const CLEAN := 14000.0         ## route cost below which nothing is touched and every bend can be flown

class Trip:
	var kind: StringName
	var from: StringName
	var to: StringName
	var curve: Curve3D
	var length := 1.0
	var s := 0.0
	var speed := 80.0
	var stop_rate := 7.0       ## m/s^2 it plans its stop with
	var dwell := 0.0
	var ship_id := 0           ## 0 while it is only a number
	var guards: AirSquad
	var berth: Berth
	var nose := Vector3.ZERO   ## which way it lies at that berth
	var pinned := false        ## a job is watching it
	var guest := false         ## made for a job: not replaced when it is gone
	var done := 0              ## trips completed
	var spec: Dictionary = {}

	func heading(at: float) -> Vector3:
		var a := curve.sample_baked(maxf(at - 6.0, 0.0), true); var b := curve.sample_baked(minf(at + 6.0, length), true)
		return (b - a).normalized() if a.distance_squared_to(b) > 0.01 else Vector3.FORWARD

	func speed_at_end(at: float) -> float: return minf(sqrt(2.0 * stop_rate * maxf(length - at - 1.0, 0.0)), speed)

class Berth:
	var island: StringName
	var pos: Vector3
	var dir: Vector3           ## along the rim
	var out: Vector3
	var taken: Trip

var sky: AirDirector
var trips: Array[Trip] = []
var berths: Dictionary = {}    ## island -> Array[Berth]
var routes: Dictionary = {}    ## [from, to] -> Array, see _survey
var _task := -1
var _closed := false           ## the world is going: workers drop what they are doing, nobody starts more
var _rng := RandomNumberGenerator.new()


func _init(director: AirDirector) -> void:
	sky = director
	_rng.randomize()


## Needs the air map, so it happens a moment after the world is up; the routes take a worker another moment.
## False when the world went away meanwhile.
func survey() -> bool:
	for id: StringName in Db.ISLANDS: berths[id] = _find_berths(id)
	var ways: Array = []
	for l: Array in SkyLanes.LANES:
		ways.append([l[0], l[1]]); ways.append([l[1], l[0]])
	return await _survey_all(ways)


## The ways nobody flies unless a job asks for them. Half a second each, which must not happen in the middle of a flight.
func survey_rest() -> bool:
	var ways: Array = []
	for a: StringName in Db.ISLANDS:
		for b: StringName in Db.ISLANDS:
			if a != b and not routes.has([a, b]): ways.append([a, b])
	return await _survey_all(ways)


func _survey_all(ways: Array) -> bool:
	if _closed: return false
	var found: Array = []
	found.resize(ways.size())
	_task = WorkerThreadPool.add_group_task(func(i: int) -> void: found[i] = _survey(ways[i][0], ways[i][1]), ways.size(), 3, false, "Air routes")
	while not WorkerThreadPool.is_group_task_completed(_task):
		await sky.get_tree().process_frame
		if _closed: return false
	_join()
	for i in ways.size(): routes[ways[i]] = found[i]
	return true


## The world is going away: no worker may look at it after this.
func finish() -> void:
	_closed = true
	_join()


func _join() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_group_task_completion(_task)
		_task = -1


func open() -> void:
	for k in FERRIES + FREIGHTERS:
		var t := Trip.new()
		t.kind = &"ferry" if k < FERRIES else &"freighter"
		var lane: Array = _pick_lane(&"", t.kind)
		if not plan(t, lane[0], lane[1]): continue
		t.s = _rng.randf_range(0.05, 0.85) * t.length
		trips.append(t)
	for k in PATROLS:
		var t := Trip.new()
		t.kind = &"patrol"
		var lane: Array = _pick_lane(&"", t.kind)
		plan(t, lane[0], lane[1])
		t.s = _rng.randf_range(0.1, 0.9) * t.length
		trips.append(t)


# ------------------------------------------------------------------ berths
## Places to hang beside an island: level with the streets, outside everything built, away from the landing pads,
## near where the lanes come in.
func _find_berths(id: StringName) -> Array:
	var out: Array = []
	var h := sky.map.hull(id)
	var isl: Island = Game.world.island(id)
	var mouths: Array[float] = []
	for i in SkyLanes.LANES.size():
		if id in SkyLanes.LANES[i]:
			var e := SkyLanes.ends(i)
			var m: Vector3 = (e[0] if SkyLanes.LANES[i][0] == id else e[1]) - h.mid
			mouths.append(atan2(m.z, m.x))
	var tries: Array = []
	for k in 72:
		var a := TAU * k / 72.0
		var near := PI
		for m in mouths: near = minf(near, absf(angle_difference(a, m)))
		tries.append([absf(near - 0.55), a]) # beside the mouth of a lane, not in it
	tries.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
	for t: Array in tries:
		if out.size() >= BERTHS: break
		var a: float = t[1]
		var dir := Vector3(cos(a), 0, sin(a))
		var side := dir.cross(Vector3.UP).normalized()
		# Walk in from outside until something is in the way for the length of a freighter.
		var r := h.radius + 260.0
		while r > h.radius * 0.5 and _clear(h.mid + dir * r + Vector3.UP * 30.0, side): r -= 15.0
		r += 22.0
		var p := h.mid + dir * r
		var rim := -INF
		for s in range(-2, 3): # deck level with the street just inside the rim
			var g := isl.ground_height(h.mid + dir * (r - 95.0 - 15.0 * absi(s)) + side * s * 25.0)
			if not is_nan(g): rim = maxf(rim, g)
		p.y = clampf(rim if rim > -INF else h.mid.y, h.mid.y - 40.0, h.mid.y + 60.0) + 14.0
		var ok := _clear(p, side)
		for pad in isl.pads: ok = ok and pad.global_position.distance_to(p) > 230.0
		for b: Berth in out: ok = ok and b.pos.distance_to(p) > 240.0
		if ok:
			var b := Berth.new()
			b.island = id; b.pos = p; b.dir = side; b.out = dir
			out.append(b)
	return out


func _clear(p: Vector3, along: Vector3) -> bool:
	for k in range(-3, 4):
		if sky.map.blocked(p + along * k * 22.0) or sky.map.blocked(p + along * k * 22.0 + Vector3.UP * 25.0): return false
	return true


# ------------------------------------------------------------------ trips
## Lanes this kind of traffic uses, starting from an island if given: [from, to].
func _pick_lane(from: StringName, kind: StringName) -> Array:
	var pool: Array = []
	for l: Array in SkyLanes.LANES:
		if kind == &"patrol" and &"tumbledown" in l: continue # no law down there
		if from == &"" or l[0] == from: pool.append([l[0], l[1]])
		if from == &"" or l[1] == from: pool.append([l[1], l[0]])
	return pool[_rng.randi() % pool.size()]


## The lane between two islands, keeping right, in the direction of travel. Without a direct lane: the islands
## to go by, crossed high over the roofs.
func lane_points(from: StringName, to: StringName) -> PackedVector3Array:
	for i in SkyLanes.LANES.size():
		var l: Array = SkyLanes.LANES[i]
		if from in l and to in l:
			var e := SkyLanes.ends(i)
			var a := e[0] if l[0] == from else e[1]
			var b := e[1] if l[0] == from else e[0]
			var right := (b - a).cross(Vector3.UP).normalized() * LANE_OFFSET
			return PackedVector3Array([a + right, b + right])
	for hub: StringName in [&"halcyon", &"vantage", &"mirrorlake"]:
		if hub == from or hub == to: continue
		var one := false; var two := false
		for l: Array in SkyLanes.LANES:
			one = one or (hub in l and from in l); two = two or (hub in l and to in l)
		if one and two:
			var h := sky.map.hull(hub)
			var out := lane_points(from, hub)
			out.append(Vector3(h.mid.x, h.peak + 90.0, h.mid.z))
			out.append_array(lane_points(hub, to))
			return out
	return PackedVector3Array([Db.ISLANDS[from].pos + Vector3.UP * 500.0, Db.ISLANDS[to].pos + Vector3.UP * 500.0])


## Every sensible way from a berth on one island to a berth on the other, worked out once on a worker thread:
## [cost, from berth, nose at departure, to berth, curve], cheapest first.
func _survey(from: StringName, to: StringName) -> Array:
	var out: Array = []
	var pts := lane_points(from, to)
	for a: Berth in berths[from]:
		for b: Berth in berths[to]:
			if _closed: return out
			for sa: float in [1.0, -1.0]:
				for sb: float in [1.0, -1.0]:
					# Stand off from the quay before turning away, like any ship.
					var a1 := a.pos + a.dir * sa * 210.0 + a.out * 130.0
					var b1 := b.pos - b.dir * sb * 230.0 + b.out * 130.0
					var all := PackedVector3Array([a.pos, a1])
					all.append_array(around(from, a1, pts[0]))
					var lane := all.size()
					all.append_array(pts)
					all.append_array(around(to, pts[-1], b1))
					all.append(b1)
					all.append(b.pos)
					var c := _smooth(all, (a.dir * sa + a.out * 0.2).normalized(), (b.dir * sb - b.out * 0.12).normalized(), lane, lane + pts.size() - 1)
					out.append([_trouble(c) * 20000.0 + c.get_baked_length() + _kinks(c) * 6000.0, a, a.dir * sa, b, c])
	out.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
	return out


func _routes(from: StringName, to: StringName) -> Array:
	var key := [from, to]
	if not routes.has(key): routes[key] = _survey(from, to)
	return routes[key]


## Books t the best way from its berth (or any) on one island to a free berth on the other. False if there is none.
func plan(t: Trip, from: StringName, to: StringName, picky: bool = true) -> bool:
	if t.kind == &"patrol":
		t.from = from; t.to = to; t.s = 0.0
		var pts := lane_points(from, to)
		t.curve = _smooth(pts, Vector3.ZERO, Vector3.ZERO, 0, pts.size() - 1)
		t.length = t.curve.get_baked_length()
		return true
	var here := t.berth if t.berth and t.berth.island == from else null
	var good: Array = []
	for r: Array in _routes(from, to):
		if picky and r[0] > CLEAN: break
		if r[3].taken and r[3] != here or here and r[1] != here: continue
		if here and t.nose.dot(r[2]) < -0.1 and not good.is_empty(): continue # rather not turn on the spot
		if not good.is_empty() and r[0] > good[0][0] + 4000.0: break
		good.append(r)
		if good.size() >= 5: break
	if good.is_empty(): return false
	t.from = from; t.to = to; t.s = 0.0
	var pick: Array = good[_rng.randi() % good.size()]
	if t.berth: t.berth.taken = null
	t.berth = pick[3]
	t.berth.taken = t
	t.curve = pick[4]
	t.length = t.curve.get_baked_length()
	t.nose = t.heading(t.length)
	return true


func _smooth(pts: PackedVector3Array, first: Vector3, last: Vector3, lane_a: int, lane_b: int) -> Curve3D:
	var c := Curve3D.new()
	c.bake_interval = 14.0
	var n := pts.size()
	for i in n:
		var dir := first if i == 0 and first != Vector3.ZERO else last if i == n - 1 and last != Vector3.ZERO else Vector3.ZERO
		if dir == Vector3.ZERO:
			var before := pts[i] - pts[maxi(i - 1, 0)]; var after := pts[mini(i + 1, n - 1)] - pts[i]
			if i == lane_a: dir = after.normalized() # dead straight along the lane itself
			elif i == lane_b: dir = before.normalized()
			else: dir = (before.normalized() + after.normalized()).normalized()
		var din := pts[i].distance_to(pts[maxi(i - 1, 0)]); var dout := pts[i].distance_to(pts[mini(i + 1, n - 1)])
		c.add_point(pts[i], -dir * minf(din * 0.4, 420.0), dir * minf(dout * 0.4, 420.0))
	return c


## Way points round the outside of an island between two spots beside it, clear of the rim.
func around(id: StringName, a: Vector3, b: Vector3) -> PackedVector3Array:
	var h := sky.map.hull(id)
	var a0 := atan2(a.z - h.mid.z, a.x - h.mid.x)
	var turn := angle_difference(a0, atan2(b.z - h.mid.z, b.x - h.mid.x))
	var out := PackedVector3Array()
	var n := int(absf(turn) / 0.6)
	for k in range(1, n + 1):
		var f := float(k) / (n + 1)
		var at := a0 + turn * f
		var p := Vector3(h.mid.x + cos(at) * (h.radius + 330.0), lerpf(a.y, b.y, f), h.mid.z + sin(at) * (h.radius + 330.0))
		while sky.map.blocked(p) and p.y < h.peak: p.y += 40.0 # an outlying rock: over the top
		out.append(p)
	return out


## Places where the curve turns tighter than a ferry can.
func _kinks(c: Curve3D) -> int:
	var bad := 0
	var l := c.get_baked_length()
	var last := Vector3.ZERO
	var s := 0.0
	while s < l:
		var dir := c.sample_baked(s).direction_to(c.sample_baked(minf(s + 40.0, l)))
		if last != Vector3.ZERO and dir.dot(last) < 0.75: bad += 1
		last = dir
		s += 60.0 if s < 2500.0 or s > l - 2500.0 else 600.0
	return bad


## How many stretches of the curve run through an island.
func _trouble(c: Curve3D) -> int:
	var bad := 0
	var l := c.get_baked_length()
	var s := 0.0
	while s < l:
		if sky.map.blocked(c.sample_baked(s)): bad += 1
		s += 35.0 if s < 3500.0 or s > l - 3500.0 else 200.0
	return bad


# ------------------------------------------------------------------ four times a second
func think(dt: float) -> void:
	for t in trips.duplicate():
		if not sky.ambient and not t.guest: continue
		if t.ship_id != 0:
			_watch(t, dt)
		elif t.kind == &"patrol" and t.guards != null:
			_watch_patrol(t)
		else:
			_drift(t, dt)


func _drift(t: Trip, dt: float) -> void:
	t.s = minf(t.s + t.speed * dt, t.length)
	if t.s >= t.length:
		_arrived(t, dt)
		return
	var big := t.kind != &"patrol"
	if sky.nearest_crew(t.curve.sample_baked(t.s)) < (NEAR_BIG if big else NEAR_SMALL) and sky.room_for(3):
		materialise(t)


func _arrived(t: Trip, dt: float) -> void:
	if t.pinned: # a job is waiting to hear about this one
		sky.trips_done += 1
		sky.on_convoy_home(t)
	if t.dwell <= 0.0 and t.kind != &"patrol":
		t.dwell = _rng.randf_range(DWELL.x, DWELL.y)
		return
	t.dwell -= dt
	if t.dwell > 0.0: return
	t.done += 1
	sky.trips_done += 1
	for k in 5:
		var next := _pick_lane(t.to, t.kind)
		if plan(t, next[0], next[1], k < 4): return
	t.dwell = 5.0 # no berth free at the far end: wait here


func materialise(t: Trip) -> int:
	var at := t.curve.sample_baked(t.s, true)
	var dir := t.heading(t.s)
	if t.kind == &"patrol":
		var sq := sky.make_squad({ids = [&"lancer", &"lancer"], faction = Tuning.FACTION_LAW, pos = at, facing = dir, skill = 0.45, moving = true, order = AirSquad.Order.ROUTE})
		sq.route = _rest_of(t)
		t.guards = sq
		return 0
	var y := (t.curve.sample_baked(0.0).y + t.curve.sample_baked(t.length).y) * 0.5
	var id: StringName = t.spec.get("ship", t.kind)
	var s := sky.spawn_ship(id, {faction = t.spec.get("faction", Tuning.FACTION_CIVIL), ai = t.kind, name = t.spec.get("name", NAMES[t.kind][_rng.randi() % NAMES[t.kind].size()]),
		loot = 0, bounty = 0, xform = Transform3D(Basis.looking_at(dir), at)}, {float_altitude = y})
	var p := HaulerPilot.new(s, sky)
	p.trip = t
	t.ship_id = s.entity_id
	sky.pilots[s.entity_id] = p
	s.linear_velocity = dir * minf(t.speed, t.speed_at_end(t.s))
	s.input.throttle = 1.0
	p.think(0.0)
	if t.kind == &"freighter":
		p.loot = int(t.spec.get("loot", _rng.randi_range(5, 11) * 100))
		p.crates = int(t.spec.get("crates", 3))
		var n := int(t.spec.get("escorts", 2 if _rng.randf() < 0.6 else 0))
		if n > 0:
			var ids: Array = []
			for k in n: ids.append(t.spec.get("escort_ship", &"lancer"))
			t.guards = sky.make_squad({ids = ids, faction = t.spec.get("escort_faction", Tuning.FACTION_LAW), pos = at + Vector3.UP * 45.0, facing = dir, moving = true,
				skill = t.spec.get("skill", 0.4), order = AirSquad.Order.ESCORT, escort_of = s.entity_id, tag = t.spec.get("tag", &""), pinned = t.pinned, name = t.spec.get("escort_name", "")})
	return s.entity_id


const NAMES := {
	&"ferry": ["Skyferry Early Riser", "Skyferry Marigold", "Skyferry Second Cousin", "Skyferry Patience", "Skyferry Long Way Round", "Skyferry Good Intentions", "Skyferry Last Tuesday"],
	&"freighter": ["Freighter Heavy Heart", "Freighter Net Weight", "Freighter Dull Thunder", "Freighter Paid By The Tonne", "Freighter Overdue", "Freighter Gentle Reminder"],
}


func _watch(t: Trip, dt: float) -> void:
	var s := sky.ship_of(t.ship_id)
	if s == null or s.state == Ship.State.DEAD:
		_lost(t)
		return
	var p: HaulerPilot = sky.pilots.get(t.ship_id)
	if p == null or p.disabled: return
	if t.s >= t.length - 4.0 and s.speed() < 3.0:
		_arrived(t, dt)
	if not t.pinned and sky.nearest_crew(s.global_position) > NEAR_BIG + KEEP:
		sky.remove(t.ship_id)
		if t.guards: sky.disband(t.guards)
		t.guards = null
		if t.guest: _lost(t)
		t.ship_id = 0


func _watch_patrol(t: Trip) -> void:
	var sq := t.guards
	if sq.pilots.is_empty() or sq.order != AirSquad.Order.ROUTE and sq.order != AirSquad.Order.HUNT:
		t.guards = null # dead or gone home; a new shift starts at the far end
		t.s = 0.0
		return
	var pos := sq.centre()
	t.s = t.curve.get_closest_offset(pos)
	if sq.at >= sq.route.size() and sq.order == AirSquad.Order.ROUTE:
		_arrived(t, 0.0)
		sq.route = _rest_of(t)
		sq.at = 0
	if sky.nearest_crew(pos) > NEAR_SMALL + KEEP:
		sky.disband(sq)
		t.guards = null


func _rest_of(t: Trip) -> PackedVector3Array:
	var out := PackedVector3Array()
	var s := t.s + 300.0
	while s < t.length:
		out.append(t.curve.sample_baked(s) + Vector3.UP * 35.0)
		s += 700.0
	out.append(t.curve.sample_baked(t.length) + Vector3.UP * 35.0)
	return out


## Shot down, or robbed and written off. Somebody else takes over the route, elsewhere.
func _lost(t: Trip) -> void:
	t.ship_id = 0
	t.guards = null
	if t.guest:
		if t.berth and t.berth.taken == t: t.berth.taken = null
		trips.erase(t)
		return
	var lane := _pick_lane(&"", t.kind)
	if plan(t, lane[0], lane[1]): t.s = 0.0
	t.dwell = 0.0


func write_off(ship_id: int) -> void:
	for t in trips:
		if t.ship_id == ship_id:
			_lost(t)
			return
