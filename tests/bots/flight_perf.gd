extends Node
## What does a sky full of ships cost per physics tick? Compares 0 and 40 ships, near and spread out.
##   HEADLESS=1 tools/run.sh --bot=res://tests/bots/flight_perf.gd --quit=40     fails above the 2 ms budget

const COUNT := 40
var ships: Array[Ship] = []
var open := 0
var spent: Array[int] = []
var steps: Array[int] = []
var closed := 0
var frame := -1


class Bookend extends Node:
	var fn: Callable
	func _physics_process(_d: float) -> void: fn.call()


func _ready() -> void:
	# Ask for far more ticks than we can have, so ticks run back to back and the gap between two is the physics step.
	Engine.physics_ticks_per_second = 3000
	Engine.max_physics_steps_per_frame = 16
	for first: bool in [true, false]:
		var b := Bookend.new()
		b.process_physics_priority = -100 if first else 100
		b.fn = _open if first else _close
		add_child(b)
	await get_tree().create_timer(1.0).timeout
	var idle := await measure()
	var results := {}
	for spread: float in [60.0, 500.0]:
		for i in COUNT:
			var id: StringName = [&"dart", &"lancer", &"hulk", &"ferry"][i % 4]
			var at := Game.player.ship.global_position + Vector3((i % 8 - 4) * spread, 150 + spread * 0.2 * (i % 3), (i / 8 - 2) * spread)
			var s := Entities.spawn(&"ship", {id = id, faction = Tuning.FACTION_CIVIL, xform = Transform3D(Basis.IDENTITY, at), ai = &"lab"}) as Ship
			s.input.throttle = 0.8
			s.input.steer = Vector2(0.9, 0.05)
			s.input.boost = i % 5 == 0
			ships.append(s)
		await get_tree().create_timer(0.5).timeout
		results[spread] = await measure()
		for s in ships: Entities.despawn(s.entity_id)
		ships.clear()
		await get_tree().create_timer(0.3).timeout
	var worst := 0.0
	for spread: float in results:
		var r: Vector2 = results[spread] - idle
		worst = maxf(worst, r.x + r.y)
		print("[perf] %d ships every %.0f m: scripts %.2f ms + physics step %.2f ms per tick" % [COUNT, spread, r.x, r.y])
	Dev.finish(worst < 2.0, "40 ships cost %.2f ms per tick (budget 2)" % worst)


func _open() -> void:
	open = Time.get_ticks_usec()
	if frame == Engine.get_process_frames(): steps.append(open - closed)
	frame = Engine.get_process_frames()


func _close() -> void:
	closed = Time.get_ticks_usec()
	spent.append(closed - open)


## Median script time and median physics step, in ms.
func measure() -> Vector2:
	spent.clear(); steps.clear()
	for i in 900: await get_tree().physics_frame
	spent.sort(); steps.sort()
	return Vector2(spent[spent.size() / 2], steps[steps.size() / 2]) / 1000.0
