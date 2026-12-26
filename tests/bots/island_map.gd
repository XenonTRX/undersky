extends Node
## Draws a plan of each island to <out>_<id>.png: ground height, roads by class, junctions, lots.
## HEADLESS=1 tools/run.sh --scene=res://tests/bots/empty.tscn --bot=res://tests/bots/island_map.gd --only=halcyon --out=/tmp/map

const S := 0.5 # pixels per metre
var img: Image
var half := 0.0


func _ready() -> void:
	for id: StringName in Db.ISLANDS:
		if Dev.has("only") and not (String(id) in Dev.opt("only").split(",")): continue
		var b := IslandBuilder.new(id)
		if not IslandBuilder.PLANS.has(b.def.theme): continue
		b.compute()
		_draw(b)
		print("[map] %s %s  roads %d  %.1f km  lots %d  problems %s  missing %s" % [id, b.times, b.plan.net.roads.size(),
			b.plan.net.roads.reduce(func(a: float, r: RoadNet.Road) -> float: return a + r.length, 0.0) / 1000.0, b.plan.sites.lots.size(), "\n   ".join(b.plan.net.problems), b.plan.sites.missing])
	Dev.finish(true)


func _px(p: Vector2) -> Vector2i: return Vector2i((p + Vector2(half, half)) * S)


func _disc(p: Vector2, r: float, c: Color) -> void:
	var o := _px(p); var k := ceili(r * S)
	img.fill_rect(Rect2i(o - Vector2i(k, k), Vector2i(2 * k + 1, 2 * k + 1)), c)


func _draw(b: IslandBuilder) -> void:
	var L := b.plan.land
	half = -L.org
	var w := int(half * 2 * S)
	img = Image.create(w, w, false, Image.FORMAT_RGB8)
	for y in range(0, w, 2):
		for x in range(0, w, 2):
			var p := Vector2(x, y) / S - Vector2(half, half)
			if L.inside(p.x, p.y) < 0.0: continue
			var h := L.height_at(p.x, p.y)
			var c := Color.from_hsv(clampf(0.6 - h / 300.0, 0.0, 1.0), 0.5, 0.35 + 0.2 * (fposmod(h, 10.0) / 10.0))
			img.fill_rect(Rect2i(x, y, 2, 2), c)
	var col := {&"highway": Color.ORANGE, &"street": Color.WHITE, &"alley": Color.CYAN, &"dirt": Color.SANDY_BROWN, &"bridge": Color.HOT_PINK}
	for r in b.plan.net.roads:
		for i in r.pts.size():
			var c: Color = col[r.kind]
			if r.mode[i] == RoadNet.AIR: c = Color.MAGENTA
			elif r.mode[i] == RoadNet.BORE: c = Color.BLACK
			_disc(r.pts[i], r.width * 0.5, c)
	for lot in b.plan.sites.lots:
		var lc := Color.YELLOW if lot.kind == &"pad" else Color.from_hsv(float(hash(lot.kind) % 100) / 100.0, 0.9, 1.0)
		for u in range(-10, 11):
			for v in 21:
				_disc(lot.front + lot.right * lot.w * u / 20.0 + lot.back * lot.d * v / 20.0, 1.0, lc)
	for n in b.plan.net.nodes: _disc(n.p, 3.0, Color.RED if n.arms.size() != 2 else Color.DARK_GREEN)
	img.save_png("%s_%s.png" % [Dev.opt("out", "/tmp/map"), b.id])
