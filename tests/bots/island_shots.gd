extends Node
## Looks at one island from a set of cameras and saves pictures, with frame statistics for each.
## tools/run.sh --island=halcyon --bot=res://tests/bots/island_shots.gd --out=/tmp/x [--views=air,low,street0]
## Views: scan40 (worst draws and triangles over 40 places) far air top low under pads0.. street0.. (roads picked along the longest edges) poi:<kind>:<i> at:x,z,yaw,height

var cam := Camera3D.new()
var isl: Island
var plan: IslandPlan


func _ready() -> void:
	isl = Game.world.island(StringName(Dev.opt("island", "halcyon")))
	cam.far = 30000.0; cam.fov = 72.0
	add_child(cam)
	_run.call_deferred()


func _run() -> void:
	print("[shots] %s times %s" % [isl.id, isl.build_times])
	var views := Dev.opt("views", "far,air,low,under,street0,street1,street2,pad0").split(",", false) if not Dev.opt("views").contains(":") else Dev.opt("views").split(";", false)
	var hud := get_tree().root.find_children("*", "CanvasLayer", true, false)
	for h: CanvasLayer in hud: h.visible = false
	for v in views:
		if v.begins_with("scan"): await _scan(int(v.trim_prefix("scan"))); continue
		_aim(v)
		cam.make_current()
		for i in 14: await get_tree().process_frame
		var vp := get_viewport().get_viewport_rid()
		RenderingServer.viewport_set_measure_render_time(vp, true)
		for i in 10: await get_tree().process_frame
		var draws := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		var tris := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
		print("[shots] %-10s draws %d  tris %.2fM  gpu %.1f ms" % [v, draws, tris / 1e6, RenderingServer.viewport_get_measured_render_time_gpu(vp)])
		await Dev.shot(v.replace(":", "_").replace(",", "_"))
	Dev.finish(true)


## Drives n places spread over all roads, both ways, and reports the worst frame statistics.
func _scan(n: int) -> void:
	var worst := [0, 0]; var at := ["", ""];
	cam.make_current()
	for k in n:
		var e: RoadGraph.Edge = isl.roads.edges[k * isl.roads.edges.size() / n]; var i := e.points.size() / 2
		for d: int in [1, -1]:
			_road(e.points[i], e.points[clampi(i + d, 0, e.points.size() - 1)])
			for f in 4: await get_tree().process_frame
			var x := [RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)]
			for q in 2:
				if x[q] > worst[q]: worst[q] = x[q]; at[q] = "%.0f,%.0f,%d" % [e.points[i].x - isl.global_position.x, e.points[i].z - isl.global_position.z, d]
	print("[shots] scan of %d views: most draws %d (near:%s), most tris %.2fM (near:%s)" % [n * 2, worst[0], at[0], worst[1] / 1e6, at[1]])


func _look(from: Vector3, to: Vector3) -> void: cam.global_transform = Transform3D(Basis.looking_at(to - from), from)


func _aim(v: String) -> void:
	var c := isl.global_position; var r: float = isl.def.radius
	var n := int(v.lstrip("abcdefghijklmnopqrstuvwxyz")) if not v.contains(":") else 0
	var side := Vector3(1, 0, 0).rotated(Vector3.UP, 0.5 + n * 1.2)
	if v.begins_with("far"): _look(c + side * 6500.0 + Vector3.UP * 250.0, c)
	elif v.begins_with("air"): _look(c + side * r * 1.75 + Vector3.UP * r * 0.75, c - Vector3.UP * r * 0.1)
	elif v.begins_with("top"): _look(c + Vector3(0, r * 1.7, r * 0.5), c)
	elif v.begins_with("low"): _look(c + side * r * 1.45 + Vector3.UP * 90.0, c + Vector3.UP * 20.0)
	elif v.begins_with("under"): _look(c + side * r * 1.5 - Vector3.UP * r * 0.75, c - Vector3.UP * 130.0)
	elif v.begins_with("pad"):
		var p := isl.pads[n % isl.pads.size()]
		_look(p.global_transform * Vector3(18, 22, -62), p.global_transform * Vector3(0, 0, 12))
	elif v.begins_with("street"):
		var order := isl.roads.edges.duplicate(); order.sort_custom(func(a: RoadGraph.Edge, b: RoadGraph.Edge) -> bool: return a.width * 60.0 + a.length > b.width * 60.0 + b.length)
		var e: RoadGraph.Edge = order[(n * 7) % order.size()]; var i := mini(3, e.points.size() - 3)
		_road(e.points[i], e.points[i + 2])
	elif v.begins_with("poi:"):
		var q := v.split(":"); var t := isl.place(StringName(q[1]), int(q[2]))
		_look(t * Vector3(-14, 7, -20), t * Vector3(0, 2.5, 4))
	elif v.begins_with("front:"): # a place seen from across the road
		var q := v.split(":"); var t := isl.place(StringName(q[1]), int(q[2]))
		_look(t * Vector3(-7, 9, -24), t * Vector3(0, 11, 12))
	elif v.begins_with("near:"): # drive position on the road closest to x,z
		var q := v.trim_prefix("near:").split_floats(",")
		var hit := isl.roads.nearest(c + Vector3(q[0], 0.0, q[1]), 2000.0)
		var d: Vector3 = hit.dir * (1.0 if q.size() < 3 or q[2] >= 0.0 else -1.0); var on: Vector3 = hit.pos + d * (q[3] if q.size() > 3 else 0.0) # 4th: metres further on
		_road(on, on + d * 20.0)
	elif v.begins_with("bore:"): # metres into the longest tunnel
		var best := Vector2i.ZERO; var road: RoadNet.Road = null
		if plan == null: var b := IslandBuilder.new(isl.id); b.compute(); plan = b.plan # the island itself keeps only its RoadGraph
		for q in plan.net.roads:
			var i := 0
			while i < q.pts.size():
				var j := i
				while j < q.pts.size() and q.mode[j] == RoadNet.BORE: j += 1
				if j - i > best.y - best.x: best = Vector2i(i, j); road = q
				i = maxi(j, i + 1)
		if road == null: return
		var s := best.x * road.step + float(v.trim_prefix("bore:"))
		_road(c + road.point(s, 0.0), c + road.point(s + 20.0, 0.0))
	elif v.begins_with("at:"):
		var q := v.trim_prefix("at:").split_floats(",")
		var from := c + Vector3(q[0], q[1], q[2]); _look(from, c + Vector3(q[3], q[4], q[5]))


func _road(a: Vector3, b: Vector3) -> void:
	var f := (b - a).normalized(); var rt := f.cross(Vector3.UP).normalized()
	_look(a + rt * 2.0 + Vector3.UP * 2.4, a + rt * 2.0 + f * 30.0 + Vector3.UP * 2.6)
