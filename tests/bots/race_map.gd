extends Node
## Draws every event's route over a plan of its island: <out>_<island>.png, and prints what each route is like.
## HEADLESS=1 tools/run.sh --scene=res://tests/bots/empty.tscn --bot=res://tests/bots/race_map.gd --only=halcyon --out=/tmp/races

const S := 0.5
var img: Image
var half := 0.0


func _ready() -> void:
	for id: StringName in Db.ISLANDS:
		if Dev.has("only") and not (String(id) in Dev.opt("only").split(",")): continue
		var isl := Island.new()
		add_child(isl)
		isl.build(id, 1207)
		_island(isl)
		isl.free()
	Dev.finish(true)


func _island(isl: Island) -> void:
	var t0 := Time.get_ticks_msec()
	var r := RaceRoutes.new(isl)
	var specs := RaceBook.specs(isl.id)
	var found := r.choose(specs)
	print("[map] %s: %d ways, %d of %d candidates raceable, %d events of %d, %d ms" % [isl.id, r.ways.size(), r.kept, r.tried, found.size(), specs.size(), Time.get_ticks_msec() - t0])
	half = float(isl.def.radius) * 1.12
	var w := int(half * 2.0 * S)
	var sheet := Image.create(w * 3, w * 2, false, Image.FORMAT_RGB8)
	for q in found.size():
		img = Image.create(w, w, false, Image.FORMAT_RGB8)
		img.fill(Color(0.05, 0.04, 0.09))
		for e in isl.roads.edges:
			for p in e.points: _dot(isl, p, 3.0, Color(0.28, 0.27, 0.34))
		var f: Dictionary = found[q]
		var spec: Dictionary = f.spec
		var tr := RaceRoutes.trace(f.path, f.s0, spec.loop)
		t0 = Time.get_ticks_msec()
		var t := RaceTrack.build(tr.points, tr.halves, spec.loop, tr.gaps, tr.caps)
		var ms := Time.get_ticks_msec() - t0
		var stats := Db.car_stats(Db.default_car_build(&"stray"))
		var v := t.speeds(float(stats.grip) * Tuning.CAR_GRAVITY * 0.85, Car.DOWNFORCE, float(stats.brake) * 0.8, float(stats.top))
		for i in t.n:
			_dot(isl, t.centre[i], 9.0, Color(0.16, 0.14, 0.22))
		for i in t.n:
			_dot(isl, t.line[i], 4.5, Color.from_hsv(clampf((v[i] - 12.0) / 55.0, 0.0, 1.0) * 0.6, 0.9, 1.0) if not t.air[i] else Color.WHITE)
		_dot(isl, t.centre_at(tr.start_s), 16.0, Color.GREEN)
		if not spec.loop: _dot(isl, t.centre_at(tr.finish_s), 16.0, Color.RED)
		for c in t.corners: _dot(isl, t.centre_at(c.s), 5.0, Color.MAGENTA)
		for p in spec.get("like", {}): for x: Transform3D in isl.poi.get(p, []): _dot(isl, x.origin, 8.0, Color.CYAN)
		sheet.blit_rect(img, Rect2i(0, 0, w, w), Vector2i((q % 3) * w, (q / 3) * w))
		var km := t.length / 1000.0
		var slow := 0; var widest := 0.0
		for i in t.n:
			if v[i] < 22.0: slow += 1
			widest = maxf(widest, absf(t.offset[i]))
		var end: float = t.length * spec.laps if spec.loop else tr.finish_s
		print("[map]   %-28s %-7s T%d  score %5.2f  %4.1f km x%d  %2d corners  %2d%% slow  climb %4d  par %5.1f s  avg %4.1f m/s  (%d ms)" % [spec.name, spec.kind, spec.tier, f.score, km, spec.laps, t.corners.size(),
			slow * 100 / t.n, t.centre[-1].y - t.centre[0].y, t.par_time(stats, tr.start_s, end, 0.85), (end - tr.start_s) / t.par_time(stats, tr.start_s, end, 0.85), ms])
	sheet.resize(sheet.get_width() * 2 / 3, sheet.get_height() * 2 / 3)
	sheet.save_png("%s_%s.png" % [Dev.opt("out", "/tmp/races"), isl.id])


func _dot(isl: Island, p: Vector3, r: float, c: Color) -> void:
	var o := Vector2i((Vector2(p.x - isl.position.x, p.z - isl.position.z) + Vector2(half, half)) * S); var k := ceili(r * S * 0.5)
	img.fill_rect(Rect2i(o - Vector2i(k, k), Vector2i(2 * k + 1, 2 * k + 1)), c)
