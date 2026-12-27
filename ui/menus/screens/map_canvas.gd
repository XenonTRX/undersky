class_name MapCanvas
extends Control
## Draws MapMenu's table. The projection is a tilted orthographic one, so anything at one altitude is an affine
## transform away from its world x,z: roads and coastlines are cached once and drawn through a matrix.

const LIFT := 3.6                        ## altitudes are stretched this much on the sky map, or nobody would see them
var map: MapMenu
var turn := 0.35
var tilt := 0.86                         ## radians from edge-on
var zoom := 0.062                        ## pixels per metre
var centre := Vector3.ZERO
var lift := LIFT
var pan := Vector2.ZERO                  ## screen offset that centres what is drawn, set by _fit()
var _drag := false
var _moved := 0.0
var _t := 0.0
var _coast: Dictionary = {}              ## island -> [Array of outlines, centre-local]
var _roads: Dictionary = {}              ## island -> segments, centre-local
var _hits: Array = []                    ## [screen pos, radius, place]


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	resized.connect(func() -> void: frame(map.streets))


func frame(streets: bool) -> void:
	var r := _room()
	if streets:
		var d: Dictionary = Db.ISLANDS[map.here()]
		centre = d.pos; lift = 1.0; tilt = 1.05
		_fit([[d.pos, float(d.radius)]], Vector2(10, 14))
	else:
		centre = Vector3.ZERO; lift = LIFT; tilt = 0.86
		var all := []
		for i: Dictionary in Db.ISLANDS.values() + Db.CLOUDS.values(): all.append([i.pos, float(i.radius)])
		_fit(all, Vector2(24, 80))        # room for the names above
	queue_redraw()


## Zooms and pans so that every [position, radius] is inside the room, at whatever turn and tilt we have.
func _fit(what: Array, margin: Vector2) -> void:
	var room := _room().grow_individual(-margin.x, -margin.y, -margin.x, -10)
	zoom = 1.0; pan = Vector2.ZERO
	var o := _room().get_center()
	var box := Rect2()
	for i in what.size():
		var e := Vector2(what[i][1], float(what[i][1]) * sin(tilt))
		var b := Rect2(at(what[i][0]) - o - e, e * 2.0)
		box = b if i == 0 else box.merge(b)
	zoom = minf(room.size.x / box.size.x, room.size.y / box.size.y)
	pan = room.get_center() - o - box.get_center() * zoom


## The part of the screen the list does not cover.
func _room() -> Rect2: return Rect2(470, 70, maxf(size.x - 510, 100), maxf(size.y - 142, 100))


func at(p: Vector3) -> Vector2:
	var q := Vector2(p.x - centre.x, p.z - centre.z).rotated(turn) * zoom
	return _room().get_center() + pan + Vector2(q.x, q.y * sin(tilt) - (p.y - centre.y) * lift * zoom * cos(tilt))


## Where a click lands on the plane at altitude y.
func ground(s: Vector2, y: float) -> Vector3:
	var q := s - _room().get_center() - pan
	q.y = (q.y + (y - centre.y) * lift * zoom * cos(tilt)) / sin(tilt)
	q = (q / zoom).rotated(-turn)
	return Vector3(q.x + centre.x, y, q.y + centre.z)


func _plane(p: Vector3) -> Transform2D:
	var x := Vector2(1, 0).rotated(turn) * zoom; var z := Vector2(0, 1).rotated(turn) * zoom
	return Transform2D(Vector2(x.x, x.y * sin(tilt)), Vector2(z.x, z.y * sin(tilt)), at(p))


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton:
		match e.button_index:
			MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT:
				if e.pressed: _moved = 0.0
				elif _drag and _moved < 6.0 and e.button_index == MOUSE_BUTTON_LEFT: _click(e.position)
				_drag = e.pressed
			MOUSE_BUTTON_WHEEL_UP: _zoom_at(1.12)
			MOUSE_BUTTON_WHEEL_DOWN: _zoom_at(1.0 / 1.12)
		accept_event()
	elif e is InputEventMouseMotion:
		if _drag:
			_moved += e.relative.length()
			if e.button_mask & MOUSE_BUTTON_MASK_RIGHT:
				centre += ground(Vector2.ZERO, centre.y) - ground(e.relative, centre.y)
			else:
				turn += e.relative.x * 0.004
				tilt = clampf(tilt + e.relative.y * 0.003, 0.35, 1.45)
			accept_event()
		else:
			for h: Array in _hits:
				if e.position.distance_to(h[0]) < h[1]: map.picked = h[2]


func _zoom_at(k: float) -> void: zoom = clampf(zoom * k, 0.03, 1.6)


func _click(p: Vector2) -> void:
	var best: Array = []
	for h: Array in _hits:
		if p.distance_to(h[0]) < h[1] and (best.is_empty() or p.distance_to(h[0]) < p.distance_to(best[0])): best = h
	if not best.is_empty():
		map.choose(best[2])
		return
	# Open sky: head for the spot at the height your own shard floats at.
	var y: float = centre.y if map.streets else float(Db.ship_stats(Profile.ship_build()).float_altitude)
	var spot := ground(p, y)
	if map.streets:
		var n: Dictionary = Game.world.island(map.here()).roads.nearest(spot, 200.0)
		if n.is_empty(): return
		spot = n.pos
	map.choose({name = "Marked spot", pos = spot, kind = &"spot", id = &"spot"})


# ------------------------------------------------------------------ drawing
func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.022, 0.014, 0.045))
	_hits.clear()
	if map.streets: _draw_streets()
	else: _draw_sky()
	_draw_travellers()
	_draw_goals()


func _ring(p: Vector3, r: float, c: Color, w: float = 1.0, from: float = 0.0, to: float = TAU) -> void:
	var pts := PackedVector2Array()
	for i in 65: pts.append(at(p + Vector3(cos(lerpf(from, to, i / 64.0)) * r, 0, sin(lerpf(from, to, i / 64.0)) * r)))
	draw_polyline(pts, c, w, true)


func _disc(p: Vector3, r: float, c: Color) -> void:
	var pts := PackedVector2Array()
	for i in 48: pts.append(at(p + Vector3(cos(TAU * i / 48.0) * r, 0, sin(TAU * i / 48.0) * r)))
	draw_colored_polygon(pts, c)


func _draw_sky() -> void:
	for i in range(1, 6): _ring(Vector3.ZERO, i * 2000.0, Color(0.55, 0.42, 1.0, 0.13 if i % 2 else 0.20), 1.0)
	for a in 8:
		var d := Vector3(cos(TAU * a / 8.0), 0, sin(TAU * a / 8.0))
		draw_line(at(d * 600.0), at(d * 10000.0), Color(0.55, 0.42, 1.0, 0.07), 1.0, true)
	for i in SkyLanes.LANES.size():
		var e := SkyLanes.ends(i)
		draw_dashed_line(at(e[0]), at(e[1]), Color(UiKit.COLD, 0.30), 1.5, 9.0, true, true)
	var order: Array = []
	for id: StringName in Db.ISLANDS: order.append([id, true, at(Db.ISLANDS[id].pos).y])
	for id: StringName in Db.CLOUDS: order.append([id, false, at(Db.CLOUDS[id].pos).y])
	order.sort_custom(func(a: Array, b: Array) -> bool: return a[2] < b[2])
	for o: Array in order:
		if o[1]: _draw_island(o[0])
		else: _draw_cloud(o[0])


func _draw_island(id: StringName) -> void:
	var d: Dictionary = Db.ISLANDS[id]
	var p: Vector3 = d.pos
	var key: Color = d.key
	var hot := StringName(map.picked.get("id", &"")) == id
	var top := at(p); var foot := at(Vector3(p.x, 0, p.z))
	# the stem: how far this island is from the trade-lane plane
	_ring(Vector3(p.x, 0, p.z), float(d.radius), Color(key, 0.28), 1.0)
	draw_line(top, foot, Color(key, 0.7), 1.5, true)
	for m in range(100, int(absf(p.y)) + 1, 100):
		var y := at(Vector3(p.x, m * signf(p.y), p.z)).y
		draw_line(Vector2(top.x - 5, y), Vector2(top.x + 5, y), Color(key, 0.7), 1.0)
	_cache(id)
	var xf := _plane(p)
	var under := Vector2(0, float(d.radius) * 1.05 * zoom * cos(tilt) + 6.0)
	for c: PackedVector2Array in _coast[id]:
		var rim := xf * c
		# rock hanging below: the outline narrowing to a point
		for k in 5:
			var u := (5 - k) / 5.0
			var mid := Vector2.ZERO
			for q in rim: mid += q
			mid /= rim.size()
			var slice := PackedVector2Array()
			for q in rim: slice.append(mid + (q - mid) * (1.0 - u * u * 0.85) + under * u)
			draw_colored_polygon(slice, key.darkened(0.86).lerp(Color(0.09, 0.05, 0.14), 0.5).lightened(0.02 * k))
		draw_colored_polygon(rim, key.darkened(0.78) if not hot else key.darkened(0.60))
	draw_set_transform_matrix(xf)
	if (_roads[id] as PackedVector2Array).size() > 1: draw_multiline(_roads[id], Color(d.accent, 0.62 if hot else 0.36), 1.1 / zoom)
	draw_set_transform_matrix(Transform2D.IDENTITY)
	for c: PackedVector2Array in _coast[id]:
		var rim := xf * c
		rim.append(rim[0])
		draw_polyline(rim, Color(key, 0.22), 6.0 if hot else 3.5, true)
		draw_polyline(rim, key.lerp(Color.WHITE, 0.4 if hot else 0.0), 2.0 if hot else 1.4, true)
	var place := {name = d.name, pos = p, kind = &"island", id = id}
	_hits.append([top, maxf(float(d.radius) * zoom, 26.0), place])
	_label(top + Vector2(0, -float(d.radius) * zoom * sin(tilt) - 20.0), String(d.name), MapMenu.metres(p.y), key, hot, int(d.police))


func _draw_cloud(id: StringName) -> void:
	var d: Dictionary = Db.CLOUDS[id]
	var hot := StringName(map.picked.get("id", &"")) == id
	var c: Color = d.color
	var p := at(d.pos)
	draw_line(p, at(Vector3(d.pos.x, 0, d.pos.z)), Color(c, 0.4), 1.0, true)
	_ring(Vector3(d.pos.x, 0, d.pos.z), d.radius, Color(c, 0.18), 1.0)
	var rng := RandomNumberGenerator.new(); rng.seed = hash(id)
	var r: float = float(d.radius) * zoom
	for i in 13:
		var a := rng.randf() * TAU; var k := sqrt(rng.randf()) * 0.72
		var q := p + Vector2(cos(a) * k * r * 1.15, sin(a) * k * r * 0.62) + Vector2(sin(_t * 0.4 + i) * 1.5, 0)
		draw_circle(q, r * rng.randf_range(0.26, 0.46), Color(c.darkened(rng.randf_range(0.1, 0.55)), 0.26 if not hot else 0.36), true, -1.0, true)
	_hits.append([p, maxf(r, 24.0), {name = d.name, pos = d.pos, kind = &"cloud", id = id}])
	if d.relic not in Profile.data.relics:
		var s := 6.0 + sin(_t * 3.0) * 1.2
		draw_colored_polygon(PackedVector2Array([p + Vector2(0, -s), p + Vector2(s, 0), p + Vector2(0, s), p + Vector2(-s, 0)]), c.lerp(Color.WHITE, 0.75))
	_label(p + Vector2(0, -r * 0.75 - 14.0), String(d.name), MapMenu.HAZARD[d.hazard] if hot else "", c.lerp(Color.WHITE, 0.25), hot)


func _label(p: Vector2, text: String, sub: String, c: Color, hot: bool, police: int = 0) -> void:
	var w := MenuKit.text_width(text.to_upper(), 18, &"title")
	if hot: MenuKit.slab(self, Rect2(p.x - w * 0.5 - 20, p.y - 38, w + 40, 27), Color(c, 0.9))
	MenuKit.text(self, Vector2(p.x - w * 0.5, p.y - 18), text.to_upper(), 18, UiKit.INK if hot else UiKit.TEXT, &"title")
	var sw := MenuKit.text_width(sub, 16, &"mono") if sub != "" else 0.0
	var full := sw + (police * 9.0 + 8.0 if police > 0 else 0.0)
	if sub != "": MenuKit.text(self, Vector2(p.x - full * 0.5, p.y + 4), sub, 16, c.lerp(Color.WHITE, 0.35), &"mono")
	for i in police: MenuKit.slab(self, Rect2(p.x - full * 0.5 + sw + 8.0 + i * 9.0, p.y - 8, 9, 12), UiKit.LAW)


func _cache(id: StringName) -> void:
	if _coast.has(id): return
	var d: Dictionary = Db.ISLANDS[id]
	var o := Vector2(d.pos.x, d.pos.z)
	var coast: Array = []; var roads := PackedVector2Array()
	var isl: Island = Game.world.island(id) if Game.world else null
	if isl:
		for line in isl.outlines():
			var c := PackedVector2Array()
			for i in range(0, line.size(), maxi(line.size() / 72, 1)): c.append(line[i] - o)
			coast.append(c)
		for r: Dictionary in isl.map_polylines():
			var pts: PackedVector3Array = r.points
			var last := pts[0]
			for i in range(1, pts.size()):
				if i % 3 == 0 or i == pts.size() - 1:
					roads.append(Vector2(last.x, last.z) - o); roads.append(Vector2(pts[i].x, pts[i].z) - o)
					last = pts[i]
	else:
		var c := PackedVector2Array()
		for i in 48: c.append(Vector2.from_angle(TAU * i / 48.0) * float(d.radius) * (0.9 + 0.1 * sin(i * 0.8 + int(d.seed))))
		coast.append(c)
	_coast[id] = coast; _roads[id] = roads


func _draw_streets() -> void:
	var id := map.here()
	var d: Dictionary = Db.ISLANDS[id]
	var isl := Game.world.island(id)
	_cache(id)
	for i in range(1, 5): _ring(d.pos + Vector3(0, -60, 0), float(d.radius) * (0.7 + i * 0.35), Color(d.key, 0.16 - i * 0.03), 1.0)
	for a in 24:
		var out := Vector3(cos(TAU * a / 24.0), 0, sin(TAU * a / 24.0)) * float(d.radius)
		draw_line(at(d.pos + out * 1.12), at(d.pos + out * (1.22 if a % 6 else 1.34)), Color(d.key, 0.35), 1.0, true)
	var xf := _plane(d.pos)
	for c: PackedVector2Array in _coast[id]:
		var rim := xf * c
		var low := PackedVector2Array()
		for q in rim: low.append(q + Vector2(0, 26))
		draw_colored_polygon(low, Color(0.05, 0.03, 0.085))
		draw_colored_polygon(rim, (d.key as Color).darkened(0.86))
		rim.append(rim[0])
		draw_polyline(rim, Color(d.key, 0.20), 7.0, true)
		draw_polyline(rim, Color(d.key, 0.9), 1.8, true)
	var lines: Array = []
	for r: Dictionary in isl.map_polylines():
		var pts := PackedVector2Array()
		for p: Vector3 in r.points: pts.append(at(p))
		lines.append([pts, maxf(float(r.width) * zoom, 2.0), r.kind])
	for l: Array in lines: draw_polyline(l[0], Color(0.02, 0.012, 0.04), l[1] + 4.0, true)
	for l: Array in lines:
		var c := Color(0.36, 0.31, 0.52)
		if l[2] == &"highway": c = (d.accent as Color).lerp(Color(0.5, 0.45, 0.65), 0.35)
		elif l[2] in [&"alley", &"dirt"]: c = Color(0.27, 0.23, 0.38)
		draw_polyline(l[0], c, l[1], true)
	for p: Dictionary in map.nearest_places():
		var hot: bool = map.picked.get("id", &"") == p.id
		var c := Color(MapMenu.PLACES[p.kind][1])
		for s: Vector3 in p.spots:
			var q := at(s)
			var r := 9.0 if hot else 6.5
			if hot: draw_circle(q, 15.0 + sin(_t * 5.0) * 2.0, Color(c, 0.25), true, -1.0, true)
			MenuKit.slab(self, Rect2(q.x - r - 3, q.y - r - 2, r * 2 + 6, r * 2 + 4), Color(0.02, 0.012, 0.04))
			MenuKit.slab(self, Rect2(q.x - r, q.y - r, r * 2, r * 2), c)
			_hits.append([q, 15.0, {name = p.name, pos = s, kind = p.kind, id = p.id}])
			if hot and s == p.spots[0]: MenuKit.text(self, q + Vector2(16, -10), p.name, 18, UiKit.TEXT, &"title")


func _draw_travellers() -> void:
	if Game.world == null: return
	var seen := {}
	for e: Node3D in Entities.all_of(&"car") + Entities.all_of(&"ship"):
		var peer := int(e.get("owner_peer")) if e.get("owner_peer") != null else 0
		if peer == 0 or not Net.roster.has(peer): continue
		var mine := peer == Net.my_id()
		if seen.has(peer) or (mine and e != Game.vehicle()): continue
		seen[peer] = true
		var c: Color = UiKit.TEXT if mine else Net.roster[peer].get("color", UiKit.COLD)
		var p := at(e.global_position)
		var ahead := at(e.global_position - e.global_basis.z * 50.0) - p
		var dir := ahead.normalized() if ahead.length() > 0.01 else Vector2.UP
		var side := dir.orthogonal()
		if not map.streets: draw_line(p, at(Vector3(e.global_position.x, 0, e.global_position.z)), Color(c, 0.5), 1.0, true)
		if mine: draw_circle(p, 13.0 + 9.0 * fmod(_t, 1.6), Color(c, 0.45 * (1.0 - fmod(_t, 1.6) / 1.6)), false, 2.0, true)
		draw_colored_polygon(PackedVector2Array([p + dir * 13.0, p - dir * 9.0 + side * 8.0, p - dir * 4.0, p - dir * 9.0 - side * 8.0]), c)
		MenuKit.text(self, p + Vector2(14, 22), "You" if mine else Net.callsign(peer), 17, c, &"title")


func _draw_goals() -> void:
	var goal: Variant = Missions.objective.get("pos")
	var from := at(map.me())
	if goal is Vector3:
		var q := at(goal)
		draw_dashed_line(from, q, Color(UiKit.GOLD, 0.45), 1.5, 8.0)
		var s := 11.0 + sin(_t * 4.0) * 2.0
		draw_polyline(PackedVector2Array([q + Vector2(0, -s), q + Vector2(s, 0), q + Vector2(0, s), q + Vector2(-s, 0), q + Vector2(0, -s)]), UiKit.GOLD, 3.0, true)
	if MapMenu.has_waypoint():
		var q := at(MapMenu.waypoint)
		draw_dashed_line(from, q, Color(UiKit.HOT, 0.6), 2.0, 10.0)
		draw_line(q, q + Vector2(0, -34), UiKit.HOT, 2.5, true)
		draw_colored_polygon(PackedVector2Array([q + Vector2(1, -34), q + Vector2(25, -28), q + Vector2(1, -18)]), UiKit.HOT)
		draw_circle(q, 4.0, UiKit.HOT, true, -1.0, true)
