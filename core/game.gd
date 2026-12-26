extends Node
## Session flow: menu <-> world, plus the handles everyone needs (world, player).

const WORLD := "res://game/world/world.tscn"
const MENU := "res://ui/menus/main_menu.tscn"

var world: World
var player: PlayerController
var world_seed := 1207
var in_menu := false ## true while a full-screen menu owns the mouse (garage, map, pause...)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Net.disconnected.connect(func(reason: String) -> void:
		to_menu()
		if reason != "":
			Events.notify.emit(reason, &"bad"))


## Start solo, or as host when Net.host() was called first.
func start_world() -> void:
	_load_world.call_deferred(world_seed)


func to_menu() -> void:
	get_tree().paused = false
	Entities.clear()
	Radio.clear()
	Heat.reset()
	Missions.reset()
	Races.reset()
	world = null
	player = null
	in_menu = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if Net.online:
		Net.leave()
	get_tree().change_scene_to_file(MENU)


func on_peer_joined(peer: int) -> void:
	if world:
		_rpc_enter_world.rpc_id(peer, world_seed)


## Host: a client's world is loaded and has every entity; hand over shared state.
func on_peer_ready(peer: int) -> void:
	Heat.sync_to(peer)
	Missions.sync_to(peer)
	Races.sync_to(peer)


@rpc("authority", "reliable")
func _rpc_enter_world(seed_value: int) -> void:
	world_seed = seed_value
	_load_world(seed_value)


func _load_world(seed_value: int) -> void:
	get_tree().paused = false
	world_seed = seed_value
	var w: World = (load(WORLD) as PackedScene).instantiate()
	var tree := get_tree()
	if tree.current_scene:
		tree.current_scene.queue_free()
	tree.root.add_child(w)
	tree.current_scene = w
	world = w
	await w.build(seed_value)
	if world != w:
		return # left while loading
	Entities.bind_world(w.entities_root)
	Entities.client_world_ready()
	player = PlayerController.new()
	player.name = "Player"
	w.add_child(player)
	player.begin()
	Events.world_ready.emit()


## Local ship or car, whichever the player is in.
func vehicle() -> Node3D:
	return player.vehicle if player else null


func quit() -> void:
	Profile.save()
	get_tree().quit()
