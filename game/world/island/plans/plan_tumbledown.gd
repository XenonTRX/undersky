class_name PlanTumbledown
extends IslandPlan
## Nine broken rocks tied together with bridges. The Rattler runs around the outside; half the inner spokes have
## collapsed, and the only way across those is fast.

## centre, radius, height
const ROCKS := [[Vector2(0, 0), 262.0, 0.0], [Vector2(60, -590), 196.0, 22.0], [Vector2(505, -350), 184.0, 40.0], [Vector2(668, 110), 176.0, 8.0], [Vector2(440, 545), 206.0, -20.0],
	[Vector2(-70, 672), 172.0, -38.0], [Vector2(-535, 440), 204.0, -16.0], [Vector2(-684, -60), 170.0, 14.0], [Vector2(-440, -490), 188.0, 36.0]]
const TOWN := 150.0


func shape() -> void:
	for i in ROCKS.size():
		var k: Array = ROCKS[i]
		land.mass(k[0], k[1], k[2], k[1] * (1.75 if i == 0 else 1.5), 67 + i * 7, 1.15)


func _rock(x: float, z: float) -> int:
	var best := 0; var bd := 1e9
	for i in ROCKS.size():
		var d: float = (ROCKS[i][0] as Vector2).distance_to(Vector2(x, z)) - ROCKS[i][1]
		if d < bd: bd = d; best = i
	return best


## A spot k metres beyond the centre of rock i, seen from the hub.
func _off(i: int, k: float) -> Vector2: var c: Vector2 = ROCKS[i][0]; return c + c.normalized() * k


func height(x: float, z: float) -> float:
	var i := _rock(x, z); var c: Vector2 = ROCKS[i][0]; var rr: float = ROCKS[i][1]
	var h: float = ROCKS[i][2] + noise.get_noise_2d(x * 1.6, z * 1.6) * 5.0
	if i == 2: var p := _off(2, rr * 0.4); h += dome(x, z, p.x, p.y, 118.0, 36.0) # the hill the Rattler goes through
	elif i > 0: h += dome(x, z, c.x, c.y, rr * 0.42, 9.0)
	return h


func roads() -> void:
	var hub := []; var ring := []; var mids := []; var ins := []; var outs := []
	for i in range(1, 9):
		var c: Vector2 = ROCKS[i][0]; var rr: float = ROCKS[i][1]; var out := c.normalized(); var tan := Vector2(-out.y, out.x); var y: float = ROCKS[i][2]
		var a := c - tan * rr * 0.56 + out * rr * 0.12; var b := c + tan * rr * 0.56 + out * rr * 0.12; var m := c - out * rr * 0.52; var p := out * TOWN
		hub.append(net.node(p.x, p.y, 0.0)); ins.append(net.node(a.x, a.y, y)); outs.append(net.node(b.x, b.y, y)); mids.append(net.node(m.x, m.y, y))
		ring.append_array([ins[-1], v3(_off(i, rr * 0.4), y), outs[-1]])
	ring.append(ring[0])
	net.path(ring, &"bridge", 16.0, {r = 95.0, direct = true, line = true, tunnel = true, gaps = 0.12, bank = 0.06})
	for i in 8: net.path([outs[i], mids[i], ins[i]], &"dirt" if i % 2 else &"street", 12.0, {r = 40.0})
	var h := hub.duplicate(); h.append(hub[0])
	net.path(h, &"street", 14.0, {r = 60.0})
	# market streets across the middle
	var x0 := net.node(-6, 8, 1.0)
	net.path([hub[0], x0, hub[4]], &"street", 14.0); net.path([hub[2], x0, hub[6]], &"street", 12.0)
	for i in 8:
		if i % 2 == 0: net.path([mids[i], hub[i]], &"bridge", 13.0, {direct = true, gaps = 0.15, guard = true}); continue
		# broken: launch from the higher side
		var down := net.nodes[mids[i]].h >= 0.0; var from: int = mids[i] if down else hub[i]; var to: int = hub[i] if down else mids[i]
		var p := net.nodes[from].p; var q := net.nodes[to].p; var d := (q - p).normalized(); var span := p.distance_to(q); var drop := absf(net.nodes[from].h - net.nodes[to].h)
		jump_road(from, [], p + d * (span * 0.5 - 14.0), 4.0, 11.0, 40.0)
		landing_road(to, q - d * (span * 0.5 - 34.0), clampf(drop * 0.35, 0.0, 14.0), 13.0)


func places() -> void:
	var any := {kinds = [&"street", &"dirt", &"bridge", &"alley"], reach = 420.0, slope = 0.12}
	want(&"pad", [_off(1, 150), _off(4, 150), _off(6, 150), _off(7, 130), _off(3, 130), _off(8, 140), _off(5, 130)], {kinds = [&"bridge"], reach = 200.0, slope = 0.05})
	want(&"garage", [Vector2(70, 120), _off(6, -60)], any)
	want(&"jobs", [Vector2(-80, 100), _off(4, -60)], any)
	want(&"vault", [Vector2(-120, -100), _off(2, -60)], any)
	want(&"truck_depot", [_off(4, 40), _off(8, -50)], any)
	want(&"hideout", [Vector2(0, -90), _off(1, -70), _off(5, -60), _off(7, -60)], any)
	want(&"race_start", [_off(3, 60), _off(1, 60), Vector2(150, 40), _off(6, 60), _off(5, 40)], any)
	want(&"terminal", [Vector2(140, -60), _off(3, -50), _off(8, 30), Vector2(-150, 50), _off(4, -90)], any)
	want(&"stash", [_off(2, 20), _off(7, 30), Vector2(20, 160), _off(5, 30), _off(6, -100), Vector2(-60, -90), _off(1, 0), _off(3, 0)], any)


# ------------------------------------------------------------------ districts
var shacks := IslandCity.style({kind = &"house", win = IslandCity.WIN_HOME, w = [8.0, 15.0], d = [8.0, 13.0], h = [4.5, 12.0], gap = [0.6, 5.0], setback = 0.8, lit = 0.6, neon = 0.0, shop = 0.6, sign = 0.7, fill = 0.55, roof = Color(0.16, 0.1, 0.08),
	models = [&"lowrise_a", &"shop_b", &"stilt_house"], tints = [Color(0.24, 0.19, 0.15), Color(0.17, 0.21, 0.19), Color(0.27, 0.17, 0.12)]})
var yards := IslandCity.style({kind = &"shed", win = IslandCity.WIN_PLANT, w = [14.0, 26.0], d = [12.0, 20.0], h = [6.0, 11.0], gap = [6.0, 26.0], setback = 2.0, lit = 0.5, neon = 0.0, shop = 0.0, sign = 0.4, fill = 0.25,
	models = [&"warehouse_a"], tints = [Color(0.25, 0.17, 0.11), Color(0.19, 0.2, 0.17), Color(0.2, 0.17, 0.2)]})


func district(x: float, z: float) -> Dictionary:
	if land.inside(x, z) < 12.0: return {}
	return shacks if _rock(x, z) in [0, 4, 6] else yards


func ground(x: float, z: float, _h: float, _slope: float, d: float) -> Color:
	var g := noise.get_noise_2d(x * 3.0, z * 3.0)
	return Color(0.13, 0.1, 0.075, 0.0).lerp(Color(0.075, 0.1, 0.055, 0.0), smoothstep(-0.05, 0.25, g) * smoothstep(3.0, 14.0, d))


func style_roads(m: RoadMesher) -> void: m.concrete = Color(0.23, 0.18, 0.15); m.metal = Color(0.36, 0.25, 0.18)
func vault_name() -> String: return "ROOK'S CUT"


func strays(b: IslandBuilder) -> void:
	var g := RandomNumberGenerator.new(); g.seed = 671
	for i in 26: # rubble between the rocks and around them
		var a := g.randf() * TAU; var rr := g.randf_range(9.0, 44.0)
		var p := Vector2.from_angle(a) * g.randf_range(330.0, 1080.0); var y := g.randf_range(-190.0, -45.0)
		if land.inside(p.x, p.y) < -rr * 1.4: b.islet(p, y - rr, rr, rr * g.randf_range(1.8, 3.6), 900 + i)


func landmarks(c: IslandCity, m: RoadMesher) -> void:
	traffic_lights = false
	c.lamp_color = Color(0.86, 1.0, 0.55)
	look = {rock_color = Color(0.17, 0.14, 0.11), top_color = Color(0.09, 0.1, 0.05), cliff_color = Color(0.17, 0.13, 0.1), dirt_color = Color(0.17, 0.12, 0.08)}
	_wreck(c, m)
	# shacks on stilts clinging to the rims
	for i in ROCKS.size():
		for q in 9:
			var a := TAU * (q + c.rng.randf() * 0.6) / 9.0; var ms := land.masses[i]; var out := Vector2.from_angle(a); var p := ms.c + out * (ms.radius(a) - 7.0)
			var rc := IslandCity.rect_at(p, out, 9.0, 9.0)
			if net.clearance(p) < 9.0 or not c.is_free(rc, 1.0): continue
			var free := true
			for lot in sites.lots: free = free and not IslandSites.overlap(rc, lot, 26.0 if lot.kind == &"pad" else 2.0)
			for j in jumps: free = free and not IslandSites.overlap(rc, j.clear, 2.0)
			if not free: continue
			c.claim(rc); c.prop(&"stilt_house", IslandCity.rect_xform(rc, c.ground(p.x, p.y) - 0.6), [Color.WHITE, Color(0.8, 0.95, 0.8), Color(1.0, 0.85, 0.75)][q % 3], true)
			c.beacon(Vector3(p.x, c.ground(p.x, p.y) + 6.0, p.y), Color(1.0, 0.75, 0.45), 1.4)
	c.scatter(&"scrap_pile", 620, func(x: float, z: float) -> bool: return _rock(x, z) != 0 or (int(x) + int(z)) % 5 == 0, [0.6, 1.7], [Color.WHITE, Color(1.0, 0.85, 0.7), Color(0.8, 0.95, 0.85)], true, 5.0)
	c.scatter(&"container", 500, func(x: float, z: float) -> bool: return _rock(x, z) in [3, 7, 8, 1], [0.95, 1.0], [Color(0.42, 0.2, 0.1), Color(0.2, 0.3, 0.2), Color(0.35, 0.3, 0.12), Color(0.28, 0.16, 0.36)], true, 5.0)
	c.scatter(&"rock_a", 380, func(_x: float, _z: float) -> bool: return true, [0.5, 1.8], [Color(0.19, 0.15, 0.11), Color(0.14, 0.11, 0.09)], true, 4.0)


## A freighter that came down on the hub and became the town hall.
func _wreck(c: IslandCity, m: RoadMesher) -> void:
	var at := Vector2(-66, 62); var yaw_a := 0.62; var rust := Color(0.3, 0.17, 0.11)
	var t := Transform3D(Basis.from_euler(Vector3(0.1, yaw_a, 0.16)), Vector3(at.x, c.ground(at.x, at.y) + 7.0, at.y))
	for q in 7:
		var z := -40.0 + q * 13.0; var w := 17.0 - absf(q - 3.0) * 1.7
		if q == 4: # broken back: only the ribs are left
			for sgn: float in [-1.0, 1.0]: m.hard.box(t.translated_local(Vector3(sgn * w * 0.5, -9.0, z)), Vector3(0.9, 19.0, 1.4), rust.darkened(0.3))
			continue
		m.hard.box(t.translated_local(Vector3(0, -9.0, z)), Vector3(w, 17.0, 12.0), rust.lerp(Color(0.2, 0.2, 0.22), (q % 3) * 0.3), Vector2.ZERO, true)
		m.hard.box(t.translated_local(Vector3(0, 4.0, z)), Vector3(w + 0.3, 1.1, 9.0), RoadMesher.glow(key if q % 2 else Color(1.0, 0.72, 0.4), 0.35))
	c.claim({c = at, right = Vector2(cos(yaw_a), -sin(yaw_a)), back = Vector2(sin(yaw_a), cos(yaw_a)), w = 26.0, d = 100.0})
	c.text("TUMBLEDOWN", Transform3D(Basis(Vector3.UP, yaw_a + PI * 0.5), Vector3(at.x, c.ground(at.x, at.y) + 17.0, at.y)).translated_local(Vector3(0, 0, -11.0)), 7.0, key)
