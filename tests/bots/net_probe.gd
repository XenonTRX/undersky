extends Node
## Two-peer smoke test: both sides fly, and each must see the other's ship cover real distance.
## The host is started with --load_delay so the client always finishes loading first (the join race).
const FAR := 60.0
var t := 0.0
var first := {}
var home := Vector3.INF
var seen := false


func _physics_process(d: float) -> void:
	t += d
	if Game.player == null: # dropped to the menu: the other side went away before we were satisfied
		set_physics_process(false)
		Dev.finish(false, "lost the session after %.1f s, crewmate_seen=%s" % [t, seen])
		return
	var me := Game.player.ship
	if me:
		if home == Vector3.INF: home = me.global_position
		if me.state == Ship.State.LANDED and t > 0.5: Game.player.launch()
		me.input.throttle = 1.0
	for o: Ship in Entities.all_of(&"ship"):
		if o.owner_peer == 0 or o.owner_peer == Net.my_id(): continue
		if not first.has(o.entity_id): first[o.entity_id] = o.global_position
		elif o.global_position.distance_to(first[o.entity_id]) > FAR: seen = true
	# Leave only once our own ship has gone far enough for the other side to have seen it too.
	if seen and me and me.global_position.distance_to(home) > FAR * 4.0:
		set_physics_process(false)
		# The host leaves last, or the client would be thrown out before it has seen enough.
		var patience := 15.0
		while Net.is_host() and Net.roster.size() > 1 and patience > 0.0:
			await get_tree().create_timer(0.25).timeout
			patience -= 0.25
		await get_tree().create_timer(0.0 if Net.is_host() else 1.5).timeout
		Dev.finish(true, "peer %d sees crewmate moving" % Net.my_id())
	elif t > 25.0:
		set_physics_process(false)
		Dev.finish(false, "peer %d: ship=%s crewmate_seen=%s roster=%s entities=%d" % [Net.my_id(), me != null, seen, Net.roster.keys(), Entities.by_id.size()])
