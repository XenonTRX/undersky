extends Node
## Every island is connected, smooth to drive, free of overlaps and complete, and comes out the same twice.
## Geometry is checked with rays against the real collision, not against the numbers it was made from.

const KINDS: Array[StringName] = [&"garage", &"jobs", &"race_start", &"hideout", &"vault", &"terminal", &"stash", &"truck_depot", &"jump"]
const LEAST := {&"terminal": 4, &"race_start": 4, &"stash": 6, &"hideout": 3}
const CAR := 1.0      ## metres above the road at which a car body would hit things
const LAUNCH := 58.0  ## m/s, a quick car with some nitro

var _islands: Array[Island] = []
var _plans := {}
var _prints := {}


func _raise() -> void:
	if not _islands.is_empty(): return
	IslandBuilder.prepare(Db.ISLANDS.keys())
	for id: StringName in Db.ISLANDS:
		var b := IslandBuilder.take(id)
		var isl := Island.new()
		add_child(isl)
		isl.raise(b)
		_islands.append(isl); _plans[id] = b.plan; _prints[id] = b.fingerprint()
	await get_tree().physics_frame
	await get_tree().physics_frame


func _exit_tree() -> void: _islands.clear()


## First few problems, so one mistake does not print a thousand lines.
func _few(id: StringName, bad: Array, most: int = 4) -> Array:
	var out := bad.slice(0, most).map(func(b: Variant) -> String: return "%s: %s" % [id, b])
	if bad.size() > most: out.append("%s: and %d more" % [id, bad.size() - most])
	return out


func _ray(isl: Island, a: Vector3, b: Vector3) -> Dictionary: # island space
	var o := isl.position
	return get_viewport().world_3d.direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a + o, b + o, Tuning.LAYER_WORLD))


func test_layout() -> Array:
	await _raise()
	var out := []
	for isl in _islands:
		var p: IslandPlan = _plans[isl.id]
		out.append_array(_few(isl.id, Array(p.net.problems) + Array(p.sites.missing)))
	return out


func test_graph() -> Array:
	await _raise()
	var out := []
	for isl in _islands:
		var g := isl.roads; var bad := []; var pairs := {}
		var seen := {0: true}; var todo := [0]
		while not todo.is_empty():
			for e: int in g.node_edges[todo.pop_back()]:
				for n: int in [g.edges[e].a, g.edges[e].b]:
					if not seen.has(n): seen[n] = true; todo.append(n)
		if seen.size() != g.nodes.size(): bad.append("%d of %d junctions reachable" % [seen.size(), g.nodes.size()])
		for n in g.nodes.size():
			if (g.node_edges[n] as Array).size() < 2: bad.append("dead end at %v" % (g.nodes[n] - isl.position).round())
		for e in g.edges:
			var k := Vector2i(mini(e.a, e.b), maxi(e.a, e.b))
			if e.a == e.b or pairs.has(k): bad.append("edge %d doubles another or loops" % e.id)
			pairs[k] = true
			if e.points[0].distance_to(g.nodes[e.a]) > 0.5 or e.points[-1].distance_to(g.nodes[e.b]) > 0.5: bad.append("edge %d does not meet its junctions" % e.id)
			for i in e.points.size() - 1:
				var d := e.points[i].distance_to(e.points[i + 1])
				if d < 7.5 or d > 12.5: bad.append("edge %d has points %.1f m apart" % [e.id, d]); break
		out.append_array(_few(isl.id, bad))
	return out


func test_curves_and_grades() -> Array:
	await _raise()
	var out := []
	for isl in _islands:
		var bad := []
		for r in (_plans[isl.id] as IslandPlan).net.roads:
			var K: Dictionary = RoadNet.KINDS[r.kind]
			var tight: float = minf(r.opts.get("r", K.r), K.r); var steep: float = r.opts.get("grade", K.grade)
			var s := r.trim_a + 10.0; var worst := 0.0; var slope := 0.0; var at := Vector2.ZERO
			while s < r.length - r.trim_b - 10.0:
				var turn := absf((r.at(s) - r.at(s - 10.0)).angle_to(r.at(s + 10.0) - r.at(s))) / 10.0
				if turn > worst: worst = turn; at = r.at(s)
				slope = maxf(slope, absf(r.height_at(s + 5.0) - r.height_at(s - 5.0)) / 10.0)
				s += 5.0
			if worst * tight > 1.2: bad.append("%s %d bends to %.0f m radius near %v, its class allows %.0f" % [r.kind, r.id, 1.0 / worst, at.round(), tight])
			if slope > steep * 1.25 and not r.ghost: bad.append("%s %d climbs %.0f%%, its class allows %.0f%%" % [r.kind, r.id, slope * 100.0, steep * 100.0])
		out.append_array(_few(isl.id, bad))
	return out


## Does the road carry straight on through its junction? If not, the outer lanes swing off its line there.
func _straight(nd: RoadNet.RNode, id: int) -> bool:
	for me: Array in nd.arms:
		if me[0] != id: continue
		for o: Array in nd.arms:
			if o != me and absf(angle_difference(me[2], o[2])) > 2.7: return true
	return false


## Wheels' view: three tracks along every road, a ray every 2 m, right through the junctions at both ends.
func test_surface_is_smooth() -> Array:
	await _raise()
	var out := []
	for isl in _islands:
		var bad := []
		var net: RoadNet = (_plans[isl.id] as IslandPlan).net
		for r in net.roads:
			for lane: float in [-0.36, 0.0, 0.36]:
				var u := r.width * lane + 0.017; var last := NAN; var before := NAN
				var s := 1.0 if lane == 0.0 or _straight(net.nodes[r.a], r.id) else r.trim_a + 0.5
				var end := r.length - (0.5 if lane == 0.0 or _straight(net.nodes[r.b], r.id) else r.trim_b + 0.5)
				# rays are 2 m apart and mesh vertices one step: the most the class's vertical radius bends between them
				var kink_max := 2.0 * r.step / float(r.opts.get("vr", RoadNet.KINDS[r.kind].vr)) * 1.15 + 0.04 # the rest is the outer lanes rolling into a bank
				while s < end:
					var p := r.point(s, u)
					var hit := _ray(isl, p + Vector3.UP * 2.5, p - Vector3.UP * 4.0)
					if hit.is_empty():
						bad.append("hole in %s %d at %v" % [r.kind, r.id, p.round()]); break
					var h: float = hit.position.y - isl.position.y
					if s > r.trim_a and s < r.length - r.trim_b and absf(h - p.y) > 0.12: bad.append("%s %d is %.2f m off its line at %v" % [r.kind, r.id, h - p.y, p.round()]); break
					if not is_nan(before) and absf(h - 2.0 * last + before) > kink_max:
						bad.append("%.2f m bump in %s %d at %v" % [h - 2.0 * last + before, r.kind, r.id, p.round()]); break
					before = last; last = h; s += 2.0
		for e in isl.roads.edges:
			for q in e.points:
				var off := Vector3(0.013, 2.0, 0.017) # not exactly through a mesh corner
				var hit := _ray(isl, q - isl.position + off, q - isl.position + off - Vector3.UP * 4.0)
				if hit.is_empty() or absf(hit.position.y - q.y) > 0.3: bad.append("graph point %v is not on the road, %s" % [(q - isl.position).round(), "hole" if hit.is_empty() else "%.2f m off" % (hit.position.y - q.y)]); break
		out.append_array(_few(isl.id, bad, 8))
	return out


## Nothing stands on a carriageway: rays along five lines at bumper and lorry height.
func test_roads_are_clear() -> Array:
	await _raise()
	var out := []
	for isl in _islands:
		var bad := []
		for r in (_plans[isl.id] as IslandPlan).net.roads:
			for lane: float in [-0.46, -0.25, 0.0, 0.25, 0.46]:
				for up: float in [CAR, 4.0]:
					var s := 1.0
					while s < r.length - 6.0:
						var hit := _ray(isl, r.point(s, r.width * lane, up), r.point(s + 5.0, r.width * lane, up))
						if not hit.is_empty():
							bad.append("%s in the way on %s %d at %v" % [(hit.collider as Node).name, r.kind, r.id, (hit.position - isl.position).round()]); break
						s += 5.0
		out.append_array(_few(isl.id, bad, 8))
	return out


func test_places() -> Array:
	await _raise()
	var out := []
	for isl in _islands:
		var bad := []; var need := KINDS.duplicate()
		if int(isl.def.police) > 0: need.append(&"police")
		elif isl.poi.has(&"police"): bad.append("has a police station it should not")
		for kind in need:
			var a := isl.places(kind)
			if a.size() < int(LEAST.get(kind, 2)): bad.append("only %d %s" % [a.size(), kind])
			for t: Transform3D in a:
				var p := t.origin - isl.position; var name_at := "%s at %v" % [kind, p.round()]
				var g := _ray(isl, p + Vector3.UP * 2.5, p - Vector3.UP * 3.0)
				if g.is_empty() or absf(g.position.y - t.origin.y) > 0.5: bad.append(name_at + " is not on the ground"); continue
				if kind == &"jump": continue
				var road := isl.roads.nearest(t.origin, 60.0)
				if road.is_empty(): bad.append(name_at + " is far from any road"); continue
				var to: Vector3 = road.pos - t.origin; to.y = 0.0
				if to.normalized().dot(-t.basis.z) < 0.7: bad.append(name_at + " does not face its road")
				var wall := _ray(isl, p + Vector3.UP * 1.1, road.pos - isl.position + Vector3.UP * 1.1)
				if not wall.is_empty(): bad.append("%s is cut off from the road by %s" % [name_at, (wall.collider as Node).name])
		out.append_array(_few(isl.id, bad, 8))
	return out


func test_pads() -> Array:
	await _raise()
	var out := []
	for isl in _islands:
		var bad := []
		if isl.pads.size() < 4: bad.append("only %d pads" % isl.pads.size())
		for pad in isl.pads:
			var t := pad.transform; var n := "pad %d" % pad.index
			for x: float in [-13.0, 0.0, 13.0]: # a ship coming straight in over the edge, and straight up
				for a: Array in [[Vector3(x, 5, -260), Vector3(x, 5, 12)], [Vector3(x, 60, -260), Vector3(x, 5, -10)], [Vector3(x, 180, 0), Vector3(x, 3, 0)]]:
					var hit := _ray(isl, t * a[0], t * a[1])
					if not hit.is_empty(): bad.append("%s approach blocked by %s at %v" % [n, (hit.collider as Node).name, (hit.position - isl.position).round()]); break
			for q: Vector3 in [Vector3.ZERO, Vector3(10, 0, 10), Vector3(-10, 0, -14)]:
				var g := _ray(isl, t * (q + Vector3.UP * 2.0), t * (q - Vector3.UP * 2.0))
				if g.is_empty() or absf(g.position.y - isl.position.y - (t * q).y) > 0.35: bad.append(n + " is not level"); break
			var car := pad.car_spawn(); var road := isl.roads.nearest(car.origin, 80.0)
			if road.is_empty(): bad.append(n + " has no road behind it"); continue
			var wall := _ray(isl, car.origin - isl.position, road.pos - isl.position + Vector3.UP * CAR)
			if not wall.is_empty(): bad.append("%s: a car rolling out hits %s" % [n, (wall.collider as Node).name])
			if (road.pos - car.origin).normalized().dot(-car.basis.z) < 0.6: bad.append(n + ": the road is not ahead of a car rolling out")
		out.append_array(_few(isl.id, bad))
	return out


## Roads that cross without meeting leave room for a lorry between them.
func test_crossings() -> Array:
	await _raise()
	var out := []
	for isl in _islands:
		var net: RoadNet = (_plans[isl.id] as IslandPlan).net; var bad := []; var cells := {}
		for r in net.roads:
			for i in r.pts.size():
				var c := Vector2i((r.pts[i] / 20.0).floor())
				if not cells.has(c): cells[c] = []
				cells[c].append([r, i])
		for r in net.roads:
			for i in range(0, r.pts.size(), 2):
				var c := Vector2i((r.pts[i] / 20.0).floor()); var stop := false
				for x in 3:
					for z in 3:
						for q: Array in cells.get(c + Vector2i(x - 1, z - 1), []):
							var o: RoadNet.Road = q[0]
							if o.id <= r.id or o.a in [r.a, r.b] or o.b in [r.a, r.b]: continue
							if o.pts[q[1]].distance_to(r.pts[i]) > (o.width + r.width) * 0.45: continue
							if absf(o.h[q[1]] - r.h[i]) < 6.3 and not stop: stop = true; bad.append("%s %d and %s %d are %.1f m apart at %v" % [r.kind, r.id, o.kind, o.id, absf(o.h[q[1]] - r.h[i]), r.pts[i].round()])
				if stop: break
		out.append_array(_few(isl.id, bad))
	return out


## Fly each jump as a point: it has to come down on something flat enough to drive away from.
func test_jumps_land() -> Array:
	await _raise()
	var out := []
	for isl in _islands:
		var bad := []
		for j: Dictionary in (_plans[isl.id] as IslandPlan).jumps:
			for speed: float in [LAUNCH, LAUNCH * 0.86]:
				var p: Vector3 = j.lip + Vector3.UP * 0.6; var v: Vector3 = j.dir * speed; var start := p; var hit := {}
				for i in 200:
					var q := p + v / 40.0
					hit = _ray(isl, p, q)
					if not hit.is_empty(): break
					p = q; v.y -= Tuning.CAR_GRAVITY / 40.0
				if hit.is_empty(): bad.append("jump at %v at %.0f m/s falls off the island" % [start.round(), speed])
				elif (hit.normal as Vector3).y < 0.8: bad.append("jump at %v at %.0f m/s hits %s after %.0f m, at %v" % [start.round(), speed, (hit.collider as Node).name, hit.position.distance_to(start + isl.position), (hit.position - isl.position).round()])
		out.append_array(_few(isl.id, bad))
	return out


## Built once on worker threads in _raise(); built again here, alone. Every bit has to match, or co-op peers part ways.
func test_deterministic() -> Array:
	await _raise()
	var bad := []
	for id: StringName in [&"mirrorlake", &"tumbledown", &"vantage"]:
		var b := IslandBuilder.new(id)
		b.compute()
		if b.fingerprint() != _prints[id]: bad.append("%s differs between two builds" % id)
	return bad


func test_map_data() -> Array:
	await _raise()
	var bad := []
	for isl in _islands:
		if isl.map_polylines().size() != isl.roads.edges.size(): bad.append("%s map lacks roads" % isl.id)
		var line := isl.outline(); var c := Vector2(isl.position.x, isl.position.z)
		if line.size() < 24 or not Geometry2D.is_point_in_polygon(c, line): bad.append("%s has no usable outline" % isl.id)
	return bad


## Police, traffic and racers measure bends along these, so a repeated point would hide a corner from them.
func test_paths_have_no_repeated_points() -> Array:
	await _raise()
	var out := []
	var rng := RandomNumberGenerator.new(); rng.seed = 11
	for isl in _islands:
		for n in 30:
			var a: Vector3 = isl.roads.random_point(rng).pos; var b: Vector3 = isl.roads.random_point(rng).pos
			var path := isl.roads.find_path(a, b)
			if path[0].distance_to(a) > 2.0 or path[-1].distance_to(b) > 2.0: out.append("%s: a path misses its ends" % isl.id)
			for i in path.size() - 1:
				if path[i].distance_to(path[i + 1]) < 1.49 and path.size() > 2 and i < path.size() - 2:
					out.append("%s: repeated point at %s" % [isl.id, path[i]]); break
	return out.slice(0, 6)
