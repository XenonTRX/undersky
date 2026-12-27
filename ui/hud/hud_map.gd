class_name HudMap
extends HudWidget
## Rotating street map. Coast and roads are one mesh per island that the GPU turns; only the blips are repainted.
## The route is walked down as you drive it and only searched for again when you leave it or the goal moves.

const R := 113.0                  ## px
const NEAR := 170.0               ## m from centre to rim when slow
const FAR := 330.0                ## ... and at 60 m/s
const SPOTS := {&"garage": ["G", UiKit.COLD], &"jobs": ["J", UiKit.GOLD], &"race_start": ["R", UiKit.HOT]}
const CONE := 62.0                ## m of a patrol's view worth warning about
const OFF_ROUTE := 28.0

var route := PackedVector3Array()
var route_len := 0.0
var _goal: Variant = null
var _spin := Node2D.new()
var _geo := MeshInstance2D.new()
var _line := RouteLine.new()
var _top := Blips.new()
var _clip: ShaderMaterial
var _meshes := {}                 ## island id -> ArrayMesh
var _isle: StringName = &""
var _angle := 0.0
var _px := 0.4                    ## px per metre
var _at := Vector3.ZERO
var _heading := 0.0
var _slow := 0.0
var _route_in := 0.0
var _spots: Array = []            ## [pos, letter, color]
var _law: Array = []
var _others: Array = []           ## racers
var _rim := UiKit.COLD


func _ready() -> void:
	_clip = ShaderMaterial.new()
	_clip.shader = preload("res://ui/hud/map_clip.gdshader")
	_clip.set_shader_parameter(&"radius", R - 1.0)
	add_child(_spin)
	_geo.material = _clip
	_line.material = _clip
	_line.map = self
	_spin.add_child(_geo)
	_spin.add_child(_line)
	_top.hud = hud
	_top.map = self
	add_child(_top)


func place_at(mid: Vector2) -> void:
	position = mid
	_clip.set_shader_parameter(&"middle", mid + (get_parent() as Control).position)
	queue_redraw()


func tick(delta: float) -> void:
	var c := hud.car()
	if c == null:
		return
	var xf := c.get_global_transform_interpolated()
	_at = xf.origin
	var f := Vector2(-xf.basis.z.x, -xf.basis.z.z)
	_heading = lerp_angle(_heading, f.angle() + PI * 0.5, 1.0 - exp(-9.0 * delta))
	_px = lerpf(_px, R / lerpf(NEAR, FAR, clampf(c.speed() / 60.0, 0.0, 1.0)), 1.0 - exp(-1.6 * delta))
	_slow -= delta
	if _slow <= 0.0:
		_slow = 0.25
		_look_around(c)
	if _isle != &"":
		var o: Vector3 = Db.ISLANDS[_isle].pos
		_spin.transform = Transform2D(-_heading, Vector2.ONE * _px, 0.0, Vector2.ZERO) * Transform2D(0.0, Vector2(o.x - _at.x, o.z - _at.z))
	_navigate(delta)
	_rim = UiKit.COLD if Heat.state == Heat.State.CLEAR else (UiKit.BAD if Heat.state == Heat.State.PURSUIT else UiKit.GOLD)
	changed([_rim])
	_top.queue_redraw()


## World position -> px from the map's centre.
func to_map(p: Vector3) -> Vector2:
	return Vector2(p.x - _at.x, p.z - _at.z).rotated(-_heading) * _px


func paint() -> void:
	draw_circle(Vector2.ZERO, R + 6.0, Color(UiKit.INK, 0.86))
	draw_circle(Vector2.ZERO, R, Color(0.055, 0.045, 0.115, 0.9))


# ------------------------------------------------------------------ gathering, four times a second
func _look_around(c: Car) -> void:
	var id := Game.world.current_island if Game.world else &""
	if id == &"" or not Game.world.islands.has(id):
		id = Db.island_at(_at, 900.0)
	if id != _isle and id != &"":
		_isle = id
		var isl := Game.world.island(id)
		if not _meshes.has(id): _meshes[id] = build_mesh(isl)
		_geo.mesh = _meshes[id]
		_spots.clear()
		for kind: StringName in SPOTS:
			for t: Transform3D in isl.places(kind): _spots.append([t.origin, SPOTS[kind][0], SPOTS[kind][1]])
		for t: Transform3D in isl.places(&"hideout"): _spots.append([t.origin, "H", UiKit.GOOD])
		route.clear(); _goal = null
	_law.clear(); _others.clear()
	for o: Car in get_tree().get_nodes_in_group(&"cars"):
		if o == c or o.dead or o.global_position.distance_squared_to(_at) > 420.0 * 420.0: continue
		if o.faction == Tuning.FACTION_LAW: _law.append(o)
		elif o.ai_role == &"racer": _others.append(o)


# ------------------------------------------------------------------ GPS
func _wants() -> Variant:
	if hud.racing:
		return Races.state.get("next_pos")
	if own_goal(): # a place the player picked beats the one the job suggests
		return MapMenu.waypoint
	if hud.objective_at == null:
		return null
	var o: Vector3 = Db.ISLANDS[_isle].pos if _isle != &"" else Vector3.ZERO
	var to: Vector3 = hud.objective_at
	if _isle != &"" and Vector2(to.x - o.x, to.z - o.z).length() > float(Db.ISLANDS[_isle].radius) + 250.0: # not on this rock: back to the ship
		return hud.player().ship.global_position if is_instance_valid(hud.player().ship) else null
	return to


## True when the player's own waypoint lies on this island.
func own_goal() -> bool:
	if _isle == &"" or hud.racing or not MapMenu.has_waypoint(): return false
	var off: Vector3 = MapMenu.waypoint - Db.ISLANDS[_isle].pos
	return Vector2(off.x, off.z).length() < float(Db.ISLANDS[_isle].radius) + 250.0


func _navigate(delta: float) -> void:
	_route_in -= delta
	if _route_in > 0.0 or _isle == &"":
		return
	_route_in = 0.2
	var to: Variant = _wants()
	if not to is Vector3:
		_goal = null
		if not route.is_empty(): route.clear(); _line.queue_redraw()
		return
	if _goal == null or (_goal as Vector3).distance_squared_to(to) > 400.0 or _walk() > OFF_ROUTE:
		_goal = to
		route = Game.world.island(_isle).roads.find_path(_at, to)
		_walk()
	route_len = _at.distance_to(route[0]) if not route.is_empty() else 0.0
	for i in route.size() - 1: route_len += route[i].distance_to(route[i + 1])
	_line.queue_redraw()


## Drops what is behind us; returns how far we are from what is left.
func _walk() -> float:
	if route.size() < 2:
		return INF if route.is_empty() else _at.distance_to(route[0])
	var best := INF; var k := 0
	for i in mini(route.size() - 1, 14):
		var p := Geometry3D.get_closest_point_to_segment(_at, route[i], route[i + 1])
		var d := p.distance_to(_at)
		if d < best - 0.5: best = d; k = i
	if k > 0: route = route.slice(k)
	return best


# ------------------------------------------------------------------ geometry
## The island as one mesh in metres around its origin: rock, coast, roads by kind.
static func build_mesh(isl: Island) -> ArrayMesh:
	var v := PackedVector2Array(); var c := PackedColorArray()
	var o := Vector2(isl.global_position.x, isl.global_position.z)
	for line: PackedVector2Array in isl.outlines():
		var idx := Geometry2D.triangulate_polygon(line)
		for i in idx: v.append(line[i] - o); c.append(Color(0.17, 0.12, 0.29))
		for i in line.size(): _stroke(v, c, line[i] - o, line[(i + 1) % line.size()] - o, 5.0, (isl.def.key as Color).lerp(Color.WHITE, 0.1))
	var looks := {&"alley": [6.0, Color(0.36, 0.31, 0.55)], &"dirt": [7.0, Color(0.42, 0.35, 0.50)], &"street": [13.0, Color(0.50, 0.46, 0.76)],
		&"bridge": [15.0, Color(0.62, 0.58, 0.86)], &"highway": [19.0, Color(0.74, 0.72, 0.97)]}
	for kind: StringName in looks: # big roads last, on top
		for e: Dictionary in isl.map_polylines():
			if e.kind != kind and not (kind == &"street" and not looks.has(e.kind)): continue
			var pts: PackedVector3Array = e.points
			for i in pts.size() - 1:
				_stroke(v, c, Vector2(pts[i].x, pts[i].z) - o, Vector2(pts[i + 1].x, pts[i + 1].z) - o, looks[kind][0], looks[kind][1])
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_COLOR] = c
	var m := ArrayMesh.new()
	if not v.is_empty(): m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


static func _stroke(v: PackedVector2Array, c: PackedColorArray, a: Vector2, b: Vector2, w: float, col: Color) -> void:
	var d := (b - a).normalized() * w * 0.5
	if d == Vector2.ZERO: return
	var s := d.orthogonal(); a -= d * 0.6; b += d * 0.6
	v.append_array([a + s, b + s, b - s, a + s, b - s, a - s])
	c.append_array([col, col, col, col, col, col])


class RouteLine extends Node2D:
	var map: HudMap
	func _draw() -> void:
		if map.route.size() < 2 or map._isle == &"":
			return
		var o: Vector3 = Db.ISLANDS[map._isle].pos
		var pts := PackedVector2Array([Vector2(map._at.x - o.x, map._at.z - o.z)])
		for p in map.route: pts.append(Vector2(p.x - o.x, p.z - o.z))
		draw_polyline(pts, Color(UiKit.INK, 0.9), 26.0)
		draw_polyline(pts, UiKit.COLD if map.own_goal() else UiKit.GOLD, 14.0)


class Blips extends HudWidget:
	var map: HudMap

	func paint() -> void:
		var c := hud.car()
		if c == null:
			return
		var hot := Heat.state != Heat.State.CLEAR
		# what the law can see
		for o: Variant in map._law:
			if not HudRadar.alive(o): continue
			var p := map.to_map(o.global_position)
			if p.length() > HudMap.R + 20.0: continue
			var face: float = Vector2(-o.global_basis.z.x, -o.global_basis.z.z).angle() - map._heading
			if hot and p.length() < HudMap.R - 12.0:
				var reach: float = HudMap.CONE * map._px
				var fan := PackedVector2Array([p]); var cols := PackedColorArray([Color(UiKit.BAD, 0.55)])
				for k in 7:
					fan.append((p + Vector2.from_angle(face + lerpf(-0.55, 0.55, k / 6.0)) * reach).limit_length(HudMap.R - 2.0)); cols.append(Color(UiKit.BAD, 0.04))
				draw_polygon(fan, cols)
		for s: Array in map._spots:
			if s[1] == "H" and not hot: continue
			var p := map.to_map(s[0])
			if p.length() < HudMap.R - 12.0 or s[1] == "H":
				_chip(p.limit_length(HudMap.R - 12.0), s[1], s[2])
		var p_ship := hud.player().ship
		if is_instance_valid(p_ship):
			HudInk.badge(self, &"ship", map.to_map(p_ship.global_position).limit_length(HudMap.R - 11.0), 8.0, UiKit.COLD)
		for o: Variant in map._others:
			if HudRadar.alive(o): _arrowhead(o, UiKit.TEXT, 5.5)
		for o: Variant in map._law:
			if HudRadar.alive(o): _arrowhead(o, UiKit.LAW.lerp(Color.WHITE, 0.25) if not hot else UiKit.BAD, 6.5)
		for m: Dictionary in hud.crew:
			if is_instance_valid(m.node): _arrowhead(m.node, (m.color as Color).lerp(Color.WHITE, 0.3), 7.0, true)
		if hud.target() is Car: # what we are after, ringed
			draw_arc(map.to_map(hud.target().global_position).limit_length(HudMap.R - 10.0), 10.0, 0, TAU, 20, UiKit.GOLD, 2.0, true)
		if map.own_goal(): _goal_mark(MapMenu.waypoint, UiKit.COLD)
		var goal: Variant = Races.state.get("next_pos") if hud.racing else hud.objective_at
		if goal is Vector3: _goal_mark(goal, UiKit.GOLD)
		# us, then the rim
		var me := PackedVector2Array([Vector2(0, -11), Vector2(8, 8), Vector2(0, 4), Vector2(-8, 8)])
		draw_colored_polygon(Transform2D(0.0, Vector2(1.45, 1.45), 0.0, Vector2.ZERO) * me, UiKit.INK)
		draw_colored_polygon(me, Color.WHITE)
		draw_arc(Vector2.ZERO, HudMap.R + 2.0, 0, TAU, 72, Color(map._rim, 0.22), 7.0, true)
		draw_arc(Vector2.ZERO, HudMap.R + 2.0, 0, TAU, 72, map._rim, 2.0, true)
		var n := Vector2.UP.rotated(-map._heading) * (HudMap.R + 1.0)
		draw_circle(n, 9.0, UiKit.INK)
		HudInk.text(self, n + Vector2(0, 5), "N", 14, UiKit.TEXT, &"mono", 0, 0)

	func _goal_mark(at: Vector3, c: Color) -> void:
		var p := map.to_map(at)
		var far := p.length() > HudMap.R - 11.0
		p = p.limit_length(HudMap.R - 11.0)
		HudInk.icon(self, &"diamond", p, 13.0, UiKit.INK)
		HudInk.icon(self, &"diamond", p, 9.5, c, 0.0, far)
		if far: draw_colored_polygon([p + p.normalized() * 11.0, p + p.orthogonal().normalized() * 6.0, p - p.orthogonal().normalized() * 6.0], c)

	func _chip(p: Vector2, letter: String, c: Color) -> void:
		draw_circle(p, 10.5, Color(UiKit.INK, 0.95))
		draw_arc(p, 9.0, 0, TAU, 18, c, 1.8, true)
		HudInk.text(self, p + Vector2(0, 5), letter, 14, c.lerp(Color.WHITE, 0.35), &"mono", 0, 0)

	func _arrowhead(o: Node3D, c: Color, r: float, always: bool = false) -> void:
		var p := map.to_map(o.global_position)
		if p.length() > HudMap.R - r:
			if not always: return
			p = p.limit_length(HudMap.R - r)
		var a := Vector2(-o.global_basis.z.x, -o.global_basis.z.z).angle() - map._heading + PI * 0.5
		HudInk.badge(self, &"up", p, r, c, a)
