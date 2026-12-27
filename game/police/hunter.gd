class_name Hunter
extends RefCounted
## One car that is after somebody: a constable, a Bastion or a road pirate. Far away it uses the roads to get ahead of, beside
## or behind its target; within a few car lengths it stops caring about lanes and works one move at a time.
## The Pursuit gives it a role, a target and what the law currently knows. It never reads the target's position directly
## unless some unit can see it.

enum Job { PATROL, HUNT, SEARCH, PARKED, LEAVE, ESCORT }
enum Role { CHASER, FLANKER, BLOCKER, RAMMER }
enum Move { ROAD, TRAIL, PIT, PRESS, FRONT, RAM, BOX }

## By heat 0..5: how much faster than the target they close in, share of grip used in bends, s between PIT attempts.
const PUSH: Array[float] = [4.0, 5.0, 6.5, 7.5, 9.0, 11.0]
const SKILL: Array[float] = [0.5, 0.56, 0.62, 0.68, 0.74, 0.82]
const REST: Array[float] = [99.0, 99.0, 7.0, 5.0, 3.6, 2.6]
const SIGHT: Array[float] = [75.0, 110.0, 130.0, 150.0, 175.0, 200.0]
const ASTRAY: Array[float] = [1.0, 1.0, 1.0, 0.85, 0.7, 0.65]  ## share of SIGHT while searching: they look everywhere at once
const CLOSE := 34.0

var chief: Pursuit
var car: Car
var drive: RoadDriver
var job := Job.PATROL
var role := Role.CHASER
var move := Move.ROAD
var target: Pursuit.Suspect
var number := 0                     ## callsign
var gang := false                   ## road pirate: no siren, no arrests
var sees := false
var dist := INF
var along := 0.0                    ## metres ahead of the target, in its direction of travel
var lat := 0.0                      ## metres to its right
var slot := -1
var born := 0.0
var idle := 0.0                     ## s being no use to anyone
var dead_for := 0.0
var struck := 0                     ## times the crew has hit us
var hit_at := -99.0
var _side := 1.0
var _rest := 0.0
var _strike := 0.0
var _squeeze := 0.0
var _plan_t := 0.0
var _look_t := 0.0
var _blind := 0.0
var _shift := Vector3.ZERO          ## nudge away from walls and colleagues
var _front := Vector3.ZERO
var _role_t := 0.0
var _think := 0.0
var _owed := 0.0
var _fire := false
var _oncoming := false
var _skip := 1
var _step := 0


func _init(p: Pursuit, c: Car, nav: RoadNav) -> void:
	chief = p; car = c
	drive = RoadDriver.new(c, nav)
	_side = 1.0 if c.entity_id & 1 else -1.0
	_think = randf() * 0.1; _look_t = randf() * 0.3; _step = c.entity_id
	born = p.boss.time


func level() -> int: return 2 if gang else clampi(Heat.level, 0, 5)
func fire_gadget() -> void: _fire = true
func alive() -> bool: return is_instance_valid(car) and not car.dead


func start(j: Job) -> void:
	if job == j: return
	job = j
	move = Move.ROAD; _plan_t = 0.0; idle = 0.0
	drive.limit = INF; drive.nitro = false; drive.ignore = null; drive.offset = NAN
	match j:
		Job.PATROL, Job.LEAVE:
			drive.polite = true; drive.nerve = 0.5; drive.skill = 0.42; drive.cruise = 13.0
			drive.wander()
		Job.HUNT:
			drive.polite = false; drive.nerve = 0.9
		Job.SEARCH:
			drive.polite = false; drive.nerve = 0.7; drive.skill = 0.5
		Job.PARKED:
			drive.stop()
		Job.ESCORT:
			drive.polite = false; drive.nerve = 0.7; drive.skill = 0.5
	car.siren = not gang and (j == Job.HUNT or j == Job.SEARCH or j == Job.PARKED)


# ------------------------------------------------------------------ every tick
func tick(dt: float) -> void:
	_step += 1
	_owed += dt
	if _step % _skip != 0: return
	dt = _owed
	_owed = 0.0
	if not alive(): return
	_think += dt
	if _think >= 0.1:
		_decide(_think)
		_think = 0.0
	if job == Job.PARKED:
		car.input.throttle = 0.0; car.input.brake = 0.0; car.input.handbrake = true
	elif move == Move.ROAD or target == null:
		drive.tick(dt)
	else:
		_close_in(dt)


func _decide(dt: float) -> void:
	_rest -= dt; _role_t -= dt
	_look_t -= dt
	if _look_t <= 0.0:
		_look_t = 0.25
		_watch()
	match job:
		Job.HUNT:
			if target: _hunt(dt)
			else: idle += dt
		Job.SEARCH: _search(dt)
		Job.LEAVE, Job.PATROL:
			var h := drive._road[mini(drive.seg, drive._road.size() - 1)] if not drive._road.is_empty() else -1
			if h >= 0: drive.cruise = float(Traffic.SPEED.get(drive.nav.graph.edges[h >> 1].kind, 13.0))
	car.input.gadget = _fire
	_fire = false


## Eyes. Anything in the way hides you: walls, hills, a tunnel. So does being behind them or a long way off.
func _watch() -> void:
	sees = false
	var eye := car.global_position + Vector3.UP * 1.3
	var fwd := -car.global_basis.z
	for s in chief.suspects:
		if s.lawless != gang: continue
		var to := s.pos + Vector3.UP * 0.9 - eye
		var d := to.length()
		var reach := SIGHT[level()] * (0.55 if s.jammed else 1.0) * (ASTRAY[level()] if job == Job.SEARCH else 1.0)
		if s.dark: reach = 9.0
		if d > reach or (d > 28.0 and to.dot(fwd) < -0.25 * d): continue
		if chief.boss.blocked(eye, eye + to): continue
		chief.spotted(self, s)
		if s == target: sees = true


# ------------------------------------------------------------------ hunting
func _hunt(dt: float) -> void:
	var t := target
	var lv := level()
	drive.skill = SKILL[lv] + (0.08 if dist > 110.0 else 0.0)
	drive.ignore = t.car
	var rel := car.global_position - t.pos
	dist = rel.length()
	along = rel.dot(t.dir); lat = rel.dot(t.right)
	_blind = 0.0 if sees else _blind + dt
	_skip = 1 if dist < 90.0 else 2
	# Coming the other way. Only Bastions play chicken: the rest keep to their side, slow down and turn in behind.
	_oncoming = along > 1.0 and t.speed > 8.0 and (-car.global_basis.z).dot(t.dir) < -0.2 and role != Role.RAMMER
	drive.limit = INF
	if move == Move.ROAD:
		if dist < CLOSE and absf(rel.y) < 3.5 and sees and not _oncoming and not drive.backing_out():
			if chief.may_close(self): _pick(lv)
			else: drive.limit = maxf(t.speed * 0.85, 0.0 if dist < 20.0 else 5.0) if dist < 25.0 else t.speed + 5.0
	elif dist > CLOSE + 12.0 or absf(rel.y) > 5.0 or _blind > 0.7:
		move = Move.ROAD; _plan_t = 0.0
	else: _pick(lv)
	if move == Move.ROAD:
		_plan_t -= dt
		if _plan_t <= 0.0 and chief.may_plan():
			_plan_t = 0.45 if dist < 150.0 else 0.8
			_plan(lv)
	else:
		_feel()
		if move == Move.FRONT: _lead(dt)


func _pick(lv: int) -> void:
	if _strike > 0.0: return
	var t := target
	if t.speed < 6.0:
		if move != Move.BOX: slot = -1
		move = Move.BOX
		return
	if role == Role.RAMMER and _rest <= 0.0:
		move = Move.RAM
	elif along > 4.0 and car.linear_velocity.dot(t.dir) > 3.0 and lv >= 2:
		if move != Move.FRONT: _squeeze = 0.0
		move = Move.FRONT
	elif lv >= 2 and _rest <= 0.0 and move == Move.PIT: pass
	elif lv >= 2 and _rest <= 0.0 and along < 1.0 and role != Role.FLANKER and chief.may_strike(self):
		move = Move.PIT
		# From the side with more road, unless we are already well over on the other one.
		_side = signf(lat) if absf(lat) > 1.6 else (-signf(t.u) if absf(t.u) > 1.5 else _side)
	elif lv >= 2 and role == Role.FLANKER:
		if move != Move.PRESS: _side = signf(lat) if absf(lat) > 1.0 else _side
		move = Move.PRESS
	elif move != Move.PIT: move = Move.TRAIL


## The hands-on part. a and l are where we are relative to the target, in its frame.
func _close_in(dt: float) -> void:
	var t := target
	if not is_instance_valid(t.car): return
	var tp := t.car.global_position
	var tv := t.car.velocity()
	var sp := tv.length()
	var f := tv / sp if sp > 4.0 else -t.car.global_basis.z
	var r := Vector3(-f.z, 0.0, f.x).normalized()
	var rel := car.global_position - tp
	var a := rel.dot(f); var l := rel.dot(r)
	var push := PUSH[level()]
	var aim := tp; var want := sp
	drive.nitro = false
	match move:
		Move.TRAIL:
			aim = tp + tv * 0.32 + r * (_side * 1.3) - f * 2.0
			want = sp + clampf((-a - 9.0) * 0.8, -8.0, push)
		Move.PIT:
			if _strike > 0.0:
				_strike -= dt
				aim = tp + tv * 0.3 + f * 1.2 - r * (_side * 1.8)
				want = sp + push + 4.0
				drive.nitro = level() >= 3
				if _strike <= 0.0:
					_rest = REST[level()] * randf_range(0.8, 1.3)
					move = Move.TRAIL
			else:
				aim = tp + tv * 0.35 + r * (_side * 2.5) - f * 1.0
				want = sp + clampf((-a - 1.5) * 1.3, -3.0, push + 2.0)
				drive.nitro = level() >= 3 and a < -12.0
				if a > -4.8 and a < -0.6 and l * _side > 1.1 and l * _side < 3.5:
					_strike = 0.6
					chief.struck(self)
		Move.PRESS:
			var into := 0.0
			if _strike > 0.0:
				_strike -= dt
				into = 2.6
				if _strike <= 0.0: _rest = REST[level()] * 0.5
			elif _rest <= 0.0 and absf(a) < 2.4 and absf(l) < 3.6: _strike = 0.55
			aim = tp + tv * 0.4 + f * 1.5 + r * (_side * (2.5 - into))
			want = sp + clampf((0.6 - a) * 1.3, -4.0, push)
		Move.FRONT:
			aim = _front
			want = maxf(sp - 2.5 - _squeeze, 4.0) if a < 16.0 else sp * 0.8
		Move.RAM:
			var closing := (tv - car.linear_velocity).length()
			var tt := clampf(dist / maxf(closing, 6.0), 0.0, 1.3)
			aim = tp + tv * tt * 0.92
			want = maxf(sp + push + 6.0, 34.0)
			drive.nitro = dist > 10.0
			if a < -7.0 and car.linear_velocity.dot(f) < 0.0 or dist < 3.2:
				_rest = 2.5; move = Move.ROAD; _plan_t = 0.0
		Move.BOX:
			if slot < 0: slot = chief.box_slot(self)
			var face := -t.car.global_basis.z
			var across := t.car.global_basis.x
			aim = tp + ([face * 5.2, -face * 5.0, across * 2.7, -across * 2.7, face * 6.5 + across * 3.0, -face * 6.0 - across * 3.0, face * 6.5 - across * 3.0, -face * 6.0 + across * 3.0][slot % 8] as Vector3)
			var d := Vector2(aim.x - car.global_position.x, aim.z - car.global_position.z).length()
			want = clampf((d - 1.0) * 1.1, 0.0, 11.0)
			if d < 2.2: want = 0.0
	aim += _shift
	# Whatever we do, we do it on the road.
	if move != Move.BOX and t.half > 0.0:
		var u := t.u + (aim - tp).dot(t.road_right)
		var over := u - clampf(u, -t.half - 1.5, t.half + 1.5)
		aim -= t.road_right * over
	drive.steer_at(aim, want, dt)


## Walls ahead and colleagues alongside push the aim point over a little.
func _feel() -> void:
	_shift = Vector3.ZERO
	var pos := car.global_position
	var bs := car.global_basis
	var v := car.linear_velocity
	var reach := 4.5 + v.length() * 0.3
	if v.length_squared() > 36.0:
		var from := pos + Vector3.UP * 0.7
		var f := v.normalized()
		var r := Vector3(-f.z, 0.0, f.x)
		if chief.boss.blocked(from, from + (f + r * 0.3) * reach): _shift -= r * 2.2
		if chief.boss.blocked(from, from + (f - r * 0.3) * reach): _shift += r * 2.2
	for h in chief.units:
		if h == self or not h.alive(): continue
		var d := h.car.global_position - pos
		if d.length_squared() > 36.0: continue
		_shift -= bs.x * signf(d.dot(bs.x) + 0.01) * (1.0 if d.dot(bs.z) < 1.0 else 0.3)


## In front of the target, going the same way: stay in its path and keep getting slower.
func _lead(dt: float) -> void:
	var t := target
	_squeeze = minf(_squeeze + dt * lerpf(1.5, 3.5, level() / 5.0), 14.0)
	if t.ahead.is_empty(): return
	_front = drive.nav.along(t.ahead, t.s, along + 9.0 + car.linear_velocity.length() * 0.45, clampf(t.u, -t.half + 1.5, t.half - 1.5)).pos


# ------------------------------------------------------------------ getting there by road
func _plan(_lv: int) -> void:
	var t := target
	var here := drive.nav.locate(car.global_position, drive.heading(), 80.0)
	if here.is_empty() or t.where.is_empty():
		idle += 0.5
		return
	drive.cruise = 90.0
	drive.nitro = dist > 60.0 or role == Role.RAMMER
	drive.offset = NAN
	# How far ahead of them are we, along the way they are going?
	var lead := -1.0
	var run := -t.s
	for i in t.ahead.size():
		if t.ahead[i] >> 1 == int(here.hop) >> 1:
			lead = run + (float(here.s) if t.ahead[i] == here.hop else drive.nav.length(here.hop) - float(here.s))
			if lead > 0.0: break
		run += drive.nav.length(t.ahead[i])
	if lead > 0.0 and t.speed > 7.0 and (role == Role.BLOCKER or role == Role.FLANKER) and _role_t <= 0.0:
		var i := 0
		while i < t.ahead.size() - 1 and t.ahead[i] >> 1 != int(here.hop) >> 1: i += 1
		var s: float = here.s if t.ahead[i] == here.hop else drive.nav.length(here.hop) - float(here.s)
		var wide := 0.0 if role == Role.BLOCKER else 3.3 * _side
		drive.offset = clampf(t.u + wide, -t.half + 1.4, t.half - 1.4)
		var rest := t.ahead.slice(i)
		drive.go_route(rest, s, drive.nav.length(rest[rest.size() - 1]), 20.0)
		drive.cruise = maxf(t.speed * (0.45 if lead > 70.0 else 0.8), 9.0) if role == Role.BLOCKER else maxf(t.speed * 0.9, 12.0)
		drive.nitro = false
		return
	if role != Role.CHASER and dist > 70.0 and t.speed > 10.0 and _role_t <= 0.0 and not (role == Role.RAMMER and lead > 0.0):
		var goal := chief.intercept(t, car.global_position)
		if not goal.is_empty():
			drive.go_to(goal, 18.0)
			return
	var end := t.speed
	if _oncoming and lead > 0.0:
		# Which side of the road is theirs, seen from here?
		var they := -t.u
		var room := drive.nav.width(here.hop) * 0.5 - 1.4
		drive.offset = room * 0.75 if they < 0.8 else -room * 0.75
		if level() >= 3: drive.offset = lerpf(drive.offset, they, 0.45)      # and lean on them a little
		if dist < 120.0: drive.cruise = 15.0; drive.nitro = false
	elif dist < 100.0:
		drive.offset = t.u if t.where.hop == here.hop else -t.u
	drive.go_to(t.where, maxf(end, 8.0))


# ------------------------------------------------------------------ lost them
var _searching := false


func _search(dt: float) -> void:
	_skip = 2
	drive.nitro = false
	_plan_t -= dt
	if _searching and (drive.finished or _plan_t <= 0.0):
		_searching = false
		drive.wander()
	drive.cruise = 26.0 if _searching else 15.0


## Go and look at a spot, then around it.
func search_at(goal: Dictionary) -> void:
	start(Job.SEARCH)
	move = Move.ROAD
	if goal.is_empty() or drive.go_to(goal, 12.0) == INF:
		drive.wander()
		return
	_searching = true
	_plan_t = 14.0


func retire() -> void:
	drive.release()
