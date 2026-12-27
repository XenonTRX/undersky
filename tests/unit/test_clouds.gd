extends Node
## Danger-cloud creatures: every one can be hit, and dies when hit enough. Crew vehicles cannot hurt each other.


func test_every_creature_can_be_hit() -> Variant:
	var bad := []
	var x := 0.0
	for species: StringName in Creature.SPECIES:
		x += 3000.0
		var at := Vector3(x, 9000, 0)
		var c := Creature.new()
		c.setup({species = species, cloud = &"pale_maw", xform = Transform3D(Basis.IDENTITY, at), seed = 5})
		c.set_physics_process(false)
		add_child(c)
		for i in 4: await get_tree().physics_frame
		var shapes := c.find_children("*", "CollisionShape3D", true, false)
		if shapes.is_empty():
			bad.append("%s has nothing to hit" % species)
		else:
			var s: CollisionShape3D = shapes[0]
			var q := PhysicsPointQueryParameters3D.new()
			q.position = s.global_position
			q.collision_mask = Tuning.LAYER_SHIPS
			var hits := s.get_world_3d().direct_space_state.intersect_point(q)
			if not hits.any(func(h: Dictionary) -> bool: return h.collider == c): bad.append("%s: a shot at it passes through" % species)
		c.free()
	return bad


class Dummy extends Node:
	var owner_peer := 0


func test_crew_cannot_hurt_each_other() -> String:
	var a := Dummy.new(); var b := Dummy.new(); var foe := Dummy.new(); var crate := Node.new()
	a.owner_peer = 1; b.owner_peer = 77
	var bad := ""
	if not Entities.same_crew(a, b): bad = "crewmates not recognised"
	if Entities.same_crew(a, a): bad = "own blast should still count"
	if Entities.same_crew(a, foe) or Entities.same_crew(foe, a) or Entities.same_crew(a, crate) or Entities.same_crew(null, a): bad = "too generous"
	for n: Node in [a, b, foe, crate]: n.free()
	return bad
