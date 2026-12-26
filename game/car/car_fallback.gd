class_name CarFallback
## Stand-in bodies and rims for cars whose .glb does not exist yet: a rough but readable silhouette with the
## same material names as the real models, so handling and paint can be judged without waiting for art.

const SHAPE := {&"van": Vector3(1.05, 1.55, 1.1), &"armored": Vector3(1.25, 1.75, 1.45), &"bastion": Vector3(1.12, 1.3, 1.12),
	&"seraph": Vector3(1.04, 0.88, 1.03), &"magnate": Vector3(1.03, 0.98, 1.1)}


static func dress(root: Node3D, id: StringName) -> void:
	root.set_meta(&"dressed", true)
	root.remove_meta(&"bounds") if root.has_meta(&"bounds") else null
	var old := root.get_node_or_null(^"Body")
	if old: old.free()
	var k: Vector3 = SHAPE.get(id, Vector3.ONE)
	var body := MeshInstance3D.new(); body.name = "Body"
	var mesh := ArrayMesh.new()
	# (z, y) from the nose over the bonnet to the tail and back underneath
	_extrude(mesh, "Paint", [[-2.12, 0.34], [-2.16, 0.56], [-1.95, 0.68], [-0.85, 0.86], [1.3, 0.92], [2.05, 0.88], [2.14, 0.60], [2.06, 0.32], [1.7, 0.24], [-1.8, 0.24]], 0.90, 0.84, k)
	_extrude(mesh, "Glass", [[-0.86, 0.86], [-0.12, 1.27], [0.75, 1.29], [1.55, 0.91]], 0.76, 0.60, k)
	_extrude(mesh, "Paint", [[-0.14, 1.26], [-0.05, 1.31], [0.70, 1.33], [0.80, 1.28]], 0.61, 0.58, k)
	_extrude(mesh, "Trim", [[-1.8, 0.18], [-1.8, 0.30], [1.75, 0.30], [1.75, 0.18]], 0.94, 0.94, k)
	for sx: float in [-1.0, 1.0]:
		_box(mesh, "LightFront", Vector3(sx * 0.62, 0.60, -2.10), Vector3(0.42, 0.10, 0.12), k)
		_box(mesh, "LightRear", Vector3(sx * 0.55, 0.72, 2.08), Vector3(0.56, 0.09, 0.12), k)
		_box(mesh, "Glow", Vector3(sx * 0.93, 0.21, 0.0), Vector3(0.05, 0.05, 2.4), k)
	body.mesh = mesh
	root.add_child(body)
	if id == &"cruiser" or id == &"bastion":
		for i in 2:
			var s := MeshInstance3D.new(); s.name = ["siren_l", "siren_r"][i]
			var bm := ArrayMesh.new()
			_box(bm, ["SirenRed", "SirenBlue"][i], Vector3((i * 2 - 1) * 0.27, 1.40, 0.25), Vector3(0.48, 0.11, 0.24), k)
			s.mesh = bm
			root.add_child(s)


static func _mat(name: String) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.resource_name = name
	match name:
		"Trim": m.albedo_color = Color(0.03, 0.03, 0.035); m.roughness = 0.6
		"Rubber": m.albedo_color = Color(0.02, 0.02, 0.022); m.roughness = 0.85
		"SirenRed": m.albedo_color = Color(0.5, 0.02, 0.05)
		"SirenBlue": m.albedo_color = Color(0.03, 0.1, 0.6)
	return m


static func _extrude(mesh: ArrayMesh, mat: String, profile: Array, half_low: float, half_high: float, k: Vector3) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var lo := INF; var hi := -INF
	for p: Array in profile: lo = minf(lo, p[1]); hi = maxf(hi, p[1])
	var ring: Array = [[], []]
	var flat := PackedVector2Array()
	for p: Array in profile:
		var half := lerpf(half_low, half_high, (p[1] - lo) / (hi - lo))
		flat.append(Vector2(p[0], p[1]))
		for s in 2:
			ring[s].append(Vector3((s * 2 - 1) * half, p[1], p[0]) * k)
	var n := profile.size()
	for i in n:
		var j := (i + 1) % n
		for v: Vector3 in [ring[0][i], ring[1][i], ring[1][j], ring[0][i], ring[1][j], ring[0][j]]: st.add_vertex(v)
	var tris := Geometry2D.triangulate_polygon(flat)
	for t in range(0, tris.size(), 3):
		for v: int in [tris[t], tris[t + 1], tris[t + 2]]: st.add_vertex(ring[1][v])
		for v: int in [tris[t], tris[t + 2], tris[t + 1]]: st.add_vertex(ring[0][v])
	st.generate_normals()
	st.set_material(_mat(mat))
	st.commit(mesh)


static func _box(mesh: ArrayMesh, mat: String, at: Vector3, size: Vector3, k: Vector3) -> void:
	var b := BoxMesh.new(); b.size = size
	var st := SurfaceTool.new()
	st.append_from(b, 0, Transform3D(Basis.IDENTITY, at * k))
	st.set_material(_mat(mat))
	st.commit(mesh)


## Tyre plus a spoked face, axle along X, face toward +X. i changes the spoke count and width.
static func rim(i: int) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var st := SurfaceTool.new()
	var tyre := CylinderMesh.new(); tyre.top_radius = 0.325; tyre.bottom_radius = 0.34; tyre.height = 0.23; tyre.radial_segments = 28
	st.append_from(tyre, 0, Transform3D(Basis(Vector3.BACK, PI / 2.0), Vector3.ZERO))
	st.set_material(_mat("Rubber")); st.commit(mesh)
	st = SurfaceTool.new()
	var lip := TorusMesh.new(); lip.inner_radius = 0.215; lip.outer_radius = 0.25; lip.rings = 28; lip.ring_segments = 8
	st.append_from(lip, 0, Transform3D(Basis(Vector3.BACK, PI / 2.0), Vector3(0.115, 0, 0)))
	var spokes: int = [5, 6, 8, 10, 4, 7][i % 6]
	for s in spokes:
		var b := BoxMesh.new(); b.size = Vector3(0.035, 0.225, 0.42 / spokes)
		var rot := Basis(Vector3.RIGHT, TAU * s / spokes)
		st.append_from(b, 0, Transform3D(rot, rot * Vector3(0.12, 0.115, 0)))
	st.set_material(_mat("Metal")); st.commit(mesh)
	return mesh
