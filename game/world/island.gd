class_name Island
extends Node3D
## One floating island. Built deterministically from its Db.ISLANDS entry, so every peer gets the same one.
## This base is the contract; IslandBuilder fills it in.

var id: StringName
var def: Dictionary
var roads := RoadGraph.new()
var pads: Array[LandingPad] = []
## Named places in WORLD space: name -> Array[Transform3D]. -Z faces the road.
## Every island provides: garage, jobs, race_start, hideout, police (if policed), vault, terminal, stash, truck_depot, jump
var poi: Dictionary = {}


func build(island_id: StringName, _world_seed: int) -> void:
	id = island_id
	def = Db.ISLANDS[island_id]
	name = String(island_id)
	position = def.pos
	IslandBuilder.new(self).run()


## World-space height of the drivable surface under pos, or NAN off the edge.
func ground_height(pos: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(Vector3(pos.x, pos.y + 400.0, pos.z), Vector3(pos.x, pos.y - 800.0, pos.z), Tuning.LAYER_WORLD)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return NAN if hit.is_empty() else float(hit.position.y)


func places(kind: StringName) -> Array: return poi.get(kind, [])


func place(kind: StringName, i: int = 0) -> Transform3D:
	var a := places(kind)
	return a[i % a.size()] if not a.is_empty() else Transform3D(Basis.IDENTITY, global_position)


func free_pad() -> LandingPad:
	for p in pads:
		if p.occupied_by == 0:
			return p
	return pads[0] if not pads.is_empty() else null
