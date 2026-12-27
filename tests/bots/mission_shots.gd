extends Node
## Set pieces for looking at: jumps a job to a step, puts the player somewhere worth a picture, takes it.
##   tools/run.sh --bot=res://tests/bots/mission_shots.gd --set=ground|air|loot|end --story=N --out=/tmp/x [--bare]

func _ready() -> void: _go.call_deferred()


func _go() -> void:
	await call("_" + Dev.opt("set", "ground"))
	Dev.finish(true, "shots taken")


## --bare moves everything flat out of the picture; the HUD turns itself back on if it is only hidden.
func snap(label: String) -> void:
	if Dev.has("bare"):
		for c: CanvasLayer in get_tree().root.find_children("*", "CanvasLayer", true, false): c.offset = Vector2(9999, 0)
		await secs(0.1)
	await Dev.shot(label)


func secs(t: float) -> void: await get_tree().create_timer(t).timeout


func job(id: StringName, step: int) -> void:
	if not Missions.active.is_empty(): Missions.abandon(); await secs(0.3)
	Missions.accept(id)
	await secs(0.2)
	Missions.run._close_step()
	Missions.run.i = step
	Missions.run._enter(false)
	await secs(0.3)


func park(at: Transform3D, back: float, side: float = 0.0) -> void:
	if Game.player.mode == PlayerController.Mode.LANDED: Game.player.roll_out(); await secs(0.5)
	Game.player.car.place(Transform3D(at.basis.rotated(Vector3.UP, PI if back < 0 else 0.0), at.origin + at.basis * Vector3(side, 0.6, -absf(back))))
	CarCameraRig.snap(Game.player.camera, Game.player.car)
	await secs(1.0)


## Car on the road, looking along it at the target.
func on_road(target: Vector3, away: float) -> void:
	if Game.player.mode == PlayerController.Mode.LANDED: Game.player.roll_out(); await secs(0.5)
	var roads := Game.world.island(&"halcyon").roads if Db.island_at(target) == &"halcyon" else Game.world.island(Db.island_at(target)).roads
	var far := roads.nearest(target + Vector3(away * 2.0, 0, 0), 600.0)
	var path := roads.find_path(far.pos, target)
	var run := 0.0
	if path.size() < 2: path = PackedVector3Array([far.pos, target])
	var k := path.size() - 2
	while k > 1 and run < away: run += path[k].distance_to(path[k - 1]); k -= 1
	Game.player.car.place(Transform3D(Basis.looking_at(Vector3(path[k + 1].x - path[k].x, 0, path[k + 1].z - path[k].z).normalized()), path[k] + Vector3.UP * 0.8))
	CarCameraRig.snap(Game.player.camera, Game.player.car)
	await secs(2.0)


func _ground() -> void:
	await job(&"first_drop", 4)
	var bag: Transform3D = Missions.run.targets[0].xform
	await on_road(bag.origin, 220.0); await snap("bag_street")
	await on_road(bag.origin, 45.0); await snap("bag_near")
	await job(&"smash_and_grab", 1)
	await on_road(Missions.run.targets[0].pos, 60.0); await snap("vault_near")
	var eye := Game.player.camera.global_position
	for up: float in [2.0, 20.0, 60.0, 120.0]: # is the light hidden, or missing?
		var hit := Game.world.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(eye, Missions.run.targets[0].pos + Vector3.UP * up))
		print("[shots] vault beam at %d m: %s" % [up, "in view" if hit.is_empty() else "behind something %d m away" % eye.distance_to(hit.position)])
	await park(Transform3D(Missions.run.targets[0].xform.basis, Missions.run.targets[0].pos), -26.0); await snap("vault_close")
	Missions.marker_used(Missions.run.targets[0].key); await secs(2.5); await snap("vault_drill")


func _loot() -> void:
	var p := Game.player
	for c: Array in [[&"smash_and_grab", 3, &"bag"], [&"hot_metal", 3, &"bars"], [&"glass_ceiling", 2, &"cores"], [&"soft_landing", 3, &"case"], [&"air_mail", 3, &"mail"], [&"keystone", 7, &"keystone"]]:
		await job(c[0], c[1])
		if p.mode == PlayerController.Mode.LANDED: p.roll_out(); await secs(0.6)
		p.car.place(p.last_pad.car_spawn())
		Missions.run.carry = {1: Missions.run.expected}
		Missions.run.dirty = true
		var cam := Camera3D.new()
		Game.world.add_child(cam)
		await secs(1.2)
		cam.global_position = p.car.global_position + p.car.global_basis * Vector3(2.6, 2.0, 3.4)
		cam.look_at(p.car.global_position + Vector3.UP * 1.0)
		cam.make_current()
		await secs(0.4)
		await snap("loot_" + c[2])
		cam.queue_free()
		p.camera.make_current()


func _air() -> void:
	var p := Game.player
	if p.mode == PlayerController.Mode.LANDED: p.launch(); await secs(0.5)
	await job(&"first_drop", 1)
	look_from(Missions.run.targets[0].pos + Vector3(700, 60, 500), Missions.run.targets[0].pos); await secs(1.5); await snap("pip")
	await job(&"first_drop", 4)
	var bag: Vector3 = Missions.run.targets[0].pos
	look_from(bag + Vector3(500, 420, 1700), bag); await secs(1.0); await snap("bag_air")
	await job(&"glass_ceiling", 1)
	var c: Vector3 = Db.ISLANDS[&"vantage"].pos
	look_from(c + Vector3(-1500, 500, 1500), c); await secs(1.0); await snap("four_towers")


func look_from(at: Vector3, to: Vector3) -> void:
	var s := Game.player.ship
	s.global_transform = Transform3D(Basis.looking_at(to - at), at)
	s.linear_velocity = Vector3.ZERO; s.input.throttle = 0.0
	s.reset_physics_interpolation()


func _end() -> void:
	Profile.data.story = 10
	Profile.data.flags.low_candle = float(Dev.opt("risen", "560"))
	LowCandle.update()
	if Game.player.mode == PlayerController.Mode.LANDED: Game.player.launch(); await secs(0.5)
	look_from(LowCandle.HOME + Vector3(-700, 60, -620), LowCandle.HOME + Vector3(0, -60, 0)); await secs(1.0); await snap("candle_near")
	look_from(Vector3(700, 120, 1000), LowCandle.HOME + Vector3(0, -120, 0)); await secs(1.0); await snap("candle_far")
	Profile.data.flags.low_candle = 0.0; LowCandle.current._shown = 0.0
	look_from(Vector3(700, 120, 1000), LowCandle.HOME + Vector3(0, -420, 0)); await secs(1.0); await snap("candle_low")
