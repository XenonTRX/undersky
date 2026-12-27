class_name PlanVantage
extends IslandPlan
## Old money. Three terraces around a spire, wide boulevards that spiral outward like a shell, an expressway
## around the foot, and the Halo: a bridge that leaves the island altogether and swings back.

const R0 := 142.0
const R1 := 322.0
const R2 := 552.0
const R25 := 708.0
const R3 := 868.0
const TIER := 26.5
const SWIRL := [0.0, 30.0, 56.0, 72.0, 88.0] ## how far a boulevard has turned at each ring, degrees
const SPUR := -1.213 ## direction of the shoulder the expressway tunnels through


func shape() -> void:
	land.mass(Vector2.ZERO, r, -16.0, 560.0, 37, 0.45, func(a: float) -> float: return 1.0 + 0.015 * cos(8.0 * a))


func height(x: float, z: float) -> float:
	var d := sqrt(x * x + z * z); var a := atan2(z, x)
	var petal := sin(a * 8.0 - d * 0.004) * 9.0
	var h := -16.0 + TIER * (1.0 - smoothstep(630.0, 668.0, d + petal)) + TIER * (1.0 - smoothstep(396.0, 432.0, d + petal * 0.7))
	var spur := (1.0 - smoothstep(0.15, 0.24, absf(angle_difference(a, SPUR)))) * smoothstep(745.0, 810.0, d) * (1.0 - smoothstep(930.0, 975.0, d))
	return h + 31.0 * spur + noise.get_noise_2d(x, z) * 1.6


func roads() -> void:
	var ring := func(rad: float, count: int, off: float, h: float) -> Array:
		var out := []
		for i in count: var p := polar(rad, off + 360.0 * i / count); out.append(net.node(p.x, p.y, h))
		return out
	var a0: Array = ring.call(R0, 4, SWIRL[0], 38.0); var a1: Array = ring.call(R1, 16, SWIRL[1], NAN); var a2: Array = ring.call(R2, 16, SWIRL[2], NAN)
	var a25: Array = ring.call(R25, 16, SWIRL[3], NAN); var a3: Array = ring.call(R3, 8, SWIRL[4], -15.0)
	var loop := func(a: Array) -> Array: var o := a.duplicate(); o.append(a[0]); return o
	# the expressway, with the two nodes where the Halo leaves and returns
	var h1 := net.node(polar(R3, 21.0).x, polar(R3, 21.0).y, -14.0); var h2 := net.node(polar(R3, 66.0).x, polar(R3, 66.0).y, -14.0)
	var outer := a3.duplicate(); outer.append(h2); outer.insert(7, h1) # ... 358, 21, 43, 66, back to 88 degrees
	outer.insert(5, v3(polar(R3, rad_to_deg(SPUR)), -15.0)) # hold it down under the spur
	net.path(loop.call(outer), &"highway", 24.0, {tunnel = true})
	net.path(loop.call(a1), &"street", 18.0, {bank = 0.02})
	# the middle ring carries two extra nodes: launch points off the terrace
	var jump_nodes := []; var middle := a2.duplicate()
	for k: int in [12, 4]:
		var deg := SWIRL[2] + 22.5 * (k - 0.5) as float; var p := polar(R2, deg); var id := net.node(p.x, p.y); jump_nodes.append([id, deg]); middle.insert(k, id)
	net.path(loop.call(middle), &"street", 20.0, {bank = 0.02})
	net.path(loop.call(a25), &"street", 14.0, {bank = 0.02})
	net.path(loop.call(a0), &"street", 16.0, {bank = 0.0})
	for i in 8:
		var p: Array = [a1[i * 2], a2[i * 2], a25[i * 2], a3[i]]
		if i % 2 == 0: p.push_front(a0[i / 2])
		net.path(p, &"street", 20.0 if i % 2 == 0 else 16.0, {grade = 0.24, vr = 70.0, r = 70.0})
		net.path([a1[i * 2 + 1], a2[i * 2 + 1], a25[i * 2 + 1]], &"alley", 9.0, {r = 60.0})
	# the Halo
	var q := func(rad: float, deg: float, h: float) -> Vector3: return v3(polar(rad, deg), h)
	net.path([h1, q.call(1010.0, 26.0, -8.0), q.call(1118.0, 36.0, 4.0), q.call(1140.0, 43.5, 8.0), q.call(1118.0, 51.0, 4.0), q.call(1010.0, 61.0, -8.0), h2], &"bridge", 16.0, {line = false})
	for j: Array in jump_nodes: jump_road(j[0], [], polar(R2 + 74.0, j[1] + 6.0), 4.0, 12.0, 105.0)


func places() -> void:
	want(&"pad", [polar(960, -20), polar(960, 215), polar(960, 100), polar(960, 245), polar(960, 160)])
	want(&"vault", [polar(400, 60), polar(470, 200), polar(620, 330)])
	want(&"garage", [polar(700, 20), polar(560, 150), polar(700, 250)], {kinds = [&"street"]})
	want(&"police", [polar(560, 90), polar(320, 280), polar(800, 190)], {kinds = [&"street"]})
	want(&"truck_depot", [polar(780, 340), polar(780, 140)], {kinds = [&"street", &"highway"]})
	want(&"jobs", [polar(560, 300), polar(700, 170)])
	want(&"hideout", [polar(630, 10), polar(630, 120), polar(440, 240), polar(440, 330)], {kinds = [&"alley", &"street"]})
	want(&"race_start", [polar(870, 5), polar(870, 200), polar(560, 45), polar(870, 110), polar(320, 160)])
	want(&"terminal", [polar(142, 45), polar(142, 225), polar(330, 100), polar(330, 250), polar(560, 180), polar(560, 0)])
	want(&"stash", [polar(630, 60), polar(440, 90), polar(700, 100), polar(700, 330), polar(440, 180), polar(630, 215), polar(630, 285), polar(870, 330)])


# ------------------------------------------------------------------ districts
var core_towers := IslandCity.style({kind = &"glass", win = IslandCity.WIN_GLASS, w = [30.0, 44.0], d = [30.0, 42.0], h = [110.0, 250.0], gap = [8.0, 22.0], setback = 7.0, lit = 0.55, neon = 0.4, shop = 0.5, sign = 0.12, fill = 0.35,
	models = [&"tower_c", &"tower_b"], tints = [Color(0.2, 0.26, 0.32), Color(0.28, 0.31, 0.36), Color(0.14, 0.2, 0.27)]})
var offices := IslandCity.style({kind = &"glass", win = IslandCity.WIN_GLASS, w = [24.0, 38.0], d = [22.0, 34.0], h = [42.0, 125.0], gap = [5.0, 16.0], setback = 5.0, lit = 0.5, neon = 0.3, shop = 0.6, sign = 0.2, fill = 0.45,
	models = [&"tower_a", &"tower_c", &"midrise_b"], tints = [Color(0.24, 0.28, 0.33), Color(0.32, 0.33, 0.36), Color(0.17, 0.22, 0.28)]})
var residences := IslandCity.style({kind = &"mid", win = IslandCity.WIN_RIBBON, w = [22.0, 36.0], d = [16.0, 24.0], h = [14.0, 38.0], gap = [5.0, 16.0], setback = 5.0, lit = 0.5, neon = 0.25, shop = 0.35, sign = 0.15, fill = 0.4,
	models = [&"midrise_a", &"midrise_b", &"lowrise_b"], tints = [Color(0.36, 0.37, 0.4), Color(0.28, 0.31, 0.35), Color(0.4, 0.38, 0.38)]})


func _park(x: float, z: float) -> bool: return noise.get_noise_2d(x * 1.4, z * 1.4 + 700.0) > 0.26 and x * x + z * z > 440.0 * 440.0


func district(x: float, z: float) -> Dictionary:
	var d := sqrt(x * x + z * z)
	if d < 215.0 or d > 935.0 or _park(x, z): return {}
	if d < 440.0: return core_towers
	return offices if d < 670.0 else residences


func yaw(x: float, z: float) -> float: return atan2(z, x)


func ground(x: float, z: float, _h: float, slope: float, d: float) -> Color:
	if d > 5.0 and (_park(x, z) or x * x + z * z > 900.0 * 900.0) or slope > 0.1: return Color(0.06, 0.1, 0.085, 0.0)
	return Color(0.17, 0.18, 0.21, 1.0)


func style_roads(m: RoadMesher) -> void: m.concrete = Color(0.33, 0.34, 0.38); m.metal = Color(0.5, 0.52, 0.56)
func vault_name() -> String: return "MERIDIAN TRUST"


func landmarks(c: IslandCity, m: RoadMesher) -> void:
	c.lamp_color = Color(0.78, 0.9, 1.0)
	look = {rock_color = Color(0.17, 0.18, 0.23), top_color = Color(0.07, 0.11, 0.09), cliff_color = Color(0.24, 0.25, 0.29), asphalt_color = Color(0.055, 0.06, 0.072)}
	# the Spire: three blades around a glass core
	var y := c.ground(0, 0); var t := Transform3D(Basis.IDENTITY, Vector3(0, y, 0))
	c.block(t, 92.0, 92.0, 9.0, Color(0.36, 0.38, 0.42), IslandCity.WIN_GLASS, 0.9, IslandCity.CROWN, 3.0, &"round")
	c.block(t.translated_local(Vector3.UP * 9.0), 50.0, 50.0, 120.0, Color(0.2, 0.27, 0.34), IslandCity.WIN_GLASS, 0.7, IslandCity.CROWN, 0.0, &"round")
	c.block(t.translated_local(Vector3.UP * 129.0), 38.0, 38.0, 110.0, Color(0.22, 0.3, 0.38), IslandCity.WIN_GLASS, 0.6, IslandCity.CROWN | IslandCity.ALT, 0.0, &"round")
	c.part(&"cone", t, Vector3.UP * 239.0, Vector3(30, 60, 30), Color(0.4, 0.44, 0.5), IslandCity.WIN_GLASS, 0.9, IslandCity.CROWN)
	c.part(&"cone", t, Vector3.UP * 299.0, Vector3(5, 70, 5), Color(0.6, 0.63, 0.7))
	c.beacon(Vector3(0, y + 372.0, 0), Color(0.6, 0.9, 1.0), 5.0); c.beacon(Vector3(0, y + 300.0, 0), Color(1, 0.25, 0.2), 2.5, 0.5)
	for i in 3:
		var b := Basis(Vector3.UP, TAU * i / 3.0); var prev := t * (b * Vector3(0, 0, 40))
		for q in range(1, 9):
			var f := q / 8.0; var p := t * (b * Vector3(0, 285.0 * f, lerpf(40.0, 9.0, pow(f, 0.7))))
			m.hard.beam(prev, p, 3.0, 9.0 * (1.0 - 0.6 * f), Color(0.42, 0.45, 0.5))
			m.hard.beam(prev + b * Vector3(0, 0, 4.9 * (1.0 - 0.55 * f)), p + b * Vector3(0, 0, 4.6 * (1.0 - 0.6 * f)), 0.6, 0.6, RoadMesher.glow(accent, 0.8))
			prev = p
		c.text("VANTAGE", Transform3D(Basis(Vector3.UP, TAU * (i + 0.5) / 3.0), Vector3(0, y + 98.0, 0)).translated_local(Vector3(0, 0, -26.5)), 9.0, accent)
		c.glow(Vector3(cos(i * 2.1), 0, sin(i * 2.1)) * 40.0, key, 70.0)
	# avenues of trees, denser parks
	for rd in net.roads:
		if rd.kind != &"street" or rd.width < 18.0: continue
		var s := rd.trim_a + 9.0
		while s < rd.length - rd.trim_b - 6.0:
			if rd.mode_at(s) == RoadNet.GROUND:
				for sgn: float in [-1.0, 1.0]:
					var p := rd.point(s, sgn * (rd.half() + 2.2), -0.4)
					if net.clearance(Vector2(p.x, p.z)) < 1.0: continue
					var free := true
					for lot in sites.lots: free = free and not IslandSites.overlap({c = Vector2(p.x, p.z), right = Vector2.RIGHT, back = Vector2.DOWN, w = 1.0, d = 1.0}, lot, 1.0)
					for j in jumps: free = free and not IslandSites.overlap({c = Vector2(p.x, p.z), right = Vector2.RIGHT, back = Vector2.DOWN, w = 1.0, d = 1.0}, j.clear, 1.0)
					if free: c.prop(&"tree_a", Transform3D(Basis(Vector3.UP, s), p).scaled_local(Vector3.ONE * 0.95), Color(0.12, 0.3, 0.26))
			s += 18.0
	c.scatter(&"tree_a", 1500, func(x: float, z: float) -> bool: return _park(x, z) or x * x + z * z > 925.0 * 925.0, [0.8, 1.7], [Color(0.1, 0.28, 0.22), Color(0.14, 0.32, 0.3), Color(0.3, 0.5, 0.55)], true)
	c.beams.append([Transform3D(Basis(Vector3.FORWARD, 0.5).scaled_local(Vector3(60, 900, 60)), Vector3(0, y + 240.0, 0)), Color(0.55, 0.85, 1.0, 0.5), 7.0])
