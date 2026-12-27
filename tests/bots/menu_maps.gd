extends Node
## Opens the street map on every island and checks that what it draws is there and on the screen; takes a picture of each.
##   tools/run.sh --mode=car --bot=res://tests/bots/menu_maps.gd --profile=maps --max=55 --out=/tmp/m

var bad: Array[String] = []
var done := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in 80:
		if Game.player.mode == PlayerController.Mode.DRIVING: break
		await _wait(0.1)
	var host := get_tree().get_first_node_in_group(&"menu_host") as MenuHost
	for id: StringName in Db.ISLANDS:
		var isl := Game.world.island(id)
		Game.vehicle().global_transform = isl.pads[0].car_spawn()
		Game.vehicle().reset_physics_interpolation()
		Events.open_menu.emit(&"map", {})
		await _wait(0.3)
		_look(id, isl, host.stack.top() as MapMenu)
		await Dev.shot("streets_%s" % id)
		host.close()
		await _wait(0.2)
		done += 1
	if done != Db.ISLANDS.size(): bad.append("the run broke off")
	Dev.finish(bad.is_empty(), "street maps of %d islands" % done if bad.is_empty() else "\n  ".join(bad))


func _wait(s: float) -> void: await get_tree().create_timer(s, true, false, true).timeout


func _look(id: StringName, isl: Island, map: MapMenu) -> void:
	if map == null or not map.streets or map.here() != id:
		bad.append("%s: no street map" % id)
		return
	var c := map._canvas
	var screen := Rect2(Vector2.ZERO, c.size)
	var room := c._room().grow(24.0)
	if (c._coast[id] as Array).is_empty() or (c._roads[id] as PackedVector2Array).size() < 20: bad.append("%s: coast %d roads %d" % [id, c._coast[id].size(), c._roads[id].size()])
	var out := 0
	for r: Dictionary in isl.map_polylines():
		for p: Vector3 in r.points:
			if not screen.has_point(c.at(p)): out += 1
	if out > 0: bad.append("%s: %d road points off the screen" % [id, out])
	var kinds := map.nearest_places()
	for p: Dictionary in kinds:
		for s: Vector3 in p.spots:
			if not room.has_point(c.at(s)): bad.append("%s: a %s is outside the map at %s" % [id, p.kind, c.at(s)])
	for need: StringName in [&"pad", &"garage", &"jobs"]:
		if not kinds.any(func(p: Dictionary) -> bool: return p.kind == need): bad.append("%s: no %s" % [id, need])
	var last := map._rows.get_child(-1) as Control
	print("[maps] %s: %d coasts, %d roads, %d kinds of place, list ends at %d of %d" % [id, c._coast[id].size(), isl.map_polylines().size(), kinds.size(), last.get_global_rect().end.y, c.size.y])
