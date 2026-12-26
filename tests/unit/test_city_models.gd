extends Node
## The city kit contract: every name the island generator places exists, is one mesh with known material
## names, stays inside its triangle budget and stands on the ground at its origin.

const DIR := "res://assets/models/city/"
const MATERIALS: Array[String] = ["Wall", "Wall2", "Trim", "Windows", "Neon", "Glass", "Metal", "LampGlow", "Foliage", "Rock"]
## name: [max triangles, min size, max size] in metres (x, y, z)
const KIT := {
	tower_a = [2500, Vector3(26, 100, 26), Vector3(36, 140, 36)], tower_b = [2500, Vector3(26, 100, 22), Vector3(38, 160, 36)],
	tower_c = [2500, Vector3(24, 60, 24), Vector3(36, 100, 36)],
	midrise_a = [1800, Vector3(16, 25, 14), Vector3(22, 45, 22)], midrise_b = [1800, Vector3(20, 25, 16), Vector3(28, 55, 24)],
	midrise_c = [1800, Vector3(16, 25, 14), Vector3(22, 45, 20)],
	lowrise_a = [1500, Vector3(12, 8, 10), Vector3(18, 16, 18)], lowrise_b = [1500, Vector3(12, 7, 10), Vector3(20, 14, 18)],
	shop_a = [1800, Vector3(10, 5, 8), Vector3(16, 13, 14)], shop_b = [1800, Vector3(10, 5, 8), Vector3(16, 13, 14)],
	warehouse_a = [1800, Vector3(18, 9, 24), Vector3(28, 16, 36)], warehouse_b = [1800, Vector3(30, 9, 18), Vector3(40, 16, 32)],
	factory_a = [2500, Vector3(30, 25, 24), Vector3(44, 45, 36)], silo = [1800, Vector3(10, 15, 6), Vector3(18, 28, 12)],
	crane = [1800, Vector3(14, 35, 40), Vector3(24, 50, 60)], gantry = [1800, Vector3(24, 11, 6), Vector3(32, 18, 12)],
	billboard_a = [600, Vector3(12, 12, 1), Vector3(18, 18, 6)], billboard_b = [600, Vector3(4, 14, 2), Vector3(8, 22, 5)],
	neon_sign_a = [600, Vector3(1, 7, 0.4), Vector3(3, 12, 2)], neon_sign_b = [600, Vector3(3, 5, 0.4), Vector3(7, 9, 2)],
	neon_sign_c = [600, Vector3(10, 5, 1), Vector3(15, 8, 4)], street_lamp = [600, Vector3(0.4, 8, 3), Vector3(1, 10, 6)],
	traffic_light = [600, Vector3(6, 6, 0.4), Vector3(9, 9, 2)], barrier = [600, Vector3(2.9, 0.8, 0.6), Vector3(3.1, 1.3, 0.9)],
	cone = [600, Vector3(0.3, 0.6, 0.3), Vector3(0.6, 0.9, 0.6)], crate = [600, Vector3(1, 1, 1), Vector3(1.4, 1.4, 1.4)],
	container = [600, Vector3(2.4, 2.5, 5.9), Vector3(2.7, 2.7, 6.4)], bench = [600, Vector3(1.8, 0.8, 0.5), Vector3(2.4, 1.2, 1)],
	tree_a = [600, Vector3(4, 6, 4), Vector3(8, 9, 8)], tree_b = [600, Vector3(4, 8, 4), Vector3(7, 12, 7)],
	rock_a = [600, Vector3(4, 2, 3), Vector3(8, 4, 7)], rock_b = [600, Vector3(5, 7, 4), Vector3(10, 11, 9)],
	guard_rail = [600, Vector3(3.99, 0.8, 0.2), Vector3(4.01, 1.1, 0.5)], tunnel_arch = [6000, Vector3(26, 10, 7.9), Vector3(32, 14, 11)],
	bridge_pylon = [6000, Vector3(26, 40, 5), Vector3(34, 60, 18)], garage_building = [6000, Vector3(26, 10, 16), Vector3(32, 20, 22)],
	police_station = [6000, Vector3(28, 14, 18), Vector3(34, 32, 28)], vault_building = [6000, Vector3(30, 20, 24), Vector3(40, 32, 36)],
	terminal_kiosk = [600, Vector3(1, 1.8, 0.8), Vector3(2, 3.2, 2)], pad_deck = [6000, Vector3(27.9, 3, 39.9), Vector3(28.1, 7, 40.1)],
	fortress_wall = [6000, Vector3(23.9, 14, 6), Vector3(24.3, 22, 11)], fortress_tower = [6000, Vector3(14, 26, 14), Vector3(22, 44, 22)],
	radar_dish = [6000, Vector3(8, 12, 8), Vector3(18, 20, 18)], stilt_house = [1800, Vector3(7, 6, 7), Vector3(11, 13, 12)],
	scrap_pile = [1200, Vector3(5, 2, 4), Vector3(11, 6, 9)],
}


func test_kit_contract() -> Array:
	var bad := []
	for id: String in KIT:
		var path := DIR + id + ".glb"
		if not ResourceLoader.exists(path):
			bad.append(id + " missing")
			continue
		var root: Node = (load(path) as PackedScene).instantiate()
		var found := ModelLib.meshes(root)
		if found.size() != 1:
			bad.append("%s has %d meshes" % [id, found.size()])
		else:
			for problem in _check(id, found[0]):
				bad.append("%s: %s" % [id, problem])
		root.free()
	return bad


func test_no_strays() -> Array:
	var bad := []
	for f in DirAccess.get_files_at(DIR):
		if f.ends_with(".glb") and not KIT.has(f.get_basename()):
			bad.append(f + " is not in the kit list")
	return bad


func test_windows_are_in_cell_units() -> Array:
	## A window quad 1 UV unit wide should be about 3 m wide, or the lit-cell shader draws the wrong scale.
	var bad := []
	for id: String in ["tower_a", "tower_b", "tower_c", "midrise_a", "midrise_b", "lowrise_a", "warehouse_b"]:
		var root: Node = (load(DIR + id + ".glb") as PackedScene).instantiate()
		var mesh := ModelLib.meshes(root)[0].mesh
		var metres := 0.0
		var cells := 0.0
		for s in mesh.get_surface_count():
			if mesh.surface_get_material(s).resource_name != "Windows":
				continue
			var a := mesh.surface_get_arrays(s)
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
			var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
			for i in range(0, ix.size(), 3):
				metres += (v[ix[i + 1]] - v[ix[i]]).cross(v[ix[i + 2]] - v[ix[i]]).length()
				cells += absf((uv[ix[i + 1]] - uv[ix[i]]).cross(uv[ix[i + 2]] - uv[ix[i]]))
		var side := sqrt(metres / maxf(cells, 0.001))
		if side < 2.4 or side > 3.6:
			bad.append("%s window cell is %.2f m" % [id, side])
		root.free()
	return bad


func _check(id: String, mi: MeshInstance3D) -> Array:
	var bad := []
	var mesh := mi.mesh as ArrayMesh
	var spec: Array = KIT[id]
	if not mi.transform.is_equal_approx(Transform3D.IDENTITY):
		bad.append("mesh node is not at the origin")
	var tris := 0
	for s in mesh.get_surface_count():
		tris += mesh.surface_get_array_index_len(s) / 3
		var m := mesh.surface_get_material(s)
		if m == null or m.resource_name not in MATERIALS:
			bad.append("material '%s'" % (m.resource_name if m else "none"))
	if mesh.get_surface_count() > 5: bad.append("%d surfaces" % mesh.get_surface_count())
	if tris == 0 or tris > int(spec[0]): bad.append("%d triangles, budget %d" % [tris, spec[0]])
	var box := mesh.get_aabb()
	if absf(box.position.y) > 0.1: bad.append("lowest point at %.2f" % box.position.y)
	var lo: Vector3 = spec[1]
	var hi: Vector3 = spec[2]
	if box.size != box.size.clamp(lo, hi): bad.append("size %.1v" % box.size)
	# the footprint must surround the origin, or a rotated instance swings off its lot
	if not AABB(box.position - Vector3.UP, box.size + Vector3.UP * 2.0).has_point(Vector3.ZERO):
		bad.append("origin outside the footprint")
	return bad
