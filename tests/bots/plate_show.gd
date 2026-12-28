extends Node
## Lines cars up on a street and photographs their number plates, close by and from the driver's seat of the game.
##   RES=1600x900 tools/run.sh --mode=car --island=halcyon --bot=res://tests/bots/plate_show.gd --out=/tmp/plates
## --chase skips most of the close-ups.

const ROW := [
	[&"stray", {}], [&"ronin", &"vesper"], [&"magnate", &"odile"], [&"seraph", &"sorrel"],
	[&"sedan", &"halcyon"], [&"van", &"cinder"], [&"sedan", &"vantage"], [&"taxi", &"mirrorlake"],
	[&"cruiser", {issue = &"law", plate = "UNIT 07"}], [&"armored", {issue = &"bond", plate = "VAULT 3"}],
	[&"sedan", &"palisade"], [&"magnate", &"tumbledown"], [&"ronin", {issue = &"undertow", plate = "UNDERTOW"}],
	[&"seraph", {issue = &"freelance", plate = "SØREN Å"}], [&"stray", &"ratchet"], [&"van", &"tumbledown"],
]

var cam := Camera3D.new()


func _ready() -> void:
	while Game.player == null or Game.player.car == null: await get_tree().physics_frame
	var c := Game.player.car
	for h: CanvasLayer in get_tree().root.find_children("*", "CanvasLayer", true, false): h.process_mode = Node.PROCESS_MODE_DISABLED; h.visible = false
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF; cam.near = 0.05; cam.far = 9000.0
	Game.world.add_child(cam)
	var isl := Game.world.island(StringName(Dev.opt("island", "halcyon")))
	var e: RoadGraph.Edge = isl.roads.edges.filter(func(x: RoadGraph.Edge) -> bool: return x.kind == &"street" and x.length > 150.0)[3]
	var k := e.points.size() / 2
	var way := Basis.looking_at(e.points[k].direction_to(e.points[k + 1]))
	var rng := RandomNumberGenerator.new(); rng.seed = 5
	for i in ROW.size() if not Dev.has("chase") else 4:
		var b: Dictionary = Db.default_car_build(ROW[i][0])
		b.paint = Color.from_hsv(rng.randf(), 0.6, 0.5)
		if ROW[i][1] is Dictionary: b.merge(ROW[i][1] if not ROW[i][1].is_empty() else CarPlate.mine(), true)
		elif RaceRivals.CAST.has(ROW[i][1]): b = RaceRivals.entry(ROW[i][1], 2).build
		else: b.merge(CarPlate.issue(ROW[i][1], rng), true)
		var m := ModelLib.instance("res://assets/models/cars/%s.glb" % b.id)
		Game.world.add_child(m)
		CarLook.apply(m, b)
		m.global_transform = Transform3D(way, e.points[k] + way * Vector3(-4.5 + 3.0 * (i % 4), 0.05, 9.0 * (i / 4)))
		var face := _plate(m)
		cam.global_position = face + way * Vector3(0.12, 0.10, 0.62); cam.fov = 45.0
		cam.look_at(face); cam.make_current()
		await get_tree().create_timer(0.35 if i else 1.5).timeout
		await Dev.shot("%02d" % i)
		if i % 4 != 0 or i > 11: m.queue_free()
	# the game's own camera, behind a real car
	c.place(Transform3D(way, e.points[k] + way * Vector3(3.0, 0.6, 22.0)))
	Game.player.camera.make_current()
	await get_tree().create_timer(1.5).timeout
	await Dev.shot("chase")
	Dev.finish(true, "plates shown, yours says %s" % CarPlate.mine().plate)


func _plate(root: Node3D) -> Vector3:
	var best := Vector3.ZERO
	for mi in ModelLib.meshes(root):
		if not mi.is_visible_in_tree(): continue
		for s in mi.mesh.get_surface_count():
			var mat := mi.mesh.surface_get_material(s)
			if mat and mat.resource_name.begins_with("Plate"):
				for p: Vector3 in mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]:
					if p.z > 0.0: best += mi.global_transform * p * 0.25
	return best
