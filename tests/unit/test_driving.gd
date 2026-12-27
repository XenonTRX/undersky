extends Node
## Puts cars on a flat plane and measures them, so "each stat is felt and no car spins" stays true while numbers move.
## Time runs 20x faster with the same 1/60 s step, so this is exactly the handling players get.

const FAST := 20
var _floor: StaticBody3D
var _figures := {}


func _open(at: Vector3 = Vector3.ZERO) -> void:
	Engine.physics_ticks_per_second = 60 * FAST
	Engine.time_scale = FAST
	Engine.max_physics_steps_per_frame = 8 * FAST
	_floor = StaticBody3D.new()
	_floor.collision_layer = Tuning.LAYER_WORLD
	var b := BoxShape3D.new(); b.size = Vector3(9000, 2, 9000)
	var cs := CollisionShape3D.new(); cs.shape = b; cs.position.y = -1.0
	_floor.add_child(cs)
	add_child(_floor)
	_floor.position = at


func _close() -> void:
	for c in get_children():
		c.queue_free()
	await get_tree().physics_frame
	Engine.physics_ticks_per_second = 60
	Engine.time_scale = 1.0
	Engine.max_physics_steps_per_frame = 8


func _car(id: StringName, x: float, extra: Dictionary = {}) -> Car:
	var c: Car = (load("res://game/car/car.tscn") as PackedScene).instantiate()
	var d := {id = id, owner_peer = 7, xform = Transform3D(Basis.IDENTITY, Vector3(x, 0.05, 0))}
	d.merge(extra, true)
	c.setup(d)
	add_child(c)
	return c


## FIGURES=1 tools/check.sh shows the measured numbers too.
func _say(s: String) -> void:
	print("[test] [drive] " if OS.has_environment("FIGURES") else "[drive] ", s)


func _step(n: int = 1) -> void:
	for i in n:
		await get_tree().physics_frame


## {id: {zero_100, top, stop_100, corner_g, drift_deg, drift_exit, ...}}
func _measure() -> Dictionary:
	if not _figures.is_empty():
		return _figures
	_open()
	var out := {}
	var cars: Array[Car] = []
	for id: StringName in get_node("/root/Db").player_cars():
		out[id] = {zero_100 = -1.0, top = 0.0, stop_100 = 0.0, corner = 0.0, radius = 0.0}
		cars.append(_car(id, cars.size() * 40.0))
	await _step(40)
	# 0-100 km/h and top speed
	for i in 60 * 26:
		for c in cars:
			c.input.throttle = 1.0
			var f: Dictionary = out[c.build.id]
			if f.zero_100 < 0.0 and c.speed() >= 27.78: f.zero_100 = i / 60.0
			f.top = maxf(f.top, c.speed())
		await _step()
	# 100-0
	for c in cars:
		c.place(Transform3D(Basis.IDENTITY, Vector3(c.position.x, 0.0, 0)))
		c.linear_velocity = Vector3(0, 0, -27.78); c.input = CarInput.new(); c.input.brake = 1.0
	await _step(2)
	var from := {}
	for c in cars: from[c] = c.position.z
	for i in 240:
		for c in cars:
			if c.speed() < 0.4 and c.input.brake > 0.0:
				c.input.brake = 0.0
				out[c.build.id].stop_100 = absf(c.position.z - from[c])
		await _step()
	# steady corner at 30 m/s, full lock
	for c in cars:
		c.place(Transform3D(Basis.IDENTITY, Vector3(c.position.x * 6.0, 0.0, 0)))
		c.linear_velocity = Vector3(0, 0, -30.0); c.input = CarInput.new()
	for i in 300:
		for c in cars:
			c.input.steer = 1.0
			c.input.throttle = clampf((30.0 - c.speed()) * 0.6 + 0.25, 0.0, 0.84)
			if i >= 180:
				out[c.build.id].corner += absf(c.angular_velocity.y) * c.speed() / 120.0
				out[c.build.id].radius += c.speed() / maxf(absf(c.angular_velocity.y), 0.01) / 120.0
		await _step()
	await _close()
	_figures = out
	for id: StringName in out:
		var f: Dictionary = out[id]
		_say("%-8s 0-100 %.2f s  top %.1f m/s  100-0 %.1f m  corner %.1f m/s2 (r %.0f m at 30)" % [id, f.zero_100, f.top, f.stop_100, f.corner, f.radius])
	return out


func test_each_car_stat_shows_up_on_the_road() -> Array:
	var bad := []
	var f: Dictionary = await _measure()
	for id: StringName in f:
		var want: Dictionary = get_node("/root/Db").CARS[id]
		if absf(f[id].top - want.top) > want.top * 0.03: bad.append("%s top %.1f wants %.1f" % [id, f[id].top, want.top])
	var order := func(key: String, ids: Array) -> void:
		for i in ids.size() - 1:
			if not f[ids[i]][key] < f[ids[i + 1]][key]: bad.append("%s: %s should beat %s (%.2f, %.2f)" % [key, ids[i], ids[i + 1], f[ids[i]][key], f[ids[i + 1]][key]])
	order.call("zero_100", [&"seraph", &"magnate", &"ronin", &"stray"])
	order.call("stop_100", [&"seraph", &"ronin", &"stray", &"magnate"])
	order.call("corner", [&"magnate", &"ronin", &"stray", &"seraph"])
	order.call("top", [&"stray", &"ronin", &"magnate", &"seraph"])
	return bad


func test_drift_holds_an_angle_and_lets_go() -> Array:
	var bad := []
	_open()
	var cars: Array[Car] = []
	for id: StringName in get_node("/root/Db").player_cars():
		var c := _car(id, cars.size() * 400.0)
		c.linear_velocity = Vector3(0, 0, -26.0)
		cars.append(c)
	await _step(5)
	var low := {}; var high := {}; var held := {}; var caught := {}
	for c in cars: low[c] = 9.0; high[c] = 0.0; held[c] = 0.0; caught[c] = -1.0
	for i in 60 * 5:
		for c in cars:
			c.input.throttle = 1.0; c.input.steer = -1.0
			c.input.handbrake = i < 14
			if i > 70:
				var a := rad_to_deg(absf(c.slip_angle))
				low[c] = minf(low[c], a) if i > 71 else a
				high[c] = maxf(high[c], a)
				held[c] += a / 229.0
		await _step()
	var v_in := {}
	for c in cars: v_in[c] = c.speed()
	for i in 90:
		for c in cars:
			c.input.steer = 0.0
			if caught[c] < 0.0 and not c.drifting and absf(c.slip_angle) < 0.09: caught[c] = i / 60.0
		await _step()
	for c in cars:
		_say("%-8s drift %.0f..%.0f deg, mean %.0f, speed %.0f m/s, straight again in %.2f s at %.0f m/s" % [c.build.id, low[c], high[c], held[c], v_in[c], caught[c], c.speed()])
		if low[c] < 22.0 or high[c] > 58.0: bad.append("%s holds %.0f..%.0f deg" % [c.build.id, low[c], high[c]])
		if caught[c] < 0.0 or caught[c] > 1.1: bad.append("%s took %.2f s to straighten" % [c.build.id, caught[c]])
		if v_in[c] < 13.0: bad.append("%s bogs down to %.0f m/s" % [c.build.id, v_in[c]])
	if not held[cars[1]] > held[cars[0]]: bad.append("the drift coupe should hang out further than the hatch")
	await _close()
	return bad


## Mash the keys at random for a minute and count how often the car ends up backwards.
func test_nobody_spins_out() -> Array:
	var bad := []
	_open()
	var rng := RandomNumberGenerator.new(); rng.seed = 5
	var cars: Array[Car] = []
	for id: StringName in get_node("/root/Db").player_cars():
		for k in 3: cars.append(_car(id, cars.size() * 300.0 - 1500.0))
	var steer := {}; var raw := {}; var spun := {}; var worst := {}
	for c in cars: steer[c] = 0.0; raw[c] = 0.0; spun[c] = 0; worst[c] = 0.0
	for i in 60 * 50:
		for c in cars:
			if i % 24 == cars.find(c) % 24:
				raw[c] = float(rng.randi_range(-1, 1))
				c.input.throttle = 1.0 if rng.randf() < 0.8 else 0.0
				c.input.handbrake = rng.randf() < 0.22
				c.input.brake = 1.0 if rng.randf() < 0.06 else 0.0
				c.input.nitro = rng.randf() < 0.2
			steer[c] = DriverInput.shape(steer[c], raw[c], c.speed(), c.drifting, 1.0 / 60.0)
			c.input.steer = steer[c]
			var sp := c.speed()
			if sp > 9.0:
				var off := rad_to_deg((-c.global_basis.z).angle_to(c.linear_velocity))
				worst[c] = maxf(worst[c], off)
				if off > 100.0: spun[c] += 1
			if absf(c.position.x) > 4300.0 or absf(c.position.z) > 4300.0:
				c.place(Transform3D(Basis.IDENTITY, Vector3(0, 0.1, 0)))
		await _step()
	for c in cars:
		if spun[c] > 0 or c.global_basis.y.y < 0.8: bad.append("%s backwards for %d ticks, worst %.0f deg, up %.2f" % [c.build.id, spun[c], worst[c], c.global_basis.y.y])
	_say("worst slip while mashing keys: %d deg" % worst.values().max())
	await _close()
	return bad


func test_heavy_shoves_light() -> Array:
	var bad := []
	_open()
	# Magnate and Stray each ram a parked cruiser from behind at 30 m/s.
	var pairs := []
	for id: StringName in [&"magnate", &"stray"]:
		var x := pairs.size() * 60.0
		var target := _car(&"cruiser", x, {owner_peer = 0, ai = &"police", faction = &"law"})
		target.position.z = -20.0
		var me := _car(id, x)
		me.linear_velocity = Vector3(0, 0, -30.0)
		pairs.append([me, target, 0.0, 0.0])
	for i in 110:
		for p: Array in pairs:
			p[0].input.throttle = 0.4
			p[2] = maxf(p[2], p[1].linear_velocity.length())
			if i == 60: p[3] = p[0].linear_velocity.length()
		await _step()
	var a: Array = pairs[0]; var b: Array = pairs[1]
	_say("ram: magnate punts the cruiser to %.0f m/s and keeps %.0f; stray %.0f and %.0f; armour left %.0f / %.0f" % [a[2], a[3], b[2], b[3], a[1].armor, b[1].armor])
	if a[2] < b[2] + 2.0: bad.append("weight does not matter: %.1f vs %.1f" % [a[2], b[2]])
	if a[2] < 14.0: bad.append("a muscle car should send a cruiser flying, got %.1f m/s" % a[2])
	if b[3] < 6.0: bad.append("ramming stops the stray dead")
	if a[1].armor >= a[1].stats.armor: bad.append("the ram did no damage")
	await _close()
	return bad


## Two players driving into each other bump, but it costs neither of them any armour.
func test_crewmates_bump_without_damage() -> Array:
	var bad := []
	_open()
	var a := _car(&"magnate", 0.0, {owner_peer = 7})
	var b := _car(&"stray", 0.0, {owner_peer = 8})
	b.global_position = Vector3(0.4, 0.05, -60.0)
	await _step(30)
	a.linear_velocity = Vector3(0, 0, -40.0); a._v_set = a.linear_velocity
	a.input.throttle = 1.0
	var thrown := 0.0
	for i in 150:
		await _step()
		thrown = maxf(thrown, b.speed())
	_say("crewmate rammed at 40: thrown at %.0f m/s, armour %.0f/%.0f and %.0f/%.0f" % [thrown, a.armor, a.stats.armor, b.armor, b.stats.armor])
	if thrown < 8.0: bad.append("no bump: only %.1f m/s" % thrown)
	if a.armor < a.stats.armor or b.armor < b.stats.armor: bad.append("crewmates hurt each other: %.0f and %.0f" % [a.armor, b.armor])
	await _close()
	return bad


## Spawned or placed on one spot, cars must slide out of each other: no launch, no damage, and solid again afterwards.
func test_cars_on_one_spot_part_gently() -> Array:
	var bad := []
	_open()
	var pairs := []
	var gaps := [Vector3.ZERO, Vector3(0.3, 0.2, 0.5), Vector3(-0.8, 0.0, -1.5), Vector3(0.0, 0.0, 2.5)]
	for i in gaps.size():
		var a := _car(&"stray", i * 30.0, {owner_peer = 7})
		var b := _car(&"magnate", i * 30.0, {owner_peer = 8})
		b.global_position += gaps[i]
		pairs.append([a, b])
	var fastest := 0.0; var highest := 0.0
	for k in 180:
		await _step()
		for p: Array in pairs:
			for c: Car in p:
				fastest = maxf(fastest, c.speed()); highest = maxf(highest, c.global_position.y)
	for i in pairs.size():
		var a: Car = pairs[i][0]; var b: Car = pairs[i][1]
		var apart := a.global_position.distance_to(b.global_position)
		if apart < 1.7: bad.append("pair %d still %.1f m apart" % [i, apart])
		if a.armor < a.stats.armor or b.armor < b.stats.armor: bad.append("pair %d lost armour" % i)
		if a._inside or b._inside or not a.get_collision_exceptions().is_empty() or not b.get_collision_exceptions().is_empty(): bad.append("pair %d stayed ghosts" % i)
	_say("on one spot: fastest %.1f m/s, highest %.2f m" % [fastest, highest])
	if fastest > 6.0: bad.append("thrown apart at %.1f m/s" % fastest)
	if highest > 0.8: bad.append("thrown %.1f m up" % highest)
	await _close()
	return bad


func test_walls_scrub_but_do_not_stick() -> Array:
	var bad := []
	_open()
	var wall := StaticBody3D.new(); wall.collision_layer = Tuning.LAYER_WORLD
	var b := BoxShape3D.new(); b.size = Vector3(2, 8, 2000)
	var cs := CollisionShape3D.new(); cs.shape = b; wall.add_child(cs)
	wall.position = Vector3(12, 4, -900)
	add_child(wall)
	var cars: Array[Car] = []
	for deg: float in [12.0, 25.0, 45.0]:
		var c := _car(&"stray", 0.0)
		var yaw := Basis(Vector3.UP, -deg_to_rad(deg))
		c.global_transform = Transform3D(yaw, Vector3(0, 0.05, -300.0 * cars.size()))
		c.linear_velocity = yaw * Vector3(0, 0, -36.0)
		c._v_set = c.linear_velocity
		cars.append(c)
	await _step(170)
	for c in cars:
		c.input.throttle = 1.0
	await _step(60)
	for i in cars.size():
		var c := cars[i]
		_say("wall at %d deg: leaves at %.0f m/s, armour %.0f/%.0f" % [[12, 25, 45][i], c.speed(), c.armor, c.stats.armor])
		if c.speed() < [24.0, 18.0, 12.0][i]: bad.append("stuck at %.1f m/s after a %d deg hit" % [c.speed(), [12, 25, 45][i]])
		if c.dead: bad.append("died")
	await _close()
	return bad


## Yards sit up to a metre below the streets: a car must be able to bounce back up, but not over real walls.
func test_bounces_up_ledges_but_not_walls() -> Array:
	var bad := []
	_open()
	var cars: Array[Car] = []
	var steps := [0.35, 0.8, 0.8, 1.6, 0.9]          # the last one is a thin barrier
	for i in steps.size():
		var tall: float = steps[i]
		var ledge := StaticBody3D.new(); ledge.collision_layer = Tuning.LAYER_WORLD
		var b := BoxShape3D.new(); b.size = Vector3(20, tall, 0.4 if i == 4 else 60.0)
		var cs := CollisionShape3D.new(); cs.shape = b; ledge.add_child(cs)
		ledge.position = Vector3(i * 30.0, tall * 0.5, -10.0 - b.size.z * 0.5)
		add_child(ledge)
		var c := _car(&"stray", i * 30.0)
		c.global_position.z = -7.0 if i == 2 else 6.0    # the third starts with its nose almost on the step
		cars.append(c)
	await _step(30)
	for c in cars: c.input.throttle = 1.0
	await _step(210)
	for i in cars.size():
		var c := cars[i]
		var up := c.global_position.z < -12.0
		_say("ledge %.2f m: at z %.0f, y %.2f, %.0f m/s, armour %.0f" % [steps[i], c.global_position.z, c.global_position.y, c.speed(), c.armor])
		if up != (i < 3): bad.append("%.2f m step: %s" % [steps[i], "climbed it" if up else "stuck below it"])
		if up and c.global_basis.y.y < 0.9: bad.append("%.2f m step tipped it over" % steps[i])
	await _close()
	return bad


func test_lands_on_its_wheels_and_rights_itself() -> Array:
	var bad := []
	_open()
	var cars: Array[Car] = []
	for i in 4:
		var c := _car(&"stray", i * 30.0)
		var tip := Basis(Vector3.RIGHT, [0.35, -0.3, 0.0, 0.0][i]) * Basis(Vector3.BACK, [0.0, 0.3, PI, PI * 0.5][i])
		c.global_transform = Transform3D(tip, Vector3(i * 30.0, 7.0 if i < 2 else 1.6, 0))
		c.linear_velocity = Vector3(0, 4, -30) if i < 2 else Vector3.ZERO
		cars.append(c)
	await _step(60 * 4)
	for i in 4:
		if cars[i].grounded < 4 or cars[i].global_basis.y.y < 0.95: bad.append("case %d: %d wheels down, up %.2f" % [i, cars[i].grounded, cars[i].global_basis.y.y])
	await _close()
	return bad


## Wheels once went missing in the chase view without anything failing, so: four of them, visible, tyre on the road.
func test_every_player_car_stands_on_four_visible_wheels() -> Array:
	var bad := []
	_open()
	var cars: Array[Car] = []
	for id: StringName in get_node("/root/Db").player_cars():
		cars.append(_car(id, cars.size() * 12.0))
	await _step(150)
	await get_tree().process_frame
	await get_tree().process_frame
	for c in cars:
		var who: StringName = c.build.id
		var wheels := CarLook.wheels(c.model)
		if wheels.size() != 4: bad.append("%s has %d wheels" % [who, wheels.size()])
		for w: MeshInstance3D in wheels:
			if w.mesh == null or not w.is_visible_in_tree() or w.layers == 0 or w.transparency > 0.0:
				bad.append("%s %s is not visible" % [who, w.name])
				continue
			var box := w.global_transform * w.mesh.get_aabb()
			var at := box.get_center() - c.global_position
			if box.size.y < 0.6 or box.size.y > 1.1: bad.append("%s %s is %.2f m tall" % [who, w.name, box.size.y])
			if absf(box.position.y) > 0.05: bad.append("%s %s floats %.2f m off the road" % [who, w.name, box.position.y])
			if absf(at.x) < 0.6 or absf(at.x) > 1.1 or absf(at.z) < 1.0 or absf(at.z) > 1.8: bad.append("%s %s sits at %s" % [who, w.name, at])
		if absf(c.global_position.y) > 0.04: bad.append("%s rides %.2f m off its springs" % [who, c.global_position.y])
	await _close()
	return bad


func test_look_applies_without_a_physics_car() -> Array:
	var bad := []
	var root := ModelLib.instance("res://assets/models/cars/stray.glb", Vector3.ONE)
	add_child(root)
	var b: Dictionary = get_node("/root/Db").default_car_build(&"stray")
	for finish: StringName in get_node("/root/Db").PAINT_FINISHES:
		for decal: StringName in get_node("/root/Db").DECALS:
			b.finish = finish; b.decal = decal
			CarLook.apply(root, b)
	if CarLook.wheels(root).size() != 4: bad.append("wheels %d" % CarLook.wheels(root).size())
	if root.get_node_or_null(^"Neon") == null: bad.append("no neon")
	root.queue_free()
	return bad


## The driver has to see the road over the roof of any car they can own.
func test_camera_clears_every_roof() -> Array:
	var bad := []
	for id: StringName in Db.CARS:
		var m := (load("res://assets/models/cars/%s.glb" % id) as PackedScene).instantiate() as Node3D
		var roof := CarLook.bounds(m).end.y
		m.free()
		for v: int in [CarCameraRig.View.CHASE, CarCameraRig.View.FAR]:
			var over := CarCameraRig.eye_height(roof, v) - roof
			if over < 0.45: bad.append("%s, view %d: only %.2f m over the roof" % [id, v, over])
	return bad
