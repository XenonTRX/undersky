extends Node
## Session layer. Solo play uses Godot's offline peer, so "I am the host" is true in every solo game
## and all RPCs marked call_local just run. Never branch on "is multiplayer"; branch on Net.is_host().

signal connected
signal connection_failed(reason: String)
signal disconnected(reason: String)

const PORT := 27415
const PROTOCOL := 1

## peer_id -> {callsign:String, color:Color, ready:bool}
var roster: Dictionary = {}
var online := false


func _ready() -> void:
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(func() -> void: _drop("Could not reach the host"); connection_failed.emit("Could not reach the host"))
	multiplayer.server_disconnected.connect(func() -> void: _drop("The host closed the session"); disconnected.emit("The host closed the session"))
	_solo_roster()


func is_host() -> bool: return multiplayer.is_server()
func my_id() -> int: return multiplayer.get_unique_id()
func callsign(peer: int) -> String: return roster.get(peer, {}).get("callsign", "Crew %d" % peer)


func host(port: int = PORT) -> Error:
	var p := ENetMultiplayerPeer.new()
	var err := p.create_server(port, Tuning.MAX_PLAYERS - 1)
	if err != OK:
		return err
	p.host.compress(ENetConnection.COMPRESS_RANGE_CODER)
	multiplayer.multiplayer_peer = p
	online = true
	_solo_roster()
	return OK


func join(address: String, port: int = PORT) -> Error:
	var p := ENetMultiplayerPeer.new()
	var err := p.create_client(address, port)
	if err != OK:
		return err
	p.host.compress(ENetConnection.COMPRESS_RANGE_CODER)
	multiplayer.multiplayer_peer = p
	online = true
	roster.clear()
	return OK


func leave() -> void:
	_drop("")


func lan_addresses() -> PackedStringArray:
	var out := PackedStringArray()
	for a in IP.get_local_addresses():
		if a.begins_with("192.168.") or a.begins_with("10.") or a.begins_with("172.") or a.begins_with("100."):
			out.append(a)
	return out


func _my_info() -> Dictionary:
	return {callsign = String(Profile.data.get("callsign", "Rookie")).left(16), color = Profile.ship_build().get("paint2", Color.WHITE), ready = false, protocol = PROTOCOL}


func _solo_roster() -> void:
	roster = {1: _my_info()}
	Events.roster_changed.emit()


func _drop(_reason: String) -> void:
	if multiplayer.multiplayer_peer != null and not multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	online = false
	_solo_roster()


func _on_connected() -> void:
	_hello.rpc_id(1, _my_info())
	connected.emit()


func _on_peer_connected(_id: int) -> void:
	pass # wait for _hello so we never list a peer without a name


func _on_peer_disconnected(id: int) -> void:
	if roster.erase(id):
		Events.roster_changed.emit()
	if is_host():
		Entities.drop_peer(id)


@rpc("any_peer", "reliable")
func _hello(info: Dictionary) -> void:
	if not is_host():
		return
	var id := multiplayer.get_remote_sender_id()
	if int(info.get("protocol", 0)) != PROTOCOL:
		_kick.rpc_id(id, "Version mismatch: update both games")
		return
	roster[id] = {callsign = String(info.get("callsign", "Crew")).left(16), color = info.get("color", Color.WHITE), ready = false}
	_sync_roster.rpc(roster)
	Events.roster_changed.emit()
	Events.notify.emit("%s joined the crew" % roster[id].callsign, &"good")
	Game.on_peer_joined(id)


@rpc("authority", "reliable")
func _sync_roster(r: Dictionary) -> void:
	roster = r
	Events.roster_changed.emit()


@rpc("authority", "reliable")
func _kick(reason: String) -> void:
	_drop(reason)
	disconnected.emit(reason)


## Called by the client once its world exists; host then replays every live entity to it.
func set_ready_state(id: int, value: bool) -> void:
	if roster.has(id):
		roster[id].ready = value


func ready_peers() -> Array:
	return roster.keys().filter(func(p: int) -> bool: return p != 1 and roster[p].ready)
