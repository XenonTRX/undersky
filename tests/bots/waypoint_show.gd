extends Node
## Sets a map waypoint and checks the HUD routes to it, then clears it.
## tools/run.sh --mode=car --bot=res://tests/bots/waypoint_show.gd --out=/tmp/x


func _ready() -> void:
	await get_tree().create_timer(2.0).timeout
	var map: HudMap = get_tree().root.find_children("*", "HudMap", true, false)[0]
	var isle: Island = Game.world.island(Db.island_at(Game.player.car.global_position))
	var there: Vector3 = isle.place(&"garage").origin
	MapMenu.set_waypoint(there, "Garage")
	await get_tree().create_timer(1.0).timeout
	await Dev.shot("set")
	var end := map.route[-1] if not map.route.is_empty() else Vector3.INF
	var ok := map.own_goal() and end.distance_to(there) < 80.0
	MapMenu.set_waypoint(Db.ISLANDS[&"vantage"].pos, "Vantage")
	await get_tree().create_timer(0.6).timeout
	ok = ok and not map.own_goal() # not on this island: the street route is not for it
	MapMenu.clear_waypoint()
	await get_tree().create_timer(0.6).timeout
	Dev.finish(ok and not MapMenu.has_waypoint() and map.route.is_empty(), "route ends %.0f m from the waypoint, left over after clearing: %d" % [end.distance_to(there), map.route.size()])
