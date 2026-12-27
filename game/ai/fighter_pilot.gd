class_name FighterPilot
extends AirPilot
## Dogfights like a person, which mostly means being beatable in ways you can see. Fights come in passes: line up,
## shoot a burst, break off, come round again. Nobody tracks perfectly: a pilot sees your velocity a moment late, so
## jinking makes them miss, and flying straight gets you hit. Pilots take turns on a target (AirDirector.claim).

enum Mode { ROUTE, PURSUE, FLANK, BREAK, EXTEND, FLIP, FLEE, HOLD }

const LAW_AND_ORDER := [Tuning.FACTION_LAW, Tuning.FACTION_PIRATE]
const TIERS := {&"sloppy": 0.1, &"regular": 0.4, &"veteran": 0.7, &"ace": 1.0}

var skill := 0.4               ## 0 sloppy .. 1 ace
var mode := Mode.ROUTE
var target: Ship
var slot := 0                  ## place in the squad's formation
var heavy := false             ## gunboat: no acrobatics, keeps its guns on you
var brave := false             ## never runs
var gave_ground := false       ## has fled
var stats_flips := 0
var stats_fire := 0.0          ## s with the trigger down, for the match bot

# temperament, from skill
var _lag := 0.4                ## s behind on what the target is doing
var _wobble := 0.04            ## rad of aim wander
var _burst := 0.6
var _pause := 1.2
var _cone := 0.96              ## cos: only shoots what is about this close to the nose, so fire comes from the front
var _hands := 0.8              ## how much of the turn rate gets used
var _patience := 7.0           ## s of one attack run
var _nerve := 0.3              ## hull fraction at which running looks good
var _awake := 1.0              ## s of being aimed at before it sinks in
var _reach := 420.0

var _mode_until := 0.0
var _run_t := 0.0              ## time in this attack run
var _stale := 0.0              ## time spent going round in circles
var _pressure := 0.0
var _chaser: Ship
var _evade_ok := 0.0
var _flip_ok := 0.0
var _dir := Vector3.FORWARD    ## BREAK and EXTEND heading
var _side := 1.0
var _tv := Vector3.ZERO        ## target velocity as this pilot sees it
var _seen_for := 0.0           ## time on this target; first shots are wild
var _first_shot := 0.0
var _bursting := false
var _burst_t := 0.0
var _next_pick := 0.0
var _p1 := 0.0
var _p2 := 0.0
var _burn := false
var _lock := 0.0
var _missile_ok := 0.0
var _launch := false
var _stopper := false          ## carries disruptors: its job is that nobody leaves
var _flare := false
var _handled: Dictionary = {}  ## missiles already reacted to
var _shot_speed := 650.0
var _nerve_tested := false
var _roll := 0.0
var _orbit := 0.0


func _init(s: Ship, director: AirDirector, how_good: float) -> void:
	super(s, director)
	skill = clampf(how_good, 0.0, 1.0)
	heavy = s.stats.turn < 40.0
	_lag = lerpf(0.36, 0.1, skill)
	_wobble = deg_to_rad(lerpf(2.0, 0.64, pow(skill, 0.7))) * (1.25 if heavy else 1.0)
	_burst = lerpf(0.8, 1.5, skill) * (1.3 if heavy else 1.0)
	_pause = lerpf(0.9, 0.35, skill)
	_cone = cos(deg_to_rad(26.0 if heavy else lerpf(16.0, 25.0, skill)))
	_hands = lerpf(0.82, 1.0, skill)
	_patience = lerpf(5.0, 10.0, skill)
	_nerve = lerpf(0.42, 0.1, skill)
	_awake = lerpf(1.5, 0.3, skill)
	_reach = lerpf(520.0, 800.0, skill) * (1.2 if heavy else 1.0)
	_p1 = randf() * TAU; _p2 = randf() * TAU
	_side = -1.0 if randf() < 0.5 else 1.0
	_stopper = &"disruptor" in s.build.get("missiles", [])
	_missile_ok = 0.8 if _stopper else randf_range(3.0, 8.0)
	if not s.build.get("guns", []).is_empty():
		_shot_speed = maxf(float(Db.gun(s.build.guns[0]).speed), 200.0)


func fighting() -> bool: return mode != Mode.ROUTE and mode != Mode.FLEE and mode != Mode.HOLD
func faction_pair_is_law_and_pirate() -> bool: return has_target() and ship.faction in LAW_AND_ORDER and target.faction in LAW_AND_ORDER
func has_target() -> bool: return is_instance_valid(target) and target.state == Ship.State.FLYING


# ------------------------------------------------------------------ every tick
func fly(dt: float) -> void:
	var i := ship.input
	i.fire = false; i.missile = false; i.kill = false; i.level = false
	i.flare = _flare; _flare = false
	i.roll = 0.0
	i.strafe = dodge
	i.target_id = 0
	var authority := _hands
	var spin := Vector3.ZERO
	if fighting() and not has_target():
		_enter(Mode.ROUTE)
	match mode:
		Mode.ROUTE: _fly_route()
		Mode.HOLD: _fly_hold(dt)
		Mode.FLEE: _fly_flee()
		_:
			i.cruise = i.cruise and (mode == Mode.PURSUE or mode == Mode.FLANK)
			var p := ship.global_position
			var tp := target.global_position
			_tv += (target.velocity() - _tv) * minf(dt / _lag, 1.0)
			_seen_for += dt
			var rel := tp - p
			var d := maxf(rel.length(), 1.0)
			var aim := Combat.lead(p, ship.linear_velocity, tp, _tv, _shot_speed)
			var line := (aim - p).normalized()
			spin = rel.cross(_tv - ship.linear_velocity) / (d * d) * skill
			match mode:
				Mode.PURSUE: _fly_pursue(line, rel, d)
				Mode.FLIP:
					i.kill = true
					i.throttle = 1.0
					want = line
					authority = 1.0
				Mode.FLANK: _fly_flank(tp, d); spin = Vector3.ZERO
				Mode.BREAK:
					want = _dir
					spin = Vector3.ZERO
					authority = maxf(_hands, 0.9)
					set_speed(80.0, _burn)
					i.strafe += Vector2(_side * lerpf(0.2, 0.9, skill), 0.0)
				Mode.EXTEND:
					want = _dir
					spin = Vector3.ZERO
					set_speed(80.0, _burn)
					i.roll = _roll
					i.strafe.y += sin(clock * 2.2 + _p1) * 0.7 * skill
			_shoot(dt, aim, line, d)
	if clock < detour_until:
		want = detour
		spin = Vector3.ZERO
		i.kill = false
	if brake_now and i.throttle > 0.45 and mode != Mode.BREAK:
		i.throttle = 0.45; i.boost = false
	if ship.stalled or (ship.lift_strain > 0.0 and ship.energy < float(ship.stats.energy) * 0.1):
		i.level = true; i.boost = false
	steer_to(want, authority, spin)


func _fly_pursue(line: Vector3, rel: Vector3, d: float) -> void:
	var i := ship.input
	want = line
	var fwd := -ship.global_basis.z
	var on := fwd.dot(line)
	var leaving := _tv.dot(rel / d)
	if leaving > -40.0 and (d > 1500.0 and leaving > 40.0 or d > 2200.0):
		if on > 0.6: i.cruise = true
	elif i.cruise and (d < 800.0 or leaving < -40.0):
		i.cruise = false
	if i.cruise:
		set_speed(80.0)
		return
	var gap := lerpf(230.0, 170.0, skill) if not heavy else 360.0
	var v := maxf(_tv.dot(rel / d), 34.0) + (d - gap) * 0.4
	if on < 0.5 and d < 380.0: # slow down to turn inside; the sloppy ones forget to
		v = lerpf(80.0, 42.0, skill)
	_burn = d > (330.0 if _burn else 480.0) and on > 0.7 and ship.energy_ratio() > (0.25 if _burn else 0.55) and v > 85.0
	set_speed(clampf(v, 26.0, 80.0), _burn)
	if skill > 0.3 and d < 700.0: # slide about on the thrusters so the nose can stay on while the hull is not where they aim
		i.strafe += Vector2(sin(clock * 1.5 + _p1), 0.6 * sin(clock * 2.1 + _p2)) * skill


## Wait for a turn at the target: off to one side, level with it, visible.
func _fly_flank(tp: Vector3, d: float) -> void:
	if target.cruise == Ship.Cruise.ON and d > (900.0 if ship.input.cruise else 1500.0): # it is leaving: everybody after it
		want = ship.global_position.direction_to(tp)
		set_speed(80.0)
		ship.input.cruise = true
		return
	ship.input.cruise = false
	var side := _tv.cross(Vector3.UP)
	side = side.normalized() if side.length_squared() > 25.0 else (ship.global_position - tp).cross(Vector3.UP).normalized()
	var spot := tp + side * _side * 420.0 + Vector3.UP * 70.0 * (1.0 if slot % 2 == 0 else -1.0) - _tv * 1.2
	var e := spot - ship.global_position
	want = (e + _tv * 1.6).normalized()
	set_speed(_tv.dot(want) + e.length() * 0.3, d > 900.0 and ship.energy_ratio() > 0.5)


func _fly_route() -> void:
	if squad == null: return
	var i := ship.input
	var boss := squad.leader()
	if squad.order == AirSquad.Order.LURK:
		i.cruise = false
		set_speed(0.0)
		want = squad.data.get("facing", want)
		return
	if squad.order == AirSquad.Order.ESCORT:
		var w := sky.ship_of(squad.ward)
		if w:
			var o := AirSquad.slot(slot + 1, w.stats.length * 0.5 + 14.0)
			o.z -= w.stats.length * 0.25
			keep_station(w.global_transform * o, w.velocity(), true)
			return
	if boss != self and boss != null and boss.mode == Mode.ROUTE:
		var b := boss.ship
		keep_station(b.global_transform * AirSquad.slot(slot, 10.0), b.linear_velocity, true)
		if b.input.cruise and ship.global_position.distance_to(b.global_position) < 900.0:
			i.cruise = true
			want = (want + boss.want * 2.0).normalized()
		return
	match squad.order:
		AirSquad.Order.HUNT:
			var prey := sky.ship_of(squad.quarry)
			if prey == null or prey.state != Ship.State.FLYING:
				_circle(squad.anchor, 400.0)
				return
			var to := prey.global_position - ship.global_position
			want = to.normalized()
			i.cruise = to.length() > (900.0 if i.cruise else 2000.0)
			set_speed(80.0, not i.cruise and ship.energy_ratio() > 0.6)
		AirSquad.Order.GUARD: _circle(squad.anchor, clampf(squad.leash * 0.35, 220.0, 520.0))
		_:
			if squad.at < squad.route.size():
				var to := squad.route[squad.at] - ship.global_position
				var d := to.length()
				want = to / maxf(d, 1.0)
				i.cruise = squad.hurry and d > 1200.0
				set_speed(squad.speed)
				if d < 160.0 or (i.cruise and d < 700.0): squad.at += 1
			else:
				i.cruise = false
				set_speed(60.0)


## A lazy banked circle round a point, at the height our own shard likes if it is close enough.
func _circle(mid: Vector3, r: float) -> void:
	var out := ship.global_position - mid
	var y := out.y
	out.y = 0.0
	var d := out.length()
	var dir := out / d if d > 1.0 else Vector3.RIGHT
	var round := dir.cross(Vector3.UP) * _side
	want = (round - dir * clampf((d - r) / 150.0, -1.0, 1.4) + Vector3.UP * clampf(-y / 260.0, -0.5, 0.5)).normalized()
	ship.input.cruise = false
	set_speed(68.0, d > r + 900.0 and ship.energy_ratio() > 0.5)


## The quarry is in a cloud. Nobody goes in there. Prowl round the edge and wait.
func _fly_hold(_dt: float) -> void:
	var c: Dictionary = Db.CLOUDS.get(squad.holding, {}) if squad else {}
	if c.is_empty():
		_enter(Mode.ROUTE)
		return
	_circle(Vector3(c.pos.x, clampf(ship.global_position.y, c.pos.y - 200.0, c.pos.y + 200.0), c.pos.z), float(c.radius) * 1.32)


func _fly_flee() -> void:
	want = _dir
	var far := not has_target() or ship.global_position.distance_to(target.global_position) > 650.0
	ship.input.cruise = far or ship.input.cruise
	set_speed(80.0, not ship.input.cruise and ship.energy_ratio() > 0.12)
	ship.input.strafe.x += sin(clock * 1.7 + _p1) * 0.6


# ------------------------------------------------------------------ guns
func _shoot(dt: float, aim: Vector3, line: Vector3, d: float) -> void:
	var i := ship.input
	_burst_t -= dt
	if _burst_t <= 0.0:
		_bursting = not _bursting
		_burst_t = (_burst if _bursting else _pause) * randf_range(0.7, 1.35)
	i.target_id = target.entity_id
	var on := (-ship.global_basis.z).dot(line)
	if _launch:
		_launch = false
		i.aim_point = aim
		i.missile = true
	if mode == Mode.FLANK or mode == Mode.BREAK or mode == Mode.EXTEND or not _bursting:
		return
	if d > _reach or on < _cone or clock < _first_shot or ship.energy_ratio() < 0.14 or i.cruise:
		return
	# Tracers walk on to the target instead of starting there, and wander about it.
	var w := _wobble * (1.0 + 1.5 * exp(-_seen_for * lerpf(0.35, 0.9, skill))) * (1.35 if mode == Mode.FLIP else 1.0)
	var right := line.cross(Vector3.UP).normalized()
	var up := right.cross(line)
	var ex := sin(clock * 1.9 + _p1) + 0.6 * sin(clock * 4.3 + _p2)
	var ey := sin(clock * 2.3 + _p2) + 0.6 * sin(clock * 3.7 + _p1)
	i.aim_point = aim + (right * ex + up * ey * 0.7) * (w * d)
	i.fire = true
	stats_fire += dt


# ------------------------------------------------------------------ a few times a second
func think(dt: float) -> void:
	if ship.state != Ship.State.FLYING:
		return
	_choose_target()
	if has_target() or mode == Mode.FLEE:
		_sense(dt)
		_missiles(dt)
	_decide(dt)
	mind_traffic()
	look_ahead()


func on_hurt(amount: float, source: Ship) -> void:
	if source == null: return
	var ahead := (-ship.global_basis.z).dot(ship.global_position.direction_to(source.global_position)) > 0.3
	if not ahead or ship.shield <= 0.0: # trading shots nose to nose is fine while the shield holds
		_pressure += clampf(amount / 60.0, 0.1, 0.5) * (0.4 if ahead else 1.0)
		_chaser = source
	if squad and squad.order == AirSquad.Order.LURK: squad.order = AirSquad.Order.HUNT
	_next_pick = minf(_next_pick, clock + _lag)


func _choose_target() -> void:
	if squad == null or mode == Mode.FLEE:
		return
	if clock < _next_pick and has_target() and target in squad.foes:
		return
	_next_pick = clock + randf_range(1.6, 3.0)
	var best: Ship = null
	var score := INF
	var p := ship.global_position
	for s: Variant in squad.foes:
		if not is_instance_valid(s) or s.state != Ship.State.FLYING: continue
		var v: float = p.distance_to(s.global_position) + 260.0 * sky.crowd(s.entity_id, self)
		if s == target: v -= 250.0
		if s == _chaser: v -= 350.0
		if s.entity_id == squad.quarry: v -= 800.0
		if v < score: score = v; best = s
	if best == target:
		return
	sky.let_go(self)
	target = best
	_seen_for = 0.0
	_stale = 0.0; _run_t = 0.0; _lock = 0.0
	_first_shot = clock + lerpf(1.1, 0.3, skill) * randf_range(0.6, 1.4)
	if best: _tv = best.velocity()


## Who has their nose on us, and for how long?
func _sense(dt: float) -> void:
	var p := ship.global_position
	var fwd := -ship.global_basis.z
	var worst: Ship = null
	var worst_d := 720.0
	for s: Variant in (squad.foes if squad else []):
		if not is_instance_valid(s) or s.state != Ship.State.FLYING: continue
		var rel: Vector3 = p - s.global_position
		var d := rel.length()
		if d < worst_d and (-s.global_basis.z as Vector3).dot(rel / maxf(d, 1.0)) > 0.955 and s.stats.length < 45.0:
			worst = s; worst_d = d
	if worst:
		var behind := fwd.dot(worst.global_position - p) < 0.0
		if behind or mode == Mode.FLANK:
			_pressure += dt
			_chaser = worst
	else:
		_pressure = maxf(_pressure - dt * 0.7, 0.0)


func _missiles(dt: float) -> void:
	if sky.hunted.has(ship.entity_id):
		for m: Dictionary in Combat.incoming(ship.entity_id, 1000.0):
			if _handled.has(m.uid) or m.eta > lerpf(1.3, 1.9, skill) + _lag:
				continue
			_handled[m.uid] = true
			if randf() < lerpf(0.3, 0.92, skill) and Ship.now() >= ship.flare_ready_at:
				_flare = true
			if randf() < lerpf(0.35, 1.0, skill) and not heavy:
				_chaser = null
				_break_from((ship.global_position - m.pos).normalized())
			break
	if not has_target() or clock < _missile_ok or ship.input.cruise or (mode != Mode.PURSUE and not (_stopper and mode == Mode.FLANK)):
		_lock = 0.0
		return
	var left := 0
	for n: int in ship.ammo: left += n
	if left <= 0:
		return
	var rel := target.global_position - ship.global_position
	var d := rel.length()
	var on := (-ship.global_basis.z).dot(rel / maxf(d, 1.0))
	if _stopper: # kept for people trying to leave
		if target.cruise == Ship.Cruise.OFF or d > 1300.0 or on < 0.8 or not sky.may_disrupt(target.entity_id):
			_lock = 0.0
			return
		_lock += dt * 1.6
	elif on > 0.95 and d > 200.0 and d < 850.0 and _seen_for > 2.0:
		_lock += dt
	else:
		_lock = maxf(_lock - dt, 0.0)
	if _lock > lerpf(2.0, 0.8, skill):
		_lock = 0.0
		_launch = true
		if _stopper: sky.disrupted(target.entity_id)
		_missile_ok = clock + (lerpf(9.0, 5.0, skill) if _stopper else lerpf(17.0, 9.0, skill)) * randf_range(0.8, 1.3)


func _decide(dt: float) -> void:
	if mode == Mode.FLEE:
		if clock > _mode_until: # pick a fresh line away now and then
			_run_away()
		return
	if squad and squad.holding != &"" and not has_target():
		if mode != Mode.HOLD: _enter(Mode.HOLD)
		return
	if mode == Mode.HOLD and (squad == null or squad.holding == &""):
		_enter(Mode.ROUTE)
	if not has_target():
		if mode != Mode.ROUTE: _enter(Mode.ROUTE)
		return
	if not _nerve_tested and not brave and ship.hull_ratio() < _nerve:
		_nerve_tested = true
		if randf() < lerpf(0.75, 0.3, skill):
			_run_away()
			gave_ground = true
			sky.on_fled(self)
			return
	var p := ship.global_position
	var rel := target.global_position - p
	var d := rel.length()
	var on := (-ship.global_basis.z).dot(rel / maxf(d, 1.0))
	match mode:
		Mode.ROUTE:
			_enter(Mode.PURSUE if sky.claim(target.entity_id, self) else Mode.FLANK)
		Mode.FLANK:
			if sky.claim(target.entity_id, self): _enter(Mode.PURSUE)
			elif _worried(): _evade()
		Mode.PURSUE:
			if not sky.claim(target.entity_id, self):
				_enter(Mode.FLANK)
				return
			if heavy:
				return
			_run_t += dt
			_stale = _stale + dt if on < 0.6 and d < 480.0 else maxf(_stale - dt * 1.5, 0.0)
			var closing := (ship.linear_velocity - _tv).dot(rel / maxf(d, 1.0))
			if _worried():
				_evade()
			elif d < 55.0 + maxf(closing, 0.0) * 0.55 and on > 0.4:
				_extend(true)
			elif _stale > lerpf(3.6, 1.7, skill):
				# Going round and round is dull. Someone has to do something about it.
				if skill > 0.55 and clock > _flip_ok and on < -0.1 and ship.energy_ratio() > 0.3: _flip()
				else: _extend(false)
			elif _run_t > _patience and d < 520.0:
				_extend(on > 0.0)
		Mode.BREAK:
			_break_dir()
			if clock > _mode_until: _enter(Mode.PURSUE)
		Mode.FLIP:
			if clock > _mode_until or (d < 45.0): _enter(Mode.PURSUE)
		Mode.EXTEND:
			if _worried() and clock > _mode_until - 1.6: _evade()
			elif clock > _mode_until or (d > lerpf(620.0, 470.0, skill) and on < 0.0 and _run_t > 1.2): _enter(Mode.PURSUE)
			_run_t += dt


func _worried() -> bool: return not heavy and _pressure > _awake and clock > _evade_ok and is_instance_valid(_chaser)


func _enter(m: Mode) -> void:
	if m == mode: return
	mode = m
	_run_t = 0.0
	_stale = 0.0
	if m != Mode.PURSUE: sky.let_go(self)
	if m == Mode.ROUTE or m == Mode.HOLD: ship.input.boost = false
	if m == Mode.PURSUE or m == Mode.FLANK: _side = -_side if randf() < 0.3 else _side


## Somebody is on our tail. What now?
func _evade() -> void:
	_pressure = 0.0
	var rel := _chaser.global_position - ship.global_position
	var d := rel.length()
	var behind := (-ship.global_basis.z).dot(rel / maxf(d, 1.0)) < -0.3
	var r := randf()
	if behind and d > 80.0 and d < 430.0 and skill > 0.5 and clock > _flip_ok and ship.energy_ratio() > 0.25 and r < 0.2 + 0.5 * skill:
		_flip()
	elif d > 260.0 and ship.energy_ratio() > 0.45 and r > 0.65:
		_extend(false)
	else:
		_break_from(-rel / maxf(d, 1.0))
	_evade_ok = clock + (_mode_until - clock) + lerpf(4.5, 2.6, skill)


## Engines off, swing round, shoot what was chasing us while still sailing backwards.
func _flip() -> void:
	_enter(Mode.FLIP)
	stats_flips += 1
	_mode_until = clock + randf_range(1.9, 2.9)
	_flip_ok = clock + lerpf(13.0, 6.0, skill) * randf_range(0.8, 1.2)
	_first_shot = minf(_first_shot, clock)
	if is_instance_valid(_chaser) and _chaser != target and _chaser.state == Ship.State.FLYING:
		target = _chaser
		_tv = target.velocity()


## Hard turn across the line of fire. away points from the danger to us.
func _break_from(away: Vector3) -> void:
	_enter(Mode.BREAK)
	var fwd := -ship.global_basis.z
	var side := away.cross(Vector3.UP).normalized()
	var lean := side.dot(fwd)
	_side = signf(lean) if absf(lean) > 0.25 else (-1.0 if randf() < 0.5 else 1.0)
	_orbit = _tilt() + randf_range(-0.35, 0.35)
	_mode_until = clock + randf_range(1.3, 2.2)
	_burn = skill > 0.35 and ship.energy_ratio() > 0.5
	_dir = (side * _side + Vector3.UP * _orbit).normalized()


func _break_dir() -> void:
	if not is_instance_valid(_chaser): return
	var away := (ship.global_position - _chaser.global_position).normalized()
	_dir = (away.cross(Vector3.UP).normalized() * _side + Vector3.UP * _orbit - away * 0.25).normalized()


## Open the range, then come round for another pass. past: go over the top of the target rather than away from it.
func _extend(past: bool) -> void:
	_enter(Mode.EXTEND)
	var rel := ship.global_position - target.global_position
	var fwd := -ship.global_basis.z
	var flat := Vector3(fwd.x, 0, fwd.z) if past else Vector3(rel.x, 0, rel.z).normalized() * 0.7 + Vector3(fwd.x, 0, fwd.z)
	flat = flat.normalized() if flat.length_squared() > 0.01 else Vector3.FORWARD
	flat = flat.rotated(Vector3.UP, _side * randf_range(0.15, 0.55))
	_dir = (flat + Vector3.UP * (_tilt() + (0.25 * (1.0 if rel.y >= 0.0 else -1.0) if past else randf_range(-0.2, 0.2)))).normalized()
	_mode_until = clock + randf_range(1.9, 3.1)
	_burn = ship.energy_ratio() > 0.35
	_roll = 0.0 if randf() > 0.25 + skill * 0.4 else _side


## Up or down? Drag the fight to the height where our shard is comfortable and theirs is not.
func _tilt() -> float:
	var off := ship.altitude_offset()
	if absf(off) > 330.0 or (absf(off) > 120.0 and ship.energy_ratio() < 0.35):
		return -signf(off) * 0.6
	if skill > 0.3 and has_target():
		var edge := float(ship.stats.float_altitude) - float(target.stats.get("float_altitude", 60.0))
		if absf(edge) > 130.0 and absf(off) < 260.0: return signf(edge) * 0.55
	return clampf(-off / 500.0, -0.3, 0.3)


func _run_away() -> void:
	if mode != Mode.FLEE: _enter(Mode.FLEE)
	var away := Vector3.ZERO
	for s: Variant in (squad.foes if squad else []):
		if is_instance_valid(s): away += (ship.global_position - s.global_position).normalized()
	if away.length_squared() < 0.01: away = -ship.global_basis.z
	away.y = 0.0
	_dir = (away.normalized().rotated(Vector3.UP, randf_range(-0.5, 0.5)) + Vector3.UP * clampf(-ship.altitude_offset() / 500.0, -0.6, 0.6)).normalized()
	_mode_until = clock + randf_range(4.0, 7.0)
