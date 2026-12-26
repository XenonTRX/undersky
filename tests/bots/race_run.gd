extends Node
## Races events for real with a bot in the player's seat and says how it went.
##   HEADLESS=1 tools/run.sh --mode=car --island=halcyon --bot=res://tests/bots/race_run.gd [--race=<id>|--kinds=circuit,sprint]
##   --skill=0.7 the stand-in's skill   --car=stray --stage=0 its car   --fast=12 simulation speed   --trace   --field_only: only the computer drivers matter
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
			if Races.start(r.id): todo.pop_front(); waiting = 0.0
			elif waiting > 5.0: bad.append("%s would not start" % r.id); todo.pop_front(); waiting = 0.0
		"countdown":
			if driver == null and Races.tracker:
				driver = RaceDriver.new(); driver.skill = skill; driver.aggression = 0.5; driver.flair = float(Dev.opt("flair", "0.2"))
				driver.setup(Game.player.car, Races.course, Races.tracker, 99)
				driver.stuck.connect(func() -> void: Races.reset_to_track())
				add_child(driver)
			if driver: Game.player.car.input.throttle = 1.0 if Races._rev < 0.78 else 0.0
		"running":
			if driver:
				driver.active = true
				if driver.car != Game.player.car: driver.take(Game.player.car)
			_watch(dt)
		"done":
			if driver: driver.active = false


func _watch(dt: float) -> void:
	if not Dev.has("trace"): return
	log_t -= dt
	if log_t > 0.0: return
	log_t = float(Dev.opt("trace", "1.0")) if float(Dev.opt("trace")) > 0.05 else 1.0
	var c := Game.player.car
	var row := "%5.1f me %4.0f m %4.1f m/s off %+4.1f slip %+3.0f gate %d want %.0f |" % [t, Races.tracker.run, c.speed(), Races.tracker.across, rad_to_deg(c.slip_angle), Races.tracker.gate, driver._planned(Races.tracker.s())]
	for e in Races.host.entrants:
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
		if e.time < 0.0 and e.run < h.course.total * 0.7: bad.append("%s: %s only got to %d%%" % [r.id, e.name, int(100.0 * e.run / h.course.total)])
	if r.quit or r.time <= 0.0: bad.append("%s: the player's stand-in did not finish (%s)" % [r.id, r.get("reason", "")])
	print("[race] ", line)
	results.append(r)


func _done() -> void:
	set_physics_process(false)
	Engine.physics_ticks_per_second = 60; Engine.time_scale = 1.0
	for b in bad: print("[race] BAD ", b)
	Dev.finish(bad.is_empty() and not results.is_empty(), "%d races, won %d" % [results.size(), results.filter(func(r: Dictionary) -> bool: return r.won).size()])
