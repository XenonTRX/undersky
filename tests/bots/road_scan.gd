extends Node
## Walks every road of every island with rays and a car-sized box: holes, lips, things standing in a lane, low ceilings.
##   HEADLESS=1 tools/run.sh --mode=car --bot=res://tests/bots/road_scan.gd   (--only=cinder,vantage  --notes=N)
const LIP := 0.22          ## m of step between samples 1 m apart that a wheel feels as a bang
var wait := 0


func _physics_process(_d: float) -> void:
	wait += 1
	if Game.player == null or Game.player.car == null or wait < 40: return
	set_physics_process(false)
	var bad := 0
	for id: StringName in Db.ISLANDS:
		if Dev.has("only") and not (String(id) in Dev.opt("only").split(",")): continue
		bad += scan(id)
	Dev.finish(bad == 0, "%d spots worth a look" % bad)


func scan(id: StringName) -> int:
	var isl := Game.world.island(id)
	var space := isl.get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.new(); ray.collision_mask = Tuning.LAYER_WORLD
	var box := BoxShape3D.new(); box.size = Vector3(1.9, 0.8, 4.2)
	var q := PhysicsShapeQueryParameters3D.new(); q.shape = box; q.collision_mask = Tuning.LAYER_WORLD
	var found := {hole = [], lip = [], blocked = [], low = []}
	var metres := 0.0
	for e: RoadGraph.Edge in isl.roads.edges:
		var last := [INF, INF, INF]
		var pts := e.points
		for k in pts.size() - 1:
			var a := pts[k]; var b := pts[k + 1]
			var span := a.distance_to(b)
			var dir := (b - a) / maxf(span, 0.01)
			var side := dir.cross(Vector3.UP).normalized()
			metres += span
			for s in range(0, int(span)):
				for l in 3:
					var p := a + dir * float(s) + side * (l - 1) * e.width * 0.27
					ray.from = p + Vector3.UP * 2.0; ray.to = p + Vector3.DOWN * 4.0
					var hit := space.intersect_ray(ray)
					var tag := "%s %.0f m" % [e.kind, e.width]
					if hit.is_empty() or (hit.position as Vector3).y < p.y - 1.2:
						mark(found.hole, p, tag + (" nothing" if hit.is_empty() else " %.1f m down" % (p.y - (hit.position as Vector3).y))); last[l] = INF
						continue
					var y: float = hit.position.y
					var expect := dir.y                       # the road's own slope is not a lip
					if last[l] != INF and absf(y - last[l] - expect) > LIP: mark(found.lip, p, tag + " %+.2f m" % (y - last[l] - expect))
					last[l] = y
					if s % 3 == 0:
						var at := Vector3(p.x, y, p.z)
						q.transform = Transform3D(Basis.looking_at(dir), at + Vector3.UP * 0.95)
						var on := space.intersect_shape(q, 1)
						if not on.is_empty(): mark(found.blocked, at, tag + " by " + String(on[0].collider.name))
						ray.from = at + Vector3.UP * 1.4; ray.to = at + Vector3.UP * 3.4
						var roof := space.intersect_ray(ray)
						if not roof.is_empty(): mark(found.low, at, tag + " %.1f m" % ((roof.position as Vector3).y - y))
	var n := 0
	for what: String in found:
		n += found[what].size()
		for f: Array in found[what].slice(0, int(Dev.opt("notes", "12"))): print("[scan] %s %s at %.0f,%.0f,%.0f (%s) x%d" % [id, what, f[0].x, f[0].y, f[0].z, f[1], f[2]])
	print("[scan] == %s: %.1f km of road, holes %d, lips %d, blocked %d, low %d" % [id, metres / 1000.0, found.hole.size(), found.lip.size(), found.blocked.size(), found.low.size()])
	return n


## One entry per spot: samples within 14 m of each other are the same problem.
func mark(list: Array, p: Vector3, text: String) -> void:
	for f: Array in list:
		if (f[0] as Vector3).distance_squared_to(p) < 196.0:
			f[2] += 1
			return
	list.append([p, text, 1])
