class_name MissionExtras
extends RefCounted
## Host only. Everything a job needs that drives or flies by itself: targets, ambushes, trucks, freighters, a rival, Pip.
## AirDirector, GroundDirector and Races do the work when they are in the world. Without them simple pilots and
## drivers in here keep every job playable.

const PIP := {ship = &"kestrel", name = "Pip Marrow"}
const LINGER := 14.0               ## s that leftovers of a finished job stay around

var wing_on := false
var _pip := 0
var _pip_t := 0.0
var _pilots := {}                  ## entity id -> {mode: hunt | haul | wing, ...}
var _drivers := {}                 ## entity id -> {path, idx, speed, loop}
var _mine: Array[int] = []         ## despawned when the job (or this attempt at it) ends
var _bye: Array = []               ## [entity id, s left]
var _cracked := {}                 ## truck id -> Vector3
var _disabled := {}                ## convoy id -> true
var _arrived := {}                 ## convoy or truck id -> true
var _tags := {}                    ## director's groups: tag -> ids
var _gone := {}                    ## ids their director has written off
var _truck_start := {}
var _wired := {}
var _race := {}
var _rng := RandomNumberGenerator.new()


func air() -> Node:
	return _director(&"spawn_group", {&"convoy_disabled": func(id: int) -> void: _disabled[id] = true, &"convoy_arrived": func(id: int) -> void: _arrived[id] = true,
		&"group_cleared": func(tag: StringName) -> void: for id: int in _tags.get(tag, []): _gone[id] = true})


func ground() -> Node:
	return _director(&"spawn_truck", {&"truck_cracked": func(id: int, pos: Vector3) -> void: _cracked[id] = pos, &"truck_arrived": func(id: int) -> void: _arrived[id] = true})


## Directors are children of the world, known by what they can do.
func _director(can: StringName, signals: Dictionary) -> Node:
	if _wired.has(can) and is_instance_valid(_wired[can]):
		return _wired[can]
	for n in Game.world.get_children() if Game.world else []:
		if n.has_method(can):
			_wired[can] = n
			for s: StringName in signals:
				if n.has_signal(s): n.connect(s, signals[s])
			return n
	return null


func alarm(amount: float, pos: Vector3) -> void:
	var g := ground()
	var isl := Db.island_at(pos, 600.0)
	if isl != &"" and int(Db.ISLANDS[isl].police) == 0:
		# Nobody reports crimes on a lawless rock; when the law comes there it is because somebody sent for it.
		Heat.add(amount, &"lancers", pos) # by air: there are no police on the streets here
	elif g and g.has_method(&"alarm") and isl != &"":
		g.call(&"alarm", pos, amount)
	else:
		Heat.add(amount, &"alarm", pos)


# ================================================================== ships
## spec: {tag, ship, count, pos: Vector3, faction, name, spread, alt, skill 0..1, hull: multiplier}
func spawn_group(spec: Dictionary) -> Array:
	var ids: Array = []
	var a := air()
	if a and not spec.get("own", false):
		var lead := _crew_ship()
		var full := {relentless = true, leash = 6000.0, ace = float(spec.get("hull", 1.0)) > 1.5}
		if lead:
			full.facing = (spec.pos as Vector3).direction_to(lead.global_position)
			if spec.at is Dictionary and spec.at.has("ahead"): full.target = lead.entity_id
		full.merge(spec, true)
		ids = a.call(&"spawn_group", full)
		for id: int in ids: _toughen(Entities.get_entity(id) as Ship, float(spec.get("hull", 1.0)))
		if spec.has("tag"): _tags[StringName(spec.tag)] = ids
		return ids
	var n := int(spec.get("count", 1))
	for k in n:
		var at: Vector3 = spec.pos + Vector3.RIGHT.rotated(Vector3.UP, TAU * k / n) * float(spec.get("spread", 70.0)) + Vector3.UP * (k % 3 - 1) * 18.0
		var s := _ship(spec.get("ship", &"dart"), at, spec.get("faction", Tuning.FACTION_PIRATE), spec.get("name", ""), float(spec.get("hull", 1.0)))
		_pilots[s.entity_id] = {mode = &"hunt", skill = float(spec.get("skill", 0.4)), home = spec.pos, brk = 0.0, away = Vector3.ZERO}
		ids.append(s.entity_id)
	return ids


func _ship(id: StringName, at: Vector3, faction: StringName, name: String, tough: float = 1.0) -> Ship:
	var b := Db.default_ship_build(id)
	b.float_altitude = at.y
	b.paint = Color("26304a") if faction == Tuning.FACTION_LAW else Color("4a3a30") if faction == Tuning.FACTION_PIRATE else b.paint
	if id == &"kestrel": b.paint = Color("ff7043"); b.paint2 = Color("fff1e0"); b.glow = Color("ff9e5e")
	var lead := _crew_ship()
	var look := (lead.global_position - at) if lead else -at
	look.y = 0.0
	var d := {build = b, faction = faction, xform = Transform3D(Basis.looking_at(look.normalized() if look.length() > 1.0 else Vector3.FORWARD), at)}
	if name != "": d.name = name
	var s := Entities.spawn(&"ship", d) as Ship
	_toughen(s, tough)
	_mine.append(s.entity_id)
	return s


func _toughen(s: Ship, by: float) -> void:
	if s and by != 1.0:
		s.hull *= by
		s.stats.hull *= by


func is_gone(id: int) -> bool: return _gone.has(id)


## A freighter on its way somewhere, with company. lane: [from, to] island ids, start and stop: 0..1 along it.
## spec: {name, escorts: count, escort_ship, escort_faction, crates, skill, tag, speed 0..1}
func spawn_convoy(lane: Array, start: float, stop: float, spec: Dictionary) -> int:
	var a := air()
	if a and a.has_method(&"convoy"):
		var full := {loot = 0, start = start, escort_ship = &"lancer", escort_faction = Tuning.FACTION_LAW}
		full.merge(spec, true)
		var id: int = a.call(&"convoy", lane[0], lane[1], full)
		if id > 0: return id
	var p0: Vector3 = Db.ISLANDS[lane[0]].pos
	var p1: Vector3 = Db.ISLANDS[lane[1]].pos
	var from := p0.lerp(p1, start) + Vector3.UP * 30.0
	var to := p0.lerp(p1, stop)
	var f := _ship(&"freighter", from, Tuning.FACTION_CIVIL, spec.get("name", "Mail Freighter"), 0.6)
	f.look_at_from_position(from, to)
	f.linear_velocity = from.direction_to(to) * Tuning.SHIP_SPEED * float(spec.get("speed", 0.5))
	_pilots[f.entity_id] = {mode = &"haul", to = to, speed = float(spec.get("speed", 0.5)), arrived = false}
	var n := int(spec.get("escorts", 2))
	for k in n:
		var e := _ship(spec.get("escort_ship", &"lancer"), from + Vector3(120.0 * (1 if k % 2 else -1), 30.0, 60.0 * k), spec.get("escort_faction", Tuning.FACTION_LAW), "")
		_pilots[e.entity_id] = {mode = &"hunt", skill = float(spec.get("skill", 0.35)), guard = f.entity_id, home = from, brk = 0.0, away = Vector3.ZERO}
	return f.entity_id


func is_disabled(id: int) -> bool: return _disabled.has(id)
func has_arrived(id: int) -> bool: return _arrived.has(id) or _pilots.get(id, {}).get("arrived", false)


## Crates that broke loose by themselves near a place, so a robbed freighter's own cargo is what gets collected.
func adopt_crates(at: Vector3, most: int, taken: Callable) -> Array:
	var ids: Array = []
	for p: Pickup in Entities.all_of(&"pickup"):
		if ids.size() < most and not p.taken and p.repair <= 0.0 and p.global_position.distance_to(at) < 400.0:
			p.collected.connect(taken)
			p.ttl = 0.0
			ids.append(p.entity_id); _mine.append(p.entity_id)
	return ids


func spawn_crate(at: Vector3, vel: Vector3, label: String, taken: Callable) -> int:
	var p := Entities.spawn(&"pickup", {pos = at, velocity = vel, loot = 0, label = label, ttl = 0.0}) as Pickup
	p.collected.connect(taken)
	_mine.append(p.entity_id)
	return p.entity_id


func wing(on: bool) -> void:
	wing_on = on
	if not on and _pip != 0:
		_bye.append([_pip, 6.0])
		_pip = 0


# ================================================================== the truck
func spawn_truck(island: StringName, from: Vector3, to: Vector3, opts: Dictionary) -> int:
	var g := ground()
	if g:
		var id: int = g.call(&"spawn_truck", island, from, to, opts)
		if id > 0:
			_mine.append(id)
			return id
	var roads := Game.world.island(island).roads
	var path := roads.find_path(from, to)
	var c := _car(&"armored", path, opts.get("name", "Bullion truck"), Tuning.FACTION_CIVIL, 4.0)
	_drivers[c.entity_id] = {path = path, idx = 1, speed = 21.0, island = island}
	_truck_start[c.entity_id] = c.armor
	return c.entity_id


func _car(id: StringName, path: PackedVector3Array, name: String, faction: StringName, lane: float) -> Car:
	var dir := path[0].direction_to(path[mini(3, path.size() - 1)])
	dir.y = 0.0
	var at := path[0] + dir.cross(Vector3.UP).normalized() * lane + Vector3.UP * 1.2
	var b := Db.default_car_build(id)
	if id == &"seraph": b.paint = Color("dff2ff"); b.paint2 = Color("7fb8ff"); b.neon = Color("bfe6ff"); b.finish = &"pearl"; b.upgrades.tires = 2
	if id == &"armored": b.issue = &"bond"; b.plate = "VAULT %d" % randi_range(1, 19)
	else: b.issue = &"mirrorlake"; b.plate = CarPlate.clean(name.get_slice(" ", 0))
	var c := Entities.spawn(&"car", {build = b, name = name, faction = faction, xform = Transform3D(Basis.looking_at(dir.normalized()), at)}) as Car
	_mine.append(c.entity_id)
	return c


func cracked_at(id: int) -> Variant: return _cracked.get(id)


func truck_damage(id: int) -> float:
	var c := Entities.get_entity(id) as Car
	if c == null: return 1.0
	return clampf((1.0 - c.armor_ratio()) / (0.55 if _truck_start.has(id) else 1.0), 0.0, 1.0)


# ================================================================== the race
## Prefers a real race on that island, started by whoever is at the line. Otherwise: gates along the roads and a rival
## who drives them too. The best race is one with the right rival in it.
static func find_race(isl: StringName, rival: StringName) -> Dictionary:
	var best := {}
	var score := 0
	for r: Dictionary in Races.list(isl):
		var kind := StringName(r.get("kind", ""))
		var n := (4 if StringName(r.get("rival", &"")) == rival else 0) + (2 if kind == &"sprint" else 1 if kind in [&"circuit", &"outrun"] else -9)
		if n > score: best = r; score = n
	return best


static func race_line(step: Dictionary) -> Transform3D:
	var r := find_race(step.island, step.get("rival", &""))
	return r.start if r.get("start") is Transform3D else Game.world.island(step.island).place(&"race_start", int(step.get("i", 0)))


## ease: taken off the skill of everybody in it, after losing it before.
func start_race(step: Dictionary, starter: int, ease := 0.0) -> void:
	_race = {}
	var r := find_race(step.island, step.get("rival", &""))
	if r.is_empty() or starter == 0:
		own_race(step)
	else:
		_race = {id = r.id, real = true, over = false, won = false, who = starter, tries = 0, again = 0.0, ease = ease, against = StringName(step.get("rival", &"nobody"))}
		Races.host.ease = ease
		Missions.ask_race(starter, r.id)


## The last race may still be showing its results, or the driver is rolling. Keep asking before settling for less.
## patience: they are busy with the police or on foot, and will be ready when that is over.
func race_refused(step: Dictionary, patience := false) -> void:
	if not _race.get("real", false): return
	if patience:
		_race.again = 4.0
		return
	_race.tries += 1
	if _race.tries > 14: own_race(step)
	else: _race.again = 1.5


func own_race(step: Dictionary) -> void:
	var isl: StringName = step.island
	var island := Game.world.island(isl)
	var from: Vector3 = island.place(&"race_start", int(step.get("i", 0))).origin
	var path := PackedVector3Array()
	var last := from
	for k: float in step.get("course", [0.33, 0.66, 1.0]):
		var a := atan2(from.z - island.global_position.z, from.x - island.global_position.x) + k * TAU * 0.6
		var n := island.roads.nearest(island.global_position + Vector3(cos(a), 0, sin(a)) * float(island.def.radius) * 0.62, 700.0)
		var leg := island.roads.find_path(last, n.pos)
		for p in leg:
			if path.is_empty() or path[path.size() - 1].distance_to(p) > 1.0: path.append(p)
		last = n.pos
	var gates := PackedVector3Array()
	var run := 0.0
	for k in range(1, path.size()):
		run += path[k].distance_to(path[k - 1])
		if run > 210.0 or k == path.size() - 1:
			gates.append(path[k]); run = 0.0
	var c := _car(&"seraph", path, Db.character(step.get("rival", &"")).name, Tuning.FACTION_CREW, 3.0)
	_drivers[c.entity_id] = {path = path, idx = 1, speed = float(step.get("pace", 27.0)), wait = 4.0}
	_race = {real = false, gates = gates, at = 0, rival = c.entity_id, over = false, won = false, count = 4.0}


func race_state() -> Dictionary:
	if _race.is_empty() or _race.real: return _race
	return {gate = _race.gates[mini(_race.at, _race.gates.size() - 1)], progress = float(_race.at) / _race.gates.size(), over = _race.over, won = _race.won}


func on_race(r: Dictionary) -> void:
	if _race.get("real", false) and (not r.has("id") or r.id == _race.id):
		_race.over = true
		_race.won = r.get("won", false) or _race.get("against", &"") in r.get("beat", []) # it is them we came to beat, not the whole field


func end_race() -> void: _race = {}


func _tick_race(dt: float) -> void:
	if _race.is_empty() or _race.over: return
	if _race.real:
		if _race.again > 0.0:
			_race.again -= dt
			if _race.again <= 0.0:
				Races.host.ease = _race.ease
				Missions.ask_race(_race.who, _race.id)
		return
	if _race.count > -1.0:
		var was := ceili(_race.count)
		_race.count -= dt
		if ceili(_race.count) != was and ceili(_race.count) in [3, 2, 1, 0]: Missions.count_down(ceili(_race.count))
		return
	for c: Car in Entities.all_of(&"car"):
		if c.owner_peer > 0 and c.global_position.distance_to(_race.gates[_race.at]) < 24.0:
			_race.at += 1
			Missions.sound(&"checkpoint", c.global_position)
			if _race.at >= _race.gates.size():
				_race.over = true; _race.won = true
				return
	if _drivers.get(_race.rival, {}).get("finished", false):
		_race.over = true


# ================================================================== every tick
func tick(dt: float) -> void:
	for k in range(_bye.size() - 1, -1, -1):
		_bye[k][1] -= dt
		if _bye[k][1] <= 0.0:
			if Entities.get_entity(_bye[k][0]): Entities.despawn(_bye[k][0])
			_pilots.erase(_bye[k][0]); _drivers.erase(_bye[k][0])
			_bye.remove_at(k)
	_tick_race(dt)
	_tick_pip(dt)
	for id: int in _pilots.keys():
		var s := Entities.get_entity(id) as Ship
		if s == null or s.state == Ship.State.DEAD:
			_pilots.erase(id)
			if s: _bye.append([id, 3.0])
			continue
		_fly(s, _pilots[id], dt)
	for id: int in _drivers.keys():
		var c := Entities.get_entity(id) as Car
		if c == null:
			_drivers.erase(id)
			continue
		if c.dead or (_truck_start.has(id) and not _cracked.has(id) and c.armor < _truck_start[id] * 0.45):
			if _truck_start.has(id): _cracked[id] = c.global_position
			c.input = CarInput.new(); c.input.brake = 1.0; c.input.handbrake = true
			_drivers.erase(id)
			_bye.append([id, LINGER])
			continue
		_drive(c, _drivers[id], dt)


func _tick_pip(dt: float) -> void:
	if not wing_on: return
	var lead := _crew_ship()
	if Entities.get_entity(_pip) == null:
		_pip_t -= dt
		if _pip_t <= 0.0 and lead:
			_pip_t = 25.0
			var s := _ship(PIP.ship, lead.global_position + lead.global_basis * Vector3(60.0, 25.0, 90.0), Tuning.FACTION_CREW, PIP.name, 3.0)
			s.linear_velocity = lead.velocity()
			_mine.erase(s.entity_id) # Pip outlives a failed attempt
			_pip = s.entity_id
			_pilots[_pip] = {mode = &"wing", skill = 0.45, home = Vector3.ZERO, brk = 0.0, away = Vector3.ZERO}


## What is left of an attempt fades out of sight instead of blinking away under the player's nose.
func cleanup() -> void:
	var a := air()
	if a and a.has_method(&"dismiss"): # the director's own go home by themselves
		for tag: StringName in _tags: a.call(&"dismiss", tag)
	for id in _mine:
		var e := Entities.get_entity(id)
		if e: _bye.append([id, LINGER if not e is Pickup else 0.0])
	_mine.clear()
	if _pip != 0 and Missions.run == null: wing(false)
	_cracked.clear(); _disabled.clear(); _truck_start.clear(); _arrived.clear(); _tags.clear(); _gone.clear()
	_race = {}


func _crew_ship() -> Ship:
	for s: Ship in Entities.all_of(&"ship"):
		if s.owner_peer > 0 and s.state == Ship.State.FLYING: return s
	return null


# ------------------------------------------------------------------ a pilot of few ideas
func _fly(s: Ship, p: Dictionary, dt: float) -> void:
	var i := s.input
	i.fire = false; i.boost = false
	match p.mode:
		&"haul":
			if _disabled.has(s.entity_id):
				i.throttle = 0.0; i.steer = Vector2.ZERO
				return
			if s.hull_ratio() < 0.35:
				_disabled[s.entity_id] = true
				s.disabled_until = Ship.now() + 600.0
				Combat.fx.rpc(&"explosion", s.global_position + s.global_basis.z * 40.0, 14.0)
				return
			_steer(s, p.to)
			i.throttle = p.speed
			if s.global_position.distance_to(p.to) < 900.0: p.arrived = true
		&"wing":
			var foe := _foe(s, 1300.0)
			if foe: _fight(s, foe, p, dt)
			else: _follow(s)
		_:
			var foe := _foe(s, 3500.0)
			if foe: _fight(s, foe, p, dt)
			else:
				var g := Entities.get_entity(int(p.get("guard", 0)))
				var home: Vector3 = g.global_position + Vector3(90, 30, 0) if g else p.home
				_steer(s, home + Vector3(cos(Time.get_ticks_msec() * 0.0004 + s.entity_id), 0, sin(Time.get_ticks_msec() * 0.0004 + s.entity_id)) * 160.0)
				i.throttle = 0.6


func _foe(s: Ship, reach: float) -> Ship:
	var best: Ship = null
	var best_d := reach
	for o: Ship in Entities.all_of(&"ship"):
		if o.state == Ship.State.FLYING and Tuning.hostile(s.faction, o.faction, Heat.level):
			if DangerClouds.cloud_at(o.global_position) != &"" and o.owner_peer > 0: continue # nobody follows you in there
			var d := s.global_position.distance_to(o.global_position)
			if o.owner_peer > 0: d *= 0.7
			if d < best_d: best = o; best_d = d
	return best


func _fight(s: Ship, foe: Ship, p: Dictionary, dt: float) -> void:
	var d := s.global_position.distance_to(foe.global_position)
	p.brk -= dt
	if d < 90.0 and p.brk <= 0.0:
		p.brk = _rng.randf_range(1.6, 3.0)
		p.away = (s.global_basis * Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-0.4, 0.4), -1.2)).normalized() * 900.0
	if p.brk > 0.0:
		_steer(s, s.global_position + p.away)
		s.input.throttle = 1.0; s.input.boost = s.energy_ratio() > 0.5
		return
	var wob: Vector3 = Vector3(sin(p.brk * 1.7 + s.entity_id), cos(p.brk * 1.3), sin(p.brk * 2.1)) * d * 0.035 * (1.0 - p.skill)
	var aim: Vector3 = Combat.lead(s.global_position, s.velocity(), foe.global_position, foe.velocity(), 650.0) + wob
	var off := _steer(s, aim)
	s.input.throttle = 1.0 if d > 260.0 else 0.65
	s.input.boost = d > 900.0 and s.energy_ratio() > 0.4
	s.input.aim_point = aim
	s.input.fire = d < 620.0 and off < 0.12 and fmod(-p.brk, 1.6) < lerpf(0.5, 1.1, p.skill)


func _follow(s: Ship) -> void:
	var lead := _crew_ship()
	if lead == null:
		s.input.throttle = 0.3
		_steer(s, s.global_position - s.global_basis.z * 300.0 + s.global_basis.x * 60.0)
		return
	var spot := lead.global_position + lead.global_basis.x * 42.0 + Vector3.UP * 8.0
	var d := s.global_position.distance_to(spot)
	if d > 6000.0: # hopelessly behind; Pip took a short cut
		s.global_position = lead.global_position + lead.global_basis * Vector3(80, 20, 250)
		s.linear_velocity = lead.velocity(); s.reset_physics_interpolation()
	_steer(s, spot + lead.velocity() * 1.2 - lead.global_basis.z * 30.0)
	s.input.cruise = d > 500.0 and lead.cruise == Ship.Cruise.ON or (s.input.cruise and d > 350.0)
	s.input.throttle = clampf(lead.speed() / Tuning.SHIP_SPEED + (d - 40.0) / 150.0, 0.0, 1.0)
	s.input.boost = d > 220.0 and s.energy_ratio() > 0.3


## Turns the nose towards a point; returns how far off it is, in radians.
func _steer(s: Ship, at: Vector3) -> float:
	var f := -s.global_basis.z
	var to := s.global_position.direction_to(at)
	var r := f.cross(Vector3.UP)
	r = r.normalized() if r.length_squared() > 0.01 else s.global_basis.x
	var u := r.cross(f)
	s.input.steer = Vector2(clampf(atan2(to.dot(r), to.dot(f)) * 2.2, -1, 1), clampf(asin(clampf(to.dot(u), -1, 1)) * 2.2, -1, 1))
	return f.angle_to(to)


# ------------------------------------------------------------------ a driver who knows the way
func _drive(c: Car, p: Dictionary, dt: float) -> void:
	var i := c.input
	if p.get("wait", 0.0) > 0.0:
		p.wait -= dt
		i.throttle = 0.0; i.handbrake = true
		return
	i.handbrake = false
	var path: PackedVector3Array = p.path
	var here := c.global_position
	while p.idx < path.size() - 1 and here.distance_to(path[p.idx]) < 9.0 + c.speed() * 0.25: p.idx += 1
	if p.idx >= path.size() - 1 and here.distance_to(path[p.idx]) < 14.0:
		if not p.has("island"):
			p.finished = true
			i.throttle = 0.0; i.brake = 1.0
			return
		_rng.randomize()
		var roads := Game.world.island(p.island).roads # a truck without a depot to go to keeps driving
		p.path = roads.find_path(here, roads.random_point(_rng, [&"street", &"highway"]).pos)
		p.idx = mini(1, p.path.size() - 1)
		return
	var at: Vector3 = path[p.idx]
	var ahead: Vector3 = path[mini(p.idx + 2, path.size() - 1)]
	var side := here.direction_to(ahead).cross(Vector3.UP).normalized() * 3.2
	var to := c.global_basis.inverse() * (at + side - here)
	var err := atan2(to.x, -to.z)
	i.steer = clampf(err * 1.8, -1.0, 1.0)
	var bend := here.direction_to(at).angle_to(at.direction_to(ahead)) if ahead != at else 0.0
	var want := float(p.speed) * clampf(1.15 - bend * 0.9 - absf(err) * 0.6, 0.28, 1.0)
	i.throttle = clampf((want - c.speed()) * 0.4, 0.0, 1.0)
	i.brake = clampf((c.speed() - want - 2.0) * 0.15, 0.0, 1.0)
	p.stuck = float(p.get("stuck", 0.0)) + dt if c.speed() < 1.5 else 0.0
	if p.stuck > 3.0:
		p.stuck = 0.0
		c.place(Transform3D(Basis.looking_at(Vector3(at.x - here.x, 0, at.z - here.z).normalized()), at + Vector3.UP * 1.0))
