class_name MissionRun
extends RefCounted
## One job in progress, on the host. A job is a list of steps; each does one thing and hands over to the next.
##
## Every step takes: do (which kind), text (objective line; {n} {total} are filled in), say (radio on entry), done (radio on
## completion), beats [[seconds, lines]], close [metres, lines], on {count: lines}, heat (added on entry), foes [groups],
## time (limit, s) with late (why it failed), clock (limit over several steps, 0 stops it), cp (true: a failure restarts here),
## retry (radio when it does), wing (Pip flies with you), no_cruise, patrols (false: none come because of Heat), loot (credits this step puts in the bag).
## Kinds:
##   launch                              somebody takes off
##   fly {at, radius}                    a ship gets there            drive {at, radius}   a car does
##   land {island}                       somebody is down on the island
##   hold {at: [..], need, hold, prompt, kind, alarm_on: touch|done, alarm, ship}   use targets in any order, together or apart
##   drill {at, time, alarm}             plant it, then stay close while it works
##   truck {island, from, to}            ram it until it spills        convoy {lane: [a, b], start, stop, spec}  shoot it until it stops
##   crates {at, n, need, label}         tractor in what is floating   kill {waves: [[group, ..], ..]}
##   race {island, pace}                 beat the rival                relic {cloud}
##   escape                              lose the law                  extract {island}     load up, take off, get clear
##   wait {time}                         hold out
## Places (at): Vector3 | {island, place, i, offset} | {island, deg, r} a road out that way | {cloud, offset} | {lane: [a, b], t, offset} | {last: true, offset}
##   | {ahead: metres} of the crew | {off: island, offset} | {island, race: rival} the start line of their race

const PUBLIC := [&"id", &"title", &"giver", &"kind", &"island", &"payout", &"tier", &"brief", &"story", &"distance_text", &"replay"]
const NEAR_PAD := 260.0

var def: Dictionary
var host: Node                     ## Missions
var x: MissionExtras
var steps: Array
var i := -1
var step: Dictionary = {}
var t := 0.0
var targets: Array[Dictionary] = []
var done_n := 0
var need := 0
var carry := {}                    ## peer -> credits of loot on them
var banked := 0                    ## handed over, can't be lost
var away := {}                     ## peers whose loot is off the island
var progress := 0.0
var dirty := true
var focus := 0                     ## entity the objective is about
var group: Array = []              ## entity ids that have to go
var last_pos := Vector3.ZERO
var fragile := -1.0                ## 0..1 what is left of delicate cargo
var alarm_at: Variant = null       ## where a bell is ringing
var expected := 0
var elapsed := 0.0

var _key := 0
var _beat := 0
var _closed := false
var _phase := 0
var _wave := 0
var _limit := -1.0
var _clock := -1.0
var _clock_late := ""
var _cp := {}
var _dead_t := -1.0
var _why := ""
var ease_off := 0                  ## setbacks in a row at checkpoint _ease_at
var _ease_at := -1
var _rang := false
var _no_law_t := 0.0


func _init(d: Dictionary, missions: Node) -> void:
	def = d
	host = missions
	x = missions.extras
	steps = d.steps
	for s: Dictionary in steps: expected += int(s.get("loot", 0))


static func public(d: Dictionary) -> Dictionary:
	var out := {}
	for k: StringName in PUBLIC:
		if d.has(k): out[k] = d[k]
		elif d.has(String(k)): out[k] = d[String(k)]
	return out


## Loot jobs pay for the loot that made it; everything else pays what was agreed.
func payout() -> int:
	if expected <= 0:
		return int(def.payout)
	return roundi(float(def.payout) * clampf(float(total_loot()) / expected, 0.0, 1.0) / 10.0) * 10


func total_loot() -> int:
	var n := banked
	for p: int in carry: n += carry[p]
	return n


func time_left() -> float:
	if _limit > 0.0 and _clock > 0.0: return minf(_limit, _clock)
	return maxf(_limit, _clock)


# ================================================================== steps
func advance() -> void:
	if not step.is_empty():
		_say(step.get("done", []))
	_close_step()
	i += 1
	if i >= steps.size():
		host.finish(true)
		return
	_enter(false)


func _close_step() -> void:
	targets.clear()
	group = []
	focus = 0
	alarm_at = null
	progress = 0.0


func _enter(again: bool) -> void:
	step = steps[i]
	t = 0.0; _beat = 0; _closed = false; _phase = 0; _wave = 0; done_n = 0; need = 0; _rang = false; _no_law_t = 0.0
	_limit = float(step.get("time", -1.0))
	if step.has("clock"):
		_clock = float(step.clock) if float(step.clock) > 0.0 else -1.0
		_clock_late = step.get("late", "Too slow")
	if step.get("cp", false) and not again:
		_cp = {i = i, carry = carry.duplicate(), banked = banked, clock = _clock, fragile = fragile}
	if step.has("fragile"):
		fragile = 1.0 if step.fragile else -1.0
	x.wing(step.wing if step.has("wing") else x.wing_on)
	_say(step.get("retry", []) if again and step.has("retry") else step.get("say", []))
	if step.has("heat"):
		_alarm(heat_due(float(step.heat), Heat.level + Heat.progress), _crew_pos())
	for g: Dictionary in step.get("foes", []):
		x.spawn_group(_placed(g))
	dirty = true
	match step.do:
		"fly", "drive":
			_target(spot(step.at), {})
		"hold":
			for a: Variant in step.at:
				_target(spot(a), {prompt = step.get("prompt", "Take it"), hold = float(step.get("hold", 1.0)), ship = step.get("ship", false), radius = float(step.get("radius", 62.0 if step.get("ship", false) else 11.0))})
			need = int(step.get("need", targets.size()))
		"drill":
			_target(spot(step.at), {prompt = "Plant the drill", hold = 1.2, radius = 14.0})
		"relic":
			_target(Transform3D(Basis.IDENTITY, Db.CLOUDS[step.cloud].pos), {prompt = "Listen to the rock", hold = 3.0, ship = true, radius = 62.0, owned = Db.CLOUDS[step.cloud].relic})
		"truck":
			var isl := Game.world.island(step.island)
			focus = x.spawn_truck(step.island, spot({island = step.island, place = "truck_depot", i = int(step.get("from", 0))}).origin, spot({island = step.island, place = "truck_depot", i = int(step.get("to", 1))}).origin, {name = step.get("name", "Bullion truck"), loot = 0, wait_for = 320.0, speed = 17.0 - 1.2 * _mercy(), armor = 1.0 - 0.15 * _mercy()})
			last_pos = isl.global_position
		"convoy":
			var spec: Dictionary = (step.get("spec", {}) as Dictionary).duplicate()
			spec.escorts = eased_count(int(spec.escorts), Net.roster.size(), _mercy()) if int(spec.get("escorts", 0)) > 0 else 0
			spec.skill = maxf(float(spec.get("skill", 0.4)) - 0.07 * _mercy(), 0.15)
			focus = x.spawn_convoy(step.lane, float(step.start), float(step.stop), spec)
		"crates":
			_spill()
		"kill":
			_next_wave()
		"race":
			_lose_the_law() # nobody races with the police on the grid
			x.start_race(step, _nearest_driver(MissionExtras.race_line(step)), 0.03 + 0.08 * _mercy())


func _next_wave() -> void:
	for g: Dictionary in step.waves[_wave]:
		var ids := x.spawn_group(_placed(g))
		if not g.get("ally", false): group.append_array(ids)
	need = 0
	for w: Array in step.waves:
		for g: Dictionary in w: need += _how_many(g) if not g.get("ally", false) else 0
	_wave += 1
	dirty = true


## Where and how many. One pilot alone meets one fewer than a crew does, and every try at the same spot goes a little easier.
func _placed(g: Dictionary) -> Dictionary:
	var d := g.duplicate()
	d.pos = spot(g.at).origin
	if not g.get("ally", false):
		d.count = _how_many(g)
		d.skill = maxf(float(g.get("skill", 0.4)) - 0.07 * _mercy(), 0.15)
		if g.has("hull"): d.hull = eased_hull(float(g.hull), Net.roster.size(), _mercy())
	return d


## A step says how hot it should be, not how much hotter: arriving with the law already behind you only adds a little.
static func heat_due(want: float, have: float) -> float:
	return maxf(want - have, 0.25) if want > 0.0 else 0.0


## patrols = false on a step keeps them away; so does a step that brings Lancers of its own.
static func brings_law(s: Dictionary) -> bool:
	if not s.get("patrols", true): return true
	if s.get("do", "") == "convoy": return int(s.get("spec", {}).get("escorts", 0)) > 0 # the lane patrol turns up once the robbery is done
	return s.get("do", "") == "kill" and (s.waves as Array).any(func(w: Array) -> bool: return w.any(func(g: Dictionary) -> bool: return g.get("faction", &"") == &"law"))


func _how_many(g: Dictionary) -> int:
	var alone := Net.roster.size() <= 1 and g.has("solo")
	return eased_count(int(g.solo) if alone else int(g.get("count", 1)), 2 if alone else Net.roster.size(), _mercy())


## Bosses: only what they have beyond an ordinary ship gets thinner.
static func eased_hull(hull: float, crew: int, mercy: int) -> float:
	return 1.0 + (hull - 1.0) * (0.7 if crew <= 1 else 1.0) * (1.0 - 0.15 * mercy)


static func eased_count(n: int, crew: int, mercy: int) -> int:
	return maxi(n - (1 if crew <= 1 and n >= 3 else 0) - mercy / 2, 1)


## Setbacks in a row at the checkpoint we are playing from, 0 to 4.
func _mercy() -> int: return mini(ease_off, 4) if not _cp.is_empty() and _ease_at == _cp.i else 0


func _spill() -> void:
	var n: int = step.n
	need = int(step.get("need", n))
	var at := spot(step.get("at", {last = true})).origin
	if not step.has("at") or (step.at is Dictionary and step.at.has("last")): group = x.adopt_crates(at, n, _on_crate)
	for k in range(group.size(), n):
		var out := Vector3.UP.rotated(Vector3.FORWARD, 0.8 + 0.5 * k).rotated(Vector3.UP, TAU * k / n)
		var id := x.spawn_crate(at + out * (14.0 + 7.0 * k), out * 5.0, step.get("label", "Cargo"), _on_crate)
		group.append(id)
	focus = 0


func tick(dt: float) -> void:
	t += dt
	elapsed += dt
	if _dead_t > 0.0:
		_dead_t -= dt
		if _dead_t <= 0.0: _restart()
		return
	if _limit > 0.0:
		_limit -= dt
		if _limit <= 0.0:
			_limit = -1.0
			if step.do == "wait": advance()
			else: setback(step.get("late", "Too slow"))
			return
	if _clock > 0.0:
		_clock -= dt
		if _clock <= 0.0:
			_clock = -1.0
			setback(_clock_late)
			return
	_chatter()
	if fragile >= 0.0: progress = fragile
	match step.do:
		"launch":
			for s: Ship in _ships():
				if s.state == Ship.State.FLYING: advance(); return
		"fly":
			if _near(targets[0].pos, _ships(true)) < float(step.get("radius", 140.0)): advance()
		"drive":
			if _near(targets[0].pos, _cars()) < float(step.get("radius", 16.0)): advance()
		"land":
			for s: Ship in _ships():
				if s.state == Ship.State.LANDED and Db.island_at(s.global_position) == step.island: advance(); return
		"hold", "relic":
			if done_n >= maxi(need, 1): advance()
		"drill": _drill(dt)
		"truck": _truck()
		"convoy": _convoy()
		"crates":
			if done_n >= need: advance()
			elif _present(group).is_empty(): setback("The cargo is gone")
		"kill":
			var alive := _present(group)
			if alive.size() != group.size():
				done_n += group.size() - alive.size()
				group = alive
				dirty = true
			if alive.size() <= (int(step.get("overlap", 0)) if Net.roster.size() > 1 else 0) and _wave < step.waves.size(): _next_wave()
			elif alive.is_empty(): advance()
		"race": _race()
		"escape": _escape(dt)
		"extract": _extract()


## Radio that belongs to a moment inside the step.
func _chatter() -> void:
	var beats: Array = step.get("beats", [])
	if _beat < beats.size() and t >= float(beats[_beat][0]):
		_say(beats[_beat][1])
		_beat += 1
	if step.has("close") and not _closed and not targets.is_empty():
		var d := INF
		for g in targets:
			if not g.done: d = minf(d, _near(g.pos, _ships(true) + _cars()))
		if d < float(step.close[0]):
			_closed = true
			_say(step.close[1])


func _drill(dt: float) -> void:
	if _phase == 0:
		return
	var close := _near(targets[0].pos, _cars()) < 48.0
	var was := progress
	if close: progress = minf(progress + dt / float(step.time_to_open), 1.0)
	if close != (_phase == 1):
		_phase = 1 if close else 2
		dirty = true
	if was < 0.5 and progress >= 0.5: _say(step.get("half", []))
	if progress >= 1.0:
		Combat.fx.rpc(&"explosion", targets[0].pos + Vector3.UP * 2.0, 5.0)
		host.sound(&"vault_open", targets[0].pos)
		advance()


func _truck() -> void:
	var e := Entities.get_entity(focus)
	if e: last_pos = e.global_position
	var at: Variant = x.cracked_at(focus)
	if at != null:
		last_pos = at
		advance()
	elif x.has_arrived(focus):
		setback(step.get("late", "The truck made its delivery"))
	elif e == null:
		advance() # gone, one way or another; its load is where it was last seen
	else:
		progress = x.truck_damage(focus)


func _convoy() -> void:
	var e := Entities.get_entity(focus)
	if e:
		last_pos = e.global_position
		progress = 1.0 - e.hull_ratio()
		if not _rang and (_near(last_pos, _ships(true)) < 1300.0 or progress > 0.01):
			_rang = true
			_alarm(float(step.get("alarm", 1.0)), last_pos)
			_say(step.get("spotted", []))
	if x.is_disabled(focus) or e == null:
		advance()
	elif x.has_arrived(focus):
		setback(step.get("late", "It made port"))


func _race() -> void:
	var r: Dictionary = x.race_state()
	if r.is_empty(): return
	if r.has("gate") and (targets.is_empty() or targets[0].pos != r.gate):
		targets.clear()
		_target(Transform3D(Basis.IDENTITY, r.gate), {gate = true})
		dirty = true
	progress = r.get("progress", 0.0)
	if r.get("over", false):
		x.end_race()
		if r.won: advance()
		else: setback(step.get("late", "Beaten to the line"))


## On wheels only the law calling it off counts. In the air, distance, a danger cloud or another island's pads will do.
func _escape(dt: float) -> void:
	if Heat.level == 0 and Heat.state == Heat.State.CLEAR:
		advance()
		return
	var from: Vector3 = Db.ISLANDS[StringName(step.get("island", def.island))].pos
	var flying := _ships(true)
	var clear := not flying.is_empty()
	for s: Ship in flying:
		if carry.is_empty() or carry.has(s.owner_peer):
			clear = clear and (s.global_position.distance_to(from) > float(step.get("far", 4200.0)) or DangerClouds.cloud_at(s.global_position) != &"")
	if not clear:
		for s: Ship in _ships():
			var isl := Db.island_at(s.global_position)
			if s.state == Ship.State.LANDED and isl != &"" and isl != StringName(step.get("island", def.island)): clear = true
	if not clear and x.ground() == null and not _cars().is_empty():
		_no_law_t += dt # nobody is policing the streets yet, so nobody can lose them either
		clear = _no_law_t > 12.0
	if clear:
		Heat.clear()
		advance()


func _extract() -> void:
	var isl: StringName = step.get("island", def.island)
	var gone := 0
	var owed := carry.keys() if not carry.is_empty() else []
	for s: Ship in _ships(true):
		if _car_of(s.owner_peer) == null and Db.island_at(s.global_position) != isl:
			gone += 1
			owed.erase(s.owner_peer)
	if gone > 0 and owed.is_empty():
		advance()


# ================================================================== going wrong
## A failure. With a checkpoint the crew picks it up from there, otherwise the job is off.
func setback(reason: String) -> void:
	if _dead_t > 0.0:
		return
	if _cp.is_empty():
		host.finish(false, reason)
		return
	_why = reason
	ease_off = ease_off + 1 if _ease_at == _cp.i else 1
	_ease_at = _cp.i
	_dead_t = 4.5 # long enough for anyone who died to be back on a pad
	_close_step()
	x.cleanup()
	dirty = true


func _restart() -> void:
	_dead_t = -1.0
	i = _cp.i
	carry = (_cp.carry as Dictionary).duplicate(); banked = _cp.banked; _clock = _cp.clock; fragile = _cp.fragile
	for p: int in carry.keys():
		if p not in Net.roster: carry.erase(p)
	away = {}
	_lose_the_law()
	_close_step()
	_enter(true)


func _lose_the_law() -> void:
	if Heat.level > 0: Heat.clear()
	if GroundDirector.instance: GroundDirector.instance.pursuit.give_room()


func _lose(peer: int, why: String) -> void:
	if not carry.has(peer):
		return
	carry.erase(peer)
	dirty = true
	if carry.is_empty() and banked == 0:
		setback(why)
	else:
		Events.notify.emit("%s lost their share of the loot" % Net.callsign(peer), &"bad")


func on_destroyed(e: Node3D) -> void:
	var peer := _peer_of(e)
	if peer <= 0:
		return
	if carry.has(peer):
		_lose(peer, "The loot went down with you")
	elif e is Ship and step.do in ["kill", "convoy", "crates", "wait", "fly", "relic"]:
		for s: Ship in _ships(true):
			if s != e: return # somebody is still up there
		setback("Shot down")


func on_damaged(id: int, amount: float, _source: int) -> void:
	if fragile < 0.0 or _dead_t > 0.0:
		return
	var e := Entities.get_entity(id)
	if not carry.has(_peer_of(e)):
		return
	fragile = maxf(fragile - amount / (260.0 if e is Car else 420.0), 0.0)
	if fragile <= 0.0:
		setback("The cargo is in pieces")


func on_roster() -> void:
	for p: int in carry.keys():
		if p not in Net.roster: # whoever leaves passes the bag to the host
			var n: int = carry[p]
			carry.erase(p)
			carry[1] = int(carry.get(1, 0)) + n
			dirty = true


func on_told(peer: int, what: StringName, arg: Variant) -> void:
	match what:
		&"busted": _lose(peer, "Busted: they kept the loot")
		&"race":
			if step.do == "race": x.on_race(arg)
		&"no_race":
			if step.do == "race": x.race_refused(step, arg == true)
		&"relic":
			if step.do == "relic" and _dead_t < 0.0 and arg == Db.CLOUDS[step.cloud].relic:
				done_n = 1
				_take(peer, int(step.get("loot", 0)))


# ================================================================== targets
func _target(at: Transform3D, o: Dictionary) -> void:
	_key += 1
	var d := {key = _key, pos = at.origin, xform = at, done = false, prompt = "", hold = 0.0, radius = 11.0, ship = step.do in ["fly", "relic"], kind = StringName(step.get("kind", step.do))}
	d.merge(o, true)
	targets.append(d)


func on_marker(peer: int, key: int, used: bool) -> void:
	for g in targets:
		if g.key != key or g.done: continue
		if not used:
			if step.get("alarm_on", "") == "touch" and not _rang: _ring(g.pos)
			return
		if step.do == "drill":
			g.prompt = "" # planted: from here on it only needs company
			_phase = 1
			_ring(g.pos)
			_say(step.get("planted", []))
			dirty = true
			return
		g.done = true
		done_n += 1
		dirty = true
		var each := roundi(float(step.get("loot", 0)) / targets.size())
		if step.get("bank", false):
			banked += int(carry.get(peer, 0)); carry.erase(peer)
			if carry.is_empty(): done_n = maxi(need, 1)
		else:
			_take(peer, each)
		if step.get("alarm_on", "") == "done": _ring(g.pos)
		_say(step.get("on", {}).get(done_n, []) if done_n < maxi(need, 1) else [])
		host.sound(&"hack_done" if step.get("kind") == "hack" else &"loot_bag", g.pos)
		return


func _on_crate(peer: int) -> void:
	if step.do != "crates" or _dead_t > 0.0: return
	done_n += 1
	_take(peer, roundi(float(step.get("loot", 0)) / maxi(need, 1)) if done_n <= need else 0)
	if done_n < need: _say(step.get("on", {}).get(done_n, []))
	dirty = true


func _take(peer: int, credits: int) -> void:
	if credits > 0:
		carry[peer] = int(carry.get(peer, 0)) + credits
		dirty = true


func _ring(pos: Vector3) -> void:
	_rang = true
	alarm_at = pos
	_say(step.get("alarm_say", []))
	_alarm(float(step.get("alarm", 1.0)), pos)
	dirty = true


func _alarm(amount: float, pos: Vector3) -> void:
	amount *= 1.0 - 0.12 * _mercy()
	if amount > 0.0: x.alarm(amount, pos)


# ================================================================== what everyone sees
func view() -> Dictionary:
	var marks := []
	for g in targets:
		marks.append(g.duplicate())
	if _dead_t > 0.0: marks = []
	return {active = public(def), objective = _objective(), loot = total_loot(), carry = carry.duplicate(), expected = expected,
		cargo = def.get("cargo", &"bag"), markers = marks, alarm = alarm_at, no_cruise = step.get("no_cruise", false)}


func _objective() -> Dictionary:
	var o := {text = _text(), kind = &"goto", island = _where(), aim = &"targets", entity = focus, group = group.duplicate(),
		progress = progress, time_left = time_left(), count = 0, total = 0, pos = null, air = false}
	if _dead_t > 0.0:
		o.text = _why; o.aim = &"none"; o.time_left = -1.0
		return o
	match step.do:
		"launch", "wait": o.aim = &"none"
		"fly": o.air = true
		"land": o.kind = &"land"; o.aim = &"pad"
		"hold":
			o.kind = StringName(step.get("kind", "steal")); o.air = step.get("ship", false)
			o.count = done_n; o.total = need if need > 1 else 0
		"relic": o.kind = &"steal"; o.air = true
		"drill": o.kind = &"hack"
		"truck": o.kind = &"chase"; o.aim = &"entity"
		"convoy": o.kind = &"chase"; o.aim = &"entity"
		"crates": o.kind = &"steal"; o.aim = &"group"; o.count = done_n; o.total = need
		"kill": o.kind = &"kill"; o.aim = &"group"; o.count = done_n; o.total = need
		"race": o.kind = &"goto"
		"escape": o.kind = &"escape"; o.aim = &"none"
		"extract": o.kind = &"escape"; o.aim = &"extract"
	return o


## The island this step sends people to: what it says, else where its targets are, else the job's own.
func _where() -> StringName:
	if step.has("island"): return step.island
	var at: Variant = step.get("at")
	if at is Array: at = at[0]
	return StringName(at.get("island", def.island)) if at is Dictionary else StringName(def.island)


func _text() -> String:
	var s: String = step.get("text", DEFAULT_TEXT.get(step.do, ""))
	if step.do == "drill" and _phase == 1: s = "Keep the car close while the drill works"
	elif step.do == "drill" and _phase == 2: s = "The drill has stopped: get back to it"
	elif step.do == "land" and not step.has("text"): s = "Land at %s" % Db.ISLANDS[step.island].name
	return s.replace("{n}", str(done_n)).replace("{total}", str(need)).replace("{left}", str(need - done_n))

const DEFAULT_TEXT := {"launch": "Take off", "escape": "Lose the law", "extract": "Get the loot off the island", "crates": "Tractor in the cargo", "kill": "Clear the sky"}


func _say(lines: Array) -> void:
	if not lines.is_empty(): host.talk(lines, i)


# ================================================================== the crew and the world
func _ships(flying: bool = false) -> Array:
	return Entities.all_of(&"ship").filter(func(s: Ship) -> bool: return s.owner_peer > 0 and s.state != Ship.State.DEAD and (not flying or s.state == Ship.State.FLYING))


func _cars() -> Array:
	return Entities.all_of(&"car").filter(func(c: Car) -> bool: return c.owner_peer > 0 and not c.dead)


func _car_of(peer: int) -> Car:
	for c: Car in _cars():
		if c.owner_peer == peer: return c
	return null


static func _near(pos: Vector3, who: Array) -> float:
	var d := INF
	for e: Node3D in who: d = minf(d, e.global_position.distance_to(pos))
	return d


## 0 for anything no human is driving.
static func _peer_of(e: Node3D) -> int:
	return int(e.owner_peer) if e is Ship or e is Car else 0


func _present(ids: Array) -> Array:
	return ids.filter(func(id: int) -> bool:
		var e := Entities.get_entity(id)
		return e != null and not x.is_gone(id) and not (e is Ship and e.state == Ship.State.DEAD) and not (e is Car and e.dead) and not (e is Pickup and e.taken))


func _nearest_driver(line: Transform3D) -> int:
	var best := 0
	var d := 2500.0 # anywhere on the island: races put you on the grid themselves
	for c: Car in _cars():
		if c.global_position.distance_to(line.origin) < d:
			best = c.owner_peer; d = c.global_position.distance_to(line.origin)
	return best


func _crew_pos() -> Vector3:
	var c := _cars() + _ships()
	return c[0].global_position if not c.is_empty() else Db.ISLANDS[def.island].pos


func spot(at: Variant) -> Transform3D:
	if at is Vector3:
		return Transform3D(Basis.IDENTITY, at)
	var d: Dictionary = at
	var out := Transform3D.IDENTITY
	if d.has("race"):
		out = MissionExtras.race_line({island = d.island, rival = d.race, i = d.get("i", 0)})
	elif d.has("place"):
		out = Game.world.island(d.island).place(StringName(d.place), int(d.get("i", 0)))
	elif d.has("deg"):
		var isl := Game.world.island(d.island)
		var a := deg_to_rad(float(d.deg))
		var n := isl.roads.nearest(isl.global_position + Vector3(cos(a), 0, sin(a)) * float(isl.def.radius) * float(d.get("r", 0.7)), 700.0)
		out.origin = n.pos if not n.is_empty() else isl.global_position
	elif d.has("pad"):
		out = Game.world.island(d.island).pads[int(d.pad) % Game.world.island(d.island).pads.size()].global_transform
	elif d.has("cloud"):
		out.origin = Db.CLOUDS[d.cloud].pos
	elif d.has("lane"):
		out.origin = (Db.ISLANDS[d.lane[0]].pos as Vector3).lerp(Db.ISLANDS[d.lane[1]].pos, float(d.get("t", 0.5)))
	elif d.has("last"):
		out.origin = last_pos
	elif d.has("ahead"): # of whoever is flying, so a fight starts in front of them
		var s := _ships(true)
		if s.is_empty(): s = _ships()
		if not s.is_empty(): out.origin = s[0].global_position - s[0].global_basis.z * float(d.ahead)
	elif d.has("off"): # metres out from an island's centre
		out.origin = Db.ISLANDS[d.off].pos
	return out.translated_local(d.get("offset", Vector3.ZERO))
