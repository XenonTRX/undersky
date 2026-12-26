extends Node
## Flies a short tour for the camera and takes a picture of each moment.
##   tools/run.sh --pos=0,70,1500 --bot=res://tests/bots/flight_show.gd --out=/tmp/fly      --only=boost,cruise

var s: Ship


func _ready() -> void:
	s = Game.player.ship
	var only := Dev.opt("only").split(",", false)
	var home := s.global_transform
	for scene: String in ["hover", "turn", "boost", "ignite", "cruise", "hit", "strain", "hurt", "fleet", "views", "land"]:
		if not only.is_empty() and scene not in only: continue
		s.input = ShipInput.new()
		s.hull = s.stats.hull; s.shield = s.stats.shield; s.energy = s.stats.energy
		if s.state == Ship.State.FLYING:
			s.global_transform = home
			s.linear_velocity = Vector3.ZERO
			s._spin = Vector3.ZERO
			s.reset_physics_interpolation()
		await call(scene)
	Dev.finish(true, "tour done")


func wait(t: float) -> void: await get_tree().create_timer(t).timeout


func hover() -> void:
	await wait(1.5)
	await Dev.shot("1_hover")


func turn() -> void:
	s.input.throttle = 1.0
	await wait(2.0)
	await Dev.shot("2_throttle")
	s.input.steer = Vector2(0.9, 0.25)
	await wait(1.1)
	await Dev.shot("2_turn")


func boost() -> void:
	s.input.throttle = 1.0
	await wait(1.5)
	s.input.boost = true
	for i in 3:
		await wait(0.14)
		await Dev.shot("3_boost%d" % i)
	await wait(1.6)
	await Dev.shot("3_boost_full")
	s.input.steer = Vector2(-0.8, 0.2)
	await wait(0.9)
	await Dev.shot("3_boost_turn")


func ignite() -> void:
	s.input.throttle = 1.0; s.input.cruise = true
	await wait(3.7)
	await Dev.shot("4_charge")
	while s.cruise != Ship.Cruise.ON: await get_tree().physics_frame
	for i in 4:
		await wait(0.13)
		await Dev.shot("4_ignite%d" % i)


func cruise() -> void:
	s.input.throttle = 1.0; s.cruise_charge = 0.95; s.input.cruise = true
	await wait(5.0)
	await Dev.shot("5_cruise")
	s.input.steer = Vector2(0.8, 0.0)
	await wait(1.2)
	await Dev.shot("5_cruise_turn")


func hit() -> void:
	s.input.throttle = 0.6
	await wait(0.8)
	for k in 2:
		Entities.damage(s.entity_id, {amount = 40.0, source = 0, type = &"pulse", pos = s.global_position + s.global_basis * (Vector3(3, 2, 4) if k == 0 else Vector3(-5, 0, 3))})
		await wait(0.12)
		await Dev.shot("6_shield%d" % k)
		await wait(0.6)
	s.input.flare = true
	await wait(0.45)
	await Dev.shot("6_flares")
	await wait(0.5)
	await Dev.shot("6_flares2")


func strain() -> void:
	s.global_position.y = 900.0
	s.reset_physics_interpolation()
	s.input.throttle = 0.4
	await wait(1.5)
	await Dev.shot("7_strain")


func hurt() -> void:
	s.hull = s.stats.hull * 0.2; s.shield = 0.0
	s.input.throttle = 0.8; s.input.steer.x = 0.25
	await wait(2.5)
	await Dev.shot("8_hurt")


func fleet() -> void:
	var ids: Array[StringName] = [&"dart", &"lancer", &"hulk", &"ferry", &"wraith"]
	for i in ids.size():
		var b := Db.default_ship_build(ids[i])
		b.paint = [Color("3b4a2a"), Color("e8ecf5"), Color("5b3520"), Color("d9a441"), Color("1b1f2b")][i]
		b.glow = [Color("9dff3d"), Color("4d8dff"), Color("ff7a1f"), Color("ffd9a0"), Color("ff3d9a")][i]
		var n := Entities.spawn(&"ship", {build = b, faction = Tuning.FACTION_CIVIL, ai = &"lab",
			xform = s.global_transform.translated_local(Vector3(-50 + i * 24, 4 + (i % 2) * 8, -70 - (90 if i == 3 else 0)))}) as Ship
		n.input.throttle = 1.0
		n.input.boost = i == 0
		n.input.steer.x = 0.5 if i == 1 else 0.0
	s.input.throttle = 1.0
	await wait(2.0)
	await Dev.shot("9_fleet")


func views() -> void:
	s.input.throttle = 1.0
	for v in [1, 2, 0]:
		ShipCameraRig._rig(Game.player.camera).view = v
		await wait(1.0)
		await Dev.shot("v_%d" % v)


func land() -> void:
	var pad: LandingPad = Game.world.island(&"halcyon").pads[1]
	s.global_transform = Transform3D(Basis(Vector3.UP, 0.9), pad.global_position + Vector3(90, 40, 100))
	s.linear_velocity = -s.global_basis.z * 70.0
	s.reset_physics_interpolation()
	ShipCameraRig._rig(Game.player.camera).ship = null
	ShipCameraRig.snap(Game.player.camera, s)
	await wait(0.2)
	s.land_on(pad)
	for i in 5:
		await wait(0.72)
		await Dev.shot("L_%d" % i)
	await wait(3.0)
	await Dev.shot("L_parked")
	Game.player.launch()
	for i in 3:
		await wait(0.35)
		await Dev.shot("L_up%d" % i)
