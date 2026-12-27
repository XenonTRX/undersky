extends Node
## Goes over a ledge beside the road: the game has to offer the way back at once, at any speed, and put the car on the road
## it came from. Then drives off the island: the rescue must not wait for the bottom of the sky.
##   HEADLESS=1 tools/run.sh --mode=car --island=mirrorlake --bot=res://tests/bots/ledge_fall.gd

var text := ""
var bad: PackedStringArray = []


func _ready() -> void:
	Events.interact_prompt.connect(func(t: String, _r: float) -> void: text = t)
	while Game.player == null or Game.player.car == null: await get_tree().physics_frame
	var c := Game.player.car
	var isl := Game.world.island(Game.player.last_pad.island_id)
	var tries := 0; var secs := 0.0
	for e: RoadGraph.Edge in isl.roads.edges:
		for i in range(2, e.points.size() - 2, 5):
			if tries >= 6: break
			var p := e.points[i]; var side := p.direction_to(e.points[i + 1]).cross(Vector3.UP).normalized()
			for sgn: float in [-1.0, 1.0]:
				var q := _ground(p + side * sgn * (e.width * 0.5 + 16.0))
				if tries >= 6 or q == Vector3.INF or p.y - q.y < 6.0 or isl.roads.nearest(q, 60.0).dist < 14.0: continue
				tries += 1
				c.place(Transform3D(Basis.looking_at(p.direction_to(e.points[i + 1])), p + Vector3.UP * 0.6))
				await _secs(1.0)
				if text.contains("Back on"): bad.append("offered on the road at %s" % p.round())
				c.global_position = q + Vector3.UP * 1.2; c.linear_velocity = side * sgn * 16.0
				var t := 0.0
				while not text.contains("Back on") and t < 4.0: await _secs(0.1); t += 0.1
				secs = maxf(secs, t)
				if t >= 4.0: bad.append("nothing offered %.0f m below the road at %s (says '%s')" % [p.y - c.global_position.y, q.round(), text])
				await _press()
				var d := c.global_position.distance_to(p)
				if d > 25.0 or c.global_basis.y.y < 0.9: bad.append("came back %.0f m from where it left" % d)
	if tries == 0: bad.append("no ledge found to try")
	print("[fall] %d ledges, offered after %.1f s at the latest" % [tries, secs])
	# off the edge of the island
	var from := c.global_position; var money := Profile.credits()
	c.global_position = isl.global_position + (from - isl.global_position).normalized() * Vector3(1, 0, 1) * (float(Db.ISLANDS[isl.id].radius) + 500.0) + Vector3.UP * (from.y - isl.global_position.y)
	var fall := 0.0
	while Profile.credits() == money and fall < 9.0: await _secs(0.1); fall += 0.1
	print("[fall] rescued after %.1f s, %.0f m from the road left, %d credits" % [fall, c.global_position.distance_to(from), Profile.credits() - money])
	if fall > 4.0: bad.append("%.1f s in the air before the rescue" % fall)
	Dev.finish(bad.is_empty(), "over the edge and back" if bad.is_empty() else ", ".join(bad))


func _ground(p: Vector3) -> Vector3:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 4.0, p + Vector3.DOWN * 60.0, Tuning.LAYER_WORLD)
	var hit := Game.player.car.get_world_3d().direct_space_state.intersect_ray(q)
	return Vector3.INF if hit.is_empty() or hit.normal.y < 0.75 else hit.position


func _press() -> void:
	Input.action_press(&"car_reset")
	await get_tree().physics_frame
	await get_tree().physics_frame
	Input.action_release(&"car_reset")
	await _secs(0.3)


func _secs(s: float) -> void: await get_tree().create_timer(s).timeout
