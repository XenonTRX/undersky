extends Node
## Low Candle can be flown into, not through.


func test_solid() -> Array:
	var bad := []
	var isle := LowCandle.new()
	add_child(isle)
	var body := isle.get_node_or_null("Ground") as StaticBody3D
	if body == null: return ["nothing to hit"]
	if body.collision_layer != Tuning.LAYER_WORLD: bad.append("on layer %d" % body.collision_layer)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var c := isle.global_position
	var space := isle.get_world_3d().direct_space_state
	for dir: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK, Vector3.DOWN]:
		var from := c + Vector3.DOWN * 60.0 + dir * 900.0
		if space.intersect_ray(PhysicsRayQueryParameters3D.create(from, c + Vector3.DOWN * 60.0, Tuning.LAYER_WORLD)).is_empty(): bad.append("flew in from %s" % dir)
	isle.queue_free()
	return bad
