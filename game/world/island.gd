class_name Island
extends Node3D
## One floating island. Built deterministically from its Db.ISLANDS entry, so every peer gets the same one.
## This is the contract other systems use; IslandBuilder fills it in.

var id: StringName
var def: Dictionary
var roads := RoadGraph.new()
var pads: Array[LandingPad] = []
## Named places in WORLD space: name -> Array[Transform3D], on level ground beside a road. -Z faces the road,
## except jump, which sits at the start of a ramp's run-up with -Z pointing at the gap.
## Every island provides: garage, jobs, race_start, hideout, police (if policed), vault, terminal, stash, truck_depot, jump
var poi: Dictionary = {}
var materials: Dictionary = {} ## name -> ShaderMaterial, should an effect want to change the island's look
var build_times: Dictionary = {}
var _outlines: Array[PackedVector2Array] = []


func build(island_id: StringName, _world_seed: int) -> void: raise(IslandBuilder.take(island_id))


## Puts a computed island into the world.
func raise(b: IslandBuilder) -> void:
	id = b.id
	def = b.def
	name = String(id)
	position = def.pos
	b.commit(self)
	b.plan.net.fill(roads, position)
	_place(b)
	for m in b.plan.land.masses:
		var line := PackedVector2Array(); var n := m.tab.size() / 2
		for i in n: line.append(m.c + Vector2.from_angle(TAU * i / n) * m.tab[i * 2] + Vector2(position.x, position.z))
		_outlines.append(line)
	build_times = b.times


func _place(b: IslandBuilder) -> void:
	for lot in b.plan.sites.lots:
		var t := IslandSites.xform(lot)
		if lot.kind == &"pad":
			var pad := LandingPad.new()
			pad.island_id = id; pad.index = pads.size(); pad.name = "Pad%d" % pads.size()
			pad.color = b.plan.key
			pad.transform = t * Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO) # nose out over the edge
			add_child(pad); pads.append(pad)
		else:
			if not poi.has(lot.kind): poi[lot.kind] = []
			poi[lot.kind].append(Transform3D(t.basis, t.origin + position))
	for j in b.plan.jumps:
		if not poi.has(&"jump"): poi[&"jump"] = []
		poi[&"jump"].append(Transform3D(j.t.basis, j.t.origin + position))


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


# ------------------------------------------------------------------ for the map
## Every road as {points: PackedVector3Array (world), width: float, kind: StringName}.
func map_polylines() -> Array:
	return roads.edges.map(func(e: RoadGraph.Edge) -> Dictionary: return {points = e.points, width = e.width, kind = e.kind})


## Coastline in world x,z. Islands made of several rocks give the hull of all of them; outlines() has each.
func outline() -> PackedVector2Array:
	if _outlines.size() == 1:
		return _outlines[0]
	var all := PackedVector2Array()
	for o in _outlines: all.append_array(o)
	return Geometry2D.convex_hull(all)


func outlines() -> Array[PackedVector2Array]: return _outlines
