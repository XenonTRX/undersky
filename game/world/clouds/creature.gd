class_name Creature
extends AnimatableBody3D
## Anything alive (or nearly) in a danger cloud, as an entity: spawn data {species, cloud, xform, seed}.
## The shared contract lives here; what it does and looks like is a CreatureBody per species.
## Fields and methods mirror Ship's where radar, HUD, homing and damage code expect them.

const SPECIES := {
	&"leviathan": {name = "The Pale Maw", hull = 9000.0, length = 440.0, script = "res://game/world/clouds/leviathan.gd"},
	&"mine": {name = "Drift mine", hull = 45.0, length = 7.0, script = "res://game/world/clouds/mine.gd"},
	&"chorister": {name = "Choristers", hull = 280.0, length = 16.0, script = "res://game/world/clouds/flock.gd"},
	&"splinter": {name = "Splinters", hull = 330.0, length = 12.0, script = "res://game/world/clouds/flock.gd"},
	&"scrapmoth": {name = "Scrapmoths", hull = 210.0, length = 10.0, script = "res://game/world/clouds/flock.gd"},
}

signal died(killer_id: int)

var entity_id := 0
var kind: StringName = &"creature"
var species: StringName = &"mine"
var cloud: StringName = &""
var faction: StringName = Tuning.FACTION_WILD
var display_name := ""
var owner_peer := 0
var stats: Dictionary = {}
var hull := 1.0
var shield := 0.0
var state := 0                      ## Ship.State values: FLYING until DEAD
var motion := Vector3.ZERO          ## velocity, on the authority
var smoother := NetSmoother.new()
var body: CreatureBody
var spawn_data: Dictionary = {}


func setup(data: Dictionary) -> void:
	spawn_data = data
	species = data.get("species", &"mine")
	cloud = data.get("cloud", &"")
	var s: Dictionary = SPECIES[species]
	display_name = s.name
	stats = {name = s.name, hull = s.hull, shield = 0.0, length = s.length, energy = 0.0}
	hull = s.hull
	transform = data.get("xform", Transform3D.IDENTITY)
	collision_layer = Tuning.LAYER_SHIPS
	collision_mask = 0
	body = (load(s.script) as GDScript).new()
	body.creature = self
	body.name = "Body"
	add_child(body)


func _ready() -> void:
	add_to_group(&"creatures")
	if species != &"leviathan": # that one only shows on the radar once it wants you to know
		add_to_group(&"contacts")


func speed() -> float: return velocity().length()
func velocity() -> Vector3: return motion if is_multiplayer_authority() else smoother.velocity
func hull_ratio() -> float: return clampf(hull / float(stats.hull), 0.0, 1.0)
func shield_ratio() -> float: return 0.0
func energy_ratio() -> float: return 0.0
func is_local_player() -> bool: return false


func _physics_process(delta: float) -> void:
	if state == Ship.State.DEAD:
		return
	if is_multiplayer_authority():
		body.think(delta)
	else:
		global_transform = smoother.sample(global_transform)
	body.pose(delta)


func take_damage(info: Dictionary) -> void:
	if state == Ship.State.DEAD:
		return
	var dealt := body.hit(info)
	hull -= dealt
	Entities.report_damage(entity_id, dealt, info.get("source", 0), info.get("pos", global_position))
	if hull <= 0.0:
		state = Ship.State.DEAD
		Entities.report_destroyed(entity_id, info.get("source", 0))
		get_tree().create_timer(body.linger).timeout.connect(func() -> void: Entities.despawn(entity_id))


func on_destroyed(killer_id: int) -> void:
	state = Ship.State.DEAD
	hull = 0.0
	collision_layer = 0
	body.die()
	died.emit(killer_id)


func on_net_event(event_name: StringName, args: Array) -> void: body.on_event(event_name, args)


func net_write() -> Array:
	return [global_position, global_basis.get_rotation_quaternion(), motion, int(hull), body.net_write()]


func net_read(s: Array) -> void:
	smoother.push(s[0], s[1], s[2])
	hull = s[3]
	body.net_read(s[4])
