extends Node
## Street races, drift trials, time attacks and outruns. The host runs the field and the order; every peer drives, times
## and pays for its own car. Friends with a car near the start gate are on the grid with whoever started it.
##
## race (from list): {id, island, name, kind: circuit|sprint|drift|time|outrun, tier 1..3, laps, buy_in, prize, points: PackedVector3Array,
##        length (whole race, m), blurb, start: Transform3D, loop, rival?, hot?, best (s, 0 = never), best_score, wins, medals? {gold, silver, bronze}}
## state (Events.race_updated, ~10 Hz while racing): {phase: idle|countdown|running|done, id, name, kind, position, racers, lap, laps,
##        checkpoint, checkpoints (this lap), next_pos, next_pos2: Vector3, time, best (record), best_lap, drift_score, progress 0..1,
##        gap (s behind the car ahead; when leading, minus the lead over the next), standings: [{name, pos, gap (s behind the leader; points in a drift), color, me, out, time, score}],
##        wrong_way, missed (checkpoint), dnf_in (s left to finish, or -1), medals, lead (outrun, m, + = I lead), result (phase done)}
## Events.race_finished {id, name, kind, position, won, time, score, medal, prize, bonus, rep, racers,
##        record (new personal best), best (best lap on a circuit, else 0), first_win, quit, out (did not finish), reason, standings}.
## Fires on the peer who raced. The host also gets crew_finished(peer, result) for everyone, for crew-wide goals.

signal crew_finished(peer: int, result: Dictionary)

const JOIN_RADIUS := 140.0          ## crew this close to the gate race too
const SHOW_RESULTS := 9.0
const MEDALS := {gold = 0.97, silver = 1.07, bronze = 1.22}   ## times par

var state: Dictionary = {phase = "idle"}
var course: RaceCourse              ## what the local player is racing on, null when not racing
var tracker: RaceTracker
var host: RaceHost
var gates: RaceGates
var duel: RaceDuel
var busy := &""                     ## race the crew has running, whoever is in it

var _books := {}                    ## island -> {job, routes, events: Array, traces: {id: trace}}
var _sites: Array[Node3D] = []
var _world: World
var _clock := 0.0
var _count := 9
var _grid := Transform3D.IDENTITY
var _held: Car                      ## frozen on the grid
var _rev := 0.0
var _score := 0
var _paid := 0
var _roster: Array = []             ## [{key, name, color}]
var _table := {}                    ## key -> {run, time, out, score}
var _gone := 0.0
var _emit := 0.0
var _send := 0.0
var _over := 0.0
var _best := 0.0
var _best_lap := 0.0
var _lap_from := 0.0
var _placed_for := 0                ## entity id we last put on the grid


func _ready() -> void:
	host = RaceHost.new(); host.name = "Host"; add_child(host)
	gates = RaceGates.new(); gates.name = "Gates"; add_child(gates)
	duel = RaceDuel.new(); duel.name = "Duel"; add_child(duel)
	Events.world_ready.connect(_survey)
	Events.drift_scored.connect(func(points: int, _t: int) -> void:
		if state.phase == "running": _score += points)


# ------------------------------------------------------------------ the events of an island
func _survey() -> void:
	_close_books()
	_world = Game.world
	for id: StringName in _world.islands:
		var b := {routes = RaceRoutes.new(_world.islands[id]), events = [], traces = {}, done = false}
		b.job = WorkerThreadPool.add_task(_fill_book.bind(b, id), false, "races " + String(id))
		_books[id] = b


## The jobs run this script's code and read Db. Nobody may tear those down (quitting does) while one is still at it.
func _close_books() -> void:
	for b: Dictionary in _books.values():
		if not b.done: (b.routes as RaceRoutes).cancelled = true
	for b: Dictionary in _books.values():
		if not b.done: WorkerThreadPool.wait_for_task_completion(b.job)
	_books.clear()


func _exit_tree() -> void: _close_books()


func _fill_book(b: Dictionary, island: StringName) -> void:
	for f: Dictionary in (b.routes as RaceRoutes).choose(RaceBook.specs(island)):
		if b.routes.cancelled: return
		var spec: Dictionary = f.spec
		var trace := RaceRoutes.trace(f.path, f.s0, spec.loop)
		var c := RaceCourse.make(spec, trace)
		if c.gates.size() < 2: continue
		spec.points = c.track.centre
		spec.length = c.total
		spec.start = c.start_pose()
		spec.lot = f.start
		var par := c.par()
		if spec.kind == &"time": spec.medals = {gold = par * MEDALS.gold, silver = par * MEDALS.silver, bronze = par * MEDALS.bronze}
		if spec.kind == &"drift": spec.targets = RaceHost.drift_targets(c, spec)
		spec.par = par
		b.traces[spec.id] = trace
		b.events.append(spec)


func _book(island: StringName) -> Dictionary:
	if not _books.has(island): return {}
	var b: Dictionary = _books[island]
	if not b.done:
		WorkerThreadPool.wait_for_task_completion(b.job)
		b.done = true; b.erase("routes")
		_open_sites(island, b)
	return b


func _open_sites(island: StringName, b: Dictionary) -> void:
	for spec: Dictionary in b.events:
		var site := RaceSite.new()
		site.setup(spec, _world.islands[island])
		_world.island(island).add_child(site)
		_sites.append(site)


func list(island_id: StringName) -> Array:
	var out := []
	for spec: Dictionary in _book(island_id).get("events", []):
		var r := spec.duplicate()
		var mine: Dictionary = record(spec.id)
		r.best = mine.get("best", 0.0); r.best_score = mine.get("score", 0); r.wins = mine.get("wins", 0); r.medal = mine.get("medal", &"")
		out.append(r)
	return out


func find(id: StringName) -> Dictionary:
	for spec: Dictionary in _book(StringName(String(id).get_slice("_", 0))).get("events", []):
		if spec.id == id: return spec
	return {}


## This player's history with a race: {best, score, wins, runs, medal}
func record(id: StringName) -> Dictionary: return Profile.data.get("races", {}).get(id, {})


func keep_record(id: StringName, rec: Dictionary) -> void:
	var races: Dictionary = Profile.data.get("races", {})
	races[id] = rec
	Profile.data.races = races


# ------------------------------------------------------------------ contract
## Any peer. Puts the player (and crew at the gate) on the grid of a race on the island they are driving on.
func start(race_id: StringName) -> bool:
	var spec := find(race_id)
	if spec.is_empty() or running() or busy != &"" or Game.player == null or Game.player.mode != PlayerController.Mode.DRIVING:
		return false
	if Db.island_at(Game.player.car.global_position) != spec.island:
		return false
	if Heat.state == Heat.State.PURSUIT:
		Events.notify.emit("Lose the law first", &"bad")
		return false
	if Profile.credits() < int(spec.buy_in):
		Events.notify.emit("Buy-in is %s" % UiKit.money(spec.buy_in), &"bad")
		return false
	_rpc_request.rpc_id(1, race_id)
	return true


func running() -> bool: return state.get("phase", "idle") in ["countdown", "running"]


## Leave the race. Counts as losing it.
func quit(reason: String = "Quit") -> void:
	if duel.on(): return duel.give_up(reason)
	if not running(): return
	_rpc_left.rpc_id(1, reason)
	_finish({position = maxi(int(state.get("racers", 1)), 1), won = false, quit = true, reason = reason})


func reset() -> void:
	host.stop()
	duel.stop()
	_leave_grid()
	gates.clear()
	course = null; tracker = null; busy = &""
	_close_books()
	_sites.clear(); _table.clear(); _roster.clear()
	_world = null
	state = {phase = "idle"}


func sync_to(peer: int) -> void:
	_rpc_busy.rpc_id(peer, busy)
	duel._rpc_roamer.rpc_id(peer, duel._card())


## Centre of the road being raced, start to finish, for the minimap. Empty when not racing.
func route() -> PackedVector3Array:
	return course.track.centre if course else PackedVector3Array()


## Back onto the road at the last honest bit of progress, rolling.
func reset_to_track() -> void:
	var c := _my_car()
	if state.phase != "running" or c == null or course == null: return
	var back := tracker.rescue_run()
	var t := course.reset_pose(back)
	c.place(t)
	c.linear_velocity = -t.basis.z * 14.0
	tracker.moved_to((course.track.locate(t.origin, back + course.start_s - 90.0, back + course.start_s + 20.0)).x - course.start_s)


# ------------------------------------------------------------------ joining
@rpc("any_peer", "reliable", "call_local")
func _rpc_request(race_id: StringName) -> void:
	var from := multiplayer.get_remote_sender_id()
	host.request(maxi(from, 1), find(race_id), _book(StringName(String(race_id).get_slice("_", 0))).get("traces", {}).get(race_id, {}))


@rpc("authority", "reliable", "call_local")
func _rpc_busy(id: StringName) -> void:
	busy = id
	for s: RaceSite in _sites:
		if is_instance_valid(s): s.set_busy(id != &"")


## Host to one peer: you are in, if you pay. The route comes along so nobody can be on a different one.
@rpc("authority", "reliable", "call_local")
func _rpc_invite(spec: Dictionary, trace: Dictionary) -> void:
	var c := _my_car()
	if c == null or running() or (int(spec.buy_in) > 0 and not Profile.spend(int(spec.buy_in))):
		_rpc_entry.rpc_id(1, false, {})
		return
	_paid = int(spec.buy_in)
	course = RaceCourse.make(spec, trace)
	_rpc_entry.rpc_id(1, true, {name = Net.callsign(Net.my_id()), color = c.build.get("paint", Color.WHITE)})


@rpc("any_peer", "reliable", "call_local")
func _rpc_entry(ok: bool, card: Dictionary) -> void:
	host.entry(maxi(multiplayer.get_remote_sender_id(), 1), ok, card)


@rpc("authority", "reliable", "call_local")
func _rpc_refund(reason: String) -> void:
	if _paid > 0: Profile.earn(_paid)
	_paid = 0; course = null
	if reason != "": Events.notify.emit(reason, &"bad")


## Host to one peer: here is the field, and your place on the grid.
@rpc("authority", "reliable", "call_local")
func _rpc_grid(roster: Array, slot: int) -> void:
	if course == null: return
	_roster = roster
	_table.clear()
	for r: Dictionary in roster: _table[int(r.key)] = {run = -10.0, time = -1.0, out = false, score = int(r.get("score", 0))}
	tracker = RaceTracker.new(course)
	_best_lap = 0.0; _lap_from = 0.0
	_clock = 0.0; _score = 0; _gone = 0.0; _count = 9; _over = 0.0; _rev = 0.0; _placed_for = 0
	_grid = course.grid(slot)
	_best = float(record(course.spec.id).get("best", 0.0))
	gates.show_course(course)
	state = {phase = "countdown"}
	_hold_on_grid()
	_refresh()
	RaceTalk.at_grid(course.spec, roster)


@rpc("authority", "reliable", "call_local")
func _rpc_count(n: int) -> void:
	if state.phase != "countdown": return
	_count = n
	if n > 0: Sfx.play(&"race_beep")
	else:
		Sfx.play(&"race_go")
		_clock = 0.0
		state.phase = "running"
		_launch()
	Events.race_countdown.emit(n)
	_refresh()


# ------------------------------------------------------------------ on the grid
func _my_car() -> Car:
	var p := Game.player
	return p.car if p and p.mode == PlayerController.Mode.DRIVING and is_instance_valid(p.car) else null


## Nobody can jump the start: the car is held, but the engine is yours to play with.
func _hold_on_grid() -> void:
	var c := _my_car()
	if c == null: return
	if _placed_for != c.entity_id:
		_placed_for = c.entity_id
		c.place(_grid)
		_held = c
	c.freeze = true


func _launch() -> void:
	var c := _my_car()
	_leave_grid()
	if c == null: return
	# Catch the revs near the top of the green for a cleaner getaway. Bouncing off the limiter gains nothing.
	var clean := clampf(1.0 - absf(_rev - 0.78) / 0.16, 0.0, 1.0)
	c.linear_velocity = -c.global_basis.z * (1.0 + 5.0 * clean)
	if clean > 0.55: Events.notify.emit("Clean launch", &"good")


func _leave_grid() -> void:
	if is_instance_valid(_held): _held.freeze = false
	_held = null


func _revs(c: Car, dt: float) -> void:
	_rev += (1.5 if c.input.throttle > 0.3 else -1.3) * dt
	if _rev > 1.0: _rev = 0.88
	_rev = maxf(_rev, 0.12)
	c.rpm = _rev
	c.wheelspin = 0.0


# ------------------------------------------------------------------ every tick
func _physics_process(dt: float) -> void:
	for id: StringName in _books:
		var b: Dictionary = _books[id]
		if not b.done and WorkerThreadPool.is_task_completed(b.job): _book(id)
	if course == null or state.phase == "idle":
		return
	var c := _my_car()
	match state.phase:
		"countdown":
			if c:
				_hold_on_grid(); _revs(c, dt)
		"running":
			_clock += dt
			if c: _race(c, dt)
		"done":
			_over += dt
			if _over > SHOW_RESULTS:
				gates.clear()
				course = null; tracker = null
				state = {phase = "idle"}
				Events.race_updated.emit(state)
				return
	if running():
		_gone = 0.0 if c else _gone + dt
		if _gone > 1.5:
			quit("Left the car")
			return
	_emit -= dt
	if _emit <= 0.0:
		_emit = 0.1
		_refresh()


func _race(c: Car, dt: float) -> void:
	# A race car is caged: knocks cost speed and paint, never the race.
	c.armor = maxf(c.armor, float(c.stats.armor) * 0.45)
	var took := tracker.update(c.global_position, c.linear_velocity, _clock, dt)
	gates.update(tracker)
	if took and course.laps > 1 and (tracker.finished or tracker.gate % course.gates.size() == 0):
		var now := tracker.finish_time if tracker.finished else _clock
		if _best_lap <= 0.0 or now - _lap_from < _best_lap: _best_lap = now - _lap_from
		_lap_from = now
	if took and not tracker.finished:
		var lap_done := course.laps > 1 and tracker.gate % course.gates.size() == 0
		Sfx.play(&"checkpoint", -3.0, 1.12 if lap_done else 1.0)
		if lap_done and tracker.lap() == course.laps: Events.notify.emit("Final lap", &"info")
	if tracker.finished:
		var live := c.stunts.live() if c.stunts else 0
		if live >= CarStunts.MIN_BANK: _score += live     # the slide you cross the line in counts
		_cross_line()
		return
	if Input.is_action_just_pressed(&"car_reset") and not Game.in_menu: reset_to_track()
	elif tracker.above < -24.0 or c.global_position.y < course.track.centre_at(tracker.s()).y - 40.0: reset_to_track()
	_send -= dt
	if _send <= 0.0:
		_send = 0.15
		_rpc_progress.rpc_id(1, tracker.run, tracker.gate, _score + (c.stunts.live() if c.stunts else 0))


func _cross_line() -> void:
	state.phase = "done"
	_over = -INF                 # results are on their way; the clock on them starts when they arrive
	gates.celebrate()
	Sfx.play(&"race_go", -2.0, 1.5)
	_rpc_crossed.rpc_id(1, tracker.finish_time, _score)
	_refresh()


@rpc("any_peer", "unreliable_ordered", "call_local")
func _rpc_progress(run: float, gate: int, score: int) -> void:
	host.progress(maxi(multiplayer.get_remote_sender_id(), 1), run, gate, score)


@rpc("any_peer", "reliable", "call_local")
func _rpc_crossed(time: float, score: int) -> void:
	host.crossed(maxi(multiplayer.get_remote_sender_id(), 1), time, score)


@rpc("any_peer", "reliable", "call_local")
func _rpc_left(reason: String) -> void:
	host.left(maxi(multiplayer.get_remote_sender_id(), 1), reason)


@rpc("authority", "reliable", "call_local")
func _rpc_table_sure(t: PackedFloat64Array) -> void: _rpc_table(t)


## Host: how everyone is doing. Flat numbers, five per racer: key, run, time (-1 = still going), out, score. Then the DNF clock.
@rpc("authority", "unreliable_ordered", "call_local")
func _rpc_table(t: PackedFloat64Array) -> void:
	if course == null: return
	for i in range(0, t.size() - 1, 5):
		_table[int(t[i])] = {run = t[i + 1], time = t[i + 2], out = t[i + 3] > 0.5, score = int(t[i + 4])}
	state.dnf_in = t[-1]


# ------------------------------------------------------------------ what the HUD sees
func _refresh() -> void:
	if course == null: return
	var me := Net.my_id()
	var c := _my_car()
	var spec := course.spec
	var n := course.gates.size()
	state.merge({id = spec.id, name = spec.name, kind = spec.kind, tier = spec.tier, laps = course.laps, checkpoints = n, best = _best, best_lap = _best_lap}, true)
	state.time = tracker.finish_time if tracker.finished else _clock
	state.lap = tracker.lap()
	state.checkpoint = n if tracker.finished else tracker.gate % n
	state.next_pos = course.gate(tracker.gate).pos
	var last := tracker.gate + 1 >= course.gate_count()
	state.next_pos2 = state.next_pos if last else course.gate(tracker.gate + 1).pos
	state.progress = clampf(tracker.run / course.total, 0.0, 1.0)
	state.wrong_way = tracker.wrong_way and state.phase == "running"
	state.missed = tracker.missed
	state.drift_score = _score + (c.stunts.live() if c and c.stunts and state.phase == "running" and spec.kind == &"drift" else 0)
	if not state.has("dnf_in"): state.dnf_in = -1.0
	if _table.has(me) and state.phase != "done": _table[me].run = tracker.run; _table[me].score = state.drift_score
	state.medals = spec.get("medals", {})
	_stand(me, maxf(c.speed() if c else 0.0, 18.0))
	Events.race_updated.emit(state)


func _stand(me: int, my_speed: float) -> void:
	var rows := []
	var spec := course.spec
	if spec.kind == &"time":
		for m: String in ["gold", "silver", "bronze"]:
			rows.append({name = m.capitalize(), key = 0, sort = float(spec.medals[m]), time = float(spec.medals[m]), color = {"gold": Color("ffc14d"), "silver": Color("d5dbe8"), "bronze": Color("d08a55")}[m], out = false})
		rows.append({name = Net.callsign(me), key = me, sort = float(state.time), time = float(state.time), color = Color.WHITE, out = false})
	else:
		for r: Dictionary in _roster:
			var t: Dictionary = _table.get(int(r.key), {})
			if t.is_empty(): continue
			var sort: float = -float(t.score) if spec.kind == &"drift" else (float(t.time) - 1e6 if float(t.time) >= 0.0 else -float(t.run))
			rows.append({name = r.name, key = int(r.key), sort = sort + (1e7 if t.out else 0.0), time = float(t.time), color = r.color, out = t.out, run = float(t.run), score = int(t.score)})
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.sort < b.sort)
	var mine := {}
	for i in rows.size():
		rows[i].pos = i + 1; rows[i].me = rows[i].key == me
		if rows[i].me: mine = rows[i]
	if mine.is_empty(): return
	var first: Dictionary = rows[0]
	for r: Dictionary in rows:
		match spec.kind:
			&"time": r.gap = float(r.time) - float(first.time)
			&"drift": r.gap = float(first.score) - float(r.score)
			_: r.gap = maxf(float(r.time) - float(first.time) if float(r.time) >= 0.0 else (float(first.run) - float(r.run)) / my_speed, 0.0)
	state.standings = rows
	state.position = int(mine.pos)
	state.racers = rows.size()
	var other := int(mine.pos) - 2 if int(mine.pos) > 1 else 1
	state.gap = float(mine.gap) - float(rows[other].gap) if other < rows.size() else 0.0


# ------------------------------------------------------------------ prizes
## Host to one racer: where you came. Money, records and reputation are settled here, on your own save.
@rpc("authority", "reliable", "call_local")
func _rpc_result(r: Dictionary) -> void:
	if course == null or (state.phase != "done" and not running()): return
	_finish(r)


func _finish(r: Dictionary) -> void:
	var spec := course.spec
	_leave_grid()
	state.phase = "done"
	_over = 0.0
	r.id = spec.id; r.name = spec.name; r.kind = spec.kind
	r.time = tracker.finish_time if tracker.finished else 0.0
	r.score = _score
	r.quit = r.get("quit", false)
	var races: Dictionary = Profile.data.get("races", {})
	var rec: Dictionary = races.get(spec.id, {best = 0.0, score = 0, wins = 0, runs = 0, medal = &""})
	r.first_win = r.won and int(rec.wins) == 0
	r.record = tracker.finished and spec.kind != &"drift" and (float(rec.best) <= 0.0 or r.time < float(rec.best))
	if spec.kind == &"drift": r.record = tracker.finished and _score > int(rec.score)
	r.best = _best_lap if course.laps > 1 else 0.0
	r.out = not tracker.finished
	var share: float = {1: 1.0, 2: 0.4, 3: 0.15}.get(int(r.position), 0.0) if tracker.finished else 0.0
	if spec.kind == &"time": share = {&"gold": 1.0, &"silver": 0.6, &"bronze": 0.3}.get(r.get("medal", &""), 0.0)
	r.prize = int(spec.prize * share)
	r.bonus = int(spec.prize) if r.first_win else 0
	rec.runs = int(rec.runs) + 1
	if tracker.finished:
		if r.record and spec.kind != &"drift": rec.best = r.time
		rec.score = maxi(int(rec.score), _score)
		if r.won: rec.wins = int(rec.wins) + 1
		var rank := [&"", &"bronze", &"silver", &"gold"]
		if rank.find(r.get("medal", &"")) > rank.find(rec.medal): rec.medal = r.medal
		var rep: Dictionary = Profile.data.rep
		r.rep = int(spec.tier) * (10 if r.won else (4 if int(r.position) <= 3 else 1))
		rep[spec.island] = int(rep.get(spec.island, 0)) + int(r.rep)
	keep_record(spec.id, rec)
	if r.won: Profile.bump("races_won")
	if int(r.prize) + int(r.bonus) > 0: Profile.earn(int(r.prize) + int(r.bonus), spec.name)
	else: Profile.save()
	_paid = 0
	Sfx.play(&"mission_done" if r.won else (&"mission_fail" if r.quit or not tracker.finished else &"notify_good"))
	_refresh()
	if r.has("position") and spec.kind != &"time": state.position = int(r.position)
	r.standings = state.get("standings", []); r.racers = state.get("racers", 1)
	state.result = r
	Events.race_updated.emit(state)
	Events.race_finished.emit(r)
	RaceTalk.at_finish(spec, r)
