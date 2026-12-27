extends Node
## Tables the menus keep about other people's data must not fall behind it.

func test_every_setting_has_a_row() -> Array:
	return Settings.DEFAULTS.keys().filter(func(k: StringName) -> bool: return not SettingsScreen.has_row(k)).map(func(k: StringName) -> String: return "no settings row for " + k)


func test_every_control_is_named() -> Array:
	return Controls.MAP.keys().filter(func(a: StringName) -> bool: return not ControlsScreen.NAMES.has(a)).map(func(a: StringName) -> String: return "no name for " + a)


func test_prices_cover_the_catalogue() -> Array:
	var bad := []
	for f: StringName in Db.PAINT_FINISHES:
		if not PriceList.FINISH.has(f) or not GarageScreen.FINISH_BLURB.has(f): bad.append("finish " + f)
	for d: StringName in Db.DECALS:
		if not PriceList.DECAL.has(d): bad.append("decal " + d)
	if PriceList.RIMS.size() != Db.RIM_COUNT: bad.append("rims")
	for id: StringName in Db.player_cars():
		for slot: StringName in Db.default_car_build(id).kit:
			if not PriceList.KIT.has(slot): bad.append("car slot " + slot)
	for id: StringName in Db.player_ships():
		for slot: StringName in Db.default_ship_build(id).kit:
			if not PriceList.SHIP_KIT.has(slot): bad.append("ship slot " + slot)
		if not HangarScreen.WHERE.has(int(Db.SHIPS[id].guns)): bad.append("mount names for %s" % id)
	for g: StringName in Db.GUNS:
		if not HangarScreen.GUN_BLURB.has(g): bad.append("gun text " + g)
	for m: StringName in Db.MISSILES:
		if not HangarScreen.MISSILE_BLURB.has(m): bad.append("missile text " + m)
	for i: StringName in Db.ISLANDS:
		if not AltitudeChart.PLACES.has(i): bad.append("altitude chart " + i)
	for c: Dictionary in Db.CLOUDS.values():
		if not MapMenu.HAZARD.has(c.hazard): bad.append("hazard " + c.hazard)
	return bad


func test_factory_parts_are_free() -> Array:
	var bad := []
	for t: Dictionary in [PriceList.KIT, PriceList.SHIP_KIT]:
		for slot: StringName in t:
			if int(t[slot][0][1]) != 0: bad.append(slot)
	return bad


func test_address_parsing() -> Array:
	var bad := []
	for c: Array in [["10.0.0.5", ["10.0.0.5", Net.PORT]], [" 10.0.0.5:9000 ", ["10.0.0.5", 9000]], ["[fe80::1]:77", ["fe80::1", 77]], ["fe80::1", ["fe80::1", Net.PORT]], ["box.lan", ["box.lan", Net.PORT]]]:
		if JoinScreen.parse(c[0]) != c[1]: bad.append("%s -> %s" % [c[0], JoinScreen.parse(c[0])])
	for s: String in ["", "   ", "10.0.0.5:x", "10.0.0.5:0", "10.0.0.5:70000", "two words", ":99", "[fe80::1"]:
		if JoinScreen.parse(s).size() != 1: bad.append("accepted '%s'" % s)
	return bad


func test_map_projection_round_trip() -> Array:
	var bad := []
	var c := MapCanvas.new()
	c.size = Vector2(1600, 900)
	for p: Vector3 in [Vector3(0, 0, 0), Vector3(4200, -260, -1800), Vector3(-900, 460, 5000)]:
		var q := c.ground(c.at(p), p.y)
		if q.distance_to(p) > 0.5: bad.append("%s came back as %s" % [p, q])
	c.free()
	return bad


func test_gun_numbers_make_sense() -> Array:
	var bad := []
	for g: StringName in Db.GUNS:
		var n := HangarScreen.gun_numbers(g)
		if n.hull <= 0.0 or n.reach <= 0.0 or n.energy <= 0.0: bad.append("%s %s" % [g, n])
	return bad


## Cameras that a screen moves every frame must not be smoothed between physics steps as well: the picture lags, and
## Godot warns about it for as long as the screen is open.
func test_preview_cameras_not_smoothed() -> Array:
	var bad := []
	for screen: Control in [ShowRoom.new(GarageSet.new()), ShowRoom.new(HangarSet.new()), HudTargetPanel.new()]:
		add_child(screen)
		var cams := screen.find_children("*", "Camera3D", true, false)
		if cams.is_empty(): bad.append("%s has no camera to check" % screen.get_script().get_global_name())
		for c: Camera3D in cams:
			if c.is_physics_interpolated(): bad.append("%s: %s is smoothed" % [screen.get_script().get_global_name(), c.get_parent().name])
		screen.free()
	return bad


## Whatever the title screen makes must go when it goes.
func test_title_screen_leaves_nothing_behind() -> String:
	var before := Node.get_orphan_node_ids()
	var m := (load(Game.MENU) as PackedScene).instantiate()
	add_child(m)
	await get_tree().process_frame
	m.free()
	await get_tree().process_frame
	var left := []
	for id in Node.get_orphan_node_ids():
		if not id in before: left.append(instance_from_id(id).get_class())
	return "" if left.is_empty() else "left behind: %s" % [left]
