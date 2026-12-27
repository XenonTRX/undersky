class_name RaceHost
extends Node
## The host's side of a race: who is in it, the computer drivers, the clock, the order, who gets what. Only ever
## active on the host. Players report their own progress and times; this decides what they are worth.

enum Phase { IDLE, ENTRY, GRID, RUN, OVER }

const FIELD := {1: 3, 2: 4, 3: 5}       ## computer drivers by tier
const MOST := 8                         ## cars on a grid
const DNF_AFTER := 40.0                 ## s everyone else gets once the winner is home
var ease := 0.0                         ## off every rival's skill and pace, for the next race only
var _soft := 0.0                        ## and what that does to the pace of this one

const BAND := 240.0                     ## metres of gap at which the rubber band is fully stretched


class Entrant:
	var key := 0                ## peer id, or a negative number for computer drivers
	var name := ""
	var color := Color.WHITE
	var human := false
	var card := {}              ## RaceRivals entry
	var car: Car
	var driver: RaceDriver
	var tracker: RaceTracker
	var run := -10.0
	var score := 0
	var time := -1.0            ## finished when >= 0
	var out := false
	var reported := false
	var ready_at := 0.0         ## when to send the result (humans), or reaction time (computer)


var phase := Phase.IDLE
var spec: Dictionary = {}
var trace: Dictionary = {}
var course: RaceCourse
var entrants: Array[Entrant] = []
var clock := 0.0
var _t := 0.0
var _count := 0
var _waiting := {}
var _first := -1.0                      ## time of the first finisher
var _tick := 0
var _leaving: Array = []                ## [Entrant, seconds] still driving about after a race


func humans() -> Array: return entrants.filter(func(e: Entrant) -> bool: return e.human)


func _car_of(peer: int) -> Car:
	for c: Car in Entities.all_of(&"car"):
		if c.owner_peer == peer and not c.dead: return c
	return null


# ------------------------------------------------------------------ gathering
func request(from: int, p_spec: Dictionary, p_trace: Dictionary) -> void:
	if not Net.is_host(): return
	if phase != Phase.IDLE or p_spec.is_empty():
		Races._rpc_refund.rpc_id(from, "There is already a race on")
		return
	_clear_leavers()
	spec = p_spec; trace = p_trace
	entrants.clear(); _waiting = {from: true}
	_first = -1.0; clock = 0.0
	var line: Vector3 = (spec.start as Transform3D).origin
	for p: int in Net.roster:
		var c := _car_of(p)
		if p != from and c and c.global_position.distance_to(line) < Races.JOIN_RADIUS: _waiting[p] = true
	phase = Phase.ENTRY; _t = 3.0
	Races._rpc_busy.rpc(spec.id)
	var asked := _waiting.keys()
	for p: int in asked: Races._rpc_invite.rpc_id(p, spec, trace)


func entry(peer: int, ok: bool, card: Dictionary) -> void:
	if phase != Phase.ENTRY or not _waiting.has(peer): return
	_waiting.erase(peer)
	if ok:
		var e := Entrant.new()
		e.key = peer; e.human = true; e.name = card.get("name", "Crew"); e.color = card.get("color", Color.WHITE)
		entrants.append(e)
	if _waiting.is_empty(): _line_up.call_deferred()


func _line_up() -> void:
	if phase != Phase.ENTRY: return
	if entrants.is_empty():
		stop()
		return
	course = RaceCourse.make(spec, trace)
	var people := entrants.duplicate()
	var roster := []
	var ai: Array[Entrant] = []
	if spec.kind in [&"circuit", &"sprint"]:
		var i := 0
		for card: Dictionary in RaceRivals.field(spec, mini(FIELD[int(spec.tier)], MOST - people.size())):
			card = card.duplicate()
			card.skill = maxf(float(card.skill) - ease, 0.3)
			ai.append(_enter(card, i)); i += 1
	elif spec.kind == &"drift":
		for i in 3: roster.append({key = -1 - i, name = spec.targets[i].name, color = spec.targets[i].color, score = spec.targets[i].score})
	_soft = ease * 0.45     # skill alone changes little: whoever falls behind gets a tow from the rubber band
	ease = 0.0
	entrants.assign(ai + people)
	for e in entrants: roster.append({key = e.key, name = e.name, color = e.color, rival = e.card.get("id", &"")})
	for i in entrants.size():
		if entrants[i].human: Races._rpc_grid.rpc_id(entrants[i].key, roster, i)
	quiet(true)
	phase = Phase.GRID; _t = 2.2; _count = 4


func _enter(card: Dictionary, slot: int) -> Entrant:
	var e := Entrant.new()
	e.key = -1 - slot; e.name = card.name; e.color = card.color; e.card = card
	e.tracker = RaceTracker.new(course, -6.0 - slot * 5.0)
	e.driver = RaceDriver.new()
	e.driver.skill = card.skill; e.driver.aggression = card.aggression; e.driver.flair = card.flair
	e.car = _spawn(e, course.grid(slot))
	e.car.freeze = true
	e.driver.setup(e.car, course, e.tracker, hash([spec.id, slot]))
	e.driver.stuck.connect(_recover.bind(e))
	add_child(e.driver)
	e.ready_at = lerpf(0.34, 0.06, float(card.skill)) + 0.05 * (slot % 3)
	return e


func _spawn(e: Entrant, at: Transform3D) -> Car:
	return Entities.spawn(&"car", {id = e.card.build.id, build = e.card.build, name = e.name, faction = Tuning.FACTION_CIVIL, ai = &"racer", lod = Car.LOD_FULL, xform = at}) as Car


# ------------------------------------------------------------------ reports from the players
func _by_peer(peer: int) -> Entrant:
	for e in entrants:
		if e.key == peer: return e
	return null


func progress(peer: int, run: float, _gate: int, score: int) -> void:
	var e := _by_peer(peer)
	if e and e.time < 0.0: e.run = run; e.score = score


func crossed(peer: int, time: float, score: int) -> void:
	var e := _by_peer(peer)
	if e == null or phase != Phase.RUN or e.out or e.time >= 0.0: return
	e.time = time; e.score = score; e.run = course.total
	e.ready_at = clock + 0.45           # someone a hair quicker may still be on the wire
	if _first < 0.0 or time < _first: _first = time
	_share_table(true)


func left(peer: int, _reason: String) -> void:
	var e := _by_peer(peer)
	if e == null: return
	e.out = true; e.reported = true
	Races.crew_finished.emit(peer, {id = spec.id, won = false, position = entrants.size(), quit = true})
	_check_over()


# ------------------------------------------------------------------ running it
func _physics_process(dt: float) -> void:
	_drive_off(dt)
	match phase:
		Phase.ENTRY:
			_t -= dt
			if _t <= 0.0: _line_up()
		Phase.GRID:
			for e in entrants:
				if e.car and is_instance_valid(e.car):
					e.car.freeze = true
					e.car.rpm = 0.45 + 0.4 * absf(sin(_t * 5.0 + e.key * 1.7)) * (1.0 if _count < 4 else 0.3)
			_t -= dt
			if _t <= 0.0:
				_t = 1.0; _count -= 1
				for e: Entrant in humans(): Races._rpc_count.rpc_id(e.key, _count)
				if _count == 0:
					phase = Phase.RUN; clock = 0.0
					if float(spec.get("hot", 0.0)) > 0.0: Heat.add(float(spec.hot), &"race", (spec.start as Transform3D).origin)
			_check_people()
		Phase.RUN:
			clock += dt
			_run(dt)
		Phase.OVER:
			_t -= dt
			_run(dt)
			if _t <= 0.0: _finish_up()


func _run(dt: float) -> void:
	_tick += 1
	for e in entrants:
		if e.human or e.car == null: continue
		if not is_instance_valid(e.car):
			e.car = null; e.out = true
			continue
		var c := e.car
		if c.freeze:
			if clock < e.ready_at: continue
			c.freeze = false
			c.linear_velocity = -c.global_basis.z * lerpf(1.0, 5.0, e.driver.skill)
			e.driver.active = true
		c.armor = maxf(c.armor, float(c.stats.armor) * 0.5)
		if e.time >= 0.0:
			_roll_out(e)
			continue
		var laps_before := e.tracker.lap()
		e.tracker.update(c.global_position, c.linear_velocity, clock, dt)
		e.run = e.tracker.run
		if e.tracker.finished and phase == Phase.RUN:
			e.time = e.tracker.finish_time
			if _first < 0.0: _first = e.time
			e.driver.coasting = true
			_share_table(true)
		elif e.tracker.lap() != laps_before and float(spec.get("hot", 0.0)) > 0.0 and e.key == -1:
			Heat.add(float(spec.hot) * 0.5, &"race", c.global_position)
	if phase != Phase.RUN: return
	if _tick % 30 == 0: _stretch_band()
	if _tick % 9 == 0: _share_table(false)
	for e: Entrant in humans():
		if not e.reported and e.time >= 0.0 and clock >= e.ready_at: _report(e, "")
	if _tick % 20 == 0:
		_check_people()
		var limit := deadline()
		if limit >= 0.0 and clock > limit:
			for e: Entrant in humans():
				if e.time < 0.0 and not e.out:
					e.out = true
					_report(e, "Out of time")
	_check_over()


## When everyone still out there is called in, on the race clock. -1 = no limit yet.
func deadline() -> float:
	match spec.kind:
		&"time": return float(spec.medals.bronze) + 5.0
		&"drift": return float(spec.par) * 3.0 + 20.0
	return _first + DNF_AFTER if _first >= 0.0 else -1.0


## Past the line: keep rolling until the road runs out.
func _roll_out(e: Entrant) -> void:
	var at := course.track.locate(e.car.global_position, e.tracker.s() - 10.0, e.tracker.s() + 20.0)
	e.tracker.run = at.x - course.start_s; e.tracker.across = at.y; e.tracker.above = at.z
	e.driver.coasting = true
	if not course.track.closed and at.x > course.track.length - 30.0: e.driver.active = false


## People ahead of the best human ease off a little, people behind find a little more. Small enough to be a coincidence.
func _stretch_band() -> void:
	var best := -INF
	for e: Entrant in humans():
		if not e.out: best = maxf(best, e.run)
	if best == -INF: return
	var wait := {1: 0.075, 2: 0.06, 3: 0.06}[int(spec.tier)] as float
	var chase := {1: 0.015, 2: 0.03, 3: 0.035}[int(spec.tier)] as float
	var usual := float(RaceRivals.TIER_PACE[int(spec.tier)]) - _soft
	for e in entrants:
		if e.driver == null: continue
		var d := clampf((e.run - best) / BAND, -1.0, 1.0)
		e.driver.pace = usual - d * wait if d > 0.0 else usual - d * chase


func _share_table(sure: bool) -> void:
	var t := PackedFloat64Array()
	for e in entrants: t.append_array([e.key, e.run, e.time, 1.0 if e.out else 0.0, e.score])
	if spec.kind == &"drift":
		for i in 3: t.append_array([-1 - i, 0.0, -1.0, 0.0, spec.targets[i].score])
	var limit := deadline()
	t.append(-1.0 if limit < 0.0 or (spec.kind != &"time" and limit - clock > DNF_AFTER) else maxf(limit - clock, 0.0))
	for e: Entrant in humans():
		if not Net.roster.has(e.key): continue
		if sure: Races._rpc_table_sure.rpc_id(e.key, t)
		else: Races._rpc_table.rpc_id(e.key, t)


func _recover(e: Entrant) -> void:
	var run := e.tracker.rescue_run()
	var spot := course.reset_pose(run)
	for across: float in [0.0, -2.6, 2.6]:
		var t := course.reset_pose(run, across)
		if entrants.all(func(o: Entrant) -> bool:
			var c := _car_of(o.key) if o.human else o.car
			return o == e or c == null or c.global_position.distance_to(t.origin) > 5.0):
			spot = t
			break
	e.car.place(spot)
	e.car.linear_velocity = -spot.basis.z * 13.0
	e.tracker.moved_to(course.track.locate(spot.origin, run + course.start_s - 90.0, run + course.start_s + 10.0).x - course.start_s)


# ------------------------------------------------------------------ results
## Ids of the rivals who came in behind e, or have yet to.
static func beaten(e: Entrant, field: Array) -> Array:
	if e.out or e.time < 0.0: return []
	return field.filter(func(o: Entrant) -> bool: return o != e and o.card.has("id") and (o.time < 0.0 or o.time > e.time)).map(func(o: Entrant) -> StringName: return StringName(o.card.id))


func _report(e: Entrant, reason: String) -> void:
	e.reported = true
	var r := {position = 1, won = false, reason = reason}
	for o in entrants:
		if o == e: continue
		if spec.kind == &"drift":
			if o.score > e.score and o.time >= 0.0: r.position += 1
		elif o.time >= 0.0 and (e.time < 0.0 or o.time < e.time): r.position += 1
	if e.out: r.position = entrants.size() + (3 if spec.kind == &"drift" else 0)
	elif spec.kind == &"drift":
		for t: Dictionary in spec.targets:
			if int(t.score) > e.score: r.position += 1
	elif spec.kind == &"time":
		r.medal = &"gold" if e.time <= spec.medals.gold else (&"silver" if e.time <= spec.medals.silver else (&"bronze" if e.time <= spec.medals.bronze else &""))
		r.position = {&"gold": 1, &"silver": 2, &"bronze": 3}.get(r.medal, 4)
	r.beat = beaten(e, entrants)
	r.won = not e.out and (r.position == 1 or (spec.kind == &"time" and r.position <= 3))
	Races._rpc_result.rpc_id(e.key, r)
	var note := r.duplicate(); note.id = spec.id; note.time = e.time
	Races.crew_finished.emit(e.key, note)


func _check_people() -> void:
	for e: Entrant in humans():
		if not Net.roster.has(e.key): e.out = true; e.reported = true
	_check_over()


func _check_over() -> void:
	if phase != Phase.RUN and phase != Phase.GRID: return
	if entrants.any(func(e: Entrant) -> bool: return e.human and not e.reported): return
	phase = Phase.OVER; _t = 5.0


func _finish_up() -> void:
	quiet(false)
	for e in entrants:
		if e.car and is_instance_valid(e.car):
			e.driver.coasting = true; e.car.freeze = false; e.driver.active = true
			_leaving.append([e, 0.0])
	entrants.clear()
	phase = Phase.IDLE
	Races._rpc_busy.rpc(&"")


## Computer drivers do not vanish on the line: they drive on until nobody is near enough to see them go.
func _drive_off(dt: float) -> void:
	for i in range(_leaving.size() - 1, -1, -1):
		var e: Entrant = _leaving[i][0]
		_leaving[i][1] += dt
		if not is_instance_valid(e.car):
			e.driver.queue_free(); _leaving.remove_at(i)
			continue
		_roll_out(e)
		var near := false
		for s: Node3D in Entities.all_of(&"car") + Entities.all_of(&"ship"):
			if int(s.owner_peer) != 0 and s.global_position.distance_to(e.car.global_position) < 140.0: near = true
		if not near or _leaving[i][1] > 25.0:
			Entities.despawn(e.car.entity_id); e.driver.queue_free(); _leaving.remove_at(i)


func _clear_leavers() -> void:
	for l: Array in _leaving:
		if is_instance_valid(l[0].car): Entities.despawn(l[0].car.entity_id)
		l[0].driver.queue_free()
	_leaving.clear()


func stop() -> void:
	if phase != Phase.IDLE: quiet(false)
	for e in entrants:
		if e.driver: e.driver.queue_free()
		if e.car and is_instance_valid(e.car) and Entities.get_entity(e.car.entity_id): Entities.despawn(e.car.entity_id)
	_clear_leavers()
	entrants.clear(); _waiting.clear()
	var was := phase
	phase = Phase.IDLE
	if was != Phase.IDLE and Net.is_host() and Game.world: Races._rpc_busy.rpc(&"")


## Ask the ground director for empty streets, if this build has one.
func quiet(on: bool) -> void:
	if Game.world == null: return
	for n in Game.world.get_children():
		if n.has_method(&"set_quiet"): n.call(&"set_quiet", on)


## Three scores to beat in a drift trial, best first. Worth more on roads that turn more.
static func drift_targets(c: RaceCourse, p_spec: Dictionary) -> Array:
	var bends := 0.0
	for k in c.track.corners: bends += k.angle
	var base: float = bends * float({1: 110.0, 2: 200.0, 3: 320.0}[int(p_spec.tier)])
	var out := []
	var cards := RaceRivals.field(p_spec, 3)
	cards.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.flair > b.flair)
	for i in 3: out.append({name = cards[i].name, color = cards[i].color, score = int(base * [1.0, 0.68, 0.4][i] / 10.0) * 10})
	return out
