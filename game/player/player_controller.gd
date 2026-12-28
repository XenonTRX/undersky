class_name PlayerController
extends Node3D
## The local human: owns one ship and one car, turns input into ShipInput/CarInput, handles landing,
## rolling out, loading up, interactions, dying and respawning. Exactly one per peer, never replicated.

enum Mode { NONE, FLYING, LANDED, DRIVING, DEAD }

var mode := Mode.NONE
var ship: Ship
var car: Car
var vehicle: Node3D
var camera: Camera3D
var target: Node3D                  ## locked contact (ship or car)
var near: Interactable
var hold := 0.0
var last_pad: LandingPad
var _respawn_at := -1.0
var _safe := Transform3D.IDENTITY
var _safe_t := 0.0
var _been := Vector3.INF             ## where the car last got anywhere, and how long the driver has been trying since
var _trying := 0.0
var off_road := false
var _been_on_road := false           ## since this car came out: a pad is not a road to fall from
var _fallen := 0.0                   ## s spent somewhere below the road
var _over_nothing := false
const LEDGE := 3.0                   ## m below the road from which one does not simply drive back up
const RESPAWN_TIME := 4.0
const TOW_FEE := 250


func _ready() -> void:
	Events.entity_spawned.connect(_on_spawned)
	Events.entity_despawned.connect(func(id: int) -> void:
		if target and target.entity_id == id: set_target(null))
	Events.entity_destroyed.connect(_on_destroyed)
	Events.loadout_changed.connect(_on_loadout_changed)
	Events.menu_closed.connect(func(_m: StringName) -> void: _on_loadout_changed())
	camera = ChaseCamera.new()
	add_child(camera)
	camera.make_current()


func begin() -> void:
	var island_id := StringName(Dev.opt("island", String(Profile.data.last_island)))
	if not Game.world.islands.has(island_id):
		island_id = &"halcyon"
	last_pad = _pad_for(island_id)
	spawn_ship(last_pad)


func speed() -> float: return vehicle.speed() if vehicle else 0.0
func active() -> bool: return not Game.in_menu and mode != Mode.DEAD and mode != Mode.NONE


## Each peer prefers a different pad so a crew never stacks up.
func _pad_for(island_id: StringName) -> LandingPad:
	var pads: Array[LandingPad] = Game.world.island(island_id).pads
	var slot := maxi(Net.roster.keys().find(Net.my_id()), 0)
	return pads[slot % pads.size()]


# ------------------------------------------------------------------ spawning
func spawn_ship(at: LandingPad) -> void:
	var data := {build = Profile.ship_build().duplicate(true), owner_peer = Net.my_id(), name = Net.callsign(Net.my_id()),
		faction = Tuning.FACTION_CREW, xform = at.global_transform.translated_local(Vector3.UP * 3.0), landed = true}
	if Dev.active and Dev.has("pos"):
		var p := Dev.opt("pos").split_floats(",")
		data.xform = Transform3D(Basis.IDENTITY, Vector3(p[0], p[1], p[2])); data.landed = false
	elif Dev.active and Dev.opt("mode") == "ship":
		data.xform = at.global_transform.translated_local(Vector3(0, 80, -60)); data.landed = false
	Entities.request_spawn(&"ship", data)


func _on_spawned(e: Node3D) -> void:
	if e.get("owner_peer") == null: return # crates and the like belong to nobody
	if int(e.get("owner_peer")) != Net.my_id() or e.get_multiplayer_authority() != Net.my_id():
		return
	if e is Ship:
		ship = e
		ship.touched_down.connect(_on_touched_down)
		if ship.state == Ship.State.LANDED:
			ship.land_on(last_pad)
			if Dev.active and Dev.opt("mode") == "car":
				roll_out.call_deferred()
		else:
			_set_mode(Mode.FLYING)
	elif e is Car:
		car = e
		_safe = car.global_transform; _been_on_road = false; _fallen = 0.0; _safe_t = 0.0
		_set_mode(Mode.DRIVING)


func _set_mode(m: Mode) -> void:
	mode = m
	vehicle = car if m == Mode.DRIVING else ship
	set_target(null)
	camera.follow(vehicle)
	Events.player_vehicle_changed.emit(vehicle)
	Events.player_mode_changed.emit(m)


# ------------------------------------------------------------------ ship <-> island
func _on_touched_down(p: LandingPad) -> void:
	last_pad = p
	Profile.data.last_island = p.island_id
	Profile.save()
	_set_mode(Mode.LANDED)
	Events.landed.emit(p.island_id, p)


func launch() -> void:
	if mode == Mode.LANDED:
		ship.launch()
		_set_mode(Mode.FLYING)
		Events.launched.emit(last_pad.island_id)


## The car as it leaves the garage: what was bought, plus plates with the driver's name.
func _my_car() -> Dictionary: return Profile.car_build().duplicate(true).merged(CarPlate.mine(), true)


func roll_out() -> void:
	if mode != Mode.LANDED:
		return
	Entities.request_spawn(&"car", {build = _my_car(), owner_peer = Net.my_id(),
		name = Net.callsign(Net.my_id()), faction = Tuning.FACTION_CREW, xform = last_pad.car_spawn()})


## Drive back up the ramp.
func load_up() -> void:
	if mode != Mode.DRIVING:
		return
	var old := car
	car = null
	_set_mode(Mode.LANDED)
	Entities.despawn(old.entity_id)


func can_load_up() -> bool:
	return mode == Mode.DRIVING and ship and car.global_position.distance_to(ship.global_position) < 32.0 and speed() < 14.0


func landing_candidate() -> LandingPad:
	if mode != Mode.FLYING or ship.state != Ship.State.FLYING or ship.speed() > LandingPad.CAPTURE_SPEED:
		return null
	var best: LandingPad = null
	var best_d := LandingPad.CAPTURE_RADIUS
	for p: LandingPad in get_tree().get_nodes_in_group(&"landing_pad"):
		var d := p.global_position.distance_to(ship.global_position)
		if p.occupied_by == 0 and d < best_d:
			best = p; best_d = d
	return best


# ------------------------------------------------------------------ per tick
func _physics_process(delta: float) -> void:
	if _respawn_at > 0.0 and _now() >= _respawn_at:
		_respawn_at = -1.0
		_respawn()
	if vehicle == null or not is_instance_valid(vehicle):
		return
	if active():
		if mode == Mode.FLYING:
			PilotInput.read(self, ship, delta)
		elif mode == Mode.DRIVING:
			DriverInput.read(self, car, delta)
	else:
		if car: car.input = CarInput.new()
		if ship: ship.input.fire = false; ship.input.missile = false; ship.input.steer = Vector2.ZERO
	_interactions(delta)
	if mode == Mode.DRIVING:
		_track_safe_spot(delta)
	elif mode == Mode.FLYING and ship.global_position.y < Tuning.WORLD_FLOOR:
		Entities.damage(ship.entity_id, {amount = 99999.0, source = 0, type = &"deep"})


func _interactions(delta: float) -> void:
	var prompt := ""
	var ratio := 0.0
	var f := Controls.key(&"interact")
	if not active():
		_drop_hold()
		Events.interact_prompt.emit("", 0.0)
		return
	var pressed := Input.is_action_just_pressed(&"interact")
	match mode:
		Mode.LANDED:
			prompt = "[%s] Roll out    [%s] Launch    [%s] Hangar" % [f, Controls.key(&"ship_throttle_up"), Controls.key(&"jobs")]
			if pressed: roll_out()
			elif Input.is_action_just_pressed(&"ship_throttle_up"): launch()
			elif Input.is_action_just_pressed(&"jobs"): Events.open_menu.emit(&"hangar", {island = last_pad.island_id})
		Mode.FLYING:
			var p := landing_candidate()
			if p:
				prompt = "[%s] Land at %s" % [f, Db.ISLANDS[p.island_id].name]
				if pressed:
					ship.land_on(p)
					pressed = false
		Mode.DRIVING:
			if can_load_up():
				prompt = "[%s] Load up" % f
				if pressed:
					load_up()
					pressed = false
	if prompt == "" or mode == Mode.DRIVING:
		var i := _nearest_interactable()
		if i != near:
			_drop_hold()
			near = i
		if near and prompt == "":
			prompt = "[%s] %s" % [("Hold " + f) if near.hold_time > 0.0 else f, near.prompt]
			if near.hold_time <= 0.0:
				if pressed: near.used.emit(self)
			elif Input.is_action_pressed(&"interact"):
				hold += delta
				ratio = hold / near.hold_time
				near.held.emit(self, ratio)
				if ratio >= 1.0:
					hold = 0.0
					near.used.emit(self)
			else:
				_drop_hold()
	if mode == Mode.DRIVING and prompt == "" and (going_nowhere() or (_fallen > 0.4 and _fallen < 15.0)):
		prompt = "[%s] Back on the road" % Controls.key(&"car_reset")
	Events.interact_prompt.emit(prompt, ratio)


## Foot down for a while and still in the same place, or lying on the roof.
func going_nowhere() -> bool: return _trying > 3.0


func _drop_hold() -> void:
	if hold > 0.0 and near and is_instance_valid(near):
		near.hold_broken.emit(self)
	hold = 0.0


func _nearest_interactable() -> Interactable:
	var best: Interactable = null
	var best_d := INF
	for i: Interactable in get_tree().get_nodes_in_group(&"interactable"):
		if i.usable_by(self):
			var d := i.global_position.distance_squared_to(vehicle.global_position)
			if d < best_d:
				best = i; best_d = d
	return best


## Remember the last good bit of road; come back to it after going over a ledge or off the island.
func _track_safe_spot(delta: float) -> void:
	var at := car.global_position
	if at.distance_to(_been) > 9.0:
		_been = at; _trying = 0.0
	elif car.input.throttle > 0.3 or car.input.brake > 0.3 or car.global_basis.y.y < 0.3: _trying += delta
	else: _trying = maxf(_trying - delta, 0.0)
	_safe_t -= delta
	if _safe_t <= 0.0:
		_safe_t = 0.25
		_look_for_road(at)
	if not off_road: _fallen = 0.0
	elif _fallen > 0.0 or (_been_on_road and _under(at) > LEDGE and car.grounded > 0): _fallen += delta
	var isl := Game.world.island(last_pad.island_id)
	if at.y < isl.global_position.y - 330.0 or _over_nothing:
		car.place(_way_back(at))
		_over_nothing = false; _fallen = 0.0
		Profile.earn(-mini(TOW_FEE, Profile.credits()))
		Events.notify.emit("Rescue drone: -%d cr" % TOW_FEE, &"bad")
	elif Input.is_action_just_pressed(&"car_reset") and active() and (off_road or speed() < 12.0 or going_nowhere()) and not (Races.running() and Races.course):
		var back := _way_back(at)
		car.place(back)
		if off_road: car.linear_velocity = -back.basis.z * 7.0 # rolling, so whoever is behind does not catch up at once
		_trying = 0.0; _fallen = 0.0; _safe_t = 0.0


func _look_for_road(at: Vector3) -> void:
	var n := Game.world.island(last_pad.island_id).roads.nearest(at, 60.0)
	off_road = true
	if not n.is_empty():
		var aside := Vector2(at.x - n.pos.x, at.z - n.pos.z).length()
		off_road = aside > n.edge.width * 0.5 + 4.0 or absf(at.y - n.pos.y) > 3.0
		if not off_road and car.grounded >= 4 and car.global_basis.y.y > 0.8: _safe = _on(n); _been_on_road = true
	_over_nothing = false
	if car.grounded == 0 and _under(at) > 45.0: # nothing down there but sky: no need to watch all of it
		var q := PhysicsRayQueryParameters3D.create(at, at + Vector3.DOWN * 400.0, Tuning.LAYER_WORLD)
		_over_nothing = car.get_world_3d().direct_space_state.intersect_ray(q).is_empty()


## How far below the last good bit of road.
func _under(at: Vector3) -> float: return _safe.origin.y - at.y


func _on(n: Dictionary) -> Transform3D:
	return Transform3D(Basis.looking_at(n.dir if n.dir.dot(-car.global_basis.z) > 0 else -n.dir), n.pos + Vector3.UP * 1.0)


## Where the car left the road, or the nearest road after a long drive across country.
func _way_back(at: Vector3) -> Transform3D:
	if Vector2(at.x - _safe.origin.x, at.z - _safe.origin.z).length() < 220.0: return _safe
	var n := Game.world.island(last_pad.island_id).roads.nearest(at, 400.0)
	return _safe if n.is_empty() else _on(n)


func set_target(e: Node3D) -> void:
	if target != e:
		target = e
		Events.target_changed.emit(e)


# ------------------------------------------------------------------ dying
func _on_destroyed(id: int, _killer: int) -> void:
	if target and is_instance_valid(target) and target.entity_id == id:
		set_target(null)
	if vehicle and is_instance_valid(vehicle) and vehicle.entity_id == id and mode != Mode.DEAD:
		mode = Mode.DEAD
		_respawn_at = _now() + RESPAWN_TIME
		Events.player_mode_changed.emit(mode)


## Also used by Heat when the crew is busted: back to the last pad, car gone, ship patched up.
func force_respawn(delay: float = 2.0) -> void:
	mode = Mode.DEAD
	Events.player_mode_changed.emit(mode)
	_respawn_at = _now() + delay


func _respawn() -> void:
	if car:
		var c := car; car = null
		Entities.despawn(c.entity_id)
	if ship == null or ship.state == Ship.State.DEAD or ship.state == Ship.State.FLYING:
		if ship:
			if ship.pad: ship.pad.occupied_by = 0
			var s := ship; ship = null; vehicle = null
			Entities.despawn(s.entity_id)
		spawn_ship(_pad_for(last_pad.island_id))
	else:
		_set_mode(Mode.LANDED)


## Garage changes apply by respawning whatever is parked.
func _on_loadout_changed() -> void:
	if Game.in_menu:
		return # one respawn when the shopping is done, not one per purchase
	if mode == Mode.LANDED and ship and ship.build.hash() != Profile.ship_build().hash():
		var s := ship; ship = null; vehicle = null; mode = Mode.NONE
		Entities.despawn(s.entity_id)
		last_pad.occupied_by = 0
		spawn_ship(last_pad)
	elif mode == Mode.DRIVING and car and car.build.hash() != _my_car().hash():
		var at := car.global_transform
		var c := car; car = null; vehicle = null; mode = Mode.NONE
		Entities.despawn(c.entity_id)
		Entities.request_spawn(&"car", {build = _my_car(), owner_peer = Net.my_id(),
			name = Net.callsign(Net.my_id()), faction = Tuning.FACTION_CREW, xform = at.translated(Vector3.UP * 0.5)})


func _now() -> float: return Time.get_ticks_msec() / 1000.0
