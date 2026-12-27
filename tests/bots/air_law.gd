extends Node
## Leaving with Heat. Each case flies one way of getting rid of the Lancers and checks that they came and that they gave up.
##   HEADLESS=1 tools/run.sh --bot=res://tests/bots/air_law.gd --case=run|cloud|kill|none|ambush|edge|ground|convoy|api --time=4
var t := 0.0
var case := "run"
var step := 0
var most := 0
var at := 0.0
var told := []
var hot := 3
var goal := Vector3.ZERO
var pilot: AirPilot
var freighter := 0
var cleared := []
var disabled := []
var friends: Array[int] = []
var slowest := 0.0


func _ready() -> void:
	AirAverage.true_steps()
	case = Dev.opt("case", "run")
	hot = int(Dev.opt("heat", "3"))
	Events.radio_started.connect(func(l: Dictionary) -> void: print("[law] %5.1f %s: %s" % [t, l.who, l.text]))
	Events.heat_changed.connect(func(l: int, _p: float) -> void: print("[law] %5.1f heat %d" % [t, l]))
	AirDirector.instance.group_cleared.connect(func(tag: StringName) -> void: cleared.append(tag); print("[law] %5.1f cleared %s" % [t, tag]))
	AirDirector.instance.convoy_disabled.connect(func(id: int) -> void: disabled.append(id); print("[law] %5.1f convoy %d disabled" % [t, id]))
	AirDirector.instance.ambient = case in ["ambush", "edge"]


## The calls the missions make, with the specs they use.
func _api(sky: AirDirector, me: Ship) -> void:
	step += 1
	var isl := Db.ISLANDS.keys()
	var pairs := []
	for a: StringName in isl:
		for b: StringName in isl:
			if a != b: pairs.append([a, b])
	if step <= pairs.size():
		var before := Time.get_ticks_usec()
		var id := sky.convoy(pairs[step - 1][0], pairs[step - 1][1], {loot = 0, start = 0.5, escort_ship = &"lancer", escort_faction = Tuning.FACTION_LAW, name = "Test Freight", escorts = 2, crates = 4, tag = &"job_convoy", speed = 0.45, skill = 0.3})
		slowest = maxf(slowest, (Time.get_ticks_usec() - before) / 1000.0)
		var f := sky.ship_of(id)
		var with := 0
		for p: AirPilot in sky.pilots.values():
			if p is FighterPilot and p.squad.ward == id: with += 1
		if f == null or with != 2 or sky.map.blocked(f.global_position) or f.display_name != "Test Freight": told.append("%s: ship %s, %d escorts" % [pairs[step - 1], f, with])
		sky.dismiss(&"job_convoy")
		for k: int in sky.pilots.keys(): sky.remove(k)
	elif step == pairs.size() + 1:
		if cleared.has(&"job_convoy"): told.append("dismissed escorts counted as a victory")
		freighter = sky.convoy(&"halcyon", &"cinder", {loot = 0, start = 0.86, escorts = 1, crates = 4, tag = &"late", speed = 1.0, skill = 0.3})
		sky.convoy_arrived.connect(func(id: int) -> void: disabled.append(id); print("[law] %5.1f convoy %d arrived" % [t, id]))
		sky.convoy_lost.connect(func(id: int) -> void: told.append("convoy %d lost" % id))
		Events.entity_despawned.connect(func(id: int) -> void:
			if id == freighter: print("[law] %5.1f freighter %d despawned" % [t, id]); print_stack())
		Heat.add(1.0, &"test", me.global_position)
		for spec: Dictionary in [
			{ship = &"lancer", count = 3, faction = &"law", tag = &"screen", skill = 0.45, alt = 480.0, pos = me.global_position + Vector3(0, 250, 1500)},
			{ship = &"hulk", count = 1, faction = &"pirate", name = "Even-Handed", tag = &"boss", skill = 0.55, hull = 2.0, pos = me.global_position + Vector3(900, 300, 1400)},
			{ship = &"dart", count = 3, faction = &"crew", name = "Rook's Finest", tag = &"rook", skill = 0.6, pos = me.global_position + Vector3(0, 250, 900)}]:
			var full := {relentless = true, leash = 6000.0, ace = float(spec.get("hull", 1.0)) > 1.5, facing = (spec.pos as Vector3).direction_to(me.global_position), target = me.entity_id}
			full.merge(spec, true)
			var ids := sky.spawn_group(full)
			if ids.size() != int(spec.count): told.append("%s: %d ships" % [spec.tag, ids.size()])
			if spec.tag == &"rook": friends = ids
	elif step < pairs.size() + 6000:
		if step % 600 == 0:
			var h := sky.pilots.get(freighter) as HaulerPilot
			print("[law] %5.1f freighter %s" % [t, "gone" if h == null else "%.0f of %.0f m, v %.1f, hold %.2f, off %.0f m, trips %d" % [h.trip.s, h.trip.length, h.ship.speed(), h._hold, h._spot.distance_to(h.ship.global_position), sky.traffic.trips.size()] if h.trip else "no trip"])
		for id: int in friends:
			var f := sky.pilots.get(id) as FighterPilot
			if f and f.has_target():
				if f.target == me: told.append("Rook's Finest went for us")
				else: at += 1.0
		if step == pairs.size() + 1500:
			for id: int in sky.pilots.keys():
				if sky.pilots[id].ship.faction in [Tuning.FACTION_PIRATE, Tuning.FACTION_LAW] and sky.pilots[id].squad and sky.pilots[id].squad.tag in [&"boss", &"screen"]:
					Entities.damage(id, {amount = 90000.0, source = me.entity_id, pos = me.global_position, type = &"pulse"})
		if step > pairs.size() + 1600 and freighter in disabled:
			for tag: StringName in [&"boss", &"screen"]:
				if cleared.count(tag) != 1: told.append("%s cleared %d times" % [tag, cleared.count(tag)])
			if at < 60.0: told.append("Rook's Finest never fought")
			done(told.is_empty() and slowest < 60.0, "%d lanes, slowest call %.1f ms, arrived %s, cleared %s %s" % [pairs.size(), slowest, disabled, cleared, told])
	else: done(false, "freighter never arrived %s %s" % [cleared, told])


func done(ok: bool, why: String) -> void:
	set_physics_process(false)
	Dev.finish(ok, "%s: %s" % [case, why])


func fly(dir: Vector3, cruise: bool, throttle: float = 1.0) -> void:
	var me := Game.player.ship
	pilot.clock += 1.0 / 60.0
	pilot.want = dir
	if Engine.get_physics_frames() % 10 == 0: pilot.look_ahead()
	pilot.steer_to(pilot.detour if pilot.clock < pilot.detour_until else dir)
	me.input.throttle = throttle
	me.input.cruise = cruise and not me.cruise_locked()


func _physics_process(dt: float) -> void:
	t += dt
	var sky := AirDirector.instance
	var me := Game.player.ship
	if me == null or not sky.map.ready(): return
	if pilot == null or pilot.ship != me: pilot = AirPilot.new(me, sky)
	if me.state == Ship.State.LANDED and case != "ground":
		if t > 1.0:
			if case in ["run", "cloud", "kill"]: Heat.add(hot, &"test", me.global_position)
			Game.player.launch()
		return
	if case != "none": me.hull = me.stats.hull; me.shield = me.stats.shield # we are testing them, not us
	most = maxi(most, sky.law.alive())
	var p := me.global_position
	me.input.flare = false
	for m: Dictionary in Combat.incoming(me.entity_id, 900.0):
		if m.eta < 1.4: me.input.flare = true
	match case:
		"run":
			fly((Vector3(p.x, 0, p.z).normalized() + Vector3(0, (120.0 - p.y) / 900.0, 0)).normalized() if p.length() > 400.0 else Vector3(0.5, 0.4, 0.5).normalized(), p.length() > 1200.0)
			if Engine.get_physics_frames() % 300 == 0: _status(sky, me)
			if most > 0 and Heat.level == 0: done(most >= mini(hot, 3) - 1, "%d Lancers came, gave up after %.0f s, %.0f m out" % [most, t, p.length()])
			elif t > 130.0: done(false, "still hunted: contact %s evade %.2f alive %d" % [sky.law.contact, sky.law.evade, sky.law.alive()])
		"cloud":
			var c: Vector3 = Db.CLOUDS[&"weeping_choir"].pos
			var d := p.distance_to(c)
			fly(p.direction_to(c), d > 1500.0 and p.length() > 1100.0, 1.0 if d > 300.0 else 0.0)
			if DangerClouds.cloud_at(p) != &"": pilot.detour_until = 0.0; pilot.steer_to(p.direction_to(c))
			if d < 700.0 : pilot.detour_until = 0.0
			var inside := 0
			for id: int in sky.pilots:
				var s := sky.pilots[id].ship as Ship
				if DangerClouds.cloud_at(s.global_position) == &"": continue
				inside += 1
				if step % 40 == 0:
					var f := sky.pilots[id] as FighterPilot
					print("[in] %5.1f #%d %s %s v%d cruise %d, %.0f m from the heart, hull %.2f, heading in %.2f, wants in %.2f, prey %s" % [t, id, "hauler" if f == null else FighterPilot.Mode.keys()[f.mode], "" if f == null else AirSquad.Order.keys()[f.squad.order], s.speed(), s.cruise,
						s.global_position.distance_to(c), s.hull_ratio(), s.velocity().normalized().dot(s.global_position.direction_to(c)), sky.pilots[id].want.dot(s.global_position.direction_to(c)), f != null and f.has_target()])
			if inside > 0: step += 1
			if Engine.get_physics_frames() % 300 == 0: _status(sky, me)
			if most > 0 and Heat.level == 0: done(step < 60 and DangerClouds.cloud_at(p) != &"", "%d Lancers, gave up after %.0f s while we hid; %d ticks of theirs inside" % [most, t, step])
			elif t > 200.0: done(false, "still hunted")
		"kill":
			fly(Vector3(0.7, 0.3, 0.7).normalized(), false, 0.6)
			if sky.law.alive() > 0:
				at += dt
				if at > 4.0:
					at = 0.0
					for id: int in sky.pilots:
						if sky.pilots[id].ship.faction == Tuning.FACTION_LAW:
							Entities.damage(id, {amount = 5000.0, source = me.entity_id, pos = p, type = &"pulse"})
							step += 1
							break
			if step > 0 and Heat.level == 0: done(true, "shot %d of them down, then quiet after %.0f s" % [step, t])
			elif t > 200.0: done(false, "endless Lancers: %d killed, heat %d" % [step, Heat.level])
		"ambush":
			var ends := SkyLanes.ends(4) # up and down the Tumbledown lane
			if p.distance_to(ends[0]) < 700.0: goal = ends[1]
			elif p.distance_to(ends[1]) < 700.0 or goal == Vector3.ZERO: goal = ends[0]
			var dir := p.direction_to(goal)
			fly(dir, p.length() > 1200.0 and not sky.trouble_near(p, 1200.0))
			sky.ambushes._flown = 99.0
			if Engine.get_physics_frames() % 300 == 0: _status(sky, me)
			for id: int in sky.pilots:
				var f := sky.pilots[id] as FighterPilot
				if f and f.has_target() and f.target == me: step += 1
			if step > 600: done(true, "ambushed after %.0f s, %d gangs" % [t, sky.ambushes.count])
			elif t > 220.0: done(false, "nobody robbed us")
		"edge": # to and fro on the doorstep of a danger cloud
			var c: Dictionary = Db.CLOUDS[&"pale_maw"]
			if step == 0:
				step = 1
				me.global_position = c.pos + Vector3(float(c.radius) + 700.0, 0, 0)
				me.reset_physics_interpolation()
			sky.ambushes._flown = 99.0
			var out := (p - (c.pos as Vector3)) * Vector3(1, 0, 1)
			var ring := float(c.radius) + 600.0
			fly((out.normalized().cross(Vector3.UP) + out.normalized() * (ring - out.length()) / 500.0 + Vector3.UP * (c.pos.y - p.y) / 500.0).normalized(), false)
			if Engine.get_physics_frames() % 300 == 0: _status(sky, me)
			if sky.ambushes.gang and sky.ambushes.gang.order == AirSquad.Order.LURK:
				for f in sky.ambushes.gang.pilots:
					if DangerClouds.cloud_at(f.ship.global_position) != &"": told.append("waiting inside")
			for id: int in sky.pilots:
				var f := sky.pilots[id] as FighterPilot
				if f and f.ship.faction == Tuning.FACTION_PIRATE and f.has_target() and f.target == me: step += 1
			if step > 600: done(told.is_empty(), "ambushed after %.0f s beside %s, %d gangs %s" % [t, c.name, sky.ambushes.count, told.slice(0, 1)])
			elif t > 220.0: done(false, "nobody robbed us")
		"ground": # --mode=car: at heat 4 two Lancers circle the island, clear of its roofs, until we take off or cool down
			if t < 1.5: Heat.add(hot - Heat.level, &"test", me.global_position)
			var over := 0
			for id: int in sky.pilots:
				var f := sky.pilots[id] as FighterPilot
				if f and f.ship.faction == Tuning.FACTION_LAW and f.ship.global_position.distance_to(me.global_position) < 1700.0:
					over += 1
					if sky.map.blocked(f.ship.global_position): told.append("in the roofs")
					if f.ship.hull_ratio() < 0.99: told.append("scraped")
			if over >= 2: step += 1
			if t > 50.0: done((step > 1200) == (hot >= 4) and told.size() < 20, "heat %d: two or more overhead for %.0f of %.0f s, most %d, %d bad ticks %s" % [hot, step / 60.0, t, most, told.size(), told.slice(0, 1)])
		"api":
			fly(Vector3(0.7, 0.3, 0.7).normalized(), false, 0.3)
			if step > 0 or sky.traffic.routes.size() >= 30: _api(sky, me)
		"convoy":
			fly(Vector3(0.7, 0.3, 0.7).normalized(), false, 0.3)
			if step == 0:
				step = 1
				freighter = sky.convoy(&"halcyon", &"cinder", {escorts = 2, loot = 3000, crates = 4, tag = &"mail", start = 0.3})
				sky.spawn_group({ids = [&"dart", &"dart"], skill = &"sloppy", target = me.entity_id, pos = p + Vector3(0, 100, 900), tag = &"goons"})
				print("[law] convoy id %d, %d pilots" % [freighter, sky.pilots.size()])
			elif step == 1 and t > 12.0:
				step = 2
				var f := sky.ship_of(freighter)
				Entities.damage(freighter, {amount = (f.hull + f.shield) - f.stats.hull * 0.2, source = me.entity_id, pos = f.global_position, type = &"pulse"})
				for id: int in sky.pilots.keys():
					if sky.pilots[id].ship.faction == Tuning.FACTION_PIRATE: Entities.damage(id, {amount = 5000.0, source = me.entity_id, pos = p, type = &"pulse"})
			elif step == 2 and t > 18.0:
				var crates := Entities.all_of(&"pickup").size()
				var angry := 0
				for q in sky.squads:
					if q.ward == freighter and not q.foes.is_empty(): angry += 1
				done(disabled == [freighter] and &"goons" in cleared and crates >= 4 and Heat.level > 0, "disabled %s, cleared %s, %d crates, heat %d, credits %d, kills %d" % [disabled, cleared, crates, Heat.level, Profile.credits(), Profile.data.stats.kills])


func _status(sky: AirDirector, me: Ship) -> void:
	var out := ""
	for id: int in sky.pilots:
		var f := sky.pilots[id] as FighterPilot
		if f: out += " #%d %s/%s %dm v%d" % [id, FighterPilot.Mode.keys()[f.mode], AirSquad.Order.keys()[f.squad.order], f.ship.global_position.distance_to(me.global_position), f.ship.speed()]
	print("[law] %5.1f me v=%d r=%d cruise=%d heat=%d contact=%s evade=%.2f danger=%.2f |%s" % [t, me.speed(), me.global_position.length(), me.cruise, Heat.level, sky.law.contact, sky.law.evade, sky.ambushes.danger, out])
