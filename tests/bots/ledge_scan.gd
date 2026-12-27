extends Node
## Looks for places where a car can leave the road over a ledge it cannot climb back up: the ground beside the road is
## more than --drop metres lower within a car's length or two, and nothing solid stands in between.
##   HEADLESS=1 tools/run.sh --mode=car --bot=res://tests/bots/ledge_scan.gd   (--only=cinder,vantage --drop=2 --notes=N --most=N)
var wait := 0


func _physics_process(_d: float) -> void:
	wait += 1
	if Game.player == null or Game.player.car == null or wait < 40: return
	set_physics_process(false)
	var open := 0
	for id: StringName in Db.ISLANDS:
		if Dev.has("only") and not (String(id) in Dev.opt("only").split(",")): continue
		open += scan(id)
	Dev.finish(open <= int(Dev.opt("most", "999999")), "%d m of open ledge" % open)


func scan(id: StringName) -> int:
	var isl := Game.world.island(id)
	var space := isl.get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.new(); ray.collision_mask = Tuning.LAYER_WORLD
	var drop := float(Dev.opt("drop", "2"))
	var metres := 0.0; var ledge := {}; var open := {}; var where := []
	var total := 0
	for e: RoadGraph.Edge in isl.roads.edges:
		var s := 0.0
		for k in e.points.size() - 1:
			var a := e.points[k]; var b := e.points[k + 1]
			var span := a.distance_to(b); var dir := (b - a) / maxf(span, 0.01)
			var side := dir.cross(Vector3.UP).normalized()
			metres += span
			while s < span:
				var p := a + dir * s
				s += 4.0
				for sgn: float in [-1.0, 1.0]:
					var low := false
					for off: float in [3.0, 6.0, 9.0]:
						var q := p + side * sgn * (e.width * 0.5 + off)
						ray.from = q + Vector3.UP * 3.0; ray.to = q + Vector3.DOWN * (drop + 0.35 * off)
						if space.intersect_ray(ray).is_empty(): low = true
					if not low: continue
					ledge[e.kind] = int(ledge.get(e.kind, 0)) + 4
					# from the edge of the lane at bumper height, going by the road surface there: curves are banked
					var lane := p + side * sgn * maxf(e.width * 0.5 - 1.5, 1.0)
					ray.from = lane + Vector3.UP * 3.0; ray.to = lane + Vector3.DOWN * 3.0
					var ground := space.intersect_ray(ray)
					if not ground.is_empty(): lane.y = (ground.position as Vector3).y
					var held := false
					for up: float in [0.45, 0.7]:
						ray.from = lane + Vector3.UP * up; ray.to = ray.from + side * sgn * 11.0
						if not space.intersect_ray(ray).is_empty(): held = true
					if held: continue
					open[e.kind] = int(open.get(e.kind, 0)) + 4
					total += 4
					where.append([p, e.kind])
			s -= span
	var line := ""
	for kind: StringName in ledge: line += "  %s %d of %d" % [kind, open.get(kind, 0), ledge[kind]]
	print("[ledge] %-11s %.1f km of road, open ledge in m:%s" % [id, metres / 1000.0, line])
	for i in range(0, where.size(), maxi(where.size() / maxi(int(Dev.opt("notes", "0")), 1), 1)):
		if i / maxi(where.size() / maxi(int(Dev.opt("notes", "0")), 1), 1) < int(Dev.opt("notes", "0")): print("[ledge]    %s %s" % [where[i][1], (where[i][0] as Vector3).round()])
	return total
