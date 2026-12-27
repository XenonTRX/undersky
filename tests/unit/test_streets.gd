extends Node
## Road navigation, the road driver's line, roadblock layouts, chatter wording and the heat state machine, without a world.

func _grid() -> RoadGraph: # 3x3 blocks of 120 m
	var g := RoadGraph.new()
	for z in 3:
		for x in 3: g.add_node(Vector3(x * 120.0, 0, z * 120.0))
	for z in 3:
		for x in 3:
			for d: Vector2i in [Vector2i(1, 0), Vector2i(0, 1)]:
				if x + d.x > 2 or z + d.y > 2: continue
				var a := z * 3 + x; var b := (z + d.y) * 3 + x + d.x
				var pts := PackedVector3Array()
				for k in 13: pts.append(g.nodes[a].lerp(g.nodes[b], k / 12.0))
				g.add_edge(a, b, pts, 14.0)
	return g


func test_lanes_keep_right() -> String:
	var n := RoadNav.new(_grid())
	var here := n.locate(Vector3(60, 0, 1), Vector3.RIGHT)
	var p := n.at(here.hop, here.s, n.lane_offset(here.hop))
	if p.z < 3.0: return "eastbound lane should be on the south side, got z %.1f" % p.z
	var back := n.locate(Vector3(60, 0, 1), Vector3.LEFT)
	if back.hop != int(here.hop) ^ 1: return "the way back is not hop ^ 1"
	return "" if n.at(back.hop, back.s, n.lane_offset(back.hop)).z < -3.0 else "westbound lane should be on the north side"


func test_routes_are_shortest_and_connected() -> Array:
	var bad := []
	var n := RoadNav.new(_grid())
	var r := n.route(n.locate(Vector3(30, 0, 0), Vector3.RIGHT), n.locate(Vector3(240, 0, 200), Vector3.BACK))
	if absf(r.length - 410.0) > 3.0: bad.append("length %.0f, wanted 410" % r.length)
	for i in r.hops.size() - 1:
		if n.end_node(r.hops[i]) != n.start_node(r.hops[i + 1]): bad.append("hop %d does not lead into the next" % i)
	var turn := n.route(n.locate(Vector3(60, 0, 0), Vector3.RIGHT), n.locate(Vector3(20, 0, 0), Vector3.RIGHT))
	if turn.hops.size() != 1 or turn.hops[0] != n.locate(Vector3(60, 0, 0), Vector3.LEFT).hop: bad.append("should turn round for something just behind")
	return bad


func test_roadblocks_always_leave_a_way_through() -> Array:
	var bad := []
	var rng := RandomNumberGenerator.new(); rng.seed = 4
	for i in 400:
		var lane := rng.randf_range(6.0, 12.0); var half := lane + rng.randf_range(1.0, 3.5)
		var gap := rng.randf_range(4.3, 5.4)
		var p := Roadblock.layout(half, lane, 2 + i % 3, gap, i % 2 == 0, rng)
		for u: float in p.cars:
			if absf(u - p.gap) < gap * 0.5 + Roadblock.CAR_LENGTH * 0.5 - 0.01: bad.append("car %.1f stands in the gap at %.1f" % [u, p.gap])
			if absf(u) > half: bad.append("car off the road")
		for u: float in p.barriers:
			if absf(u - p.gap) < gap * 0.5 - 0.01 + 0.7: bad.append("barrier %.1f in the gap at %.1f" % [u, p.gap])
		if absf(p.gap) + gap * 0.5 > lane + 0.01: bad.append("gap runs off the road")
		if p.cars.is_empty(): bad.append("nobody there")
	return bad.slice(0, 5)


func test_chatter_words() -> Array:
	var bad := []
	if Chatter.heading(Vector3(0, 0, -1)) != "north" or Chatter.heading(Vector3(1, 0, 0)) != "east" or Chatter.heading(Vector3(-1, 0, 1)) != "southwest": bad.append("compass")
	if Chatter.colour(Color("7a1fd1")) != "purple" or Chatter.colour(Color("14161c")) != "black": bad.append("colours")
	var cast: Dictionary = get_node("/root/Db").CHARACTERS
	for k: StringName in Chatter.LINES:
		var l: Array = Chatter.LINES[k]
		if not cast.has(l[0]): bad.append("%s is said by nobody" % k)
		for t: String in l[4]:
			if t.length() > 78: bad.append("%s too long: %s" % [k, t])
	return bad


func test_heat_states() -> Array:
	var bad := []
	var h: Node = get_node("/root/Heat")
	h.reset()
	h._rpc_add(0.4, &"test", Vector3(0, 5, 0))
	if h.level != 0 or h.state != h.State.CLEAR: bad.append("a scrape should not start a pursuit")
	h._rpc_add(2.0, &"test", Vector3(0, 5, 0))
	if h.level != 2 or h.state != h.State.PURSUIT: bad.append("2.4 heat should be level 2 and a pursuit, got %d/%d" % [h.level, h.state])
	h._grace = 0.0
	for i in 60: h.step(0.1)
	if h.state != h.State.COOLDOWN: bad.append("nobody has seen us for 6 s: should be cooling down")
	h.sight(Vector3(50, 5, 0))
	if h.state != h.State.PURSUIT or h.evade != 0.0: bad.append("being seen should restart the pursuit")
	for i in 60: h.step(0.1)
	h.cooling = 4.0
	var t := 0.0
	while h.state != h.State.CLEAR and t < 60.0: h.step(0.1); t += 0.1
	if t > h.COOL_TIME[2] / 4.0 + 0.5: bad.append("a hideout should cool four times faster, took %.1f" % t)
	if h.level != 0: bad.append("escaping should clear the level")
	h._rpc_add(3.0, &"test", get_node("/root/Db").ISLANDS[&"tumbledown"].pos)
	if h.level != 0: bad.append("no law on Tumbledown")
	h._rpc_add(3.0, &"lancers", get_node("/root/Db").ISLANDS[&"tumbledown"].pos)
	if h.level != 3 or h.state != h.State.PURSUIT or h.island == &"tumbledown": bad.append("Lancers should come when somebody sends for them")
	h.reset()
	return bad
