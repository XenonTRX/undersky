extends Node
## Measures the physics cost of 60 NPC cars. --lod=0|1 picks the model, --cars=N the count.
## The budget is 3 ms per tick for 60 cars in LOD_SIMPLE (which is what traffic starts as).
var cars: Array[Car] = []
var t := 0.0
var sum := 0.0
var n := 0
var base := 0.0
var rng := RandomNumberGenerator.new()

func _ready() -> void:
	base = -1.0

func _physics_process(d: float) -> void:
	t += d
	if t > 4.0 and base < 0.0: # the monitor reports the worst tick of the last second, so let loading fade
		base = _cost()
		var isl := Game.world.island(&"halcyon")
		var count := int(Dev.opt("cars", "60"))
		rng.seed = 3
		for i in count:
			var p := isl.roads.random_point(rng)
			var c: Car = Entities.spawn(&"car", {id = [&"sedan", &"van", &"taxi"][i % 3], faction = Tuning.FACTION_CIVIL, ai = &"traffic",
				xform = Transform3D(Basis.looking_at(p.dir), p.pos + Vector3.UP * 0.1 + p.dir.cross(Vector3.UP) * 4.0)})
			c.lod = int(Dev.opt("lod", "1"))
			cars.append(c)
	for i in cars.size():
		cars[i].input.throttle = 0.6
		cars[i].input.steer = sin(t * 0.7 + i) * 0.4
		if cars[i].global_position.y < -120.0:
			var p := Game.world.island(&"halcyon").roads.random_point(rng)
			cars[i].place(Transform3D(Basis.looking_at(p.dir), p.pos + Vector3.UP * 0.3))
	if t > 6.5:
		sum += _cost(); n += 1
	if t > 11.0:
		set_physics_process(false)
		var each := sum / n
		var moving := cars.filter(func(c: Car) -> bool: return c.speed() > 5.0).size()
		var up := cars.filter(func(c: Car) -> bool: return c.global_basis.y.y > 0.9).size()
		Dev.finish(moving > cars.size() * 0.8 and (int(Dev.opt("lod", "1")) == 0 or each - base < 3.0),
			"%d cars lod %s: %.2f ms per tick (%.2f without them), %d moving, %d upright" % [cars.size(), Dev.opt("lod", "1"), each, base, moving, up])

func _cost() -> float: return Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
