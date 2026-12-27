class_name PlanCinder
extends IslandPlan
## Foundries. A slag canal runs from the Crucible down through the works and pours off the southern edge.
## Wide haul roads on a square plan, a banked loop around them, a tunnel through the slag heap, jumps over the canal.

const CANAL := [Vector2(-20, -235), Vector2(-46, -120), Vector2(-86, 40), Vector2(-28, 200), Vector2(42, 340), Vector2(58, 520), Vector2(34, 690), Vector2(40, 960)]
const SLAG_Y := -6.2
const HEAP := Vector2(-500, -400)
const CRUCIBLE := Vector2(-14, -296)


func shape() -> void:
	land.mass(Vector2.ZERO, r, 0.0, 470.0, 23, 1.0, func(a: float) -> float: return 1.0 + 0.04 * cos(4.0 * a) - 0.02 * sin(2.0 * a))


static func canal_distance(x: float, z: float) -> float:
	var p := Vector2(x, z); var best := 1e9
	for i in CANAL.size() - 1:
		best = minf(best, Geometry2D.get_closest_point_to_segment(p, CANAL[i], CANAL[i + 1]).distance_squared_to(p))
	return sqrt(best)


func height(x: float, z: float) -> float:
	var h := noise.get_noise_2d(x, z) * 5.0
	h += 15.0 * smoothstep(210.0, 330.0, x) * smoothstep(20.0, -110.0, z)
	h -= 12.0 * smoothstep(420.0, 640.0, z)
	h += dome(x, z, HEAP.x, HEAP.y, 300.0, 58.0) + dome(x, z, 640.0, 560.0, 260.0, 26.0)
	var d := canal_distance(x, z)
	if d < 30.0: h = lerpf(minf(h - 9.0, -9.5), h, smoothstep(12.0, 21.0, d))
	return h


func roads() -> void:
	var n := {}
	for a: Array in [["s2", 172, 606], ["se", 590, 332], ["e", 676, 66], ["e2", 652, -196], ["ne", 520, -452], ["n", 166, -664], ["n2", -196, -690], ["w", -694, 60], ["sw", -604, 332], ["s1", -212, 604],
			["a1", -430, -182], ["a2", -432, 68], ["a3", -428, 330], ["b0", -208, -424], ["b1", -212, -180], ["b2", -208, 70], ["b3", -212, 330],
			["c0", 168, -424], ["c1", 172, -182], ["c2", 168, 68], ["c3", 172, 332], ["d0", 420, -426], ["d1", 424, -180], ["d2", 420, 70], ["d3", 424, 330],
			["m1", -320, -181], ["m2", -320, 69], ["m3", 296, -181], ["m4", 296, 69], ["m5", 298, 331], ["k1", 170, 200], ["k2", -212, 462], ["k3", 424, -300], ["k4", -430, 200], ["k5", -210, 200]]:
		n[a[0]] = net.node(a[1], a[2])
	var N := func(keys: Array) -> Array: return keys.map(func(k: Variant) -> Variant: return n[k] if k is String else k)
	net.path(N.call(["s2", Vector2(410, 545), "se", "e", "e2", "ne", Vector2(370, -600), "n", "n2", Vector3(-395, -585, 2), Vector3(-590, -390, 0), Vector2(-690, -160), "w", "sw", Vector2(-440, 520), "s1", "s2"]),
		&"highway", 22.0, {tunnel = true, lift = 5.0})
	net.path(N.call(["a1", "m1", "b1", "c1", "m3", "d1", "e2"]), &"street", 18.0, {lift = 5.0})
	net.path(N.call(["w", "a2", "m2", "b2", "c2", "m4", "d2", "e"]), &"street", 20.0, {lift = 5.0})
	net.path(N.call(["sw", "a3", "b3", "c3", "m5", "d3", "se"]), &"street", 18.0, {lift = 5.0})
	net.path(N.call(["b0", "c0", "d0", "ne"]), &"street", 16.0)
	net.path(N.call(["a1", "a2", "k4", "a3"]), &"street", 16.0)
	net.path(N.call(["n2", "b0", "b1", "b2", "k5", "b3", "k2", "s1"]), &"street", 18.0)
	net.path(N.call(["n", "c0", "c1", "c2", "k1", "c3", "s2"]), &"street", 18.0)
	net.path(N.call(["d0", "k3", "d1", "d2", "d3"]), &"street", 16.0)
	net.path(N.call(["m1", "m2"]), &"alley", 9.0)
	net.path(N.call(["m3", "m4", "m5"]), &"alley", 9.0)
	net.path(N.call(["k4", "k5"]), &"alley", 9.0)
	# loading roads along the rim
	net.path(N.call(["e2", Vector2(762, -160), Vector2(772, -10), "e"]), &"street", 16.0)
	net.path(N.call(["s2", Vector2(196, 730), Vector2(130, 786), Vector2(-60, 790), Vector2(-196, 756), "s1"]), &"street", 16.0, {lift = 5.0})
	net.path(N.call(["w", Vector2(-782, 130), Vector2(-748, 264), "sw"]), &"street", 16.0)
	net.path(N.call(["n", Vector2(110, -756), Vector2(-120, -768), "n2"]), &"street", 16.0)
	# over the slag, once in each direction
	jump_road(n.k1, [], Vector2(-9, 200), 7.0, 12.0, 45.0, &"alley", {curl = 3.0, far_bank = [8.0, 42.0]})
	jump_road(n.k2, [], Vector2(22, 462), 4.0, 12.0, 45.0)


func places() -> void:
	want(&"pad", [Vector2(110, 860), Vector2(-110, 860), Vector2(860, -90), Vector2(-10, -860), Vector2(-850, 190)])
	want(&"vault", [Vector2(330, 160), Vector2(-330, -90)])
	want(&"garage", [Vector2(-120, 110), Vector2(480, 250)], {kinds = [&"street"]})
	want(&"police", [Vector2(300, -330), Vector2(-500, 250)], {kinds = [&"street"]})
	want(&"truck_depot", [Vector2(-320, 400), Vector2(500, -90), Vector2(60, -520)], {kinds = [&"street"]})
	want(&"jobs", [Vector2(240, 0), Vector2(-280, 260)])
	want(&"hideout", [Vector2(-320, 0), Vector2(296, -60), Vector2(300, 230), Vector2(-330, 200)], {kinds = [&"alley"]})
	want(&"race_start", [Vector2(660, 200), Vector2(-650, 250), Vector2(0, -690), Vector2(0, 620), Vector2(-650, -240)])
	want(&"terminal", [Vector2(240, -430), Vector2(-430, 0), Vector2(420, 180), Vector2(-60, 340), Vector2(90, -180)])
	want(&"stash", [Vector2(-320, -120), Vector2(300, 120), Vector2(-60, 760), Vector2(420, -360), Vector2(-430, 130), Vector2(730, -160), Vector2(-90, -430), Vector2(330, 520)])


# ------------------------------------------------------------------ districts
var foundry := IslandCity.style({kind = &"factory", win = IslandCity.WIN_PLANT, w = [30.0, 54.0], d = [24.0, 40.0], h = [14.0, 26.0], gap = [3.0, 12.0], setback = 3.0, lit = 0.55, neon = 0.35, shop = 0.0, sign = 0.4, fill = 0.55,
	models = [&"factory_a", &"warehouse_b"], tints = [Color(0.24, 0.15, 0.12), Color(0.2, 0.17, 0.16), Color(0.27, 0.19, 0.12)]})
var works := IslandCity.style({kind = &"shed", win = IslandCity.WIN_PLANT, w = [24.0, 40.0], d = [18.0, 30.0], h = [9.0, 17.0], gap = [2.0, 9.0], setback = 2.0, lit = 0.45, neon = 0.1, shop = 0.0, sign = 0.35, fill = 0.5,
	models = [&"warehouse_a", &"warehouse_b", &"factory_a"], tints = [Color(0.25, 0.17, 0.13), Color(0.19, 0.18, 0.19), Color(0.3, 0.2, 0.1)]})
var tenements := IslandCity.style({kind = &"mid", win = IslandCity.WIN_HOME, w = [14.0, 24.0], d = [13.0, 20.0], h = [14.0, 34.0], gap = [0.4, 3.0], lit = 0.55, neon = 0.25, shop = 0.65, sign = 0.6, fill = 0.7,
	models = [&"midrise_c", &"lowrise_a", &"lowrise_b", &"shop_b"], tints = [Color(0.25, 0.16, 0.13), Color(0.2, 0.17, 0.17), Color(0.17, 0.15, 0.15)]})


func district(x: float, z: float) -> Dictionary:
	if canal_distance(x, z) < 40.0 or Vector2(x, z).distance_to(CRUCIBLE) < 95.0 or Vector2(x, z).distance_to(HEAP) < 250.0: return {}
	if x > 215.0 and z > -30.0 and x < 640.0: return tenements
	return foundry if noise.get_noise_2d(x * 1.7 + 400.0, z * 1.7) > 0.02 else works


func ground(x: float, z: float, h: float, _slope: float, d: float) -> Color:
	var heat := 1.0 - smoothstep(14.0, 46.0, canal_distance(x, z))
	var c := Color(0.115, 0.085, 0.075).lerp(Color(0.05, 0.03, 0.03), heat)
	if Vector2(x, z).distance_to(HEAP) < 290.0 and d > 3.0: c = Color(0.085, 0.06, 0.06)
	c.a = 0.35 if d < 25.0 and h > -4.0 else 0.0
	return c


func style_roads(m: RoadMesher) -> void: m.concrete = Color(0.22, 0.185, 0.17)
func vault_name() -> String: return "ASSAY OFFICE"


func landmarks(c: IslandCity, m: RoadMesher) -> void:
	c.lamp_color = Color(1.0, 0.62, 0.28)
	look = {rock_color = Color(0.16, 0.1, 0.09), top_color = Color(0.1, 0.06, 0.05), cliff_color = Color(0.13, 0.08, 0.07), dirt_color = Color(0.14, 0.09, 0.07), asphalt_color = Color(0.056, 0.05, 0.052)}
	_slag(c)
	# the Crucible
	var g := c.ground(CRUCIBLE.x, CRUCIBLE.y); var t := Transform3D(Basis.IDENTITY, Vector3(CRUCIBLE.x, g, CRUCIBLE.y))
	c.block(t, 84.0, 84.0, 26.0, Color(0.2, 0.14, 0.12), IslandCity.WIN_PLANT, 0.6, IslandCity.CROWN, 4.0, &"round")
	c.block(t.translated_local(Vector3.UP * 26.0), 66.0, 66.0, 34.0, Color(0.17, 0.12, 0.11), IslandCity.BLANK, 0.0, IslandCity.CROWN | IslandCity.ALT, 0.0, &"cone")
	m.hard.tube(t.origin + Vector3.UP * 60.0, 21.5, 23.0, 5.0, 24, RoadMesher.glow(Color(1.0, 0.42, 0.08), 0.95))
	c.text("CRUCIBLE No.1", t * Transform3D(Basis(Vector3.UP, PI), Vector3(0, 14, 43.0)), 7.0, Color(1.0, 0.55, 0.12))
	for i in 5:
		var d := Vector3.FORWARD.rotated(Vector3.UP, TAU * (i + 0.5) / 5.0 + 0.4) * 62.0
		if d.z > 45.0: continue
		c.stack(t * d - Vector3.UP * 2.0, 104.0 + 13.0 * (i % 3), 5.2)
		m.hard.beam(t * (d + Vector3.UP * 32.0), t * (d * 0.45 + Vector3.UP * 36.0), 3.4, 3.4, Color(0.24, 0.17, 0.15))
	c.claim({c = CRUCIBLE, right = Vector2.RIGHT, back = Vector2.DOWN, w = 150.0, d = 130.0})
	# silo rows, and pipe bridges over the haul roads
	for row: Array in [[Vector2(-545, 140), Vector2(0, 21)], [Vector2(500, -250), Vector2(19, 9)], [Vector2(-330, 430), Vector2(20, 2)], [Vector2(30, -590), Vector2(-20, 2)]]:
		for i in 5:
			var p: Vector2 = row[0] + row[1] * i; var rc := IslandCity.rect_at(p, Vector2.DOWN, 11.0, 11.0)
			if land.clear_at(p.x, p.y) < 13.0 or not c.is_free(rc, 1.0) or land.inside(p.x, p.y) < 14.0: continue
			var free := true
			for lot in sites.lots: free = free and not IslandSites.overlap(rc, lot, 1.0)
			if free: c.claim(rc); c.prop(&"silo", c.on_ground(p.x, p.y, 0.0, 1.0, 0.4), Color.WHITE, true)
	for at: Vector2 in [Vector2(-212, 200 - 60), Vector2(170, -300), Vector2(420, 190), Vector2(-430, -60)]:
		var hit := net.beside(at)
		if hit.is_empty(): continue
		var rd: RoadNet.Road = hit.road
		for k in 3:
			var s: float = hit.s + (k - 1) * 3.2
			m.hard.beam(rd.point(s, -rd.half() - 16.0, 11.0 + k), rd.point(s, rd.half() + 16.0, 11.0 + k), 1.5, 1.5, Color(0.33, 0.2, 0.12))
		for sgn: float in [-1.0, 1.0]: m.hard.box(Transform3D(Basis.IDENTITY, rd.point(hit.s, sgn * (rd.half() + 1.4), -2.0)), Vector3(1.6, 15.5, 1.6), Color(0.2, 0.16, 0.15))
		m.hard.beam(rd.point(hit.s, -rd.half(), 10.2), rd.point(hit.s, rd.half(), 10.2), 0.3, 0.3, RoadMesher.glow(accent, 0.8))
	c.scatter(&"rock_a", 260, func(x: float, z: float) -> bool: return Vector2(x, z).distance_to(HEAP) < 290.0, [0.6, 2.4], [Color(0.13, 0.09, 0.09), Color(0.1, 0.07, 0.07)])


## The molten surface of the canal, and where it falls off the island.
func _slag(c: IslandCity) -> void:
	var slag := MeshBuf.new(); var prev := -1; var run := 0.0; var end := Vector2.ZERO
	for i in CANAL.size() - 1:
		var a: Vector2 = CANAL[i]; var b: Vector2 = CANAL[i + 1]; var steps := ceili(a.distance_to(b) / 12.0)
		var here := (b - a).normalized(); var before := (a - (CANAL[i - 1] as Vector2)).normalized() if i > 0 else here
		for q in steps:
			var f := float(q) / steps; var p := a.lerp(b, f)
			if land.inside(p.x, p.y) < -4.0: break
			var tan := before.lerp(here, minf(0.5 + f * 1.5, 1.0)).normalized(); var sd := Vector2(-tan.y, tan.x) * 19.0
			var v := slag.vert(Vector3(p.x - sd.x, SLAG_Y, p.y - sd.y), Vector3.UP, Color(1, 1, 1, 0.85), Vector2(-19, run))
			slag.vert(Vector3(p.x + sd.x, SLAG_Y, p.y + sd.y), Vector3.UP, Color(1, 1, 1, 0.85), Vector2(19, run))
			if prev >= 0: slag.quad(v, v + 1, prev + 1, prev)
			prev = v; end = p; run += a.distance_to(b) / steps
			if q % 2 == 0: c.glow(Vector3(p.x, 0, p.y), Color(1.0, 0.36, 0.06), 42.0)
	var last := -1
	for q in 15: # falls, narrows, cools
		var f := q / 14.0; var w := 16.0 * (1.0 - 0.45 * f); var y := SLAG_Y + 0.2 - 460.0 * f; var z := end.y + (3.0 if q == 0 else 9.0 + 46.0 * sqrt(f)); var k := Color(1, 1, 1, 0.98 - 0.75 * f)
		var v := slag.vert(Vector3(end.x - w, y, z), Vector3(0, 0.2, 1), k, Vector2(-w, run + 460.0 * f)); slag.vert(Vector3(end.x + w, y, z), Vector3(0, 0.2, 1), k, Vector2(w, run + 460.0 * f))
		if last >= 0: slag.quad(last, last + 1, v + 1, v); slag.quad(last + 1, last, v, v + 1)
		last = v
	extra[&"slag"] = slag; extra_mat[&"slag"] = &"slag"
