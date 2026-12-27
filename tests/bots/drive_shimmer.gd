extends Node
## Judges the road surface at speed: four frames in a row of the stretch ahead, stacked in one picture, plus how much of the
## brightness is flicker (one frame up, next frame down) and not movement. Needs a window.
##   tools/run.sh --island=halcyon --mode=car --bot=res://tests/bots/drive_shimmer.gd --out=/tmp/x   (--speed=60)
const BAND := Rect2i(140, 350, 1000, 110)
var c: Car
var road: RoadGraph.Edge
var shots: Array[Image] = []
var t := 0.0
var done := false


func _physics_process(d: float) -> void:
	if done or Game.player.car == null or Game.player.mode != PlayerController.Mode.DRIVING: return
	if c == null:
		c = Game.player.car
		# the longest straight on the island
		var best := 0.0
		for e: RoadGraph.Edge in Game.world.island(StringName(Dev.opt("island", "halcyon"))).roads.edges:
			var span := e.points[0].distance_to(e.points[-1])
			var bend := e.length / maxf(span, 1.0)
			if bend < 1.01 and span > best: best = span; road = e
		var dir := (road.points[-1] - road.points[0]).normalized()
		c.place(Transform3D(Basis.looking_at(dir), road.points[1] + Vector3.UP * 0.3 + dir.cross(Vector3.UP) * 2.5))
		print("[shimmer] %s, %.0f m straight" % [road.kind, best])
	t += d
	var want := float(Dev.opt("speed", "60"))
	var on := Game.world.island(StringName(Dev.opt("island", "halcyon"))).roads.nearest(c.global_position)
	var lane: Vector3 = on.pos + on.dir * 25.0 + (on.dir as Vector3).cross(Vector3.UP) * 2.5
	var dir := (lane - c.global_position).normalized()
	c.global_basis = Basis.looking_at(Vector3(dir.x, 0, dir.z).normalized())
	if t > 0.6: c.linear_velocity = dir * want + Vector3.UP * minf(c.linear_velocity.y, 0.0)


func _process(_d: float) -> void:
	if done or c == null or t < 2.2: return
	done = true
	for i in 6:
		await RenderingServer.frame_post_draw
		shots.append(get_viewport().get_texture().get_image().get_region(BAND))
	var sheet := Image.create(BAND.size.x, BAND.size.y * 4, false, shots[0].get_format())
	for i in 4: sheet.blit_rect(shots[i], Rect2i(Vector2i.ZERO, BAND.size), Vector2i(0, i * BAND.size.y))
	sheet.save_png(Dev.opt("out", "/tmp/shimmer") + "_sheet.png")
	var flicker := 0.0; var light := 0.0; var n := 0
	for f in range(1, 5):
		for y in range(0, BAND.size.y, 2):
			for x in range(0, BAND.size.x, 2):
				if absi(x + BAND.position.x - 640) < 190: continue        # the car itself
				var a := shots[f - 1].get_pixel(x, y).get_luminance(); var b := shots[f].get_pixel(x, y).get_luminance(); var e := shots[f + 1].get_pixel(x, y).get_luminance()
				if (b - a) * (b - e) > 0.0: flicker += minf(absf(b - a), absf(b - e))
				light += b; n += 1
	Dev.finish(true, "flicker %.2f %% of brightness at %.0f m/s, %d fps" % [flicker / maxf(light, 0.001) * 100.0, c.speed(), Engine.get_frames_per_second()])
