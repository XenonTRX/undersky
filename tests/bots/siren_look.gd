extends Node
## Two police cars with their lights on, seen from close up and from down the road.
##   tools/run.sh --mode=car --island=halcyon --bot=res://tests/bots/siren_look.gd --out=/tmp/siren


func _ready() -> void:
	while Game.player == null or Game.player.car == null: await get_tree().physics_frame
	var me := Game.player.car
	await get_tree().create_timer(4.0).timeout
	var cam := Camera3D.new(); cam.fov = 60.0; add_child(cam)
	var at := me.global_transform
	var cars: Array[Car] = []
	for k in 2:
		var id: StringName = [&"cruiser", &"bastion"][k]
		var c := Entities.spawn(&"car", {id = id, build = Db.default_car_build(id), faction = Tuning.FACTION_LAW, name = "Unit %d" % k, lod = Car.LOD_FULL,
			xform = at.translated_local(Vector3(-2.0 + 4.5 * k, 0.4, -14.0))}) as Car
		c.siren = true; cars.append(c)
	await get_tree().create_timer(1.6).timeout
	cam.make_current()
	var mid := (cars[0].global_position + cars[1].global_position) * 0.5
	for v: Array in [["close", Vector3(5.5, 2.2, -8.0)], ["far", Vector3(3.0, 3.0, -45.0)]]:
		cam.look_at_from_position(mid + at.basis * v[1], mid + Vector3.UP * 0.8)
		cam.reset_physics_interpolation()
		await get_tree().create_timer(0.35).timeout
		await Dev.shot(v[0])
	Dev.finish(true, "looked")
