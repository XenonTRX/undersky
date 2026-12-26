extends Node
## Cost of 400 live projectiles in the real world with 24 ships about. The limit is 2 ms per physics tick.
##   tools/run.sh --mode=ship --bot=res://tests/bots/combat_bench.gd   (also with HEADLESS=1)
const WANT := 400
var ships: Array[Ship] = []
var phase := 0
var t := 0
var cost := PackedFloat32Array()
var count := PackedFloat32Array()
var frames := PackedFloat32Array()
const MIXES := [[&"pulse"], [&"pulse", &"autocannon", &"pulse", &"singer"], [&"scatter", &"pulse", &"dart", &"glasswind", &"swarm"]]


func _ready() -> void:
	Combat.set_physics_process(false) # we call it ourselves, with a stopwatch
	var at := Vector3(0, 900, 1400)
	for i in 24:
		var a := TAU * i / 24.0
		var s: Ship = Entities.spawn(&"ship", {id = [&"dart", &"lancer", &"hulk"][i % 3], faction = [Tuning.FACTION_PIRATE, Tuning.FACTION_LAW][i % 2],
			xform = Transform3D(Basis(Vector3.UP, a), at + Vector3(sin(a), 0.2 * cos(a * 5.0), cos(a)) * 280.0)})
		s.input.throttle = 0.6; s.input.steer = Vector2(0.5, 0.0)
		ships.append(s)


func _process(d: float) -> void:
	if t > 60: frames.append(d * 1000.0)


func _physics_process(delta: float) -> void:
	t += 1
	for s in ships: s.hull = 9999.0; s.shield = 500.0 if s.entity_id % 2 else 0.0
	var mix: Array = MIXES[phase]
	var guard := 0
	while Combat.sim.live.size() < WANT and guard < (40 if t < 30 else 14):
		var s: Ship = ships[(t * 7 + guard) % ships.size()]
		var o: Ship = ships[(t * 3 + guard * 5 + 1) % ships.size()]
		guard += 1
		if o.faction == s.faction: continue
		var w: StringName = mix[(t + guard) % mix.size()]
		var from := s.global_position + s.global_position.direction_to(o.global_position) * 14.0
		Combat.fire(s, w, from, from.direction_to(o.global_position) + Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5) * 0.12, o.entity_id)
	var t0 := Time.get_ticks_usec()
	Combat.sim.tick(delta)
	var t1 := Time.get_ticks_usec()
	Combat.effects.tick(Combat.sim.clock)
	if t > 60:
		cost.append((t1 - t0) / 1000.0); count.append(Combat.sim.live.size())
	if t >= 300:
		cost.sort(); frames.sort()
		var mean := 0.0
		for c in cost: mean += c / cost.size()
		var n := 0.0
		for c in count: n += c / count.size()
		print("[bench] %s: %d live, tick mean %.2f ms, p95 %.2f, worst %.2f | frame median %.1f ms" % [", ".join(mix), n, mean, cost[int(cost.size() * 0.95)], cost[-1], frames[frames.size() / 2]])
		if phase == 1: set_meta(&"mean", mean)
		cost.clear(); count.clear(); frames.clear(); t = 0
		Combat.sim.clear(); Combat.effects.clear()
		phase += 1
		if phase >= MIXES.size():
			set_physics_process(false)
			Combat.set_physics_process(true)
			Dev.finish(get_meta(&"mean") < 2.0, "400 mixed shots: %.2f ms per tick" % get_meta(&"mean"))
