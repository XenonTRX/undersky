extends Node
## Two people in one race over the network. Both sit at the same start line, one of them starts the race, both drive it.
##   tests/bots/race_peers.sh [--starter=guest] [--race=<id>] [--fast=2] [--leaver=guest]
## Each side checks: same field, both people in it, its own place, prize and purse, the friend seen moving, free again afterwards.
## The script beside it checks that the two sides agree.

var driver: RaceDriver
var result := {}
var roster := []
var t := 0.0
var idle_for := 0.0
var purse := 0
var asked := false
var friend_from := Vector3.INF
var friend_moved := 0.0
var friend_at := Vector3.INF
var bad: PackedStringArray = []
var spec := {}
var role := ""
var seen_me := false


func _ready() -> void:
	role = "host" if Net.is_host() else "guest"
	var fast := int(Dev.opt("fast", "2"))
	Engine.physics_ticks_per_second = 60 * fast; Engine.time_scale = fast; Engine.max_physics_steps_per_frame = 8 * fast
	Profile.data.credits = 50000
	Profile.data.erase("races")
	Events.race_finished.connect(func(r: Dictionary) -> void: result = r.duplicate())


func _physics_process(dt: float) -> void:
	t += dt
	if Game.player == null:
		if t > 15.0 or seen_me: _end("lost the session after %.1f s" % t)
		return
	seen_me = true
	if t > 330.0: return _end("still in phase %s after %.0f s" % [Races.state.phase, t])
	if Game.player.mode != PlayerController.Mode.DRIVING: return
	var c := Game.player.car
	for o: Car in Entities.all_of(&"car"):
		if o.owner_peer == 0 or o.owner_peer == Net.my_id(): continue
		if friend_from == Vector3.INF or Races.state.phase != "running": friend_from = o.global_position
		friend_at = o.global_position
		friend_moved = maxf(friend_moved, friend_from.distance_to(o.global_position))
	match String(Races.state.phase):
		"idle":
			if not result.is_empty():
				idle_for += dt
				if idle_for > 1.0: _end("")
				return
			_to_the_line(c)
		"countdown":
			if driver == null and Races.tracker:
				roster = Races._roster.duplicate(true)
				driver = RaceDriver.new(); driver.skill = 0.85 if Net.is_host() else 0.6; driver.aggression = 0.4; driver.flair = 0.2
				driver.setup(c, Races.course, Races.tracker, 90 + Net.my_id() % 7)
				driver.stuck.connect(func() -> void: Races.reset_to_track())
				add_child(driver)
		"running":
			driver.active = true
			if Dev.opt("leaver", "") == role and Races.tracker.run > Races.course.total * 0.3: Races.quit("Left")
		"done":
			if driver: driver.active = false
			DriverInput.drive(c, 0.0, 1.0 if c.speed() > 2.0 else 0.0, 0.0, false, false, false, dt)


func _to_the_line(c: Car) -> void:
	if spec.is_empty():
		for r: Dictionary in Races.list(&"halcyon"):
			if Dev.has("race"):
				if String(r.id) == Dev.opt("race"): spec = r
			elif r.kind == &"sprint" and (spec.is_empty() or int(r.tier) < int(spec.tier)): spec = r
		if spec.is_empty(): return
	if friend_from == Vector3.INF or t < 6.0: return
	var spot := (spec.start as Transform3D).translated_local(Vector3(-2.5 if Net.is_host() else 2.5, 0.3, 14))
	if c.global_position.distance_to(spot.origin) > 12.0:
		c.place(spot); Heat.clear() if Net.is_host() else null
		purse = Profile.credits(); idle_for = 0.0
		return
	if friend_at.distance_to(spot.origin) > 40.0: # on their way
		idle_for = 0.0
		return
	idle_for += dt_now()
	if idle_for > 4.0 and not asked and Dev.opt("starter", "host") == role:
		asked = Races.start(spec.id)
		if not asked: idle_for = 0.0
	if asked: idle_for = 0.0


func dt_now() -> float: return get_physics_process_delta_time()


func _end(why: String) -> void:
	set_physics_process(false)
	Engine.physics_ticks_per_second = 60; Engine.time_scale = 1.0
	if why != "": bad.append(why)
	var people := roster.filter(func(r: Dictionary) -> bool: return int(r.key) > 0)
	if people.size() != 2: bad.append("%d people on the grid" % people.size())
	if friend_moved < 100.0: bad.append("the friend's car moved only %.0f m on this screen" % friend_moved)
	if result.is_empty(): bad.append("no result")
	else:
		var due: int = purse - int(spec.buy_in) + int(result.prize) + int(result.bonus)
		if Profile.credits() != due: bad.append("has %d credits, should have %d" % [Profile.credits(), due])
		if result.quit != (Dev.opt("leaver", "") == role): bad.append("quit is %s (%s)" % [result.quit, result.get("reason", "")])
	print("[agree] race %s field %s" % [spec.get("id", "?"), ",".join(roster.map(func(r: Dictionary) -> String: return "%d:%s" % [r.key, r.name]))])
	print("[place] %s P%d of %d in %.2f s, prize %d" % [role, result.get("position", 0), roster.size(), result.get("time", 0.0), int(result.get("prize", 0)) + int(result.get("bonus", 0))])
	for b in bad: print("[peers] BAD %s: %s" % [role, b])
	# whoever is done first keeps the session open for the other
	if Net.is_host():
		var until := Time.get_ticks_msec() + 40000
		while Net.roster.size() > 1 and Time.get_ticks_msec() < until: await get_tree().create_timer(0.3).timeout
	Dev.finish(bad.is_empty(), "%s: P%d in %.1f s" % [role, result.get("position", 0), result.get("time", 0.0)])
