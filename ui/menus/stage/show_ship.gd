class_name ShowShip
extends Node3D
## A ship for looking at: dressed like the real one, standing on its legs, no physics, no net.

const SHARD := Color("7dffe6")
var id: StringName
var model: Node3D
var box := AABB()
var feet := 0.0                     ## how far below the origin the legs reach


func show_build(build: Dictionary) -> void:
	var want := StringName(build.id)
	if want != id:
		id = want
		if model: model.free()
		model = ModelLib.instance("res://assets/models/ships/%s.glb" % id, Vector3(5, 2.4, float(Db.SHIPS[id].length)))
		add_child(model)
		_light_up()
		box = AABB()
		for mi in ModelLib.meshes(model):
			if mi.mesh == null or _is_kit(mi): continue
			var b := CarLook._to_root(mi, model) * mi.mesh.get_aabb()
			box = b if box.size == Vector3.ZERO else box.merge(b)
		feet = -box.position.y
		model.position.y = feet
	ShipPaint.dress(model, build)
	ModelLib.set_material(model, "Shard", ShipPaint.glow(SHARD, 4.0))


## Marker position in this node's space, or the middle of the ship.
func marker(prefix: String, i: int = 0) -> Vector3:
	var m := ModelLib.markers(model, prefix)
	var at := m[mini(i, m.size() - 1)].origin if not m.is_empty() else box.get_center()
	return at + model.position


func _is_kit(n: Node) -> bool:
	var p := n
	while p and p != model:
		for slot: StringName in Db.SHIP_KIT_SLOTS:
			if String(p.name).begins_with(String(slot) + "_"): return true
		if String(p.name).begins_with("door"): return true
		p = p.get_parent()
	return false


func _light_up() -> void:
	ModelLib.set_material(model, "LightFront", CarLook.glow(Color("fff0d8"), 5.0))
	ModelLib.set_material(model, "LightRear", CarLook.glow(Color("ff2a3c"), 2.6))
