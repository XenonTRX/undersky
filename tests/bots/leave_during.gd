extends Node
## Leaves for the title screen in the middle of things, the way a player does: paused, from a key press. The engine hands
## those out before the physics step of the same frame, so everything that outlives the world gets one more turn after the
## world is gone. Then starts the game again. Fails on any error the engine reports on the way.
##   HEADLESS=1 tools/run.sh --mode=car --island=halcyon --bot=res://tests/bots/leave_during.gd --what=race|grid|duel|chase|nothing
##   --after=2 seconds in the world before anything starts; early on, workers are still busy with it
##   --what=nothing goes with anything: --mode=ship --mission=dress_rehearsal --story=8 --after=8

## Listens to everything the engine complains about.
class Ear extends Logger:
	var heard: PackedStringArray = []
	func _log_error(_function: String, file: String, line: int, code: String, rationale: String, _notify: bool, type: int, traces: Array[ScriptBacktrace]) -> void:
		if type == ERROR_TYPE_WARNING: return
		var at := "%s:%d" % [file, line]
		for b in traces:
			if b.get_frame_count() > 0: at = "%s:%d" % [b.get_frame_file(0), b.get_frame_line(0)]
		heard.append("%s (%s)" % [rationale if rationale != "" else code, at])


var ear := Ear.new()
var what := Dev.opt("what", "race")
var took := 0


func _ready() -> void:
	OS.add_logger(ear)
	while Game.player == null or Game.player.vehicle == null or (what != "nothing" and Game.player.mode != PlayerController.Mode.DRIVING): await get_tree().physics_frame
	await _secs(float(Dev.opt("after", "2")))
	var c := Game.player.car
	match what:
		"race", "grid":
			var all: Array = Races.list(&"halcyon")
			while all.is_empty(): await _secs(0.5); all = Races.list(&"halcyon")
			for r: Dictionary in all:
				c.place((r.start as Transform3D).translated_local(Vector3(0, 0.3, 12)))
				await _secs(0.5)
				if Races.start(r.id): break
			if not await _until(func() -> bool: return Races.state.phase == ("running" if what == "race" else "countdown")): return _end("no race to leave")
			await _secs(3.0 if what == "race" else 1.0)
			print("[leave] %d rivals" % Races.host.entrants.filter(func(e: RaceHost.Entrant) -> bool: return e.driver != null).size())
		"duel":
			var n := Game.world.island(&"halcyon").roads.nearest(c.global_position)
			c.place(Transform3D(Basis.looking_at(n.dir), n.pos + Vector3.UP * 0.3))
			await _secs(1.0)
			if not await _until(func() -> bool: return Races.duel.appear(c, &"")): return _end("no rival to leave")
			await _secs(3.0)
			print("[leave] rival %.0f m away" % Races.duel.car.global_position.distance_to(c.global_position))
		"chase":
			Heat.add(3.0, &"alarm", c.global_position)
			if not await _until(func() -> bool: return Entities.all_of(&"car").size() > 1): return _end("no police to leave")
			await _secs(3.0)
			print("[leave] heat %d, %d cars" % [Heat.level, Entities.all_of(&"car").size()])
	var before := ear.heard.size()
	get_tree().paused = true
	process_mode = Node.PROCESS_MODE_ALWAYS
	await _secs(0.3)
	var k := InputEventKey.new()
	k.keycode = KEY_F14; k.pressed = true
	Input.parse_input_event(k)
	await _secs(1.5)
	if Game.world != null: return _end("still in the world")
	print("[leave] left in %d ms, %d errors" % [took, ear.heard.size() - before])
	if took > 400: return _end("leaving froze the game for %d ms" % took)
	Game.start_world()
	if not await _until(func() -> bool: return Game.player != null and Game.player.vehicle != null): return _end("no way back in")
	await _secs(2.0)
	_end("")


func _input(e: InputEvent) -> void:
	if e is InputEventKey and e.keycode == KEY_F14 and e.pressed:
		var t := Time.get_ticks_msec()
		Game.to_menu()
		took = Time.get_ticks_msec() - t


func _secs(s: float) -> void: await get_tree().create_timer(s, true).timeout


func _until(yes: Callable) -> bool:
	for i in 80:
		if yes.call(): return true
		await _secs(0.25)
	return false


func _end(why: String) -> void:
	OS.remove_logger(ear)
	var seen := {}
	for h in ear.heard: seen[h] = int(seen.get(h, 0)) + 1
	for h: String in seen: print("[leave] %d x %s" % [seen[h], h])
	Dev.finish(why == "" and seen.is_empty(), "%s: %s" % [what, why if why != "" else "%d errors" % ear.heard.size()])
