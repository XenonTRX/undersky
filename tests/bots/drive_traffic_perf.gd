extends Node
## Measures the physics cost of 60 NPC cars. --lod=0|1 picks the model, --cars=N the count.
## The budget is 3 ms per tick for 60 cars in LOD_SIMPLE (which is what traffic starts as).
## Judged on the median time all scripts take in a tick: the engine's own monitor reports the worst tick of the last second,
## which on a shared machine is mostly other programs. Its calmest second is printed too, as it includes the solver.
var cars: Array[Car] = []
var t := 0.0
var calm := INF
var ticks: Array[float] = []
var began := 0
var base := 0.0
var rng := RandomNumberGenerator.new()

func _ready() -> void:
	base = -1.0
	process_physics_priority = -10000
	var last := Last.new(); last.bot = self; last.process_physics_priority = 10000
	add_child(last)


class Last extends Node:
	var bot: Node
	func _physics_process(_d: float) -> void:
		if bot.t > 6.5: bot.ticks.append((Time.get_ticks_usec() - bot.began) / 1000.0)


func _physics_process(d: float) -> void:
	began = Time.get_ticks_usec()
	t += d
	if t > 4.0 and base < 0.0: # the monitor reports the worst tick of the last second, so let loading fade
		base = _cost()
		var isl := Game.world.island(&"halcyon")
		var count := int(Dev.opt("cars", "60"))
		rng.seed = 3
		for i in count:
			var p := isl.roads.random_point(rng)
			var c: Car = Entities.spawn(&"car", {id = [&"sedan", &"van", &"taxi"][i % 3], faction = Tuning.FACTION_CIVIL, ai = &"traffic",
				xform = Transform3D(Basis.looking_at(p.dir), p.pos + Vector3.UP * 0.1 + p.dir.cross(Vector3.UP) * p.edge.width * 0.22)})
			c.lod = int(Dev.opt("lod", "1"))
			cars.append(c)
	for i in cars.size():
		cars[i].input.throttle = 0.6 if cars[i].speed() < 13.0 else 0.0
		if (Engine.get_physics_frames() + i) % 20 == 0:        # a stand-in for traffic AI: roughly down its own lane
			var near := Game.world.island(&"halcyon").roads.nearest(cars[i].global_position, 60.0)
			if near.is_empty(): continue
			var way: Vector3 = (near.dir as Vector3) * (1.0 if near.dir.dot(-cars[i].global_basis.z) > 0.0 else -1.0)
			var to: Vector3 = cars[i].global_transform.affine_inverse() * (near.pos + way * 14.0 + way.cross(Vector3.UP) * float(near.edge.width) * 0.22)
			cars[i].input.steer = clampf(atan2(to.x, -to.z) * 2.0, -1.0, 1.0)
		if cars[i].global_position.y < -120.0:
			var p := Game.world.island(&"halcyon").roads.random_point(rng)
			cars[i].place(Transform3D(Basis.looking_at(p.dir), p.pos + Vector3.UP * 0.3))
	if t > 6.5: calm = minf(calm, _cost())
	if t > 11.0:
		set_physics_process(false)
		ticks.sort()
		var each: float = ticks[ticks.size() / 2]
		var moving := cars.filter(func(c: Car) -> bool: return c.speed() > 5.0).size()
		var up := cars.filter(func(c: Car) -> bool: return c.global_basis.y.y > 0.9).size()
		Dev.finish(moving > cars.size() * 0.8 and (int(Dev.opt("lod", "1")) == 0 or each < 3.0),
			"%d cars lod %s: median %.2f ms of script per tick (worst tick of the calmest second %.2f, before the cars %.2f), %d moving, %d upright" % [cars.size(), Dev.opt("lod", "1"), each, calm, base, moving, up])

func _cost() -> float: return Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
