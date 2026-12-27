class_name RaceDuel
extends Node
## Outrun duels. A rival cruises the same streets as you now and then. Flash your lights at them (F) and it is on:
## whoever gets LEAD metres ahead wins, anywhere, any way you like. The host finds the rival a road and referees by
## where the two cars are; the challenger's own machine shows it and pays out. One rival on the prowl at a time.
##
## The rival in front picks its own way. Behind you it follows the line you drove, so there is no hiding round a corner.

const LEAD := 300.0
const LIMIT := 150.0               ## s; then whoever is in front has it
const TRAIL := 8.0                 ## metres between the crumbs the chasing rival follows
const PRIZE := {1: 900, 2: 2200, 3: 5000}
const PACE := {1: 0.89, 2: 0.95, 3: 0.985}
const CRUISE := 0.3

enum { NONE, CRUISING, READY, ON }

# --- host
var phase := NONE
var car: Car
var driver: RaceDriver
var card := {}
var tier := 1
var peer := 0                       ## who is racing them
var lead := 0.0                     ## metres, + = the challenger is in front
var _t := 0.0
var _next := 40.0                   ## s until somebody new turns up
var _trail := PackedVector3Array()
var _job := -1
var _made: Array = []               ## [RaceCourse] once the job is done
var _path_t := 0.0
var _gone := 0.0
var _chasing := false
var _count := 0
var _tick := 0
var _rng := RandomNumberGenerator.new()

# --- every peer
var roamer := {}                    ## {id, name, tier, prize, rival}
var spot: Interactable
var mine := false                   ## the local player is in a duel


func on() -> bool: return mine


# ------------------------------------------------------------------ roads for the rival
## Roads ahead of pos, mostly straight on, as something RaceCourse can use. `before` = points to drive first.
static func wander(g: RoadGraph, pos: Vector3, dir: Vector3, length: float, rng: RandomNumberGenerator, before := PackedVector3Array()) -> Dictionary:
	var pts := before.duplicate(); var halves := PackedFloat32Array()
	halves.resize(pts.size()); halves.fill(4.0)
	var at := g.nearest(pos, 150.0)
	if not at.is_empty():
		var e: RoadGraph.Edge = at.edge; var up := (at.dir as Vector3).dot(dir) >= 0.0
		var line: PackedVector3Array = e.points.slice(int(at.seg) + 1)
		if not up:
			line = e.points.slice(0, int(at.seg) + 1); line.reverse()
		var left := length
		while true:
			for p in line:
				if left <= 0.0: break
				if pts.is_empty() or pts[-1].distance_to(p) > 3.0:
					if not pts.is_empty(): left -= pts[-1].distance_to(p)
					pts.append(p); halves.append(e.width * 0.5)
			if left <= 0.0 or pts.size() < 2: break
			var node := e.b if up else e.a
			var head := pts[-1] - pts[-2]; head.y = 0.0
			var best := 1.9; var pick: RoadGraph.Edge = null; var pick_up := true
			for id: int in g.node_edges[node]:
				var o := g.edges[id]
				if o == e or o.points.size() < 2: continue
				var out := o.points[1] - o.points[0] if o.a == node else o.points[-2] - o.points[-1]
				out.y = 0.0
				var turn := head.angle_to(out) + rng.randf() * 0.7
				if turn < best: best = turn; pick = o; pick_up = o.a == node
			if pick == null: break
			e = pick; up = pick_up
			line = e.points.duplicate()
			if not up: line.reverse()
	if pts.size() < 3: return {}
	var total := 0.0
	for i in pts.size() - 1: total += pts[i].distance_to(pts[i + 1])
	if total < 60.0: return {}
	return {points = pts, halves = halves, gaps = PackedByteArray(), caps = PackedFloat32Array(), start_s = 0.0, finish_s = total}


func _plan(trace: Dictionary) -> void:
	if _job >= 0 or trace.is_empty(): return
	_made = []
	var box := _made
	_job = WorkerThreadPool.add_task(func() -> void: box.append(RaceCourse.make({loop = false, laps = 1, id = &"outrun"}, trace, false)), true, "outrun road")


func _collect() -> void:
	if _job < 0 or not WorkerThreadPool.is_task_completed(_job): return
	WorkerThreadPool.wait_for_task_completion(_job); _job = -1
	if _made.is_empty() or not is_instance_valid(car) or driver == null: return
	var c: RaceCourse = _made[0]
	var tr := RaceTracker.new(c, 0.0)
	tr.moved_to(c.track.locate(car.global_position, 0.0, c.track.length).x)
	if driver.car == null: driver.setup(car, c, tr, randi())
	else: driver.reroute(c, tr)


func _island_of(c: Car) -> Island:
	var id := Db.island_at(c.global_position) if is_instance_valid(c) else &""
	return Game.world.island(id) if id != &"" and Game.world else null


# ------------------------------------------------------------------ host: coming and going
func _physics_process(dt: float) -> void:
	_attach()
	if not Net.is_host() or Game.world == null: return
	_collect()
	match phase:
		NONE:
			_next -= dt
			if _next <= 0.0:
				_next = 20.0
				_look_for_company()
		CRUISING:
			_t += dt
			if not is_instance_valid(car) or car.dead: leave(false)
			elif Engine.get_physics_frames() % 30 == 0 and (_nearest_human(car.global_position) > 520.0 or _t > 150.0 and _nearest_human(car.global_position) > 160.0): leave(false)
			else: _drive(dt)
		READY:
			_t -= dt
			_drive(dt)
			if _t <= 0.0:
				_t = 1.0; _count -= 1
				_rpc_say_count.rpc_id(peer, _count)
				if _count == 0: phase = ON; _t = 0.0; _path_t = 0.0
		ON:
			_t += dt
			_drive(dt)
			_referee(dt)


func _nearest_human(pos: Vector3) -> float:
	var best := INF
	for c: Car in Entities.all_of(&"car"):
		if c.owner_peer != 0: best = minf(best, c.global_position.distance_to(pos))
	return best


func _look_for_company() -> void:
	if Races.busy != &"" or Heat.state != Heat.State.CLEAR or not Missions.objective.is_empty(): return
	var people: Array = Entities.all_of(&"car").filter(func(c: Car) -> bool: return c.owner_peer != 0 and not c.dead and c.speed() > 8.0)
	if not people.is_empty(): appear(people[_rng.randi() % people.size()])


## Puts a rival on the road some way in front of this player's car. Returns false when there is no good road for it.
func appear(near: Car, who: StringName = &"") -> bool:
	var isl := _island_of(near)
	if phase != NONE or isl == null: return false
	_rng.seed = hash([Time.get_ticks_usec(), near.entity_id])
	var dir := near.velocity() if near.speed() > 4.0 else -near.global_basis.z
	var ahead := wander(isl.roads, near.global_position, dir, 260.0, _rng)
	if ahead.is_empty(): return false
	var top := float(near.stats.top)
	tier = 1 if top < 70.0 else (2 if top < 80.0 else 3)
	if who == &"":
		var pool: Array = RaceRivals.CAST.keys().filter(func(k: StringName) -> bool: return tier in RaceRivals.CAST[k].tiers)
		who = pool[_rng.randi() % pool.size()]
	card = RaceRivals.entry(who, tier)
	var pts: PackedVector3Array = ahead.points
	var f := pts[-1] - pts[-2]; f.y = 0.0; f = f.normalized()
	var at := Transform3D(Basis.looking_at(f), pts[-1] + f.cross(Vector3.UP) * float(ahead.halves[-1]) * 0.45 + Vector3.UP * 0.3)
	car = Entities.spawn(&"car", {id = card.build.id, build = card.build, name = card.name, faction = Tuning.FACTION_CIVIL, ai = &"racer", lod = Car.LOD_FULL, xform = at}) as Car
	car.linear_velocity = f * 14.0
	driver = RaceDriver.new(); driver.skill = card.skill; driver.aggression = card.aggression; driver.flair = card.flair
	driver.active = true; driver.pace = CRUISE
	driver.stuck.connect(_unstick)
	add_child(driver)
	phase = CRUISING; _t = 0.0
	_plan(wander(isl.roads, at.origin, f, 4500.0, _rng))
	_rpc_roamer.rpc(_card())
	return true


func _card() -> Dictionary:
	return {} if phase == NONE else {id = car.entity_id if is_instance_valid(car) else 0, name = card.name, tier = tier, prize = PRIZE[tier], rival = card.id}


func _unstick() -> void:
	if driver.course == null: return
	var run := driver.tracker.rescue_run()
	var t := driver.course.reset_pose(maxf(run, 0.0))
	car.place(t); car.linear_velocity = -t.basis.z * 13.0
	driver.tracker.moved_to(driver.course.track.locate(t.origin, maxf(run - 60.0, 0.0), run + 30.0).x)


## The rival goes its own way: despawned when nobody is there to see it, otherwise it just drives on for a bit.
func leave(finished: bool) -> void:
	_rpc_roamer.rpc({})
	if finished and is_instance_valid(car) and not car.dead:
		phase = CRUISING; _t = 110.0; driver.pace = CRUISE; peer = 0
		return
	_drop()


func _drop() -> void:
	if _job >= 0: WorkerThreadPool.wait_for_task_completion(_job)
	_job = -1; _made = []
	if driver: driver.queue_free()
	driver = null
	if is_instance_valid(car) and Entities.get_entity(car.entity_id): Entities.despawn(car.entity_id)
	car = null; phase = NONE; peer = 0
	_next = _rng.randf_range(60.0, 140.0)


func stop() -> void:
	_drop()
	roamer = {}; mine = false; spot = null; _next = 40.0


func _exit_tree() -> void:
	if _job >= 0: WorkerThreadPool.wait_for_task_completion(_job); _job = -1


# ------------------------------------------------------------------ host: the duel
@rpc("any_peer", "reliable", "call_local")
func _rpc_challenge() -> void:
	var from := maxi(multiplayer.get_remote_sender_id(), 1)
	var c := Races.host._car_of(from)
	if not Net.is_host() or phase != CRUISING or c == null or not is_instance_valid(car) or c.global_position.distance_to(car.global_position) > 60.0: return
	peer = from; phase = READY; _t = 0.6; _count = 4; _gone = 0.0
	_trail = PackedVector3Array([c.global_position]); _chasing = false
	lead = _sign(c) * c.global_position.distance_to(car.global_position)
	_rpc_begin.rpc_id(peer, _card())


## +1 when c is in front of the rival, going by the way they are both headed.
func _sign(c: Car) -> float:
	var way := c.velocity() + car.velocity()
	if way.length_squared() < 4.0: way = -car.global_basis.z
	return 1.0 if (c.global_position - car.global_position).dot(way) > 0.0 else -1.0


func _referee(dt: float) -> void:
	var c := Races.host._car_of(peer)
	if not Net.roster.has(peer): return leave(true)
	_gone = 0.0 if c else _gone + dt
	if _gone > 2.0: return _verdict(false, "Left the car")
	if not is_instance_valid(car) or car.dead: return _verdict(true, "They are out of it")
	if c == null: return
	if _trail[-1].distance_to(c.global_position) > TRAIL and c.grounded > 0: _trail.append(c.global_position)
	if _trail.size() > 160: _trail = _trail.slice(40)
	var d := c.global_position.distance_to(car.global_position)
	# Who leads only changes hands where one could see the other do it.
	var sgn := _sign(c) if d < 70.0 else signf(lead)
	lead = sgn * d
	_tick += 1
	if _tick % 6 == 0: _rpc_lead.rpc_id(peer, lead, _t)
	if lead >= LEAD: _verdict(true, "")
	elif lead <= -LEAD: _verdict(false, "Lost them")
	elif _t > LIMIT: _verdict(lead > 0.0, "Called on distance")


func _verdict(won: bool, reason: String) -> void:
	_rpc_verdict.rpc_id(peer, won, reason, _t, lead)
	leave(true)


## Picks the rival's pace and keeps road in front of it.
func _drive(dt: float) -> void:
	if phase == ON:
		var d := clampf(-lead / 220.0, -1.0, 1.0)      # + = the rival is in front
		driver.pace = float(PACE[tier]) - (d * 0.05 if d > 0.0 else d * 0.03)
	if driver.tracker: driver.tracker.update(car.global_position, car.linear_velocity, _t, dt)
	_path_t -= dt
	if _path_t > 0.0 or _job >= 0: return
	_path_t = 0.5
	var isl := _island_of(car)
	if isl == null: return
	var ran_out := driver.course == null or driver.tracker.run > driver.course.total - 160.0
	var c := Races.host._car_of(peer) if phase == ON else null
	if c and lead > 18.0:
		_chasing = true; _path_t = 1.6
		var from := _trail.size() - 1; var best := INF
		for i in _trail.size():
			var q := _trail[i].distance_squared_to(car.global_position)
			if q < best: best = q; from = i
		var line := _trail.slice(mini(from + 1, _trail.size() - 1))
		line.insert(0, car.global_position)
		line.append(c.global_position)
		var v := c.velocity()
		_plan(wander(isl.roads, c.global_position + v * 0.4, v if v.length() > 3.0 else -c.global_basis.z, 380.0, _rng, line))
	elif _chasing or ran_out:
		_chasing = false
		_plan(wander(isl.roads, car.global_position, car.linear_velocity if car.speed() > 3.0 else -car.global_basis.z, 3500.0, _rng, PackedVector3Array([car.global_position])))


# ------------------------------------------------------------------ every peer: the car you can challenge
@rpc("authority", "reliable", "call_local")
func _rpc_roamer(r: Dictionary) -> void:
	roamer = r
	if is_instance_valid(spot): spot.queue_free()
	spot = null


func _attach() -> void:
	if roamer.is_empty() or is_instance_valid(spot): return
	var c := Entities.get_entity(int(roamer.id)) as Car
	if c == null: return
	spot = Interactable.make("Outrun %s    win %s" % [roamer.name, UiKit.money(roamer.prize)], 18.0)
	spot.max_speed = 90.0
	spot.used.connect(func(_p: PlayerController) -> void: challenge())
	c.add_child(spot)


## Local player to the rival nearby: race you.
func challenge() -> void:
	if roamer.is_empty() or Races.running() or Races.busy != &"": return
	if Heat.state == Heat.State.PURSUIT:
		Events.notify.emit("Lose the law first", &"bad")
		return
	_rpc_challenge.rpc_id(1)


func give_up(reason: String) -> void:
	if mine: _rpc_quit.rpc_id(1, reason)


@rpc("any_peer", "reliable", "call_local")
func _rpc_quit(reason: String) -> void:
	if phase in [READY, ON] and maxi(multiplayer.get_remote_sender_id(), 1) == peer: _verdict(false, reason)


# ------------------------------------------------------------------ the challenger's own screen and purse
@rpc("authority", "reliable", "call_local")
func _rpc_begin(r: Dictionary) -> void:
	mine = true; roamer = r
	if is_instance_valid(spot): spot.enabled = false
	Races.state = {phase = "countdown", id = StringName("outrun_" + String(r.rival)), name = "Outrun " + String(r.name), kind = &"outrun", tier = r.tier, laps = 1, lap = 1,
		checkpoint = 0, checkpoints = 0, racers = 2, position = 2, time = 0.0, lead = 0.0, progress = 0.5, wrong_way = false, missed = false, dnf_in = -1.0, drift_score = 0, gap = 0.0, medals = {}}
	_show(0.0, 0.0)
	RaceTalk.at_grid({rival = r.rival}, [{rival = r.rival}])


@rpc("authority", "reliable", "call_local")
func _rpc_say_count(n: int) -> void:
	if not mine: return
	if n == 0: Races.state.phase = "running"
	Sfx.play(&"race_go" if n == 0 else &"race_beep")
	Events.race_countdown.emit(n)
	_show(0.0, 0.0)


@rpc("authority", "unreliable_ordered", "call_local")
func _rpc_lead(m: float, t: float) -> void:
	if mine: _show(m, t)


func _show(m: float, t: float) -> void:
	var s: Dictionary = Races.state
	var c := Entities.get_entity(int(roamer.get("id", 0))) as Car
	s.lead = m; s.time = t; s.progress = clampf(0.5 + m / LEAD * 0.5, 0.0, 1.0); s.position = 1 if m > 0.0 else 2
	if c: s.next_pos = c.global_position; s.next_pos2 = c.global_position
	var me := {name = Net.callsign(Net.my_id()), me = true, color = Color.WHITE, out = false, gap = maxf(-m, 0.0)}
	var them := {name = roamer.get("name", ""), me = false, color = UiKit.COLD, out = false, gap = maxf(m, 0.0)}
	s.standings = [me, them] if m > 0.0 else [them, me]
	for i in 2: s.standings[i].pos = i + 1
	s.gap = -m
	Events.race_updated.emit(s)


@rpc("authority", "reliable", "call_local")
func _rpc_verdict(won: bool, reason: String, t: float, m: float) -> void:
	if not mine: return
	mine = false
	var s: Dictionary = Races.state
	var rec: Dictionary = Races.record(s.id).duplicate()
	var r := {id = s.id, name = s.name, kind = &"outrun", position = 1 if won else 2, racers = 2, won = won, time = t, score = 0, medal = &"", lead = m, quit = false, out = false,
		reason = reason, first_win = won and int(rec.get("wins", 0)) == 0, record = false, best = 0.0, rep = 0}
	r.prize = int(roamer.prize) if won else 0
	r.bonus = int(roamer.prize) if r.first_win else 0
	rec.runs = int(rec.get("runs", 0)) + 1; rec.wins = int(rec.get("wins", 0)) + (1 if won else 0)
	Races.keep_record(s.id, rec)
	if won:
		r.rep = int(roamer.tier) * 6
		var c := Races._my_car()
		var isl := Db.island_at(c.global_position) if c else &""
		if isl != &"": Profile.data.rep[isl] = int(Profile.data.rep.get(isl, 0)) + int(r.rep)
		Profile.bump("races_won")
		Profile.earn(int(r.prize) + int(r.bonus), s.name)
	else: Profile.save()
	Sfx.play(&"mission_done" if won else &"mission_fail")
	s.phase = "done"; s.result = r; r.standings = s.get("standings", [])
	Events.race_updated.emit(s)
	Events.race_finished.emit(r)
	RaceTalk.at_finish({rival = roamer.rival}, r)
	get_tree().create_timer(6.0).timeout.connect(func() -> void:
		if Races.state == s: Races.state = {phase = "idle"}; Events.race_updated.emit(Races.state))
