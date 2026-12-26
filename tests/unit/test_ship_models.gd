extends Node
## Holds every ship .glb to the model contract in docs/ARCHITECTURE.md, so a careless rebuild cannot break the game.

const DIR := "res://assets/models/ships/"
const KNOWN := ["Paint", "Paint2", "Trim", "Glass", "LightFront", "LightRear", "Glow", "Metal", "Rubber", "Shard", "Windows", "CargoA", "CargoB", "CargoC"]
const ENGINES := {&"kestrel": 2, &"marlin": 2, &"ox": 4, &"wraith": 2, &"dart": 2, &"hulk": 3, &"lancer": 1, &"ferry": 4, &"freighter": 4}
const MAX_TRIS := {&"dart": 12000, &"lancer": 12000, &"hulk": 30000, &"ferry": 30000, &"freighter": 30000}
const PLAYER_TRIS := Vector2i(6000, 25000)

var _ships := {}


func _ready() -> void:
	for id: StringName in _db().SHIPS:
		if ResourceLoader.exists(DIR + id + ".glb"):
			_ships[id] = (load(DIR + id + ".glb") as PackedScene).instantiate()


func _exit_tree() -> void:
	for n: Node in _ships.values():
		n.free()


func _db() -> Node: return get_node("/root/Db")


func test_every_ship_has_a_model() -> Array:
	var bad := []
	for id: StringName in _db().SHIPS:
		if not _ships.has(id): bad.append(id)
	return bad


func test_length_matches_db() -> Array:
	var bad := []
	for id: StringName in _ships:
		var box := _bounds(_ships[id], true)
		var want: float = _db().SHIPS[id].length
		if absf(box.size.z - want) > want * 0.02: bad.append("%s is %.2f m, Db says %.1f" % [id, box.size.z, want])
		if absf(box.get_center().z) > want * 0.05: bad.append("%s is off centre by %.2f m" % [id, box.get_center().z])
	return bad


func test_markers_match_hardpoints() -> Array:
	var bad := []
	for id: StringName in _ships:
		var s: Dictionary = _db().SHIPS[id]
		for want: Array in [["gun", int(s.guns)], ["missile", int(s.missiles)], ["engine", ENGINES[id]], ["cockpit", 1], ["ramp", 1], ["shard", 1]]:
			var n := ModelLib.markers(_ships[id], want[0]).size()
			if n != want[1]: bad.append("%s has %d %s, wants %d" % [id, n, want[0], want[1]])
	return bad


## Nose is -Z: cockpit ahead of the engines, ramp behind the cockpit, every hardpoint looking straight forward.
func test_faces_forward() -> Array:
	var bad := []
	for id: StringName in _ships:
		var root: Node3D = _ships[id]
		var cockpit := ModelLib.markers(root, "cockpit")[0].origin.z
		for e in ModelLib.markers(root, "engine"):
			if e.origin.z <= cockpit or not e.basis.is_equal_approx(Basis.IDENTITY): bad.append("%s engine marker" % id)
		for g in ModelLib.markers(root, "gun") + ModelLib.markers(root, "missile"):
			if not e_forward(g): bad.append("%s hardpoint is turned" % id)
		if ModelLib.markers(root, "ramp")[0].origin.z <= cockpit: bad.append("%s ramp is ahead of the cockpit" % id)
	return bad


func e_forward(t: Transform3D) -> bool: return (-t.basis.z).normalized().dot(Vector3.FORWARD) > 0.999


func test_player_kits_and_landing_parts() -> Array:
	var bad := []
	for id: StringName in _db().player_ships():
		if not _ships.has(id): continue
		var root: Node3D = _ships[id]
		for slot: StringName in _db().SHIP_KIT_SLOTS:
			for i in int(_db().SHIP_KIT_SLOTS[slot]):
				if not root.find_child("%s_%d" % [slot, i], true, false) is MeshInstance3D: bad.append("%s lacks %s_%d" % [id, slot, i])
		for extra: String in ["gear", "door"]:
			if not root.find_child(extra, true, false) is MeshInstance3D: bad.append("%s lacks %s" % [id, extra])
		var gear := root.find_child("gear", true, false) as MeshInstance3D
		if gear and absf(gear.position.y + gear.get_aabb().position.y + 3.0) > 0.06: bad.append("%s feet are not 3 m down" % id)
	return bad


func test_materials_and_triangles() -> Array:
	var bad := []
	for id: StringName in _ships:
		var seen := {}
		var tris := 0
		for mi in ModelLib.meshes(_ships[id]):
			for s in mi.mesh.get_surface_count():
				var m := mi.mesh.surface_get_material(s)
				var n: String = m.resource_name if m else "none"
				seen[n] = true
				if not n in KNOWN: bad.append("%s uses material %s" % [id, n])
				tris += (mi.mesh as ArrayMesh).surface_get_array_index_len(s) / 3
				if n == "Shard" and mi.name != &"shard": bad.append("%s has loose Shard on %s" % [id, mi.name])
		for need: String in ["Paint", "Paint2", "Trim", "Glow", "Shard"]:
			if not seen.has(need): bad.append("%s has no %s" % [id, need])
		if MAX_TRIS.has(id):
			if tris > MAX_TRIS[id]: bad.append("%s has %d triangles" % [id, tris])
		elif tris < PLAYER_TRIS.x or tris > PLAYER_TRIS.y: bad.append("%s has %d triangles" % [id, tris])
	return bad


## Bounds in the ship's own space. Only the default kit counts.
func _bounds(root: Node3D, default_kit: bool) -> AABB:
	var out := AABB()
	for mi in ModelLib.meshes(root):
		var part := String(mi.name).get_slice("_", 0)
		if default_kit and part in ["nose", "wing", "tail"] and not String(mi.name).ends_with("_0"): continue
		var b := mi.transform * mi.get_aabb()
		out = b if out.size == Vector3.ZERO else out.merge(b)
	return out
