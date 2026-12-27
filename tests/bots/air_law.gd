extends Node
## Leaving with Heat. Each case flies one way of getting rid of the Lancers and checks that they came and that they gave up.
##   HEADLESS=1 tools/run.sh --bot=res://tests/bots/air_law.gd --case=run|cloud|kill|none|ambush|convoy|patrol --time=4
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


func _ready() -> void:
	case = Dev.opt("case", "run")
	hot = int(Dev.opt("heat", "3"))
	Events.radio_started.connect(func(l: Dictionary) -> void: print("[law] %5.1f %s: %s" % [t, l.who, l.text]))
	Events.heat_changed.connect(func(l: int, _p: float) -> void: print("[law] %5.1f heat %d" % [t, l]))
	AirDirector.instance.group_cleared.connect(func(tag: StringName) -> void: cleared.append(tag); print("[law] %5.1f cleared %s" % [t, tag]))
	AirDirector.instance.convoy_disabled.connect(func(id: int) -> void: disabled.append(id); print("[law] %5.1f convoy %d disabled" % [t, id]))
	AirDirector.instance.ambient = case == "ambush"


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
	if me.state == Ship.State.LANDED:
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
				if DangerClouds.cloud_at(sky.pilots[id].ship.global_position) != &"": inside += 1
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
