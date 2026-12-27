extends Node
## Four starter Kestrels, one per danger cloud, really flown: in from a random side, take the relic, out again.
## Prints how many come back.  --style=careful|careless  --runs=N per cloud  --cloud=<id> only that one  --log=1  --fast=8
## Careful: slow and quiet, dodges what it can see half a second late, shoots what is in front, turns back when badly hurt.
## Careless: cruises to the edge, burns straight in, looks at nothing but the relic and cruises out.

const REACT := 0.45

var hz: CloudHazards
var left := 0


class Run:
	var s: Ship
	var pilot: AirPilot
	var id: StringName
	var c: Dictionary
	var careful := true
	var t := 0.0
	var phase := "in"          ## in, hold, out
	var hold := 0.0
	var got := false
	var worst := 1.0
	var hurt := {}
	var out_dir := Vector3.ZERO
	var dodging := {}          ## bolt -> which way we decided to go
	var noticed := {}          ## threat instance id -> when first seen

	func health() -> float: return (s.hull + s.shield) / float(s.stats.hull + s.stats.shield)

	func seen(o: Object) -> bool:
		var k := o.get_instance_id()
		if not noticed.has(k): noticed[k] = t
		return t - float(noticed[k]) > REACT

	func tick(dt: float) -> void:
		t += dt
		var i := s.input
		i.boost = false; i.fire = false; i.strafe = Vector2.ZERO
		var p := s.global_position
		var heart: Vector3 = c.pos
		var d := p.distance_to(heart)
		worst = minf(worst, health())
		var goal := heart if phase != "out" else p + out_dir * 500.0
		match phase:
			"in":
				if careful:
					var pace: float = {&"pale_maw": 0.36, &"blackglass": 0.55, &"rust_veil": 0.6}.get(id, 0.85) if d < float(c.radius) * 1.3 else 1.0
					i.throttle = minf(pace, maxf(d - 20.0, 0.0) / 130.0)
					i.cruise = d > float(c.radius) + 900.0
					if health() < 0.4: phase = "out"; out_dir = (heart.direction_to(p) + Vector3(0, 0.05, 0)).normalized()
				else:
					i.cruise = d > float(c.radius) + 250.0
					i.throttle = minf(1.0, maxf(d - 20.0, 0.0) / 90.0)
					i.boost = d < float(c.radius) + 200.0 and d > 260.0 and s.energy > 25.0
				if d < 45.0: phase = "hold"
			"hold":
				i.cruise = false
				i.throttle = clampf((d - 25.0) / 130.0, 0.0, 0.25)
				if d > 58.0: i.throttle = 0.25
				if careful and health() < 0.3: phase = "out"; out_dir = (-s.global_basis.z + Vector3(0, 0.02, 0)).normalized()
			"out":
				i.throttle = 1.0
				if careful:
					i.throttle = {&"pale_maw": 0.4, &"blackglass": 0.55}.get(id, 1.0) if d < float(c.radius) and health() > 0.3 else 1.0
				else:
					i.cruise = true
		if phase != "out": # the relic's own rule: near, slow, held
			hold = hold + dt if d <= 62.0 and s.speed() <= 26.0 else 0.0
			if hold > 2.4:
				got = true
				phase = "out"
				out_dir = Vector3(-s.global_basis.z.x, 0, -s.global_basis.z.z).normalized()
		pilot.want = p.direction_to(goal)
		if careful: _look_out(p, goal)
		pilot.steer_to(pilot.want)

	func _look_out(p: Vector3, goal: Vector3) -> void:
		var i := s.input
		var v := s.velocity()
		var fwd := -s.global_basis.z
		for b in s.get_tree().get_nodes_in_group(&"cloud_bolts"):
			if b.at.distance_to(p) > 260.0 or b._struck or not seen(b): continue
			var then: Vector3 = p + v * (CloudBolt.TELL - b._t)
			if dodging.has(b) or b.distance_to_channel(then) < CloudBolt.REACH + 15.0:
				if not dodging.has(b): # pick a side once and mean it
					var off: Vector3 = then - b.at
					off = Vector3(off.x, 0, off.z) - fwd * off.dot(fwd)
					dodging[b] = off.normalized() if off.length() > 1.0 else s.global_basis.x
				var away: Vector3 = dodging[b]
				_slide(away)
				i.boost = s.energy > 15.0 and away.dot(pilot.want) > -0.5
				pilot.want = (pilot.want + away * 0.9).normalized()
		var best: Creature = null
		var best_d := 420.0
		for k: Creature in s.get_tree().get_nodes_in_group(&"creatures"):
			if k.cloud != id or k.state == Ship.State.DEAD: continue
			var to := k.global_position - p
			var d := to.length()
			match k.species:
				&"leviathan":
					if k.body.st in [2, 3] and seen(k): # lights out: get off the line and run
						var line := (p - k.global_position).normalized()
						var side := line.cross(Vector3.UP).normalized()
						if side.dot(fwd) < 0.0: side = -side
						pilot.want = (side + line * 0.25).normalized()
						_slide(side)
						i.throttle = 1.0
						i.boost = s.energy > 5.0
					elif not k.body.st in [2, 3]: noticed.erase(k.get_instance_id())
				&"mine":
					if d < 330.0 and seen(k):
						var when := clampf(-(-to).dot(v - k.velocity()) / maxf((v - k.velocity()).length_squared(), 1.0), 0.0, 5.0)
						var miss := to + (k.velocity() - v) * when
						var danger := miss.length() < 80.0
						if danger and d < 110.0 and phase != "hold": # too close to shoot: swerve
							var away := -miss.normalized() if miss.length() > 3.0 else s.global_basis.x
							pilot.want = (pilot.want + away * 1.2).normalized()
							_slide(away)
							i.boost = s.energy > 20.0
						if d > 62.0 and d < best_d and (danger or d < 100.0) and k.body.alarm > 0.1: best = k; best_d = d
				_: # leave them be until they come for you
					if d < best_d and d < 230.0 and seen(k) and k.body.frenzy > 0.3: best = k; best_d = d
		if best and id != &"pale_maw" and s.energy > 12.0:
			var at := best.global_position
			if best.body.get("_members"): # shoot one of them, not the space between them
				for m in best.body._members.size():
					if best.body.alive & (1 << m): at = best.body._members[m].global_position; break
			var aim := Combat.lead(p, v, at, best.velocity(), 700.0)
			if best.species == &"mine" and (best_d > 90.0 or phase == "hold") and phase != "out": # clear the road before driving on
				pilot.want = p.direction_to(aim)
				i.throttle = minf(i.throttle, 0.3)
			if fwd.angle_to(p.direction_to(aim)) < deg_to_rad(26.0):
				i.fire = true
				i.aim_point = aim + Vector3(randfn(0, 1), randfn(0, 1), randfn(0, 1)) * best_d * 0.012 # a hand, not a computer

	func _slide(world_dir: Vector3) -> void:
		s.input.strafe = Vector2(world_dir.dot(s.global_basis.x), world_dir.y).limit_length(1.0)


var runs: Array[Run] = []


func _ready() -> void:
	var fast := int(Dev.opt("fast", "1")) # the same 1/60 s steps, more of them
	Engine.physics_ticks_per_second = 60 * fast; Engine.time_scale = fast; Engine.max_physics_steps_per_frame = 8 * fast
	AirAverage.true_steps()
	process_physics_priority = -100
	if AirDirector.instance: AirDirector.instance.process_mode = Node.PROCESS_MODE_DISABLED # pirates are somebody else's test
	Events.entity_damaged.connect(func(id: int, amount: float, source: int, _p: Vector3) -> void:
		for r in runs:
			if is_instance_valid(r.s) and r.s.entity_id == id:
				var by := Entities.get_entity(source) as Creature
				var who: String = by.species if by else "other"
				r.hurt[who] = r.hurt.get(who, 0) + roundi(amount))
	hz = DangerClouds.current.get_node("Hazards")
	hz.child_entered_tree.connect(func(n: Node) -> void: if n is CloudBolt: n.add_to_group(&"cloud_bolts"))
	for id: StringName in Db.CLOUDS:
		if Dev.opt("cloud", id) == id:
			left += 1
			fly.call_deferred(id)


func _physics_process(dt: float) -> void:
	for r in runs:
		if Dev.has("trace") and int(r.t * 60.0) % 120 == 0 and is_instance_valid(r.s):
			var kin := {}
			for e: Creature in get_tree().get_nodes_in_group(&"creatures"):
				if e.cloud == r.id and e.state != Ship.State.DEAD and e.global_position.distance_to(r.s.global_position) < 330.0: kin[e.species] = kin.get(e.species, 0) + 1
			print("[trace] %s %3.0f %s d=%4.0f v=%3.0f health=%.2f energy=%.2f fire=%s %s" % [r.id, r.t, r.phase, r.s.global_position.distance_to(r.c.pos), r.s.speed(), r.health(), r.s.energy_ratio(), r.s.input.fire, kin])
		if is_instance_valid(r.s) and r.s.state == Ship.State.FLYING: r.tick(dt)


func fly(id: StringName) -> void:
	var careful := Dev.opt("style", "careful") == "careful"
	var c: Dictionary = Db.CLOUDS[id]
	var n := int(Dev.opt("runs", "3"))
	var tally := {home = 0, lost = 0, turned = 0}
	var worst := 0.0
	for k in n:
		for e: Creature in get_tree().get_nodes_in_group(&"creatures"):
			if e.cloud == id: Entities.despawn(e.entity_id)
		if hz._live.has(id): hz._live[id].clear()
		for key: Array in hz._due.keys(): if key[0] == id: hz._due.erase(key)
		var a := randf() * TAU
		var from: Vector3 = c.pos + Vector3(cos(a), randf_range(-0.15, 0.25), sin(a)).normalized() * (float(c.radius) + 600.0)
		var r := Run.new()
		r.id = id; r.c = c; r.careful = careful
		r.s = Entities.spawn(&"ship", {build = Db.default_ship_build(&"kestrel"), faction = Tuning.FACTION_CREW, owner_peer = 77 + Db.CLOUDS.keys().find(id),
			name = "Test " + id, xform = Transform3D(Basis.looking_at(c.pos - from), from)})
		r.pilot = AirPilot.new(r.s, null)
		r.s.input.throttle = 1.0
		runs.append(r)
		var how := "stuck"
		while r.t < 240.0:
			await get_tree().physics_frame
			if not is_instance_valid(r.s) or r.s.state == Ship.State.DEAD: how = "lost"; break
			if r.phase == "out" and r.s.global_position.distance_to(c.pos) > float(c.radius) * 1.1 + 100.0: how = "home" if r.got else "turned"; break
		tally[how] = tally.get(how, 0) + 1
		worst += r.worst
		if Dev.has("log") or how == "stuck": print("[run] %-14s %-8s %-6s relic=%s  %3.0f s  low %2.0f%%  %s" % [id, Dev.opt("style", "careful"), how, r.got, r.t, maxf(r.worst, 0.0) * 100, r.hurt])
		runs.erase(r)
		if is_instance_valid(r.s): Entities.despawn(r.s.entity_id)
		await get_tree().physics_frame
	print("[runs] %-14s %-8s home %d, turned back %d, lost %d of %d, average low point %.0f%%" % [id, Dev.opt("style", "careful"), tally.home, tally.turned, tally.lost, n, worst / n * 100])
	left -= 1
	if left == 0: Dev.finish(true, "all flown")
