extends Node
## RoadDriver by itself: --cars=12 of --id=cruiser wander the island flat out with --skill=0.72 and nobody else about.
## Reports mean speed, wall hits per km and time lost to being stuck; --verbose says where.
var cars: Array[Car] = []
var drives: Array[RoadDriver] = []
var t := 0.0
var metres := 0.0; var hits := 0; var stuck := 0.0; var off := 0.0; var total := 0.0; var lost := 0
var hit_t := {}
var isl: Island


func _physics_process(dt: float) -> void:
	t += dt
	if t < 1.0: return
	if cars.is_empty():
		isl = Game.world.island(StringName(Dev.opt("island", "halcyon")))
		GroundDirector.instance.set_physics_process(false)
		var nav := RoadNav.of(isl.roads)
		var rng := RandomNumberGenerator.new(); rng.seed = int(Dev.opt("seed", "5"))
		for i in int(Dev.opt("cars", "12")):
			var p := isl.roads.random_point(rng)
			var at := nav.locate(p.pos, p.dir)
			var c: Car = Entities.spawn(&"car", {id = StringName(Dev.opt("id", "cruiser")), faction = Tuning.FACTION_CIVIL, ai = &"police", xform = GroundDirector.on_road(nav, at.hop, at.s, nav.lane_offset(at.hop))})
			c.collision_mask = Tuning.LAYER_WORLD; c.collision_layer = 0; c.remove_from_group(&"cars")
			var d := RoadDriver.new(c, nav)
			d.skill = float(Dev.opt("skill", "0.72")); d.cruise = float(Dev.opt("cruise", "90")); d.nerve = 0.85; d.polite = false; d.restless = 0.6; d.nitro = Dev.has("nitro")
			d.wander()
			cars.append(c); drives.append(d)
			c.hit_something.connect(_hit.bind(i))
	for i in cars.size():
		var c := cars[i]; var d := drives[i]
		d.tick(dt)
		if int(Dev.opt("trace", "-1")) == i and Engine.get_physics_frames() % 12 == 0:
			var k := d._road[mini(d.seg, d._road.size() - 1)]
			print("    %5.2f v %4.1f cap %5.1f off %5.1f steer %5.2f thr %.1f brk %.1f hand %s drift %s slip %.2f rev %s gnd %d up %.2f slope %.2f yaw %.2f hop %d seg %d %s" % [t, c.linear_velocity.length(), d.caps[d.seg], d.off_line, c.input.steer, c.input.throttle, c.input.brake, c.input.handbrake, c.drifting, c.slip_angle, d.backing_out(), c.grounded, c.global_basis.y.y, c.linear_velocity.normalized().y, c.angular_velocity.y, k, d.seg, c.global_position.round()])
		if t < 4.0: continue
		var sp := c.linear_velocity.length()
		metres += sp * dt; total += dt
		if d.backing_out() or sp < 1.0: stuck += dt
		if absf(d.off_line) > 5.0: off += dt
		if d.lost:
			lost += 1
			_say("lost", i)
			var at := d.nav.locate(c.global_position, -c.global_basis.z, 400.0)
			c.place(GroundDirector.on_road(d.nav, at.hop, at.s, 0.0)); d.lost = false; d._tries = 0; d.wander()
	if t > float(Dev.opt("secs", "60")):
		set_physics_process(false)
		var per_km := hits / maxf(metres / 1000.0, 0.01)
		Dev.finish(per_km < 1.0 and stuck / total < 0.03, "%s skill %s: mean %.1f m/s, %.2f wall hits/km, stuck %.1f%%, off line %.1f%%, given up %d in %.0f km" % [Dev.opt("id", "cruiser"), Dev.opt("skill", "0.72"), metres / total, per_km, 100.0 * stuck / total, 100.0 * off / total, lost, metres / 1000.0])


func _hit(j: float, _o: Node, i: int) -> void:
	if t < 4.0 or j < 4000.0 or t - float(hit_t.get(i, -9.0)) < 1.0: return
	hit_t[i] = t
	hits += 1
	_say("hit %.0fk" % (j / 1000.0), i)


func _say(what: String, i: int) -> void:
	if not Dev.has("verbose"): return
	var d := drives[i]; var c := cars[i]
	var h := d._road[mini(d.seg, d._road.size() - 1)]
	var e := d.nav.graph.edges[h >> 1]
	print("  %5.1f %s car %d at %s v %.0f cap %.0f off %.1f on %s w %.0f seg %d/%d next kink %s" % [t, what, i, c.global_position.round(), c.linear_velocity.length(), d.caps[d.seg], d.off_line, e.kind, e.width, d.seg, d.pts.size(), d.caps.slice(d.seg, d.seg + 5)])
