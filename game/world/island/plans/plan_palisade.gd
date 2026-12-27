class_name PlanPalisade
extends IslandPlan
## The Constabulary's fortress: three walls on an octagonal rock. The Kingsway cuts straight through the middle in
## a trench and under the Keep; everything else goes around in long straights with gates.

const PERIM := 622.0
const MID := 478.0
const INNER := 292.0
const KEEP := 118.0
const BREACH := 62.0 ## how far off the axis the jump streets leave the inner ring


## Distance from the centre in octagonal rings (flat sides face the axes and diagonals).
static func oct(x: float, z: float) -> float:
	var ax := absf(x); var az := absf(z)
	return maxf(maxf(ax, az), (ax + az) * 0.70711)


## Corner k sits at 22.5 + 45k degrees, side k faces 45k degrees: 0 E, 1 SE, 2 S, 3 SW, 4 W, 5 NW, 6 N, 7 NE.
static func corner(ap: float, k: float) -> Vector2: return polar(ap / cos(PI / 8.0), 22.5 + 45.0 * k)
static func side(ap: float, k: float) -> Vector2: return polar(ap, 45.0 * k)
static func polar3(rad: float, deg: float) -> Vector3: var p := polar(rad, deg); return Vector3(p.x, 0, p.y)


func shape() -> void:
	land.mass(Vector2.ZERO, r, 0.0, 460.0, 53, 0.16, func(a: float) -> float: return 0.945 * cos(PI / 8.0) / cos(fposmod(a + PI / 8.0, PI / 4.0) - PI / 8.0))


func height(x: float, z: float) -> float:
	var o := oct(x, z)
	return 12.0 * (1.0 - smoothstep(392.0, 408.0, o)) + 24.0 * (1.0 - smoothstep(172.0, 190.0, o)) - 5.0 * smoothstep(660.0, 700.0, o)


## The two points where a ring road leaves one straight and joins the next.
static func _bend(ap: float, k: int, cut: float) -> Array:
	var c := corner(ap, k); return [c.move_toward(side(ap, k), cut), c.move_toward(side(ap, k + 1.0), cut)]


func roads() -> void:
	var N := func(p: Vector2, h: float) -> int: return net.node(p.x, p.y, h)
	var pe := []; var mi := []; var inn := {}
	for k in 8:
		pe.append(N.call(side(PERIM, k), 0.0)); mi.append(N.call(side(MID, k), 0.0))
		if k % 4 != 2: inn[k] = N.call(side(INNER, k), 12.0)
	var b_east: int = N.call(Vector2(INNER, BREACH), 12.0); var b_west: int = N.call(Vector2(-INNER, -BREACH), 12.0)
	var outer := []; var middle := []; var inner := []
	for k in 8:
		outer.append(pe[k]); outer.append_array(_bend(PERIM, k, 95.0)); middle.append(mi[k]); middle.append_array(_bend(MID, k, 42.0))
		inner.append(inn[k] if inn.has(k) else v3(side(INNER, k), 12.0))
		if k == 0: inner.append(b_east)
		elif k == 4: inner.append(b_west)
		inner.append_array(_bend(INNER, k, 34.0))
	outer.append(outer[0]); middle.append(middle[0]); inner.append(inner[0])
	net.path(outer, &"highway", 24.0, {rail = &"none"})
	net.path(middle, &"street", 14.0, {r = 70.0})
	# the Kingsway
	net.path([pe[6], mi[6], Vector3(0, -400, 1), Vector3(0, -200, 1), Vector3(0, 0, 1), Vector3(0, 200, 1), Vector3(0, 400, 1), mi[2], pe[2]], &"highway", 24.0, {tunnel = true, direct = true, gantry = false})
	net.path(inner, &"street", 16.0, {r = 60.0, over = true})
	for k: int in inn: net.path([pe[k], mi[k], inn[k]], &"street", 18.0 if k % 4 == 0 else 14.0)
	# up to the Keep and around it
	var ks := []
	for k in 4: ks.append(N.call(polar(KEEP, 45.0 + 90.0 * k), 36.0))
	for k: int in ks: net.nodes[k].rails = true
	net.path([ks[0], ks[1], ks[2], ks[3], ks[0]], &"street", 14.0, {r = 60.0, gaps = 0.0, fence = -1.0}) # nobody runs wide, over the bank and out through the breaches for the ramps
	for u: Array in [[7, -45.0, 0], [3, 135.0, 2]]:
		var a: float = u[1]
		net.path([inn[u[0]], v3(polar(262, a + 17), 14.5), v3(polar(236, a + 45), 22.0), v3(polar(214, a + 74), 29.0), v3(polar(176, a + 98), 35.5), ks[u[2]]], &"street", 13.0, {r = 54.0, lift = 6.0, line = false, gaps = 0.0, guard = true})
	# through breaches in the inner wall, down onto the outer bailey
	jump_road(b_east, [], Vector2(410, BREACH), 3.0, 12.0, 60.0); jump_road(b_west, [], Vector2(-410, -BREACH), 3.0, 12.0, 60.0)


func places() -> void:
	want(&"pad", [Vector2(740, 130), Vector2(-740, 130), Vector2(530, 530), Vector2(-530, -530), Vector2(130, 740), Vector2(-130, -740)])
	want(&"vault", [Vector2(0, -60), Vector2(60, 60)], {kinds = [&"street"], reach = 260.0})
	want(&"police", [Vector2(400, -60), Vector2(-400, 60), Vector2(60, 540)], {kinds = [&"street"]})
	want(&"garage", [Vector2(420, 330), Vector2(-430, -330)], {kinds = [&"street"]})
	want(&"truck_depot", [Vector2(540, -200), Vector2(-540, 200)], {kinds = [&"street", &"highway"]})
	want(&"jobs", [Vector2(-540, -120), Vector2(200, 540)])
	want(&"hideout", [Vector2(300, 440), Vector2(-300, -440), Vector2(-440, 300), Vector2(440, -300)])
	want(&"race_start", [Vector2(560, 300), Vector2(-560, -300), Vector2(60, 580), Vector2(-60, -580), Vector2(-560, 260)])
	want(&"terminal", [Vector2(290, -100), Vector2(-290, 100), Vector2(180, 250), Vector2(-180, -250), Vector2(120, 0), Vector2(-120, 20)])
	want(&"stash", [Vector2(470, 160), Vector2(-470, -160), Vector2(480, -180), Vector2(-480, 180), Vector2(160, 480), Vector2(-160, -480), Vector2(330, 330), Vector2(-330, -330)])


# ------------------------------------------------------------------ districts
var barracks := IslandCity.style({kind = &"fort", win = IslandCity.WIN_SLIT, w = [20.0, 40.0], d = [14.0, 22.0], h = [9.0, 20.0], gap = [4.0, 12.0], setback = 3.0, lit = 0.6, neon = 0.35, shop = 0.0, sign = 0.12, fill = 0.4,
	models = [&"warehouse_b", &"midrise_c"], tints = [Color(0.19, 0.21, 0.27), Color(0.23, 0.24, 0.28), Color(0.16, 0.18, 0.24)]})
var command := IslandCity.style({kind = &"fort", win = IslandCity.WIN_RIBBON, w = [22.0, 34.0], d = [18.0, 26.0], h = [16.0, 34.0], gap = [6.0, 14.0], setback = 4.0, lit = 0.6, neon = 0.6, shop = 0.0, sign = 0.1, fill = 0.35,
	models = [&"midrise_b", &"midrise_a"], tints = [Color(0.2, 0.23, 0.3), Color(0.25, 0.27, 0.33)]})


func district(x: float, z: float) -> Dictionary:
	var o := oct(x, z)
	if o > 655.0 or absf(o - 395.0) < 26.0 or o < 200.0 or absf(x) < 34.0: return {}
	return barracks if o > 420.0 else command


func ground(x: float, z: float, _h: float, _slope: float, _d: float) -> Color:
	return Color(0.1, 0.105, 0.13, 0.7) if oct(x, z) < 700.0 else Color(0.09, 0.09, 0.1, 0.0)


func style_roads(m: RoadMesher) -> void: m.concrete = Color(0.2, 0.215, 0.27)
func vault_name() -> String: return "EVIDENCE"
func strays(b: IslandBuilder) -> void: ring_of_rocks(b, 8, 16.0, 44.0)


func landmarks(c: IslandCity, m: RoadMesher) -> void:
	c.lamp_color = Color(0.72, 0.82, 1.0)
	look = {rock_color = Color(0.12, 0.13, 0.18), top_color = Color(0.08, 0.08, 0.1), cliff_color = Color(0.15, 0.16, 0.2), asphalt_color = Color(0.05, 0.053, 0.066)}
	_wall(c, 700.0, 19.0); _wall(c, 397.0, 17.0); _wall(c, 181.0, 13.0)
	# the Keep
	var t := Transform3D(Basis(Vector3.UP, PI / 8.0), Vector3(0, 36, 0)); var steel := Color(0.17, 0.2, 0.28)
	c.block(t, 96.0, 96.0, 30.0, steel, IslandCity.WIN_SLIT, 0.7, IslandCity.CROWN, 3.0, &"cut")
	c.block(t.translated_local(Vector3.UP * 30.0), 70.0, 70.0, 46.0, steel.lightened(0.04), IslandCity.WIN_SLIT, 0.7, IslandCity.CROWN | IslandCity.EDGE, 0.0, &"cut")
	c.block(t.translated_local(Vector3.UP * 76.0), 42.0, 42.0, 40.0, steel.lightened(0.08), IslandCity.WIN_RIBBON, 0.9, IslandCity.CROWN | IslandCity.ALT, 0.0, &"cut")
	for k in 4:
		var q := t * Transform3D(Basis.IDENTITY, polar3(50.0, 45.0 + 90.0 * k)); c.block(q, 17.0, 17.0, 62.0, steel.darkened(0.1), IslandCity.WIN_SLIT, 0.5, IslandCity.CROWN | IslandCity.ALT, 3.0, &"cut")
		c.beacon(q.origin + Vector3.UP * 64.0, accent, 2.4, 0.5)
	c.part(&"cone", t, Vector3.UP * 116.0, Vector3(6, 34, 6), steel)
	# the Keystone, hanging in the air above the crown
	var stone := RoadMesher.glow(key.lightened(0.3), 0.9)
	m.hard.tube(Vector3(0, 196, 0), 0.4, 9.0, 13.0, 6, stone, false, false); m.hard.tube(Vector3(0, 209, 0), 9.0, 0.4, 24.0, 6, stone, false, false); c.beacon(Vector3(0, 210, 0), key, 14.0)
	for k in 6: # searchlights on the outer wall
		var p := polar(690, 60.0 * k)
		c.beams.append([Transform3D(Basis(Vector3.UP, TAU * k / 6.0) * Basis(Vector3.FORWARD, 1.02).scaled_local(Vector3(70, 850, 70)), Vector3(p.x, 30, p.y)), Color(0.55, 0.68, 1.0, 0.55), 11.0 * (1.0 if k % 2 else -1.0)])
	for p: Vector2 in [Vector2(-560, 130), Vector2(560, -130), Vector2(150, -545), Vector2(-240, 330), Vector2(240, -330)]:
		var rc := IslandCity.rect_at(p, Vector2.DOWN, 18.0, 18.0); var free := land.clear_at(p.x, p.y) > 12.0 and c.is_free(rc, 1.0)
		for lot in sites.lots: free = free and not IslandSites.overlap(rc, lot, 2.0)
		if free: c.claim(rc); c.prop(&"radar_dish", c.on_ground(p.x, p.y, c.rng.randf() * TAU), Color.WHITE, true)


## Octagonal curtain wall from the fortress kit. Opens wherever a road, a lot or a jump comes through: towers flank
## the gap, and roads narrow enough get a gatehouse overhead.
func _wall(c: IslandCity, ap: float, h: float) -> void:
	const CELL := 6.0
	for k in 8:
		var a := corner(ap, k - 1.0); var b := corner(ap, k); var n := roundi(a.distance_to(b) / CELL)
		var dir := (b - a).normalized(); var out := side(1.0, k); var foot := side(ap - 14.0, k); var y0 := height(foot.x, foot.y); var from := 0
		_tower(c, a, out, y0, h)
		for i in n + 1:
			var p := a.lerp(b, (i + 0.5) / n); var rc := {c = p, right = dir, back = out, w = CELL, d = 9.0}
			var open := i == n or net.clearance(p) < 5.0
			for lot in sites.lots: open = open or IslandSites.overlap(rc, lot, 1.0)
			for j in jumps: open = open or IslandSites.overlap(rc, j.clear, 1.0)
			if not open: continue
			var run := (i - from) * CELL
			if run > 13.0:
				var m := maxi(roundi(run / 24.0), 1)
				for q in m:
					var at := a.lerp(b, (from + (i - from) * (q + 0.5) / m) / n)
					var t := IslandCity.rect_xform({c = at, back = -out}, minf(land.height_at(at.x, at.y), y0) - 0.6)
					c.prop(&"fortress_wall", t.scaled_local(Vector3(run / m / 24.0, (y0 + h - t.origin.y) / 17.6, 0.9)), Color.WHITE, true)
					c.claim({c = at, right = dir, back = out, w = run / m, d = 10.0})
				if from > 0: _tower(c, a.lerp(b, (from + 0.6) / n), out, y0, h)
				if i < n: _tower(c, a.lerp(b, (i - 0.6) / n), out, y0, h)
			from = i + 1
	for r in net.roads:
		if r.ghost: continue
		for i in range(1, r.pts.size()):
			if (oct(r.pts[i].x, r.pts[i].y) < ap) == (oct(r.pts[i - 1].x, r.pts[i - 1].y) < ap): continue
			if r.mode[i] != RoadNet.GROUND or i * r.step < r.trim_a + 3.0 or i * r.step > r.length - r.trim_b - 3.0: continue
			var s := (i - 0.5) * r.step; var k := (r.half() + 0.5) / 11.2; var f := r.forward(s); f.y = 0.0
			var t := Transform3D(Basis.looking_at(f), r.point(s, 0.0, -0.2)).scaled_local(Vector3(k, 1.15, 1.3))
			c.prop(&"tunnel_arch", t, Color(0.2, 0.22, 0.3))
			for x: float in [-12.7, 12.7]: c.boxes.append([Transform3D(t.basis.orthonormalized(), t * Vector3(x, 5.0, 0)), Vector3(2.4 * k, 11.0, 10.0)])


func _tower(c: IslandCity, p: Vector2, out: Vector2, y0: float, h: float) -> void:
	var rc := {c = p, right = Vector2(-out.y, out.x), back = out, w = 14.0, d = 14.0}
	if net.clearance(p) < 9.5: return
	for lot in sites.lots:
		if IslandSites.overlap(rc, lot, 0.5): return
	for j in jumps:
		if IslandSites.overlap(rc, j.clear, 0.0): return
	c.claim(rc)
	var y := minf(land.height_at(p.x, p.y), y0) - 0.8; var t := IslandCity.rect_xform({c = p, back = -out}, y)
	c.prop(&"fortress_tower", t.scaled_local(Vector3(0.8, (y0 + h + 8.0 - y) / 30.0, 0.8)), Color.WHITE, true)
	c.beacon(t.origin + Vector3.UP * (y0 + h + 14.0 - y), accent, 1.7, 0.4)
