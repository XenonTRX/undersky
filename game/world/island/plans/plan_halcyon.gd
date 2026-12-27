class_name PlanHalcyon
extends IslandPlan
## Port city. A dense warped grid between a ring expressway that flies over the docks and dives under the old
## town hill, and a quay with the landing pads at the water-less waterfront.

const STEP_X := 150.0
const STEP_Z := 140.0
var g := {} ## Vector2i -> node


func shape() -> void:
	land.mass(Vector2.ZERO, r, 0.0, 520.0, 11, 0.9, func(a: float) -> float: return 1.0 - 0.05 * cos(2.0 * a) + 0.03 * sin(3.0 * a + 1.0))


func height(x: float, z: float) -> float:
	var h := lerpf(0.0, -24.0, smoothstep(430.0, 620.0, z))
	h += dome(x, z, -520.0, -480.0, 340.0, 66.0)
	h += dome(x, z, 420.0, -520.0, 420.0, 16.0)
	h += dome(x, z, 60.0, -60.0, 460.0, 7.0)
	return h + noise.get_noise_2d(x, z) * 3.0


func _warp(ix: float, iz: float) -> Vector2:
	return Vector2(ix * STEP_X + 24.0 * sin(iz * 1.05 + 0.4) + 10.0, iz * STEP_Z + 20.0 * sin(ix * 0.95 + 0.3))


func roads() -> void:
	# the Loop: expressway, elevated along the docks, tunnelled under the hill
	var s0 := net.node(22, 612, 4.0); var e2 := net.node(684, 292, -2.0); var e0 := net.node(752, -6, 0.0); var e1 := net.node(702, -292, 6.0)
	var n2 := net.node(318, -668, 10.0); var n0 := net.node(6, -738, 9.0); var w0 := net.node(-748, 34, -1.0); var w2 := net.node(-690, 306, -3.0)
	net.path([s0, Vector3(385, 545, 3), e2, e0, e1, Vector3(560, -520, 11), n2, n0, Vector3(-300, -700, 7), Vector3(-545, -540, 4), Vector3(-735, -270, 1), w0, w2, Vector3(-370, 552, 2), s0],
		&"highway", 22.0, {tunnel = true})
	# downtown grid, minus the corner the hill takes
	for ix in range(-3, 4):
		for iz in range(-3, 4):
			if ix + iz <= -5: continue
			var p := _warp(ix, iz)
			g[Vector2i(ix, iz)] = net.node(p.x, p.y)
	# half-block nodes where alleys cut through
	var cut := {}
	for a: Array in [[-1.5, [-1, 0, 1, 2]], [0.5, [-3, -2, -1, 0, 1]], [1.5, [0, 1, 2, 3]], [2.5, [-2, -1, 0]], [-2.5, [1, 2, 3]]]:
		for iz: int in a[1]:
			var p := _warp(a[0], iz)
			cut[Vector2(a[0], iz)] = net.node(p.x, p.y)
	var me := {-2: net.node(596, -286), 0: net.node(606, -4), 2: net.node(584, 286)}
	var mw := {0: net.node(-606, 24), 2: net.node(-588, 292)}
	for iz in range(-3, 4):
		var row: Array = []
		if mw.has(iz): row.append_array([w0 if iz == 0 else w2, mw[iz]])
		for h in range(-6, 7):
			var x := h * 0.5
			if h % 2 == 0 and g.has(Vector2i(h / 2, iz)): row.append(g[Vector2i(h / 2, iz)])
			elif cut.has(Vector2(x, iz)): row.append(cut[Vector2(x, iz)])
		if me.has(iz): row.append_array([me[iz], {-2: e1, 0: e0, 2: e2}[iz]])
		net.path(row, &"street", 20.0 if iz == 0 else 14.0)
	for ix in range(-3, 4):
		var col: Array = []
		if ix == 0: col.append(n0)
		elif ix == 2: col.append(n2)
		for iz in range(-3, 4):
			if g.has(Vector2i(ix, iz)): col.append(g[Vector2i(ix, iz)])
		if ix == 0: col.append(s0)
		net.path(col, &"street", 24.0 if ix == 0 else 14.0)
	for a: Array in [[-1.5, -1, 2], [0.5, -3, 1], [1.5, 0, 3], [2.5, -2, 0], [-2.5, 1, 3]]:
		var col: Array = []
		for iz in range(a[1], a[2] + 1): col.append(cut[Vector2(a[0], iz)])
		net.path(col, &"alley", 8.0)
	# arcs between the grid and the Loop
	net.path([g[Vector2i(3, -3)], Vector2(575, -425), me[-2], me[0], me[2], Vector2(532, 372), g[Vector2i(3, 3)]], &"street", 14.0)
	net.path([mw[0], mw[2], Vector2(-530, 372), g[Vector2i(-3, 3)]], &"street", 14.0)
	# the quay runs below the elevated Loop
	var q := [net.node(560, 690), net.node(292, 800), net.node(0, 832), net.node(-292, 802), net.node(-556, 690)]
	net.path([e2, Vector2(800, 400), Vector2(740, 560), q[0], q[1], q[2], q[3], q[4], Vector2(-735, 560), Vector2(-800, 420), w2], &"street", 18.0)
	net.path([g[Vector2i(1, 3)], Vector2(190, 600), q[1]], &"street", 14.0)
	net.path([g[Vector2i(-1, 3)], Vector2(-180, 600), q[3]], &"street", 14.0)
	net.path([q[0], Vector2(470, 632), Vector2(336, 690), q[1]], &"alley", 9.0)
	# two streets that stop at the edge of the upper city: over the Loop, down into the docks
	jump_road(cut[Vector2(1.5, 3)], [], Vector2(266, 541), 7.0, 12.0, 70.0, &"alley", {run_out = 255.0})
	jump_road(cut[Vector2(-2.5, 3)], [], Vector2(-380, 520), 7.0, 12.0, 70.0, &"alley", {run_out = 255.0})
	# east terrace, more pads
	net.path([e0, Vector2(868, -40), Vector2(872, -230), e1], &"street", 16.0)
	# Lantern Hill: up through the old town and back
	var t1 := net.node(-395, -590); var t2 := net.node(-600, -430)
	net.path([g[Vector2i(-1, -3)], Vector2(-215, -560), Vector2(-300, -620), t1, Vector2(-470, -480), t2, Vector2(-660, -300), Vector2(-600, -130), mw[0]], &"street", 13.0, {r = 34.0, grade = 0.2})
	net.path([t1, Vector2(-500, -655), Vector2(-630, -575), t2], &"alley", 9.0)


func places() -> void:
	want(&"pad", [Vector2(150, 900), Vector2(420, 850), Vector2(900, -130), Vector2(-430, 840)])
	want(&"vault", [Vector2(80, 90), Vector2(-250, -170)])
	want(&"garage", [Vector2(-90, 480), Vector2(430, -90), Vector2(640, 150)], {kinds = [&"street"]})
	want(&"police", [Vector2(260, -330), Vector2(-430, 230)], {kinds = [&"street"]})
	want(&"truck_depot", [Vector2(560, 720), Vector2(-560, 720)], {kinds = [&"street"]})
	want(&"jobs", [Vector2(180, 330), Vector2(-330, 60)])
	want(&"hideout", [Vector2(-225, 70), Vector2(75, -210), Vector2(380, 660), Vector2(-560, -590)], {kinds = [&"alley"]})
	want(&"race_start", [Vector2(0, 700), Vector2(760, -290), Vector2(0, -600), Vector2(-740, 200), Vector2(-300, -540)])
	want(&"terminal", [Vector2(150, -90), Vector2(-320, 330), Vector2(450, 260), Vector2(-60, -430), Vector2(600, -130)])
	want(&"stash", [Vector2(230, 80), Vector2(-225, 230), Vector2(-420, -640), Vector2(400, 700), Vector2(-720, 500), Vector2(75, 60), Vector2(560, -440), Vector2(380, -210)])


# ------------------------------------------------------------------ districts
var downtown := IslandCity.style({kind = &"tower", w = [24.0, 38.0], d = [22.0, 34.0], h = [48.0, 150.0], win = IslandCity.WIN_OFFICE, lit = 0.5, neon = 0.5, shop = 0.85, sign = 0.85, fill = 0.75,
	models = [&"tower_a", &"tower_b", &"tower_c", &"midrise_a"]})
var midtown := IslandCity.style({kind = &"mid", w = [16.0, 30.0], d = [15.0, 25.0], h = [15.0, 52.0], lit = 0.45, neon = 0.35, shop = 0.75, sign = 0.7, fill = 0.7,
	models = [&"midrise_a", &"midrise_b", &"midrise_c", &"lowrise_a", &"shop_a"]})
var east_side := IslandCity.style({kind = &"mid", win = IslandCity.WIN_RIBBON, w = [18.0, 36.0], d = [16.0, 26.0], h = [12.0, 34.0], lit = 0.4, neon = 0.3, shop = 0.5, sign = 0.45, fill = 0.6,
	models = [&"midrise_b", &"midrise_c", &"lowrise_b", &"shop_b"], tints = [Color(0.2, 0.17, 0.2), Color(0.16, 0.19, 0.24), Color(0.23, 0.2, 0.19)]})
var old_town := IslandCity.style({kind = &"house", win = IslandCity.WIN_HOME, w = [9.0, 15.0], d = [9.0, 14.0], h = [6.0, 13.0], gap = [0.3, 3.0], lit = 0.6, neon = 0.0, shop = 0.5, sign = 0.4, fill = 0.75,
	models = [&"lowrise_a", &"lowrise_b", &"shop_a"], tints = [Color(0.26, 0.17, 0.15), Color(0.24, 0.2, 0.17), Color(0.17, 0.17, 0.2)]})
var docks := IslandCity.style({kind = &"shed", win = IslandCity.WIN_PLANT, w = [26.0, 44.0], d = [20.0, 30.0], h = [9.0, 15.0], gap = [4.0, 14.0], lit = 0.4, neon = 0.1, shop = 0.0, sign = 0.25, fill = 0.35,
	models = [&"warehouse_a", &"warehouse_b"], tints = [Color(0.16, 0.2, 0.24), Color(0.25, 0.16, 0.14), Color(0.2, 0.2, 0.2)]})


func district(x: float, z: float) -> Dictionary:
	if z > 520.0: return docks
	if Vector2(x + 520.0, z + 480.0).length() < 330.0: return old_town
	var d := Vector2(x - 20.0, z + 20.0).length() + noise.get_noise_2d(x * 2.0, z * 2.0) * 90.0
	if d < 265.0: return downtown
	if d < 520.0: return midtown
	return east_side


func ground(x: float, z: float, h: float, slope: float, d: float) -> Color:
	if Vector2(x + 520.0, z + 480.0).length() < 340.0 and d > 4.0: return Color(0.07, 0.1, 0.075, 0.1)
	if land.inside(x, z) < 40.0 and d > 12.0: return Color(0.1, 0.1, 0.1, 0.0)
	return Color(0.1, 0.1, 0.125, 0.8)


func landmarks(c: IslandCity, _m: RoadMesher) -> void:
	# cranes along the quay, booms out over the void
	for a: float in [62.0, 74.0, 98.0, 116.0]:
		var dir := Vector2.from_angle(deg_to_rad(a)); var p := dir * (land.masses[0].radius(deg_to_rad(a)) - 24.0)
		var rc := IslandCity.rect_at(p, -dir, 26.0, 26.0)
		var free := true
		for lot in sites.lots:
			if IslandSites.overlap(rc, lot, 8.0): free = false
		if not free or net.clearance(p) < 15.0: continue
		c.claim(rc)
		c.prop(&"crane", IslandCity.rect_xform(rc, c.ground(p.x, p.y)))
		c.beacon(IslandCity.rect_xform(rc, c.ground(p.x, p.y)) * Vector3(0, 47, 0), Color(1, 0.2, 0.12), 2.0, 0.5)
		for sx: float in [-9.0, 9.0]: c.boxes.append([IslandCity.rect_xform(rc, c.ground(p.x, p.y)).translated_local(Vector3(sx, 17, 0)), Vector3(2.4, 34, 18)])
