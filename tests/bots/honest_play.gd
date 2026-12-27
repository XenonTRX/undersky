extends "res://tests/bots/mission_play.gd"
## Plays a job the way a person has to: takes off, flies there, fights what shoots, lands, drives the streets, holds F,
## runs from the police and drives back. No teleporting, no free damage, no cleared heat. Everything is switched on.
##   HEADLESS=1 tools/run.sh --bot=res://tests/bots/honest_play.gd --mission=smash_and_grab --story=1 --fast=4 --max=170
##   --fast=N the same physics N times quicker than real time (headless only)    --aid: hull and armour never run out

const HOVER := 70.0
var ai: AirPilot
var gunner: AirAverage
var driver: RoadDriver
var goal := Vector3.INF           ## where the current vehicle is heading
var replan := 0.0
var slow := 0.0
var look_in := 0.0
var _dt := 0.0
var stats := {air = 0.0, road = 0.0, fight = 0.0, chase = 0.0, deaths = 0, busts = 0, resets = 0, top_heat = 0}
var stuck := 0.0
var ram: Car
var charging := true
var been := Vector3.INF
var skipped := false


func _ready() -> void:
	if Dev.has("fast"):
		var k := int(Dev.opt("fast"))
		Engine.physics_ticks_per_second = 60 * k; Engine.time_scale = k; Engine.max_physics_steps_per_frame = 8 * k
	_go_shopping(int(Dev.opt("story", "0")))
	var sky := DangerClouds.current.get_node_or_null("Hazards") if DangerClouds.current else null
	if sky: sky.child_entered_tree.connect(func(n: Node) -> void: if n is CloudBolt: n.add_to_group(&"cloud_bolts")) # what a player sees glowing
	Events.entity_damaged.connect(func(who: int, amount: float, _src: int, _pos: Vector3) -> void:
		if ram and who == ram.entity_id and amount > 5.0: say("rammed for %.0f, truck at %.0f%%" % [amount, 100.0 * ram.armor_ratio()]))
	Events.notify.connect(func(text: String, _kind: StringName) -> void: if text.begins_with("Hull patched"): stats.kits = int(stats.get("kits", 0)) + 1; say("%s, now %.0f%%" % [text, 100.0 * Game.player.ship.hull_ratio()]))
	Events.race_finished.connect(func(r: Dictionary) -> void:
		say("race over: P%d, %.1f s, I got to %.0f of %.0f m, %d resets" % [r.position, r.time, Races.tracker.run if Races.tracker else -1.0, Races.course.total if Races.course else -1.0, racer.resets if racer else -1]))
	Events.entity_destroyed.connect(func(eid: int, _k: int) -> void:
		if Game.player and Game.player.vehicle and is_instance_valid(Game.player.vehicle) and Game.player.vehicle.entity_id == eid: stats.deaths += 1)
	Events.busted.connect(func() -> void: stats.busts += 1; say("BUSTED heat island '%s', here '%s'" % [Heat.island, Db.island_at(Game.vehicle().global_position) if Game.vehicle() else &"?"]))
	super()


## What the jobs so far have paid for, spent sensibly. --bare keeps the starter gear.
func _go_shopping(story: int) -> void:
	if Dev.has("bare"): return
	if story >= 7:
		Profile.data.ships[&"marlin"] = Db.default_ship_build(&"marlin")
		Profile.data.active_ship = &"marlin"
	Profile.edit_ship(func(b: Dictionary) -> void:
		if story >= 2: b.shield = &"s2"
		if story >= 4: b.reactor = &"r2"
		if story >= 8: b.guns[0] = &"autocannon"; b.guns[1] = &"autocannon")
	Profile.edit_car(func(b: Dictionary) -> void:
		for k: String in b.upgrades.keys(): b.upgrades[k] = 2 if story >= 7 and not k in ["nitro", "weight"] else (1 if story >= 3 else 0))


func _on_done(m: Dictionary, pay: int) -> void:
	say("SUMMARY %s: %.0f s, air %.0f, road %.0f, fighting %.0f, chased %.0f, deaths %d, busts %d, resets %d, top heat %d" % [m.id, t, stats.air, stats.road, stats.fight, stats.chase, stats.deaths, stats.busts, stats.resets, stats.top_heat])
	super(m, pay)


func _physics_process(dt: float) -> void:
	_dt = dt
	super(dt)
	var p := Game.player
	if over or p == null or p.vehicle == null or not is_instance_valid(p.vehicle): return
	stats.top_heat = maxi(stats.top_heat, Heat.level)
	if Heat.level > 0: stats.chase += dt
	if Dev.has("from") and not skipped and Missions.run and t > 1.0: skipped = true; _skip_ahead()
	if Dev.has("trace") and fmod(t, float(Dev.opt("trace"))) < dt:
		var a: Interactable = null
		for m: Dictionary in Missions.view.get("markers", []): if not m.done and a == null: a = _act(m.key)
		say("  .. at %s, %.0f m/s, goal %.0f m off, hull %.0f%%, foes %d, act %s" % [p.vehicle.global_position.round(), p.vehicle.speed(), p.vehicle.global_position.distance_to(goal), 100.0 * (p.ship.hull_ratio() if p.ship and p.mode == PlayerController.Mode.FLYING else 1.0), _enemies(p.ship, 1100.0).size() if p.ship else 0,
			"none" if a == null else "%.0f m away, enabled %s" % [a.global_position.distance_to(p.vehicle.global_position), a.enabled]])
	if Dev.has("aid"):
		if p.ship and p.ship.state == Ship.State.FLYING: p.ship.hull = p.ship.stats.hull
		if p.car: p.car.armor = p.car.stats.armor
	if p.mode == PlayerController.Mode.FLYING: stats.air += dt; _pilot(p.ship, dt)
	elif p.mode == PlayerController.Mode.DRIVING: stats.road += dt; _drive(p.car, dt)


# ------------------------------------------------------------------ hands on the stick
func _enemies(s: Ship, reach: float) -> Array:
	return get_tree().get_nodes_in_group(&"ships").filter(func(o: Node) -> bool:
		return o is Ship and o != s and o.state == Ship.State.FLYING and o.owner_peer == 0 and o.global_position.distance_to(s.global_position) < reach and _hostile(o))


func _hostile(o: Ship) -> bool:
	if _hunting() and (o.entity_id == int(Missions.objective.get("entity", 0)) or o.entity_id in Missions.view.get("objective", {}).get("group", [])): return true
	return o.faction == Tuning.FACTION_PIRATE or (o.faction == Tuning.FACTION_LAW and Heat.level > 0)


func _kit(s: Ship) -> Pickup:
	if s.hull_ratio() > 0.8: return null
	for q: Pickup in Entities.all_of(&"pickup"):
		if q.repair > 0.0 and not q.taken and q.global_position.distance_to(s.global_position) < 1200.0: return q
	return null


## --from="Pads are": straight to the step whose text starts like that, with the loot so far in hand.
func _skip_ahead() -> void:
	var run := Missions.run
	for k in run.steps.size():
		if String(run.steps[k].get("text", "")).begins_with(Dev.opt("from")):
			run._close_step(); run.i = k
			for j in k: run._take(1, int(run.steps[j].get("loot", 0)))
			run._enter(false)
			return
	Dev.finish(false, "no step starts with '%s'" % Dev.opt("from"))


func _hunting() -> bool: return Missions.objective.get("kind", &"") in [&"chase", &"kill"]


func _pilot(s: Ship, dt: float) -> void:
	if s.state != Ship.State.FLYING: return
	if ai == null or ai.ship != s:
		ai = AirPilot.new(s, AirDirector.instance)
		gunner = AirAverage.new(s, AirDirector.instance)
		gunner.foes = func() -> Array: return _enemies(s, 1500.0)
	var foes := _enemies(s, 1100.0)
	var hunting := _hunting()
	var kit := _kit(s)
	if kit and (foes.is_empty() or foes.all(func(f: Ship) -> bool: return f.global_position.distance_to(s.global_position) > 450.0) or s.hull_ratio() < 0.35):
		goal = kit.global_position # patch up first
	elif not foes.is_empty() and (hunting or Heat.level == 0 or (foes.size() <= 2 and s.hull_ratio() > 0.3)): # one or two on your tail: turn and deal with them
		s.input.cruise = false
		gunner.tick(dt); stats.fight += dt
		return
	var i := s.input
	i.fire = false; i.missile = false; i.strafe = Vector2.ZERO; i.boost = false
	if goal == Vector3.INF: i.throttle = 0.0; i.cruise = false; return
	var e := goal - s.global_position
	var d := e.length()
	ai.clock += dt
	ai.want = e.normalized()
	look_in -= dt
	var into_cloud := Db.CLOUDS.values().any(func(c: Dictionary) -> bool: return goal.distance_to(c.pos) < float(c.radius)) # which NPC pilots refuse
	if look_in <= 0.0 and not into_cloud: look_in = 0.15; ai.look_ahead()
	i.cruise = d > (1200.0 if i.cruise else 2200.0) and foes.is_empty()
	ai.set_speed(d * 0.35 if d > 12.0 else 0.0, Heat.level > 0 and s.energy_ratio() > 0.3)
	if ai.brake_now and not i.cruise: i.throttle = minf(i.throttle, 0.4)
	ai.steer_to(ai.detour if ai.clock < ai.detour_until else ai.want)
	_mind_the_sky(s)
	if d < 90.0: # the last bit on thrusters
		i.strafe = Vector2(e.dot(s.global_basis.x), e.y).limit_length(30.0) / 30.0


## In a danger cloud: no cruising, no hurry, and out from under whatever is about to strike.
func _mind_the_sky(s: Ship) -> void:
	var p := s.global_position
	for id: StringName in Db.CLOUDS:
		if p.distance_to(Db.CLOUDS[id].pos) < float(Db.CLOUDS[id].radius) + 500.0:
			s.input.cruise = false; s.input.throttle = minf(s.input.throttle, 0.7)
	for b in get_tree().get_nodes_in_group(&"cloud_bolts"):
		if b._struck or b.at.distance_to(p) > 260.0: continue
		if b.distance_to_channel(p + s.velocity() * (CloudBolt.TELL - b._t)) < CloudBolt.REACH + 15.0:
			var away: Vector3 = (p - b.at) * Vector3(1, 0, 1)
			away = away.normalized() if away.length() > 1.0 else s.global_basis.x
			s.input.strafe = Vector2(away.dot(s.global_basis.x), away.dot(s.global_basis.y)).normalized()
			s.input.boost = true; s.input.throttle = 1.0


# ------------------------------------------------------------------ hands on the wheel
var racer: RaceDriver

## True while a race is on and somebody better is at the wheel.
func _racing(c: Car) -> bool:
	if not Races.running() or Races.tracker == null:
		if racer: racer.queue_free(); racer = null
		return false
	if racer == null:
		racer = RaceDriver.new(); racer.skill = 0.8; racer.flair = 0.2
		racer.setup(c, Races.course, Races.tracker, 99)
		racer.stuck.connect(func() -> void: Races.reset_to_track())
		add_child(racer)
	racer.active = Races.state.phase == "running"
	return true


func _drive(c: Car, dt: float) -> void:
	if _racing(c): return
	if goal == Vector3.INF: c.input.throttle = 0.0; c.input.brake = 1.0; return
	if driver == null or driver.car != c:
		driver = RoadDriver.new(c, RoadNav.of(Game.world.island(Db.island_at(c.global_position)).roads)); replan = 0.0
		driver.cruise = 44.0; driver.skill = 0.8; driver.nerve = 0.9; driver.polite = false # late for a heist, not on the way to work
	replan -= dt
	var d := c.global_position.distance_to(goal)
	if ram and is_instance_valid(ram) and d < 60.0: # a run-up, nitrous, bang, drop back, again
		if charging and d < 8.5: charging = false
		elif not charging and d > 36.0: charging = true
		driver.steer_at(ram.global_position + ram.linear_velocity * 0.3, 60.0 if charging else maxf(ram.linear_velocity.length() - 9.0, 4.0), dt)
		c.input.nitro = charging
		return
	if d > 45.0:
		if replan <= 0.0 or driver.lost: replan = 6.0; driver.go(goal, 8.0)
		if driver.finished: driver.steer_at(goal, 12.0, dt)
		else: driver.tick(dt)
	else:
		driver.steer_at(goal, clampf((d - 3.0) * 0.8, 0.0, 16.0), dt)
	if c.global_position.distance_to(been) > 15.0: been = c.global_position; stuck = 0.0
	stuck = stuck + dt if d > 12.0 else 0.0
	if stuck > 9.0: # going nowhere: the player has a key for this
		stuck = 0.0; stats.resets += 1; replan = 0.0
		say("reset at %s, %.0f m to go, %.1f m/s, %d wheels down, up %.2f, on road %.0f m off, touching %s" % [c.global_position.round(), d, c.speed(), c.grounded, c.global_basis.y.y,
			driver.nav.graph.nearest(c.global_position, 400.0).get("dist", -1.0), c.get_colliding_bodies().map(func(b: Node) -> String: return "%s/%s" % [b.get_parent().name, b.name])])
		if Game.player.has_method(&"reset_car"): Game.player.call(&"reset_car")
		else:
			var r: Dictionary = driver.nav.graph.nearest(c.global_position, 400.0)
			if not r.is_empty(): c.place(Transform3D(Basis.looking_at(r.dir), r.pos + Vector3.UP * 0.8))


# ------------------------------------------------------------------ what to do next
func hop(_s: Ship, to: Vector3) -> void: goal = to


func land(p: PlayerController, isl: StringName) -> void:
	if p.mode == PlayerController.Mode.LANDED and p.last_pad.island_id == isl: goal = Vector3.INF; return
	if not fly(p): return
	var pad := Game.world.island(isl).free_pad()
	goal = pad.global_position + Vector3(0, HOVER, 0)
	if p.landing_candidate() and p.ship.global_position.distance_to(goal) < 110.0: press(0.0)


func load_up(p: PlayerController) -> void:
	goal = p.ship.global_position if p.car.global_position.distance_to(p.last_pad.car_spawn().origin) < 25.0 else p.last_pad.car_spawn().origin
	if p.can_load_up(): press(0.0)


func _escape_by_car(p: PlayerController, isl: StringName) -> void:
	var best := Vector3.INF
	for h: Transform3D in Game.world.island(isl).places(&"hideout"):
		if best == Vector3.INF or p.car.global_position.distance_to(h.origin) < p.car.global_position.distance_to(best): best = h.origin
	goal = best


func _play(p: PlayerController, o: Dictionary, raw: Dictionary) -> void:
	ram = null
	match raw.aim:
		&"none":
			if raw.kind == &"escape":
				if p.mode == PlayerController.Mode.DRIVING: _escape_by_car(p, raw.island)
				elif fly(p):
					var c: Vector3 = Db.ISLANDS[raw.island].pos
					goal = c + ((p.ship.global_position - c) * Vector3(1, 0, 1)).normalized() * 7000.0 + Vector3.UP * 60.0
			elif raw.text.begins_with("Take off") or raw.kind == &"goto": fly(p)
		&"pad": land(p, raw.island)
		&"targets": _target(p, raw)
		&"group", &"entity":
			var e := Entities.get_entity(int(o.entity)) if int(o.get("entity", 0)) else null
			var at: Variant = e.global_position if e else o.get("pos")
			if e is Car:
				if drive(p, raw.island): goal = e.global_position; replan = minf(replan, 1.0); ram = e
			elif at is Vector3 and fly(p): goal = at + Vector3(0, 20, 0)
		&"extract":
			if p.mode == PlayerController.Mode.DRIVING: load_up(p)
			elif fly(p):
				var c: Vector3 = Db.ISLANDS[raw.island].pos
				goal = c + ((p.ship.global_position - c) * Vector3(1, 0, 1)).normalized() * (float(Db.ISLANDS[raw.island].radius) + 1600.0) + Vector3.UP * 60.0


func _target(p: PlayerController, raw: Dictionary) -> void:
	var here := p.vehicle.global_position
	var best: Dictionary = {}
	for m: Dictionary in Missions.view.markers:
		if not m.done and (best.is_empty() or here.distance_to(m.pos) < here.distance_to(best.pos)): best = m
	if best.is_empty():
		if raw.text.begins_with("Beat "): drive(p, raw.island) # the race waits for a car
		return
	if raw.air:
		if not fly(p): return
		var act := _act(best.key)
		if act and not act.enabled: act = _relic()
		goal = best.pos + Vector3(10, 0, 0)
		if act and act.usable_by(p): press(act.hold_time)
	else:
		if not drive(p, raw.island): return
		goal = best.pos
		if raw.text.begins_with("Keep the car close"): # nobody sits still with the police coming: laps up and down the road outside
			var along: Vector3 = best.xform.basis.x * (22.0 if fmod(t, 9.0) < 4.5 else -22.0)
			var r: Dictionary = driver.nav.graph.nearest(best.pos + along, 60.0) if driver else {}
			if not r.is_empty(): goal = r.pos
			return
		if here.distance_to(best.pos) < best.radius - 0.5 and best.prompt != "" and p.car.speed() < 6.0: press(best.hold)
