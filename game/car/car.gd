class_name Car
extends RigidBody3D
## A drivable car: player, traffic, police. Forward is -Z. Authority simulates, others interpolate.
## PLACEHOLDER handling: the public API below is the contract.

signal wrecked(killer_id: int)
signal hit_something(impulse: float, other: Node)

var entity_id := 0
var kind: StringName = &"car"
var build: Dictionary = {}
var stats: Dictionary = {}
var faction: StringName = Tuning.FACTION_CREW
var display_name := ""
var owner_peer := 0
var ai_role: StringName = &""       ## traffic | police | racer | truck; directors attach the driver
var spawn_data: Dictionary = {}

var input := CarInput.new()
var armor := 1.0
var nitro := 1.0                    ## seconds of nitrous left
var nitro_active := false
var rpm := 0.0                      ## 0..1 for tach and engine pitch
var gear := 1
var drifting := false
var slip := 0.0                     ## 0..1 how sideways we are
var grounded := 0                   ## wheels touching
var gadget_ready_at := 0.0
var disabled_until := 0.0
var dead := false
var siren := false
var smoother := NetSmoother.new()
var model: Node3D


func setup(data: Dictionary) -> void:
	spawn_data = data
	build = data.get("build", Db.default_car_build(data.get("id", &"stray")))
	stats = Db.car_stats(build)
	faction = data.get("faction", Tuning.FACTION_CREW)
	display_name = data.get("name", stats.name)
	owner_peer = int(data.get("owner_peer", 0))
	ai_role = data.get("ai", &"")
	armor = stats.armor; nitro = stats.nitro
	transform = data.get("xform", Transform3D.IDENTITY)


func _ready() -> void:
	add_to_group(&"contacts")
	add_to_group(&"cars")
	collision_layer = Tuning.LAYER_CARS
	collision_mask = Tuning.LAYER_WORLD | Tuning.LAYER_CARS | Tuning.LAYER_PROPS
	mass = stats.mass
	gravity_scale = Tuning.CAR_GRAVITY / Tuning.GRAVITY
	center_of_mass_mode = CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0, -0.35, 0)
	freeze = not is_multiplayer_authority()
	freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	model = ModelLib.instance("res://assets/models/cars/%s.glb" % build.id, Vector3(1.9, 1.1, 4.3), build.paint)
	add_child(model)
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new(); b.size = Vector3(1.9, 0.9, 4.3); cs.shape = b; cs.position.y = 0.25
	add_child(cs)


func speed() -> float: return velocity().length()
func velocity() -> Vector3: return linear_velocity if is_multiplayer_authority() else smoother.velocity
func is_local_player() -> bool: return owner_peer == Net.my_id()
func armor_ratio() -> float: return armor / float(stats.armor)
func nitro_ratio() -> float: return nitro / maxf(float(stats.nitro), 0.01)


func _physics_process(delta: float) -> void:
	if not is_multiplayer_authority():
		global_transform = smoother.sample(global_transform)
		return
	var space := get_world_3d().direct_space_state
	grounded = 0
	for o: Vector3 in [Vector3(-0.8, 0, -1.4), Vector3(0.8, 0, -1.4), Vector3(-0.8, 0, 1.4), Vector3(0.8, 0, 1.4)]:
		var from := global_transform * o
		var q := PhysicsRayQueryParameters3D.create(from, from - global_basis.y * 0.8, Tuning.LAYER_WORLD)
		var hit := space.intersect_ray(q)
		if hit:
			grounded += 1
			var comp := 1.0 - from.distance_to(hit.position) / 0.8
			var v := (linear_velocity + angular_velocity.cross(from - global_position)).dot(global_basis.y)
			apply_force(global_basis.y * mass * (comp * 45.0 - v * 3.0) , from - global_position)
	if grounded == 0:
		return
	var f := -global_basis.z
	var fwd := linear_velocity.dot(f)
	var acc := 0.0
	if fwd < stats.top:
		acc += input.throttle * stats.accel
	acc -= input.brake * (stats.brake if fwd > 1.0 else 6.0)
	acc -= fwd * 0.04
	var side := linear_velocity.dot(global_basis.x)
	apply_central_force((f * acc - global_basis.x * side * 6.0) * mass)
	var yaw := -input.steer * clampf(fwd / 8.0, -1.0, 1.0) * lerpf(2.4, 0.9, clampf(fwd / 60.0, 0, 1))
	angular_velocity += global_basis.y * (yaw - angular_velocity.dot(global_basis.y)) * minf(delta * 8.0, 1.0)
	rpm = clampf(absf(fwd) / stats.top, 0.0, 1.0)


## Puts the car upright somewhere, stationary.
func place(t: Transform3D) -> void:
	global_transform = t
	linear_velocity = Vector3.ZERO; angular_velocity = Vector3.ZERO
	reset_physics_interpolation()


func take_damage(info: Dictionary) -> void:
	if dead:
		return
	armor -= float(info.amount)
	Entities.report_damage(entity_id, info.amount, info.get("source", 0), info.get("pos", global_position))
	if armor <= 0.0:
		dead = true
		Entities.report_destroyed(entity_id, info.get("source", 0))


func on_destroyed(killer_id: int) -> void:
	dead = true
	wrecked.emit(killer_id)


func on_net_event(_event_name: StringName, _args: Array) -> void: pass


func net_write() -> Array:
	return [global_position, global_basis.get_rotation_quaternion(), linear_velocity, input.steer, int(armor), nitro_active, siren, drifting, rpm]


func net_read(s: Array) -> void:
	smoother.push(s[0], s[1], s[2])
	input.steer = s[3]; armor = s[4]; nitro_active = s[5]; siren = s[6]; drifting = s[7]; rpm = s[8]
