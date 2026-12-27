extends Node
## Holds every car .glb and the rims to the model contract in docs/ARCHITECTURE.md, so a careless rebuild cannot
## break the game.

const DIR := "res://assets/models/cars/"
const KNOWN := ["Paint", "Paint2", "Trim", "Glass", "LightFront", "LightRear", "Glow", "Metal", "Steel", "Rubber", "SirenRed", "SirenBlue", "Gold"]
const LENGTH := {&"stray": 4.0, &"ronin": 4.5, &"magnate": 4.8, &"seraph": 4.5, &"cruiser": 4.8, &"bastion": 5.0, &"sedan": 4.5, &"taxi": 4.5, &"van": 4.8, &"armored": 6.8}
const PLAYER_TRIS := Vector2i(15000, 40000)
const NPC_TRIS := Vector2i(2000, 8000)

var _cars := {}
var _rims: Node3D


func _ready() -> void:
	for id: StringName in _db().CARS:
		if ResourceLoader.exists(DIR + id + ".glb"):
			_cars[id] = (load(DIR + id + ".glb") as PackedScene).instantiate()
	_rims = (load(DIR + "rims.glb") as PackedScene).instantiate()


func _exit_tree() -> void:
	for n: Node in _cars.values():
		n.free()
	_rims.free()


func _db() -> Node: return get_node("/root/Db")


func _is_npc(id: StringName) -> bool: return bool((_db().CARS[id] as Dictionary).get("npc", false))


func test_every_car_has_a_model() -> Array:
	var bad := []
	for id: StringName in _db().CARS:
		if not _cars.has(id): bad.append(id)
	return bad


func test_size_and_ground() -> Array:
	var bad := []
	for id: StringName in _cars:
		var box := CarLook.bounds(_cars[id])
		if absf(box.size.z - float(LENGTH[id])) > 0.35: bad.append("%s is %.2f m long" % [id, box.size.z])
		if box.size.x < 1.7 or box.size.x > 2.75: bad.append("%s is %.2f m wide" % [id, box.size.x])
		if absf(box.get_center().z) > 0.4: bad.append("%s is off centre by %.2f m" % [id, box.get_center().z])
		if absf(box.get_center().x) > 0.02: bad.append("%s leans to one side by %.2f m" % [id, box.get_center().x])
		if box.position.y < 0.05 or box.position.y > 0.5: bad.append("%s floor is at %.2f m" % [id, box.position.y])
	return bad


## The game draws a wheel of radius hub.y at each hub, so the hub has to sit at the height of a sensible wheel.
func test_hubs() -> Array:
	var bad := []
	for id: StringName in _cars:
		var at := {}
		for n in ["fl", "fr", "rl", "rr"]:
			var e := _cars[id].find_child("wheel_" + n, true, false) as Node3D
			if e: at[n] = CarLook._to_root(e, _cars[id]).origin
		if at.size() != 4:
			bad.append("%s has %d hubs" % [id, at.size()]); continue
		var box := CarLook.bounds(_cars[id])
		for n: String in at:
			var p: Vector3 = at[n]
			if (p.x > 0.0) != n.ends_with("r") or (p.z < 0.0) != n.begins_with("f"): bad.append("%s wheel_%s is on the wrong corner" % [id, n])
			if absf(p.y - (at.fl as Vector3).y) > 0.001 or p.y < 0.33 or p.y > 0.5: bad.append("%s wheel_%s is %.2f m up" % [id, n, p.y])
			if absf(p.x) + 0.12 < box.end.x - 0.35: bad.append("%s wheel_%s is lost inside the body" % [id, n])
	return bad


## Nose is -Z.
func test_lights_and_exhausts() -> Array:
	var bad := []
	for id: StringName in _cars:
		for want: Array in [["light_f_l", -1, -1], ["light_f_r", 1, -1], ["light_r_l", -1, 1], ["light_r_r", 1, 1], ["exhaust_0", 0, 0], ["exhaust_1", 0, 0]]:
			var n := _cars[id].find_child(want[0], true, false) as Node3D
			if n == null: bad.append("%s lacks %s" % [id, want[0]])
			elif n.position.x * int(want[1]) < 0.0 or n.position.z * int(want[2]) < 0.0: bad.append("%s has %s in the wrong corner" % [id, want[0]])
	return bad


func test_player_kits() -> Array:
	var bad := []
	for id: StringName in _cars:
		for slot: StringName in _db().KIT_SLOTS:
			for i in int(_db().KIT_SLOTS[slot]):
				var part := _cars[id].find_child("%s_%d" % [slot, i], true, false) as MeshInstance3D
				if _is_npc(id) == (part != null): bad.append("%s: %s_%d" % [id, slot, i])
	return bad


func test_police_have_sirens() -> Array:
	var bad := []
	for id: StringName in [&"cruiser", &"bastion"]:
		for want: Array in [["siren_l", "SirenRed", -1], ["siren_r", "SirenBlue", 1]]:
			var mi := _cars[id].find_child(want[0], true, false) as MeshInstance3D
			if mi == null: bad.append("%s lacks %s" % [id, want[0]]); continue
			if mi.mesh.surface_get_material(0).resource_name != want[1]: bad.append("%s %s is not %s" % [id, want[0], want[1]])
			var box := CarLook._to_root(mi, _cars[id]) * mi.get_aabb()
			if box.get_center().x * int(want[2]) < 0.2 or box.end.y < CarLook.bounds(_cars[id]).end.y - 0.1: bad.append("%s %s is not up on the roof" % [id, want[0]])
	return bad


func test_materials_and_triangles() -> Array:
	var bad := []
	for id: StringName in _cars:
		var seen := {}
		var tris := 0
		for mi in ModelLib.meshes(_cars[id]):
			for s in mi.mesh.get_surface_count():
				var n := mi.mesh.surface_get_material(s).resource_name if mi.mesh.surface_get_material(s) else "none"
				seen[n] = true
				if not n in KNOWN: bad.append("%s uses material %s" % [id, n])
				tris += (mi.mesh as ArrayMesh).surface_get_array_index_len(s) / 3
				if n == "Paint" and not _uv_fits(mi.mesh, s): bad.append("%s %s has no usable paint UVs" % [id, mi.name])
		for need: String in ["Paint", "Paint2", "Trim", "Glass", "LightFront", "LightRear"] + ([] if _is_npc(id) else ["Glow"]):
			if not seen.has(need) and not (id == &"sedan" and need == "Paint2"): bad.append("%s has no %s" % [id, need])
		var span := NPC_TRIS if _is_npc(id) else PLAYER_TRIS
		if tris < span.x or tris > span.y: bad.append("%s has %d triangles" % [id, tris])
	return bad


## Decals run nose to tail along U and across the car along V.
func _uv_fits(mesh: Mesh, s: int) -> bool:
	var uv: Variant = mesh.surface_get_arrays(s)[Mesh.ARRAY_TEX_UV]
	if uv == null: return false
	for p: Vector2 in uv:
		if p.x < -0.15 or p.x > 1.15 or p.y < -0.05 or p.y > 1.05: return false
	return true


func test_rims() -> Array:
	var bad := []
	for i in 6:
		var mi := _rims.find_child("rim_%d" % i, true, false) as MeshInstance3D
		if mi == null: bad.append("no rim_%d" % i); continue
		var box := mi.get_aabb()
		if absf(box.size.y - 0.68) > 0.01 or absf(box.size.z - 0.68) > 0.01 or absf(box.size.x - 0.24) > 0.04 or absf(box.get_center().y) > 0.01: bad.append("rim_%d measures %s" % [i, box])
		var names := []
		for s in mi.mesh.get_surface_count():
			names.append(mi.mesh.surface_get_material(s).resource_name)
		for need: String in ["Rubber", "Metal"]:
			if not need in names: bad.append("rim_%d has no %s" % [i, need])
	return bad
