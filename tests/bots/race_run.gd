extends Node
## Races events for real with a bot in the player's seat and says how it went.
##   HEADLESS=1 tools/run.sh --mode=car --island=halcyon --bot=res://tests/bots/race_run.gd [--race=<id>|--kinds=circuit,sprint]
##   --skill=0.7 the stand-in's skill   --car=stray --stage=0 its car   --fast=12 simulation speed   --trace=0.2 every 0.2 s   --watch=Vesper trace that racer instead   --incidents   --last: wait short of the line until every other racer is home, so that all of them have to make it
## Fails when a racer never finishes, gets stuck a lot, or leaves the road too much.

var todo: Array = []
var results: Array = []
var driver: RaceDriver
var mine: RaceTracker
var car: Car
var skill := 0.7
var bad: PackedStringArray = []
var t := 0.0
var log_t := 0.0
var waiting := 0.0
var last_run := {}
var gone: Array = []
var purse := 0


func _ready() -> void:
	skill = float(Dev.opt("skill", "0.7"))
	var fast := int(Dev.opt("fast", "12"))
	if DisplayServer.get_name() == "headless" and fast > 1:
		# same 1/60 s step as the real game, just more of them
		Engine.physics_ticks_per_second = 60 * fast; Engine.time_scale = fast; Engine.max_physics_steps_per_frame = 8 * fast
	Profile.data.credits = 50000
	var id := StringName(Dev.opt("car", "stray"))
	Profile.data.cars[id] = Db.default_car_build(id); Profile.data.active_car = id
	var st := int(Dev.opt("stage", "0"))
	Profile.data.cars[id].upgrades = {engine = st, nitro = st, tires = st, weight = st, armor = 0}
	Profile.data.erase("races")
	for r: Dictionary in Races.list(StringName(Dev.opt("island", "halcyon"))):
		if Dev.has("race") and String(r.id) != Dev.opt("race"): continue
		if Dev.has("kinds") and not (String(r.kind) in Dev.opt("kinds").split(",")): continue
		if Dev.has("tier") and not (str(r.tier) in Dev.opt("tier").split(",")): continue
		todo.append(r)
	Events.race_finished.connect(_on_finished)
	Events.race_countdown.connect(func(n: int) -> void: if n == 0: t = 0.0)


func _physics_process(dt: float) -> void:
	if Game.player == null or Game.player.mode != PlayerController.Mode.DRIVING: return
	t += dt; waiting += dt
	if waiting > 420.0:
		bad.append("gave up waiting in phase %s" % Races.state.phase)
		return _done()
	match Races.state.phase:
		"idle":
			if driver: driver.queue_free(); driver = null
			if Races.busy != &"": return
			if todo.is_empty(): return _done()
			var r: Dictionary = todo[0]
			var there: Transform3D = r.start
			Game.player.car.place(there.translated_local(Vector3(0, 0.3, 12)))
			Heat.clear()
			purse = Profile.credits()
			if Races.start(r.id): todo.pop_front(); waiting = 0.0
			elif waiting > 5.0: bad.append("%s would not start" % r.id); todo.pop_front(); waiting = 0.0
		"countdown":
			if driver == null and Races.tracker:
				driver = RaceDriver.new(); driver.skill = skill; driver.aggression = 0.5; driver.flair = float(Dev.opt("flair", "0.2")); driver.show = Races.course.spec.kind == &"drift"
				driver.setup(Game.player.car, Races.course, Races.tracker, 99)
				driver.stuck.connect(func() -> void: Races.reset_to_track())
				add_child(driver)
			if driver: Game.player.car.input.throttle = 1.0 if Races._rev < 0.78 else 0.0
		"running":
			if driver:
				driver.active = not (Dev.has("last") and Races.tracker.run > Races.course.total - 450.0 and Races.host.entrants.any(func(e: RaceHost.Entrant) -> bool: return e.driver != null and e.time < 0.0))
				if driver.car != Game.player.car: driver.take(Game.player.car)
			_watch(dt)
		"done":
			if driver: driver.active = false


## --incidents: a line each time somebody leaves the road, hits something hard or has to be put back.
func _incidents() -> void:
	for e in Races.host.entrants:
		if e.driver and (not is_instance_valid(e.car) or e.car.dead) and not e.name in gone:
			gone.append(e.name)
			print("[inc] %5.1f %s LOST ITS CAR at run %.0f across %.1f up %.1f, last speed %.0f" % [t, e.name, e.run, e.tracker.across, e.tracker.above, last_run.get(e.name, [0, 0, -1.0])[2]])
		if e.driver == null or not is_instance_valid(e.car): continue
		var was: Array = last_run.get(e.name, [false, 0, 0.0])
		var c: Car = e.car
		var tag := ""
		if e.tracker.off_road and not was[0]: tag = "OFF"
		elif e.driver.resets > was[1]: tag = "RESET"
		elif was[2] - c.speed() > 7.0: tag = "HIT %.0f->%.0f" % [was[2], c.speed()]
		if tag != "":
			var i := Races.course.track.index(e.tracker.s()); var near := ""
			for o: Car in get_tree().get_nodes_in_group(&"cars"):
				if o != c and o.global_position.distance_to(c.global_position) < 9.0: near += " " + o.display_name.get_slice(" ", 0)
			print("[inc] %5.1f %-9s %-13s run %4.0f gate %d (%4.0f) sp %2.0f want %2.0f across %+5.1f lim %+.1f/%+.1f line %+.1f shift %+.1f->%+.1f steer %+.1f %s trust %.2f err %.2f up %+.1f near:%s" % [t, e.name.get_slice(" ", 0).left(9), tag, e.tracker.run, e.tracker.gate, Races.course.gate_run(e.tracker.gate), c.speed(), e.driver._planned(e.tracker.s()),
				e.tracker.across, Races.course.track.left[i], Races.course.track.right[i], Races.course.track.offset[i], e.driver._shift, e.driver._want_shift, c.input.steer, "drift" if c.drifting else ("hand" if c.input.handbrake else "-"), e.driver._trust, e.driver._error, e.tracker.above, near])
		last_run[e.name] = [e.tracker.off_road, e.driver.resets, c.speed()]


func _watch(dt: float) -> void:
	if Dev.has("incidents"): _incidents()
	if not Dev.has("trace"): return
	log_t -= dt
	if log_t > 0.0: return
	log_t = float(Dev.opt("trace"))
	var c := Game.player.car; var tr := Races.tracker; var dr := driver; var who := "me"
	for e in Races.host.entrants:
		if Dev.has("watch") and e.driver and e.name.begins_with(Dev.opt("watch")): c = e.car; tr = e.tracker; dr = e.driver; who = Dev.opt("watch")
	var row := "%5.1f %s %4.0f m %4.1f m/s off %+4.1f up %+.1f slip %+3.0f gate %d want %.0f plan %+4.1f steer %+.2f%s thr %.1f brk %.1f%s w%d shift %+.1f trust %.2f slow %.0f |" % [t, who, tr.run, c.speed(), tr.across, tr.above, rad_to_deg(c.slip_angle), tr.gate, dr._planned(tr.s()), Races.course.track.offset_at(tr.s()), c.input.steer, "H" if c.input.handbrake else ("d" if c.drifting else " "),
		c.input.throttle, c.input.brake, "N" if c.nitro_active else " ", c.grounded, dr._shift, dr._trust, dr._slow_for]
	if not Dev.has("watch"): for e in Races.host.entrants:
		if e.car: row += "  %s %4.0f/%2.0f%s" % [e.name.get_slice(" ", 0).left(5), e.tracker.run, e.car.speed(), "d" if e.car.drifting else ""]
	print("[t] ", row)


func _on_finished(r: Dictionary) -> void:
	# let the rest of the field come home before judging it
	var h := Races.host
	var spec := h.spec
	var ran := h.entrants.duplicate()
	var line := "%-24s %-7s T%d  me P%d %6.1f s%s" % [r.name, r.kind, spec.tier, r.position, r.time, "  score %d of %d" % [r.score, spec.targets[0].score] if r.kind == &"drift" else ""]
	if r.kind == &"time": line += "  medal %s (gold %.1f bronze %.1f)" % [r.get("medal", ""), spec.medals.gold, spec.medals.bronze]
	if driver:
		line += "  off %.1f%% resets %d" % [100.0 * driver.off_ticks / maxf(driver.ticks, 1), driver.resets]
	for e in ran:
		if e.driver == null: continue
		var off: float = 100.0 * e.driver.off_ticks / maxf(e.driver.ticks, 1)
		line += "\n[race]        %-16s %-8s skill %.2f  %s  off %.1f%% resets %d mistakes %d nerve %.2f" % [e.name, e.card.build.id, e.driver.skill, "%6.1f s" % e.time if e.time >= 0 else "at %d%%" % int(100.0 * e.run / h.course.total), off, e.driver.resets, e.driver.mistakes, e.driver._trust]
		if off > 6.0: bad.append("%s: %s off road %.0f%%" % [r.id, e.name, off])
		if e.driver.resets > 1: bad.append("%s: %s reset %d times" % [r.id, e.name, e.driver.resets])
		if e.time < 0.0 and (Dev.has("last") or e.run < h.course.total * 0.7): bad.append("%s: %s only got to %d%%" % [r.id, e.name, int(100.0 * e.run / h.course.total)])
	if (r.quit or r.time <= 0.0) and not Dev.has("last"): bad.append("%s: the player's stand-in did not finish (%s)" % [r.id, r.get("reason", "")])
	# paid out what was promised, minus the buy-in
	var due: int = purse - int(spec.buy_in) + int(r.prize) + int(r.bonus)
	if Profile.credits() != due: bad.append("%s: has %d credits, should have %d" % [r.id, Profile.credits(), due])
	if r.won and (int(r.prize) <= 0 or not r.first_win or int(r.bonus) <= 0): bad.append("%s: won but no prize" % r.id)
	line += "\n[race]        paid %d + %d for a buy-in of %d" % [r.prize, r.bonus, spec.buy_in]
	print("[race] ", line)
	results.append(r)


func _done() -> void:
	set_physics_process(false)
	Engine.physics_ticks_per_second = 60; Engine.time_scale = 1.0
	for b in bad: print("[race] BAD ", b)
	Dev.finish(bad.is_empty() and not results.is_empty(), "%d races, won %d" % [results.size(), results.filter(func(r: Dictionary) -> bool: return r.won).size()])
