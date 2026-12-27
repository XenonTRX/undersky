extends Node
## Frame rate and GPU time inside and 2 km outside every danger cloud, after three seconds to settle at each.
##   RES=1280x720 tools/run.sh --pos=0,200,1500 --max=80 --bot=res://tests/bots/cloud_fps.gd --out=/tmp/x


func _ready() -> void:
	await get_tree().create_timer(3.0).timeout
	var vp := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	var worst := 0.0
	for id: StringName in Db.CLOUDS:
		var c: Dictionary = Db.CLOUDS[id]
		for out: bool in [false, true]:
			var ship := Game.player.ship
			var side := Vector3(1, 0.05, 0.4).normalized()
			var at: Vector3 = c.pos + side * (float(c.radius) + 2000.0 if out else float(c.radius) * 0.45)
			ship.global_transform = Transform3D(Basis.looking_at(c.pos - at), at)
			ship.reset_physics_interpolation()
			await get_tree().create_timer(3.0).timeout
			var gpu := PackedFloat32Array(); var frames := 0; var t0 := Time.get_ticks_usec()
			while Time.get_ticks_usec() - t0 < 2_500_000:
				await get_tree().process_frame
				gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(vp)); frames += 1
			gpu.sort()
			var mid := gpu[gpu.size() / 2]
			worst = maxf(worst, mid)
			print("[fps] %-14s %-7s %4.0f fps  gpu median %.1f ms  p95 %.1f ms  hull %.0f%%" % [id, "2 km" if out else "inside", frames / 2.5, mid, gpu[int(gpu.size() * 0.95)], ship.hull_ratio() * 100.0])
			await Dev.shot("%s_%s" % [id, "far" if out else "in"])
			if Game.player.ship: Game.player.ship.hull = Game.player.ship.stats.hull
	Dev.finish(worst < 10.0, "worst median %.1f ms" % worst)
