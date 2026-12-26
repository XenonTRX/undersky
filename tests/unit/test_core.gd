extends Node

func test_design_speeds_are_law() -> String:
	if Tuning.SHIP_SPEED != 80.0: return "ship speed must be 80 m/s"
	if Tuning.CRUISE_SPEED != 300.0: return "cruise must be 300 m/s"
	return ""


func test_every_id_reference_resolves() -> Array:
	var bad := []
	var db: Node = get_node("/root/Db")
	for c: Dictionary in db.CLOUDS.values():
		if not db.RELICS.has(c.relic): bad.append("cloud relic " + c.relic)
	for r: Dictionary in db.RELICS.values():
		if not (db.GUNS.has(r.grants) or db.MISSILES.has(r.grants)): bad.append("relic grants " + r.grants)
	return bad


func test_builds_produce_stats() -> Array:
	var bad := []
	var db: Node = get_node("/root/Db")
	for id: StringName in db.SHIPS:
		var s: Dictionary = db.ship_stats(db.default_ship_build(id))
		if s.hull <= 0 or s.float_altitude != 60.0: bad.append(id)
	for id: StringName in db.CARS:
		if db.car_stats(db.default_car_build(id)).top <= 0: bad.append(id)
	return bad


func test_upgrades_help() -> String:
	var db: Node = get_node("/root/Db")
	var b: Dictionary = db.default_car_build(&"stray")
	var before: Dictionary = db.car_stats(b)
	b.upgrades.engine = 3
	return "" if db.car_stats(b).top > before.top else "engine upgrade did nothing"


func test_lead_hits_crossing_target() -> String:
	var combat: Node = get_node("/root/Combat")
	var tp := Vector3(0, 0, -400); var tv := Vector3(80, 0, 0)
	var aim: Vector3 = combat.lead(Vector3.ZERO, Vector3.ZERO, tp, tv, 650.0)
	var t := aim.length() / 650.0
	var miss := (tp + tv * t).distance_to(aim)
	return "" if miss < 0.5 else "missed by %.1f m" % miss


func test_islands_do_not_overlap() -> Array:
	var bad := []
	var db: Node = get_node("/root/Db")
	var ids: Array = db.ISLANDS.keys()
	for i in ids.size():
		for j in range(i + 1, ids.size()):
			var a: Dictionary = db.ISLANDS[ids[i]]; var b: Dictionary = db.ISLANDS[ids[j]]
			var gap: float = a.pos.distance_to(b.pos) - a.radius - b.radius
			if gap < 2000.0: bad.append("%s-%s gap %d" % [ids[i], ids[j], gap])
	return bad


func test_road_graph_paths() -> Array:
	var bad := []
	var g := RoadGraph.new()
	var n: Array = [g.add_node(Vector3.ZERO), g.add_node(Vector3(100, 0, 0)), g.add_node(Vector3(100, 0, 100)), g.add_node(Vector3(0, 0, 100))]
	for i in 4:
		var a := g.nodes[n[i]]; var b := g.nodes[n[(i + 1) % 4]]
		var pts := PackedVector3Array()
		for k in 11: pts.append(a.lerp(b, k / 10.0))
		g.add_edge(n[i], n[(i + 1) % 4], pts)
	var near := g.nearest(Vector3(50, 0, 6))
	if near.is_empty() or absf(near.pos.z) > 0.01: bad.append("nearest")
	var path := g.find_path(Vector3(50, 0, 0), Vector3(50, 0, 100))
	if path[0].distance_to(Vector3(50, 0, 0)) > 0.1 or path[path.size() - 1].distance_to(Vector3(50, 0, 100)) > 0.1: bad.append("path ends")
	for i in path.size() - 1:
		if path[i].distance_to(path[i + 1]) > 15.0: bad.append("path jumps at %d: %s -> %s" % [i, path[i], path[i + 1]])
	return bad
