extends Node
## Everything that moves and matters is an entity: spawned by the host, simulated by its authority,
## mirrored everywhere else. Entity scenes implement:
##   func setup(data: Dictionary) -> void        before entering the tree; data is what spawn() was given
##   func net_write() -> Array                   small state packet, called on the authority at NET_HZ
##   func net_read(state: Array) -> void         applied on everyone else
##   func take_damage(info: Dictionary) -> void  authority only; {amount, source, pos, type, dir}
## and get these set for them: entity_id:int, kind:StringName, multiplayer authority, node name "e<id>".

const SCENES := {
	&"ship": "res://game/ship/ship.tscn",
	&"car": "res://game/car/car.tscn",
	&"pickup": "res://game/combat/pickup.tscn",
	&"creature": "res://game/world/creature.tscn",
}
var by_id: Dictionary = {}
var _spawn_data: Dictionary = {}
var _next_id := 1
var _accum := 0.0
var _root: Node3D


func bind_world(root: Node3D) -> void:
	_root = root


func clear() -> void:
	for id: int in by_id.keys():
		if is_instance_valid(by_id[id]):
			by_id[id].queue_free()
	by_id.clear()
	_spawn_data.clear()
	_next_id = 1
	_root = null


func get_entity(id: int) -> Node3D:
	var e: Variant = by_id.get(id)
	return e if is_instance_valid(e) else null


func all_of(kind: StringName) -> Array:
	return by_id.values().filter(func(e: Variant) -> bool: return is_instance_valid(e) and e.kind == kind)


## Host only. Returns the new node. authority = the peer that simulates it.
func spawn(kind: StringName, data: Dictionary, authority: int = 1) -> Node3D:
	assert(Net.is_host(), "Only the host spawns; use request_spawn")
	var id := _next_id
	_next_id += 1
	_spawn_data[id] = [kind, data, authority]
	_do_spawn(id, kind, data, authority)
	for p: int in Net.ready_peers():
		_rpc_spawn.rpc_id(p, id, kind, data, authority)
	return by_id.get(id)


## Any peer: ask for something you will simulate yourself (your ship, your car). Listen to
## Events.entity_spawned and match on data.token to find it.
func request_spawn(kind: StringName, data: Dictionary) -> void:
	if Net.is_host():
		spawn(kind, data, Net.my_id())
	else:
		_rpc_request.rpc_id(1, kind, data)


## Host, or the entity's authority.
func despawn(id: int) -> void:
	if Net.is_host():
		_do_despawn(id)
		_spawn_data.erase(id)
		for p: int in Net.ready_peers():
			_rpc_despawn.rpc_id(p, id)
	else:
		_rpc_request_despawn.rpc_id(1, id)


## Any peer: the shooter decides a hit happened, the target's authority decides what it costs.
func damage(target_id: int, info: Dictionary) -> void:
	var e := get_entity(target_id)
	if e == null or same_crew(get_entity(int(info.get("source", 0))), e):
		return
	var auth := e.get_multiplayer_authority()
	if auth == Net.my_id():
		_rpc_damage(target_id, info)
	else:
		_rpc_damage.rpc_id(auth, target_id, info)


## Two different players' vehicles. Crewmates cannot hurt each other, by gun, blast or bumper.
func same_crew(a: Node, b: Node) -> bool:
	return a != b and _player_of(a) > 0 and _player_of(b) > 0 and _player_of(a) != _player_of(b)


func _player_of(e: Node) -> int:
	var p: Variant = e.get("owner_peer") if e else null
	return p if p is int else 0


## Authority calls this after applying damage so every HUD can react.
func report_damage(id: int, amount: float, source_id: int, pos: Vector3) -> void:
	_rpc_damaged.rpc(id, amount, source_id, pos)


## Authority calls this once when the entity dies. Does not despawn; the host decides that.
func report_destroyed(id: int, killer_id: int) -> void:
	_rpc_destroyed.rpc(id, killer_id)


## Generic one-shot event on an entity (horn, gadget, landing...). Calls entity.on_net_event(name, args) on every peer.
func event(id: int, event_name: StringName, args: Array = []) -> void:
	_rpc_event.rpc(id, event_name, args)


# --- joining
func client_world_ready() -> void:
	if not Net.is_host():
		_rpc_ready.rpc_id(1)


func drop_peer(peer: int) -> void:
	for id: int in by_id.keys():
		var e := get_entity(id)
		if e and e.get_multiplayer_authority() == peer:
			despawn(id)


@rpc("any_peer", "reliable")
func _rpc_ready() -> void:
	var p := multiplayer.get_remote_sender_id()
	Net.set_ready_state(p, true)
	for id: int in _spawn_data:
		var s: Array = _spawn_data[id]
		_rpc_spawn.rpc_id(p, id, s[0], s[1], s[2])
	Game.on_peer_ready(p)


# --- replication
func _physics_process(delta: float) -> void:
	if not Net.online or _root == null:
		return
	_accum += delta
	if _accum < 1.0 / Tuning.NET_HZ:
		return
	_accum = fmod(_accum, 1.0 / Tuning.NET_HZ)
	var batch: Array = []
	var me := Net.my_id()
	for id: int in by_id:
		var e := get_entity(id)
		if e and e.get_multiplayer_authority() == me:
			batch.append(id)
			batch.append(e.net_write())
			if batch.size() >= 16: # keep each packet under the MTU
				_send(batch)
				batch = []
	if not batch.is_empty():
		_send(batch)


func _send(batch: Array) -> void:
	if Net.is_host():
		for p: int in Net.ready_peers():
			_rpc_state.rpc_id(p, batch)
	else:
		_rpc_state.rpc(batch)


@rpc("any_peer", "unreliable_ordered", "call_remote", 1)
func _rpc_state(batch: Array) -> void:
	var from := multiplayer.get_remote_sender_id()
	for i in range(0, batch.size() - 1, 2):
		var e := get_entity(batch[i])
		if e and e.get_multiplayer_authority() == from:
			e.net_read(batch[i + 1])


@rpc("any_peer", "reliable")
func _rpc_request(kind: StringName, data: Dictionary) -> void:
	if Net.is_host() and SCENES.has(kind):
		spawn(kind, data, multiplayer.get_remote_sender_id())


@rpc("any_peer", "reliable")
func _rpc_request_despawn(id: int) -> void:
	var e := get_entity(id)
	if Net.is_host() and e and e.get_multiplayer_authority() == multiplayer.get_remote_sender_id():
		despawn(id)


@rpc("authority", "reliable")
func _rpc_spawn(id: int, kind: StringName, data: Dictionary, authority: int) -> void:
	if not by_id.has(id):
		_do_spawn(id, kind, data, authority)


@rpc("authority", "reliable")
func _rpc_despawn(id: int) -> void:
	_do_despawn(id)


@rpc("any_peer", "reliable")
func _rpc_damage(target_id: int, info: Dictionary) -> void:
	var e := get_entity(target_id)
	if e and e.get_multiplayer_authority() == Net.my_id() and e.has_method(&"take_damage"):
		e.take_damage(info)


@rpc("any_peer", "unreliable", "call_local")
func _rpc_damaged(id: int, amount: float, source_id: int, pos: Vector3) -> void:
	Events.entity_damaged.emit(id, amount, source_id, pos)


@rpc("any_peer", "reliable", "call_local")
func _rpc_destroyed(id: int, killer_id: int) -> void:
	var e := get_entity(id)
	if e and e.has_method(&"on_destroyed"):
		e.on_destroyed(killer_id)
	Events.entity_destroyed.emit(id, killer_id)


@rpc("any_peer", "reliable", "call_local")
func _rpc_event(id: int, event_name: StringName, args: Array) -> void:
	var e := get_entity(id)
	if e and e.has_method(&"on_net_event"):
		e.on_net_event(event_name, args)


func _do_spawn(id: int, kind: StringName, data: Dictionary, authority: int) -> void:
	if _root == null or not SCENES.has(kind):
		return
	var e: Node3D = (load(SCENES[kind]) as PackedScene).instantiate()
	e.name = "e%d" % id
	e.entity_id = id
	e.kind = kind
	e.set_multiplayer_authority(authority)
	e.setup(data)
	by_id[id] = e
	_root.add_child(e)
	if e.is_inside_tree():
		e.reset_physics_interpolation()
	Events.entity_spawned.emit(e)


func _do_despawn(id: int) -> void:
	var e := get_entity(id)
	by_id.erase(id)
	if e:
		Events.entity_despawned.emit(id)
		e.queue_free()
