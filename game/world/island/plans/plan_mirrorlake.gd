class_name PlanMirrorlake
extends IslandPlan
## One mountain, one road. The Thread corkscrews off the summit, zigzags down the lake face and ends at a lake
## a hand deep that you can drift across. The Rimway runs fast around the foot. No guard rails anywhere.

const PEAK := Vector2(-210, -290)
const LAKE := Vector2(300, 470)
const LAKE_R := 296.0
const LAKE_Y := -40.0
const FOOT := -36.0
const THREAD := 1.0 ## marking style that identifies the mountain road


func shape() -> void:
	land.mass(Vector2.ZERO, r, FOOT, 620.0, 41, 1.0, func(a: float) -> float: return 1.0 + 0.02 * sin(2.0 * a))


func height(x: float, z: float) -> float:
	var dx := x - PEAK.x; var dz := z - PEAK.y
	var d := sqrt(dx * dx + dz * dz); var a := atan2(dz, dx)
	var t := minf(d / 640.0, 1.0)
	var h := FOOT + 276.0 * pow(1.0 - t, 1.25)
	# ribs on the far side, a clean face toward the lake
	var back := smoothstep(0.9, 1.9, absf(angle_difference(a, 0.98)))
	h += (sin(a * 7.0 + 0.6) * 0.5 + sin(a * 13.0 + d * 0.01) * 0.25) * 34.0 * back * t * (1.0 - t) * 4.0
	h = minf(h, 196.0 + (h - 196.0) * 0.05)
	h += noise.get_noise_2d(x, z) * 5.0 * smoothstep(80.0, 200.0, d)
	# the spur the Rimway tunnels through, and the gorge it leaps
	h += dome(x, z, -770.0, -390.0, 230.0, 62.0) + dome(x, z, 560.0, -640.0, 260.0, 34.0) + dome(x, z, -560.0, 560.0, 300.0, 24.0)
	if x < -520.0:
		var g := absf((x + 860.0) * 0.18 + (z - 150.0)) * 0.98
		h -= 62.0 * (1.0 - smoothstep(16.0, 46.0, g)) * smoothstep(-520.0, -680.0, x)
	var l := Vector2(x, z).distance_to(LAKE)
	if l < LAKE_R + 70.0: h = lerpf(LAKE_Y - 0.14, h, smoothstep(LAKE_R - 14.0, LAKE_R + 62.0, l))
	return h


## Polar coordinates around the summit.
func _on(deg: float, rad: float) -> Vector2: return PEAK + polar(rad, deg)
func _shore(deg: float, out: float = 46.0) -> Vector2: return LAKE + polar(LAKE_R + out, deg)
func _node(p: Vector2) -> int: return net.node(p.x, p.y)


func roads() -> void:
	var bare := {rail = &"none"}
	# the Rimway
	var rim := []
	for a: Array in [[356, 880], [22, 890], [55, 905], [93, 885], [124, 850], [160, 850], [186, 868], [226, 862], [250, 868], [282, 872], [318, 872]]: rim.append(_node(polar(a[1], a[0])))
	var o := rim.duplicate(); o.append(rim[0])
	net.path(o, &"highway", 18.0, {tunnel = true, smooth = 130.0, lift = 7.0, rail = &"none"})
	# lakeside street, inner shore
	var l1 := _node(_shore(-52)); var l2 := _node(_shore(-84)); var l3 := _node(_shore(-150)); var l4 := _node(_shore(166))
	net.path([rim[1], _shore(-24), l1, l2, _shore(-116), l3, l4, _shore(132), rim[3]], &"street", 15.0, {r = 60.0, rail = &"none"})
	# the Thread: a turn around the summit, one full spiral, then four traverses
	var top := []
	for i in 4: top.append(_node(_on(60.0 + i * 90.0, 46.0)))
	net.path([top[0], top[1], top[2], top[3], top[0]], &"street", 11.0, {r = 34.0, rail = &"none", lamps = 30.0})
	var t1 := _node(_on(40, 236)); var t2 := _node(_on(70, 262)); var t3 := _node(_on(74, 356)); var t4 := _node(_on(46, 368)); var t5 := _node(_on(68, 466)); var t6 := _node(_on(80, 536))
	net.path([top[0], _on(84, 92), _on(130, 112), _on(180, 132), _on(230, 154), _on(280, 178), _on(328, 202), _on(6, 220), t1, t2, _on(102, 282),
		_on(111, 308), _on(104, 336), t3, t4, _on(26, 384), _on(17, 409), _on(25, 436), _on(44, 450), t5, _on(88, 480), _on(101, 492), _on(107, 517), _on(100, 540), t6, _on(62, 545), _on(46, 556), l2],
		&"street", 14.0, {r = 25.0, marks = THREAD, bank = 0.1, bank_r = 34.0, smooth = 95.0, vr = 130.0, grade = 0.2, walk = 1.6, rail = &"none", lamps = 0.0, line = false, blend = 34.0, lift = 14.0})
	# dirt cuts between the traverses
	net.path([t1, _on(54, 296), t3], &"dirt", 9.0, {grade = 0.32})
	net.path([t4, _on(56, 414), t5], &"dirt", 9.0, {grade = 0.32})
	net.path([t6, _on(76, 596), l3], &"dirt", 9.0, {grade = 0.32})
	# the village between the lake and the rim
	var v := [net.node(566, 96), net.node(676, 6), net.node(640, 196), net.node(752, 108), net.node(480, 6), net.node(590, -84)]
	net.path([l1, v[0], v[1], rim[0]], &"street", 14.0, bare)
	net.path([v[0], v[2]], &"street", 12.0, bare); net.path([v[4], v[0]], &"street", 12.0, bare)
	net.path([v[5], v[1], v[3]], &"street", 12.0, bare); net.path([v[2], v[3]], &"street", 12.0, bare)
	net.path([l2, Vector2(410, 70), v[4], v[5], Vector2(680, -190), rim[10]], &"street", 14.0, bare)
	# forest roads back to the western rim
	net.path([l4, Vector2(-170, 420), Vector2(-330, 520), Vector2(-440, 640), rim[4]], &"street", 13.0, {rail = &"none"})
	net.path([l3, Vector2(-190, 330), Vector2(-420, 300), Vector2(-600, 330), rim[5]], &"dirt", 11.0, {r = 40.0})
	# off the third traverse and over the fourth; and a kicker straight onto the lake
	jump_road(t5, [], _on(64, 524), 6.0, 11.0, 120.0)
	jump_road(l4, [], LAKE + polar(LAKE_R - 24.0, 160), 2.5, 10.0, 60.0)


func places() -> void:
	want(&"pad", [polar(980, 10), polar(980, 72), polar(980, 140), polar(980, 262), polar(980, 300), polar(980, 35)])
	var o := {kinds = [&"street", &"highway"], reach = 480.0}
	want(&"garage", [Vector2(620, 150), Vector2(-60, 560)], o)
	want(&"jobs", [Vector2(560, 60), Vector2(700, 120)], o)
	want(&"police", [Vector2(560, -60), polar(860, 145)], o)
	want(&"vault", [Vector2(660, -40), Vector2(470, 80)], o)
	want(&"truck_depot", [polar(830, 330), polar(850, 105)], o)
	want(&"hideout", [polar(860, 240), Vector2(-300, 420), Vector2(-500, 330), polar(860, 178)], {kinds = [&"street", &"highway", &"dirt"], reach = 480.0})
	want(&"race_start", [PEAK + Vector2(40, 60), Vector2(330, 130), polar(880, 40), polar(860, 200), Vector2(-40, 470)], {reach = 480.0})
	want(&"terminal", [PEAK, Vector2(740, 60), polar(880, 290), Vector2(-60, 360), _on(290, 180)], {reach = 480.0, slope = 0.13})
	want(&"stash", [_on(200, 140), _on(100, 300), _on(20, 400), polar(860, 235), Vector2(-400, 600), Vector2(-430, 300), polar(870, 310), Vector2(600, 240)], {reach = 480.0, slope = 0.13})


# ------------------------------------------------------------------ districts
var village := IslandCity.style({kind = &"house", win = IslandCity.WIN_HOME, w = [9.0, 16.0], d = [9.0, 14.0], h = [5.0, 10.0], gap = [1.5, 7.0], setback = 1.5, lit = 0.7, neon = 0.0, shop = 0.55, sign = 0.4, fill = 0.4, roof = Color(0.07, 0.12, 0.12),
	models = [&"lowrise_a", &"shop_a"], tints = [Color(0.33, 0.28, 0.25), Color(0.25, 0.2, 0.18), Color(0.38, 0.35, 0.33)]})
var lodges := IslandCity.style({kind = &"house", win = IslandCity.WIN_HOME, w = [10.0, 16.0], d = [10.0, 14.0], h = [5.0, 8.0], gap = [22.0, 70.0], setback = 5.0, lit = 0.6, neon = 0.0, shop = 0.0, sign = 0.15, fill = 0.0, roof = Color(0.1, 0.07, 0.09),
	models = [&"lowrise_a"], tints = [Color(0.3, 0.22, 0.18), Color(0.24, 0.2, 0.19)]})


func district(x: float, z: float) -> Dictionary:
	var p := Vector2(x, z); var l := p.distance_to(LAKE)
	if l < LAKE_R + 18.0: return {}
	if x > 420.0 and x < 850.0 and z > -170.0 and z < 270.0: return village
	if p.distance_to(PEAK) < 560.0: return {}
	return lodges if l < LAKE_R + 120.0 or p.length() > 760.0 else {}


func ground(x: float, z: float, h: float, slope: float, d: float) -> Color:
	var l := Vector2(x, z).distance_to(LAKE)
	if l < LAKE_R + 26.0: return Color(0.1, 0.1, 0.105, 0.2).lerp(Color(0.05, 0.06, 0.07, 0.6), 1.0 - smoothstep(LAKE_R - 20.0, LAKE_R + 10.0, l))
	var snow := smoothstep(118.0, 170.0, h + noise.get_noise_2d(x * 5.0, z * 5.0) * 26.0) * (1.0 - smoothstep(0.16, 0.3, slope))
	var c := Color(0.055, 0.095, 0.075).lerp(Color(0.09, 0.08, 0.075), smoothstep(40.0, 120.0, h)).lerp(Color(0.46, 0.5, 0.6), snow)
	if d < 4.0: c = c.lerp(Color(0.1, 0.09, 0.085), 0.6)
	c.a = 0.0
	return c


func vault_name() -> String: return "BATHHOUSE BANK"
func strays(b: IslandBuilder) -> void: ring_of_rocks(b, 10, 22.0, 80.0)


func landmarks(c: IslandCity, m: RoadMesher) -> void:
	traffic_lights = false
	c.lamp_color = Color(1.0, 0.7, 0.5)
	look = {rock_color = Color(0.12, 0.15, 0.16), top_color = Color(0.05, 0.09, 0.07), cliff_color = Color(0.15, 0.155, 0.17), dirt_color = Color(0.13, 0.1, 0.085)}
	var w := MeshBuf.new(); var o := w.vert(Vector3(LAKE.x, LAKE_Y, LAKE.y), Vector3.UP)
	for i in 97: var p := LAKE + polar(LAKE_R + 24.0, i * 3.75); w.vert(Vector3(p.x, LAKE_Y, p.y), Vector3.UP)
	for i in 96: w.idx.append(o); w.idx.append(o + 1 + i); w.idx.append(o + 2 + i)
	extra[&"water"] = w; extra_mat[&"water"] = &"water"
	_observatory(c, m)
	_lanterns(c, m)
	# gates over the road: near the top, at the lake, into the village
	var red := Color(0.5, 0.11, 0.13)
	for at: Vector2 in [_on(100, 98), _on(52, 552), Vector2(620, 50)]:
		var hit := net.beside(at)
		if hit.is_empty(): continue
		var rd: RoadNet.Road = hit.road; var f := rd.forward(hit.s); f.y = 0.0; var b := Basis.looking_at(f); var u := rd.half() - 0.5
		for sgn: float in [-1.0, 1.0]: m.hard.box(Transform3D(b, rd.point(hit.s, u * sgn, -0.5)), Vector3(0.8, 9.0, 0.8), red)
		m.hard.box(Transform3D(b, rd.point(hit.s, 0, 8.3)), Vector3(u * 2.0 + 4.5, 0.9, 1.2), red, Vector2.ZERO, true); m.hard.box(Transform3D(b, rd.point(hit.s, 0, 6.7)), Vector3(u * 2.0 + 1.0, 0.6, 0.8), red, Vector2.ZERO, true)
		m.hard.box(Transform3D(b, rd.point(hit.s, 0, 9.2)), Vector3(u * 2.0 + 5.0, 0.25, 1.5), RoadMesher.glow(accent, 0.6), Vector2.ZERO, true)
	var pink := [Color(0.85, 0.42, 0.58), Color(0.95, 0.55, 0.68), Color(0.7, 0.32, 0.5)]; var green := [Color(0.07, 0.17, 0.13), Color(0.09, 0.2, 0.14), Color(0.05, 0.13, 0.12)]
	c.scatter(&"tree_b", 1500, func(x: float, z: float) -> bool: return Vector2(x, z).distance_to(LAKE) > LAKE_R + 32.0 and land.height_at(x, z) < 20.0 and noise.get_noise_2d(x * 2.0, z * 2.0) > -0.12, [0.8, 1.7], pink, true)
	c.scatter(&"tree_a", 3600, func(x: float, z: float) -> bool: return Vector2(x, z).distance_to(LAKE) > LAKE_R + 40.0 and noise.get_noise_2d(x * 2.0 + 90.0, z * 2.0) > -0.05 and land.height_at(x, z) < 150.0, [0.9, 2.1], green, true)
	c.scatter(&"rock_b", 420, func(x: float, z: float) -> bool: return Vector2(x, z).distance_to(PEAK) < 420.0, [0.8, 3.2], [Color(0.17, 0.18, 0.2), Color(0.12, 0.13, 0.15)], true, 5.0)
	for i in 26: # stones and floating lanterns in the mirror
		var p := LAKE + polar(c.rng.randf_range(60.0, LAKE_R - 25.0), c.rng.randf() * 360.0)
		if i % 3 == 0:
			if not IslandSites.overlap(IslandCity.rect_at(p, Vector2.DOWN, 6.0, 6.0), jumps[1].clear, 4.0): c.prop(&"rock_b", c.on_ground(p.x, p.y, i, c.rng.randf_range(0.8, 2.6), 0.4), Color(0.1, 0.12, 0.13), true)
		else: c.beacon(Vector3(p.x, LAKE_Y + 0.7, p.y), Color(1.0, 0.68, 0.42), 0.8); c.glow(Vector3(p.x, 0, p.y), Color(1.0, 0.6, 0.38), 12.0)


func _observatory(c: IslandCity, m: RoadMesher) -> void:
	var t := Transform3D(Basis.IDENTITY, Vector3(PEAK.x, c.ground(PEAK.x, PEAK.y), PEAK.y)); var shell := Color(0.62, 0.65, 0.72)
	c.block(t, 30.0, 30.0, 9.0, Color(0.34, 0.34, 0.38), IslandCity.WIN_RIBBON, 0.8, IslandCity.CROWN, 3.0, &"round")
	m.hard.tube(t.origin + Vector3.UP * 9.0, 12.5, 12.0, 4.0, 24, shell, false)
	for q in 5:
		var a0 := q * PI / 10.0; var a1 := (q + 1) * PI / 10.0
		m.hard.tube(t.origin + Vector3.UP * (13.0 + sin(a0) * 12.0), cos(a0) * 12.0, maxf(cos(a1) * 12.0, 0.1), (sin(a1) - sin(a0)) * 12.0, 24, shell, false)
	m.hard.beam(t * Vector3(0, 15, 0), t * Vector3(9, 29, 9), 3.0, 3.0, Color(0.3, 0.3, 0.34)); m.hard.box(t.translated_local(Vector3(9, 28.4, 9)), Vector3(2, 2, 2), RoadMesher.glow(key, 0.9))
	c.beacon(t * Vector3(0, 27, 0), key, 4.0); c.glow(t.origin, key, 48.0)
	c.beams.append([Transform3D(Basis(Vector3.FORWARD, 0.35).scaled_local(Vector3(30, 700, 30)), t * Vector3(0, 20, 0)), Color(key, 0.5), 5.0])


## Reflector posts and lanterns instead of rails, both sides of the Thread.
func _lanterns(c: IslandCity, m: RoadMesher) -> void:
	var warm := Color(1.0, 0.65, 0.42)
	for rd in net.roads:
		if rd.ghost or rd.opts.get("marks", 0.0) != THREAD: continue
		var s := rd.trim_a + 4.0; var i := 0
		while s < rd.length - rd.trim_b:
			for sgn: float in [-1.0, 1.0]:
				var p := rd.point(s, sgn * (rd.half() - 0.3), 0.1)
				if i % 6 == 0 and sgn > 0.0:
					m.hard.box(Transform3D(Basis.IDENTITY, p), Vector3(0.16, 2.6, 0.16), Color(0.12, 0.1, 0.1)); m.hard.box(Transform3D(Basis.IDENTITY, p + Vector3.UP * 2.3), Vector3(0.5, 0.75, 0.5), RoadMesher.glow(warm, 0.7))
					c.glow(p, warm, 15.0); c.beacon(p + Vector3.UP * 2.6, warm, 1.2)
					c.lamps.append(p + Vector3.UP * 3.0); c.lamp_cols.append(warm)
				else: m.hard.box(Transform3D(Basis.IDENTITY, p), Vector3(0.12, 0.8, 0.12), RoadMesher.glow(accent if sgn > 0.0 else key, 0.5))
			s += 11.0; i += 1
