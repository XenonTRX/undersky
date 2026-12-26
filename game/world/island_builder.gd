class_name IslandBuilder
extends RefCounted
## PLACEHOLDER: flat disc with a street grid, enough to drive, chase and land on.

var isl: Island


func _init(island: Island) -> void:
	isl = island


func run() -> void:
	var r: float = isl.def.radius
	var body := StaticBody3D.new()
	body.collision_layer = Tuning.LAYER_WORLD
	var shape := CylinderShape3D.new(); shape.radius = r; shape.height = 60.0
	var cs := CollisionShape3D.new(); cs.shape = shape; cs.position.y = -30.0
	body.add_child(cs)
	var mesh := CylinderMesh.new(); mesh.top_radius = r; mesh.bottom_radius = r * 0.3; mesh.height = 260.0
	var mat := StandardMaterial3D.new(); mat.albedo_color = Color(0.12, 0.12, 0.16); mat.roughness = 0.5
	mesh.material = mat
	var mi := MeshInstance3D.new(); mi.mesh = mesh; mi.position.y = -130.0
	isl.add_child(mi); isl.add_child(body)
	var step := 200.0
	var n := int(r * 0.68 / step)
	var ids := {}
	for x in range(-n, n + 1):
		for z in range(-n, n + 1):
			ids[Vector2i(x, z)] = isl.roads.add_node(isl.def.pos + Vector3(x * step, 0.0, z * step))
	for k: Vector2i in ids:
		for d: Vector2i in [Vector2i(1, 0), Vector2i(0, 1)]:
			if ids.has(k + d):
				var a: Vector3 = isl.roads.nodes[ids[k]]; var b: Vector3 = isl.roads.nodes[ids[k + d]]
				var pts := PackedVector3Array()
				for i in 21: pts.append(a.lerp(b, i / 20.0))
				isl.roads.add_edge(ids[k], ids[k + d], pts, 16.0)
				_strip(a - isl.def.pos, b - isl.def.pos)
	for i in 4:
		var pad := LandingPad.new()
		pad.island_id = isl.id; pad.index = i; pad.name = "Pad%d" % i
		pad.position = Vector3(-90 + i * 60, 0.1, r * 0.86)
		isl.add_child(pad); isl.pads.append(pad)
	var kinds := [&"garage", &"jobs", &"race_start", &"hideout", &"police", &"vault", &"terminal", &"stash", &"truck_depot", &"jump"]
	for i in kinds.size():
		var a := TAU * i / kinds.size()
		var p: Vector3 = isl.def.pos + Vector3(cos(a), 0, sin(a)) * r * 0.45
		isl.poi[kinds[i]] = [Transform3D(Basis.IDENTITY, isl.roads.nearest(p).pos)]


func _strip(a: Vector3, b: Vector3) -> void:
	var m := BoxMesh.new(); m.size = Vector3(16, 0.1, a.distance_to(b))
	var mat := StandardMaterial3D.new(); mat.albedo_color = Color(0.22, 0.22, 0.3)
	m.material = mat
	var mi := MeshInstance3D.new(); mi.mesh = m
	mi.position = (a + b) * 0.5 + Vector3.UP * 0.02
	if absf(b.x - a.x) > 1.0: mi.rotation.y = PI / 2
	isl.add_child(mi)
