extends Node
## The parts of the HUD that decide something: who matters, who gets locked, what the altitude tape claims.


func test_threat_order() -> Array:
	var bad := []
	var far_hostile := HudRadar.threat(HudRadar.Stance.HOSTILE, 3000.0, 3200.0, 0, 0.0)
	var near_loot := HudRadar.threat(HudRadar.Stance.LOOT, 10.0, 3200.0, 0, 0.0)
	var near_civil := HudRadar.threat(HudRadar.Stance.NEUTRAL, 10.0, 3200.0, 6, 1.0)
	var near_friend := HudRadar.threat(HudRadar.Stance.FRIEND, 10.0, 3200.0, 6, 1.0)
	if not (far_hostile > near_loot and near_loot > near_civil and near_civil > near_friend): bad.append("sides out of order")
	if HudRadar.threat(HudRadar.Stance.HOSTILE, 300.0, 3200.0, 2, 0.0) <= HudRadar.threat(HudRadar.Stance.HOSTILE, 1500.0, 3200.0, 2, 0.0): bad.append("nearer must rank higher")
	if HudRadar.threat(HudRadar.Stance.HOSTILE, 800.0, 3200.0, 2, 1.0) <= HudRadar.threat(HudRadar.Stance.HOSTILE, 800.0, 3200.0, 2, 0.0): bad.append("one pointing at you must rank higher")
	if HudRadar.threat(HudRadar.Stance.HOSTILE, 800.0, 3200.0, 2, 0.0) != HudRadar.threat(HudRadar.Stance.HOSTILE, 803.0, 3200.0, 2, 0.0): bad.append("a few metres must not reshuffle the list")
	return bad


## A camera at the origin looking down -Z and contacts at the given spots.
func _radar(spots: Array) -> HudRadar:
	var r := HudRadar.new()
	for s: Array in spots:
		var n := Node3D.new()
		add_child(n)
		n.position = s[0]
		var c := HudRadar.Contact.new()
		c.node = n; c.side = s[1]
		if c.side == HudRadar.Stance.HOSTILE: r.hostiles += 1
		r.contacts.append(c)
	return r


func _eye() -> HudEye:
	var e := HudEye.new()
	e.set_view(Transform3D.IDENTITY, 70.0, Vector2(1600, 900))
	return e


func test_target_under_cursor_wins() -> Array:
	var bad := []
	var eye := _eye()
	var r := _radar([[Vector3(0, 0, 500), HudRadar.Stance.HOSTILE], [Vector3(-200, 0, -500), HudRadar.Stance.HOSTILE], [Vector3(200, 0, -500), HudRadar.Stance.HOSTILE], [Vector3(205, 0, -500), HudRadar.Stance.NEUTRAL], [Vector3(0, 0, -100), HudRadar.Stance.LOOT]])
	if r.choose(eye, eye.at(Vector3(-190, 0, -500))) != r.contacts[1].node: bad.append("left one")
	if r.choose(eye, eye.at(Vector3(206, 0, -500))) != r.contacts[2].node: bad.append("the hostile beats the ferry beside it")
	if r.choose(eye, Vector2(800, 20)) != r.contacts[0].node: bad.append("nothing near the cursor: most urgent, even behind")
	for c in r.contacts: c.node.free()
	return bad


func test_next_target_cycles_hostiles() -> Array:
	var bad := []
	var r := _radar([[Vector3.ZERO, HudRadar.Stance.HOSTILE], [Vector3.ZERO, HudRadar.Stance.HOSTILE], [Vector3.ZERO, HudRadar.Stance.LOOT], [Vector3.ZERO, HudRadar.Stance.NEUTRAL]])
	var a := r.contacts[0].node; var b := r.contacts[1].node
	if r.after(null) != a or r.after(a) != b or r.after(b) != a: bad.append("must go round the hostiles only")
	if HudRadar.new().after(null) != null: bad.append("empty sky")
	for c in r.contacts: c.node.free()
	return bad


func test_eye() -> Array:
	var bad := []
	var e := _eye()
	if not e.at(Vector3(0, 0, -50)).is_equal_approx(Vector2(800, 450)): bad.append("ahead is the middle")
	if e.at(Vector3(0, 10, -50)).y >= 450.0: bad.append("up is up")
	if e.on_screen(Vector3(0, 0, 50)): bad.append("behind is not on screen")
	if e.bearing(Vector3(40, 0, 50)).x < 0.9: bad.append("behind to the right points right")
	if not Rect2(0, 0, 1600, 900).grow(-80).has_point(e.rim(Vector3(40, 30, 50))): bad.append("pointer left the screen")
	return bad


func test_altitude_words_match_the_cost() -> Array:
	var bad := []
	var band := Tuning.FLOAT_BAND
	var regen := 14.0
	var free := HudAltitude.lift_state(band * 0.5, band, regen, regen, 100.0, false, false)
	if free.grade != 0 or free.flow != regen: bad.append("inside the band is free")
	var full := HudAltitude.lift_state(Tuning.FLOAT_FULL, band, regen, regen, 100.0, false, false)
	if full.grade != 2 or full.flow >= 0.0 or not String(full.detail).ends_with("dive"): bad.append("far up must drain and say dive")
	if not String(HudAltitude.lift_state(-Tuning.FLOAT_FULL, band, regen, regen, 100.0, false, false).detail).ends_with("climb"): bad.append("far down must say climb")
	if HudAltitude.lift_state(Tuning.FLOAT_FULL, band, regen, regen, 0.0, false, true).grade != 3: bad.append("stalled")
	var last := -INF
	for off in range(-900, 901, 50):
		var y := HudAltitude.squeeze(off)
		if y <= last: bad.append("tape folds at %d" % off)
		last = y
	if absf(HudAltitude.squeeze(0.0)) > 0.001: bad.append("the shard sits in the middle")
	return bad


func test_speed_marks() -> Array:
	var bad := []
	for pair: Array in [[0.0, 0.0], [40.0, 0.5], [Tuning.SHIP_SPEED, 1.0], [Tuning.CRUISE_SPEED, 3.0]]:
		if absf(HudSpeed.gear(pair[0]) - pair[1]) > 0.02: bad.append("%s -> %.2f" % [pair, HudSpeed.gear(pair[0])])
	return bad


func test_prompt_parts() -> Array:
	var bad := []
	if HudPrompt.parse("[F] Enter garage") != [["F", "Enter garage", false]]: bad.append("plain")
	if HudPrompt.parse("[Hold F] Crack the vault") != [["F", "Crack the vault", true]]: bad.append("hold")
	if HudPrompt.parse("Too fast to land") != [["", "Too fast to land", false]]: bad.append("no key")
	return bad


func test_missile_urgency() -> String:
	return "" if HudSight.urgency(9.0) == 0.0 and HudSight.urgency(0.3) == 1.0 and HudSight.urgency(2.0) > HudSight.urgency(4.0) else "closer must be more urgent"


func test_every_icon_is_drawable() -> Array:
	var bad := []
	for id: StringName in HudInk.ICONS:
		for flat: Array in HudInk.ICONS[id]:
			var p := PackedVector2Array()
			for i in range(0, flat.size(), 2): p.append(Vector2(flat[i], flat[i + 1]))
			if Geometry2D.triangulate_polygon(p).is_empty(): bad.append(id)
	return bad
