class_name Ship
extends RigidBody3D
## A flyable ship: player, pirate, patrol, ferry. Authority simulates, others interpolate.
## PLACEHOLDER flight model: the public API below is the contract.

enum State { FLYING, LANDING, LANDED, DEAD }
enum Cruise { OFF, CHARGING, ON }

signal died(killer_id: int)
signal touched_down(pad: LandingPad)

var entity_id := 0
var kind: StringName = &"ship"
var build: Dictionary = {}
var stats: Dictionary = {}
var faction: StringName = Tuning.FACTION_CREW
var display_name := ""
var owner_peer := 0                 ## >0 when a human flies it
var ai_role: StringName = &""       ## set for NPCs; AirDirector attaches the pilot
var spawn_data: Dictionary = {}

var input := ShipInput.new()
var state := State.FLYING
var cruise := Cruise.OFF
var cruise_charge := 0.0            ## 0..1
var hull := 1.0
var shield := 1.0
var energy := 1.0
var ammo: Array = []                ## per missile hardpoint
var lift_strain := 0.0              ## 0 floating free .. 1 fighting the shard as hard as it can
var pad: LandingPad
var smoother := NetSmoother.new()
var model: Node3D
var disabled_until := 0.0           ## engine time; EMP / disruptor


func setup(data: Dictionary) -> void:
	spawn_data = data
	build = data.get("build", Db.default_ship_build(data.get("id", &"kestrel")))
	stats = Db.ship_stats(build)
	faction = data.get("faction", Tuning.FACTION_CREW)
	display_name = data.get("name", stats.name)
	owner_peer = int(data.get("owner_peer", 0))
	ai_role = data.get("ai", &"")
	hull = stats.hull; shield = stats.shield; energy = stats.energy
	for m: StringName in build.get("missiles", []):
		ammo.append(int(Db.missile(m).ammo))
	transform = data.get("xform", Transform3D.IDENTITY)
	state = State.LANDED if data.get("landed", false) else State.FLYING


func _ready() -> void:
	add_to_group(&"contacts")
	add_to_group(&"ships")
	collision_layer = Tuning.LAYER_SHIPS
	collision_mask = Tuning.LAYER_WORLD | Tuning.LAYER_SHIPS
	gravity_scale = 0.0
	freeze = not is_multiplayer_authority()
	freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	var l: float = stats.length
	model = ModelLib.instance("res://assets/models/ships/%s.glb" % build.id, Vector3(l * 0.7, l * 0.2, l), build.paint)
	add_child(model)
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new(); b.size = Vector3(l * 0.6, l * 0.2, l * 0.9); cs.shape = b
	add_child(cs)


func speed() -> float: return linear_velocity.length() if is_multiplayer_authority() else smoother.velocity.length()
func velocity() -> Vector3: return linear_velocity if is_multiplayer_authority() else smoother.velocity
func is_local_player() -> bool: return owner_peer == Net.my_id()
func hull_ratio() -> float: return hull / float(stats.hull)
func shield_ratio() -> float: return shield / float(stats.shield)
func energy_ratio() -> float: return energy / float(stats.energy)
func altitude_offset() -> float: return global_position.y - float(stats.float_altitude)


func _physics_process(delta: float) -> void:
	if not is_multiplayer_authority():
		global_transform = smoother.sample(global_transform)
		return
	if state == State.LANDED:
		linear_velocity = Vector3.ZERO; angular_velocity = Vector3.ZERO
		return
	energy = minf(energy + stats.regen * delta, stats.energy)
	cruise_charge = move_toward(cruise_charge, 1.0 if input.cruise else 0.0, delta / Tuning.CRUISE_CHARGE_TIME)
	cruise = Cruise.ON if cruise_charge >= 1.0 else (Cruise.CHARGING if input.cruise else Cruise.OFF)
	var spd := Tuning.CRUISE_SPEED if cruise == Cruise.ON else (Tuning.BOOST_SPEED if input.boost else Tuning.SHIP_SPEED * input.throttle)
	var want := -global_basis.z * spd + global_basis * Vector3(input.strafe.x, input.strafe.y, 0) * 30.0
	linear_velocity = linear_velocity.move_toward(want, stats.accel * (3.0 if cruise == Cruise.ON else 1.0) * delta)
	var t := deg_to_rad(stats.turn)
	var w := global_basis * Vector3(input.steer.y * t, -input.steer.x * t, -input.roll * t)
	angular_velocity = angular_velocity.lerp(w, 1.0 - exp(-stats.agility * delta))


func land_on(p: LandingPad) -> void:
	pad = p
	p.occupied_by = entity_id
	state = State.LANDED
	global_transform = p.global_transform.translated_local(Vector3.UP * 3.0)
	reset_physics_interpolation()
	touched_down.emit(p)


func launch() -> void:
	if pad: pad.occupied_by = 0
	pad = null
	state = State.FLYING
	linear_velocity = Vector3.UP * 25.0


func take_damage(info: Dictionary) -> void:
	if state == State.DEAD:
		return
	var left: float = info.amount
	var s := minf(shield, left)
	shield -= s; left -= s
	hull -= left
	Entities.report_damage(entity_id, info.amount, info.get("source", 0), info.get("pos", global_position))
	if hull <= 0.0:
		state = State.DEAD
		Entities.report_destroyed(entity_id, info.get("source", 0))


func on_destroyed(killer_id: int) -> void:
	state = State.DEAD
	visible = false
	died.emit(killer_id)


func on_net_event(_event_name: StringName, _args: Array) -> void: pass


func net_write() -> Array:
	return [global_position, global_basis.get_rotation_quaternion(), linear_velocity, state, cruise, int(hull), int(shield), input.boost]


func net_read(s: Array) -> void:
	smoother.push(s[0], s[1], s[2])
	state = s[3]; cruise = s[4]; hull = s[5]; shield = s[6]; input.boost = s[7]
