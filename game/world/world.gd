class_name World
extends Node3D
## The whole archipelago. build() is deterministic per seed; nothing static is ever networked.

var islands: Dictionary = {} ## StringName -> Island
var entities_root: Node3D
var fx_root: Node3D
var sky: Node3D
var current_island: StringName = &""


func build(world_seed: int) -> void:
	entities_root = Node3D.new(); entities_root.name = "Entities"; add_child(entities_root)
	fx_root = Node3D.new(); fx_root.name = "Fx"; add_child(fx_root)
	sky = (load("res://game/world/sky.tscn") as PackedScene).instantiate()
	add_child(sky)
	var ids: Array = Db.ISLANDS.keys()
	IslandBuilder.prepare(ids) # all of them at once, on worker threads
	for i in ids.size():
		Events.world_loading.emit(float(i) / ids.size(), "Raising %s" % Db.ISLANDS[ids[i]].name)
		await get_tree().process_frame
		var isl := Island.new()
		add_child(isl)
		isl.build(ids[i], world_seed)
		islands[ids[i]] = isl
	Events.world_loading.emit(1.0, "Clearing for launch")
	for scene: String in ["res://game/world/clouds.tscn", "res://game/ai/air_director.tscn", "res://game/police/ground_director.tscn", "res://ui/hud/hud.tscn", "res://ui/menus/menu_host.tscn"]:
		if ResourceLoader.exists(scene):
			add_child((load(scene) as PackedScene).instantiate())
	await get_tree().physics_frame


func island(id: StringName) -> Island: return islands.get(id)


func _physics_process(_d: float) -> void:
	var v := Game.vehicle()
	if v == null:
		return
	var now := Db.island_at(v.global_position)
	if now != current_island:
		if current_island != &"":
			Events.island_left.emit(current_island)
		current_island = now
		if now != &"":
			Events.island_entered.emit(now)
