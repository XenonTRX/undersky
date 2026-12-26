extends Node
## Two-peer smoke test. Host flies; both sides must see 2 ships and see the other one move.
var t := 0.0
var first := {}
func _physics_process(d: float) -> void:
	t += d
	var me := Game.player.ship
	if me and me.state == Ship.State.LANDED and t > 1.0: Game.player.launch()
	if me: me.input.throttle = 1.0
	var others := Entities.all_of(&"ship").filter(func(s: Ship) -> bool: return s.owner_peer > 0 and s.owner_peer != Net.my_id())
	for o: Ship in others:
		if not first.has(o.entity_id): first[o.entity_id] = o.global_position
		elif o.global_position.distance_to(first[o.entity_id]) > 60.0:
			set_physics_process(false)
			await get_tree().create_timer(3.0).timeout # stay connected so the other side can see us too
			Dev.finish(true, "peer %d sees crewmate moving (%d ships)" % [Net.my_id(), others.size() + 1])
			return
	if t > 25.0:
		Dev.finish(false, "peer %d never saw a moving crewmate; roster=%s entities=%d" % [Net.my_id(), Net.roster.keys(), Entities.by_id.size()])
		set_physics_process(false)
