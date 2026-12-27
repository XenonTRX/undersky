extends Node
## Outrun duel: a rival is put on the road ahead, the bot in the player's seat catches up, challenges and drives off.
##   HEADLESS=1 tools/run.sh --mode=car --island=halcyon --bot=res://tests/bots/race_duel.gd [--skill=0.8] [--car=stray] [--rival=brindle]
##   --park: stops at GO, so it must be lost    --trace    --fast=8

var driver: RaceDriver
var rng := RandomNumberGenerator.new()
var t := 0.0
var step := 0
var wait := 0.0
var log_t := 0.0
var said := ""


func _ready() -> void:
	rng.seed = int(Dev.opt("seed", "5"))
	var fast := int(Dev.opt("fast", "8"))
	if DisplayServer.get_name() == "headless": Engine.physics_ticks_per_second = 60 * fast; Engine.time_scale = fast; Engine.max_physics_steps_per_frame = 8 * fast
	Profile.data.credits = 1000
	var id := StringName(Dev.opt("car", "stray"))
	Profile.data.cars[id] = Db.default_car_build(id); Profile.data.active_car = id
	Profile.data.erase("races")
	Events.race_finished.connect(_over)
	Events.notify.connect(func(text: String, _k: StringName) -> void: said = text)


func _road(length: float) -> void:
	var c := Game.player.car
	var id := Db.island_at(c.global_position)
	var isl: Island = Game.world.island(id) if id != &"" else null
	var dir := c.linear_velocity if c.speed() > 4.0 else -c.global_basis.z
	var trace := RaceDuel.wander(isl.roads, c.global_position, dir, length, rng, PackedVector3Array([c.global_position])) if isl else {}
	if trace.is_empty(): return
	var course := RaceCourse.make({loop = false, laps = 1, id = &"bot"}, trace, false)
	var tr := RaceTracker.new(course, 0.0)
	if driver == null:
		driver = RaceDriver.new(); driver.skill = float(Dev.opt("skill", "0.8")); driver.flair = 0.2
		driver.setup(c, course, tr, 3); driver.active = true
		driver.stuck.connect(func() -> void: c.place(driver.course.reset_pose(maxf(driver.tracker.run - 5.0, 0.0))))
		add_child(driver)
	else: driver.reroute(course, tr)


func _physics_process(dt: float) -> void:
	var p := Game.player
	if p == null or p.mode != PlayerController.Mode.DRIVING: return
	t += dt; wait += dt
	if t > 420.0: return _end(false, "nothing came of it (step %d)" % step)
	var c := p.car; var d := Races.duel
	if driver:
		driver.tracker.update(c.global_position, c.linear_velocity, 0.0, dt)
		if driver.tracker.run > driver.course.total - 200.0: _road(5000.0)
	match step:
		0:
			var n := Game.world.island(Db.island_at(c.global_position)).roads.nearest(c.global_position)
			c.place(Transform3D(Basis.looking_at(n.dir), n.pos + Vector3.UP * 0.3)); _road(5000.0)
			step = 1; wait = 0.0
		1:
			if wait > 3.0:
				if d.appear(c, StringName(Dev.opt("rival", ""))): step = 2; wait = 0.0; print("[duel] %s appears %.0f m away, tier %d" % [d.card.name, d.car.global_position.distance_to(c.global_position), d.tier])
				elif wait > 30.0: _end(false, "no road for a rival")
		2:
			if d.phase == RaceDuel.NONE: return _end(false, "the rival left before we met")
			# follow them until we are close
			if d.driver.course and Engine.get_physics_frames() % 90 == 0:
				var v := d.car.linear_velocity
				var line := PackedVector3Array([c.global_position]); line.append_array(Game.world.island(Db.island_at(c.global_position)).roads.find_path(c.global_position, d.car.global_position))
				var tr := RaceDuel.wander(Game.world.island(Db.island_at(c.global_position)).roads, d.car.global_position + v * 0.5, v, 400.0, rng, line)
				if not tr.is_empty():
					var course := RaceCourse.make({loop = false, laps = 1, id = &"bot"}, tr, false); driver.reroute(course, RaceTracker.new(course, 0.0))
			Heat.clear() # nobody gets a duel with the police behind them, and this one speeds
			if c.global_position.distance_to(d.car.global_position) < 30.0 and d.spot:
				print("[duel] caught up after %.0f s, prompt '%s'" % [wait, d.spot.prompt])
				d.spot.used.emit(p); step = 3; wait = 0.0
		3:
			if Races.state.phase == "running":
				step = 4; wait = 0.0; _road(5000.0)
				if Dev.has("park"): driver.active = false
			elif wait > 10.0: _end(false, "the duel did not start: said '%s', duel phase %d, race state %s, busy '%s', law %d, %.0f m apart" % [said, d.phase, Races.state.phase, Races.busy, Heat.state,
				c.global_position.distance_to(d.car.global_position) if is_instance_valid(d.car) else -1.0])
		4:
			# behind: take the road the rival takes, like anyone would. In front: go where the road goes.
			var after := d.lead < 12.0
			if after and d.driver.course and driver.course != d.driver.course and not d._chasing:
				var tr := RaceTracker.new(d.driver.course, 0.0)
				var at := d.driver.course.track.locate(c.global_position, maxf(d.driver.tracker.run - 320.0, 0.0), d.driver.tracker.run + 40.0)
				if absf(at.y) < 40.0: tr.moved_to(at.x); driver.reroute(d.driver.course, tr)
			elif not after and driver.course == d.driver.course and d.driver.course: _road(5000.0)
	if Dev.has("trace") and step >= 2 and t > log_t:
		log_t = t + 2.0
		if is_instance_valid(d.car): print("[t] %.0f %s lead %+.0f  me %.0f m/s  rival %.0f m/s %s run %.0f off %s pace %.2f" % [wait, Races.state.phase, Races.state.get("lead", 0.0), c.speed(), d.car.speed(), "chasing" if d._chasing else "ahead", d.driver.tracker.run if d.driver.tracker else 0.0, d.driver.tracker.off_road if d.driver.tracker else false, d.driver.pace])


func _over(r: Dictionary) -> void:
	print("[duel] %s: %s after %.0f s, lead %+.0f, prize %d + %d, credits %d, rival resets %d %s" % [r.name, "WON" if r.won else "LOST", r.time, r.lead, r.prize, r.bonus, Profile.credits(), Races.duel.driver.resets if Races.duel.driver else -1, r.reason])
	if Dev.has("park"): _end(not r.won and Profile.credits() == 1000, "parked, so it had to be lost")
	else: _end(r.won and Profile.credits() == 1000 + r.prize + r.bonus and r.prize > 0, "driven to win")


func _end(ok: bool, why: String) -> void:
	set_physics_process(false)
	Engine.physics_ticks_per_second = 60; Engine.time_scale = 1.0
	Dev.finish(ok, why)
