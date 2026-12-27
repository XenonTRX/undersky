class_name Ship
extends RigidBody3D
## A flyable ship: player, pirate, patrol, ferry. Authority simulates, others interpolate.
## The maths and tuning are in ShipFlight, guns in ShipWeapons, the autopilot in ShipLanding, looks in ShipFx.

enum State { FLYING, LANDING, LANDED, DEAD }
enum Cruise { OFF, CHARGING, ON }

const TUMBLE_DECAY := 3.0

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
var stalled := false                ## out of energy off-altitude: the shard is dragging us home
var boosting := false               ## afterburner actually lit (input.boost is only the wish)
var coasting := false               ## engine kill in effect
var pad: LandingPad
var smoother: NetSmoother = ShipSmoother.new()
var model: Node3D
var disabled_until := 0.0           ## engine time (Ship.now()); EMP
var cruise_locked_until := 0.0      ## engine time; disruptor hit
var flare_until := 0.0              ## engine time; missiles lose this ship while now() is below it
var flare_ready_at := 0.0           ## engine time
var weapons: ShipWeapons
var fx: ShipFx

var _auth := true
var _t := 0.0                       ## own clock, runs with the simulation
var _spin := Vector3.ZERO           ## pitch, yaw, roll rates in the un-banked frame
var _tumble := Vector3.ZERO         ## world spin from knocks, dies away
var _vel := Vector3.ZERO            ## velocity asked for last tick; the solver has eaten it by the time we see a contact
var _hurt_at := -100.0
var _bounce_t := 0.0                ## engines go soft after a knock so it reads as one
var _bump_at := -1.0
var _pressed_t := 0.0
var _launch_t := 0.0
var _stall_k := 0.0
var _boost_lock := false
var _flare_held := false
var _exploded := false
var _landing: ShipLanding
var _body: PhysicsDirectBodyState3D
# flight stats, unpacked from the dictionary because they are read every tick
var _accel := 50.0
var _turn := 1.0
var _agility := 4.0
var _grip := 3.0
var _regen := 10.0
var _base_regen := 10.0
var _energy_max := 100.0
var _alt := 0.0
var _band := 60.0


func setup(data: Dictionary) -> void:
	spawn_data = data
	build = data.get("build", Db.default_ship_build(data.get("id", &"kestrel")))
	stats = Db.ship_stats(build)
	faction = data.get("faction", Tuning.FACTION_CREW)
	display_name = data.get("name", stats.name)
	owner_peer = int(data.get("owner_peer", 0))
	ai_role = data.get("ai", &"")
	hull = stats.hull; shield = stats.shield; energy = stats.energy
	_fill_racks()
	transform = data.get("xform", Transform3D.IDENTITY)
	state = State.LANDED if data.get("landed", false) else State.FLYING
	refresh_stats()


## Call after changing `stats` on a live ship.
func refresh_stats() -> void:
	_accel = stats.accel
	_turn = deg_to_rad(stats.turn)
	_agility = stats.agility
	_grip = ShipFlight.grip(_agility)
	_regen = stats.regen
	_base_regen = Db.SHIPS[StringName(build.id)].regen
	_energy_max = stats.energy
	_alt = stats.float_altitude
	_band = stats.float_band


func _ready() -> void:
	add_to_group(&"contacts")
	add_to_group(&"ships")
	_auth = is_multiplayer_authority()
	collision_layer = Tuning.LAYER_SHIPS
	collision_mask = Tuning.LAYER_WORLD | Tuning.LAYER_SHIPS
	gravity_scale = 0.0
	linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	angular_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	linear_damp = 0.0
	angular_damp = 0.0
	can_sleep = false
	continuous_cd = true # 300 m/s is 5 m a tick
	max_contacts_reported = 4
	mass = maxf(pow(float(stats.length), 2.0) * 60.0, 1000.0)
	freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	freeze = not _auth or state == State.LANDED
	fx = ShipFx.new()
	fx.name = "Rig"
	add_child(fx)
	fx.build_for(self)
	model = fx.model
	weapons = ShipWeapons.new(self)
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(fx.bounds.size.x * 0.86, maxf(fx.bounds.size.y * 0.8, 1.5), fx.bounds.size.z * 0.94)
	cs.shape = box
	cs.position = fx.bounds.get_center()
	add_child(cs)
	_body = PhysicsServer3D.body_get_direct_state(get_rid())


func _exit_tree() -> void:
	_claim(null)


static func now() -> float: return Time.get_ticks_msec() * 0.001
func velocity() -> Vector3:
	if not _auth: return smoother.velocity
	return _vel if freeze else linear_velocity
func speed() -> float: return velocity().length()
func is_local_player() -> bool: return owner_peer == Net.my_id()
## A repair kit: some hull, half a shield. Only on the peer that flies it, and never for a wreck.
func patch(share: float) -> void:
	if state == State.DEAD or not is_multiplayer_authority(): return
	hull = minf(hull + share * float(stats.hull), float(stats.hull))
	shield = maxf(shield, 0.5 * float(stats.shield))


func hull_ratio() -> float: return hull / float(stats.hull)
func shield_ratio() -> float: return shield / float(stats.shield)
func energy_ratio() -> float: return energy / float(stats.energy)
func altitude_offset() -> float: return global_position.y - _alt
func is_disabled() -> bool: return disabled_until > 0.0 and now() < disabled_until
func cruise_locked() -> bool: return cruise_locked_until > 0.0 and now() < cruise_locked_until
func flares_active() -> bool: return flare_until > 0.0 and now() < flare_until
## Metres off-altitude this ship can hold without ever running dry.
func hover_range() -> float: return ShipFlight.hover_range(_band, _regen, _base_regen)
func stop_distance() -> float: return ShipFlight.stop_distance(stats, speed())
## Height of the origin above the ground when parked.
func rest_height() -> float: return fx.rest_height


func _physics_process(delta: float) -> void:
	_t += delta
	if not _auth:
		if smoother.has_data():
			global_transform = smoother.sample(global_transform)
		cruise_charge = move_toward(cruise_charge, 0.0 if cruise == Cruise.OFF else 1.0, delta / Tuning.CRUISE_CHARGE_TIME)
	elif state == State.FLYING:
		_fly(delta)
	elif state == State.LANDING:
		_approach(delta)
	fx.tick(delta)


# ------------------------------------------------------------------ flight
func _fly(delta: float) -> void:
	var i := input
	var b := global_basis
	var fwd := -b.z
	var vel := linear_velocity
	var off := global_position.y - _alt
	var dead_stick := is_disabled()
	_bounce_t = maxf(_bounce_t - delta, 0.0)
	if _body.get_contact_count() > 0:
		vel = _touch(vel, delta)
		if state != State.FLYING:
			return # that was the end of it
	elif _pressed_t > 0.0:
		_pressed_t = maxf(_pressed_t - delta * 2.0, 0.0)

	# --- cruise
	if i.cruise and not dead_stick and not i.kill and not cruise_locked():
		cruise_charge = minf(cruise_charge + delta / Tuning.CRUISE_CHARGE_TIME, 1.0)
		cruise = Cruise.ON if cruise_charge >= 1.0 else Cruise.CHARGING
	elif cruise != Cruise.OFF:
		cruise = Cruise.OFF
		cruise_charge = 0.0
	var cruising := cruise == Cruise.ON

	# --- energy: one pool for the shard, the burner and the guns
	lift_strain = clampf((absf(off) - _band) / (Tuning.FLOAT_FULL - _band), 0.0, 1.0)
	if not i.boost or dead_stick: _boost_lock = false
	boosting = i.boost and not _boost_lock and not cruising and not dead_stick and energy > 0.0
	coasting = i.kill and not boosting
	var flow := _regen
	if not i.level: # letting the shard have its way is free
		flow -= lift_strain * ShipFlight.LIFT_COST * _base_regen
	if boosting:
		flow -= ShipFlight.BOOST_COST * _base_regen
	energy = clampf(energy + flow * delta, 0.0, _energy_max)
	if energy <= 0.0:
		_boost_lock = i.boost
		stalled = stalled or lift_strain > 0.0
	elif stalled and (lift_strain <= 0.0 or energy > _energy_max * ShipFlight.LIFT_RECOVER):
		stalled = false
	_stall_k = move_toward(_stall_k, 1.0 if stalled else 0.0, delta * 1.6)

	# --- where the engines want to go
	var top := Tuning.SHIP_SPEED * i.throttle
	if cruising: top = Tuning.CRUISE_SPEED
	elif boosting: top = Tuning.BOOST_SPEED
	var want := fwd * top
	var strafe := i.strafe
	if strafe != Vector2.ZERO:
		var side := ShipFlight.STRAFE_SPEED * (0.4 if cruising else 1.0)
		want = (want + (b.x * strafe.x + Vector3.UP * strafe.y) * side).limit_length(maxf(top, side))
	if _launch_t > 0.0:
		_launch_t -= delta
		want.y += ShipFlight.LAUNCH_KICK * clampf(_launch_t / ShipFlight.LAUNCH_TIME, 0.0, 1.0)
	if i.level:
		want.y = ShipFlight.shard_pull(off, lift_strain) * ShipFlight.LEVEL_HELP
	elif _stall_k > 0.0:
		var pull := ShipFlight.shard_pull(off, lift_strain)
		want.y = lerpf(want.y, (want.y * 0.1 if want.y * pull < 0.0 else want.y) + pull, _stall_k)

	if dead_stick:
		vel *= exp(-0.12 * delta)
	elif coasting:
		vel += (b.x * strafe.x + Vector3.UP * strafe.y) * (_accel * 0.4 * delta)
		if _stall_k > 0.0: vel.y = move_toward(vel.y, want.y, 30.0 * _stall_k * delta)
		var v := vel.length()
		if v > Tuning.BOOST_SPEED: # a coast out of cruise bleeds down to something you can fight at
			vel *= maxf(1.0 - 0.35 * delta, Tuning.BOOST_SPEED / v)
	else:
		vel = _thrust(vel, want, delta, cruising)
	linear_velocity = vel
	_vel = vel

	# --- attitude. Yaw and pitch act on axes with the auto-bank taken out, so a banked turn stays level.
	var rate := _turn
	if cruising: rate *= 0.28
	elif boosting: rate *= 0.8
	elif coasting: rate *= 1.2
	elif cruise == Cruise.CHARGING: rate *= 0.75
	var bank := atan2(-b.x.y, b.y.y)
	var auto := clampf(bank, -ShipFlight.BANK_BODY, ShipFlight.BANK_BODY)
	var ca := cos(auto)
	var sa := sin(auto)
	var steer := i.steer
	var roll: float
	if absf(i.roll) > 0.05:
		roll = i.roll * maxf(_turn * 1.7, 0.2)
	else:
		# Gain is a quarter of the angular response: the fastest that settles without overshooting.
		var upright := smoothstep(0.15, 0.5, sqrt(maxf(1.0 - fwd.y * fwd.y, 0.0))) * (1.0 - 0.7 * absf(steer.y))
		roll = clampf(angle_difference(bank, steer.x * ShipFlight.BANK_BODY) * _agility * 0.25, -0.9, 0.9) * upright
	if dead_stick:
		_spin *= exp(-0.4 * delta)
	else:
		var goal := Vector3(steer.y * rate, -steer.x * rate, roll)
		var snap := _agility if goal.length_squared() > _spin.length_squared() else _agility * 1.35 # stopping a turn is crisper than starting one
		_spin = _spin.lerp(goal, 1.0 - exp(-snap * delta))
	_tumble *= exp(-TUMBLE_DECAY * delta)
	angular_velocity = (b.x * ca + b.y * sa) * _spin.x + (b.y * ca - b.x * sa) * _spin.y + fwd * _spin.z + _tumble

	# --- everything else
	if shield < stats.shield and _t - _hurt_at > float(stats.shield_delay):
		shield = minf(shield + float(stats.shield_recharge) * delta, stats.shield)
	if i.fire or i.missile:
		weapons.tick(_t, dead_stick or cruising or stalled) # a shard running dry starves the guns first
	else:
		weapons.released()
	if i.flare and not _flare_held and now() >= flare_ready_at and not dead_stick:
		flare_ready_at = now() + ShipFlight.FLARE_COOLDOWN
		Entities.event(entity_id, &"flare")
	_flare_held = i.flare


## Swing the velocity round to where we want to go. Along that line it obeys the engines; across it, it slides.
func _thrust(vel: Vector3, want: Vector3, delta: float, cruising: bool) -> Vector3:
	var soft := 0.25 if _bounce_t > 0.0 else 1.0
	var was := vel.length()
	var top := want.length()
	var dir := want / top if top > 0.5 else (vel / was if was > 0.01 else -global_basis.z)
	var along := vel.dot(dir)
	var across := (vel - dir * along) * exp(-_grip * soft * (0.55 if cruising else 1.0) * delta)
	var gap := top - along
	var pull := _accel
	if gap > 0.0:
		if cruising: pull = ShipFlight.cruise_accel(_accel)
		elif boosting: pull = _accel * 2.0
		elif along < 0.0: pull = _accel * 1.5
	elif along > Tuning.BOOST_SPEED + 5.0:
		pull = ShipFlight.cruise_brake(_accel)
	elif input.throttle > 0.05 and along > Tuning.SHIP_SPEED:
		pull = ShipFlight.glide(_accel) # glide out of a burn instead of slamming the brakes
	else:
		pull = ShipFlight.brake(_accel)
	along += signf(gap) * minf(absf(gap), minf(pull * soft, absf(gap) * 5.0 + 2.0) * delta) # the last few m/s ease in
	var out := dir * along + across
	var now_speed := out.length()
	var cap := maxf(was, top)
	return out * (cap / now_speed) if now_speed > cap else out


## In contact with something. Glance off it, pay for it, and never end up leaning on it.
func _touch(vel: Vector3, delta: float) -> Vector3:
	var n := Vector3.ZERO
	var at := global_position
	var solid := false
	var other: Ship = null
	for k in _body.get_contact_count():
		var c := _body.get_contact_local_normal(k)
		var o := _body.get_contact_collider_object(k)
		if o is Ship: other = o
		else: solid = true
		at = _body.get_contact_collider_position(k)
		n += c
	if n.length_squared() < 0.0001:
		n = (global_position - at).normalized()
	n = n.normalized()
	if n.dot(global_position - at) < 0.0:
		n = -n
	var rel := _vel - (other.velocity() if other and not solid else Vector3.ZERO)
	var vn := -rel.dot(n)
	if solid:
		if vn > 0.0:
			# Bounce what we came in with, not what the solver left of it.
			vel = _vel + n * (vn * 1.32)
			vel -= (vel - n * vel.dot(n)) * clampf(vn / maxf(_vel.length(), 1.0), 0.0, 1.0) * 0.45
		var away := vel.dot(n)
		if away < 4.0:
			vel += n * (4.0 - away)
		_pressed_t += delta
		if _pressed_t > 0.9: # wedged: shove off, up and out
			_pressed_t = 0.0
			_bounce_t = 0.8
			vel = n * 14.0 + Vector3.UP * 9.0
	if vn > 4.0:
		_bounce_t = maxf(_bounce_t, clampf(vn / 60.0, 0.12, 0.5))
		# turn the nose along the surface rather than back into it
		var fwd := -global_basis.z
		var into := fwd.dot(n)
		if solid and into < 0.0:
			_tumble = fwd.cross((fwd - n * into).normalized()) * (0.9 * TUMBLE_DECAY)
	if other and not solid:
		_tumble = (_tumble + angular_velocity * 0.5).limit_length(2.0)
	if vn > ShipFlight.SAFE_BUMP and _t - _bump_at > 0.25:
		_bump_at = _t
		if vn > 18.0:
			drop_cruise()
		var amount := ShipFlight.impact_damage(vn)
		if other and not solid:
			amount *= clampf(2.0 * other.mass / (other.mass + mass), 0.15, 1.6)
		take_damage({amount = amount, source = other.entity_id if other else 0, pos = at, type = &"collision", dir = -n})
		Combat.fx.rpc(&"spark", at, clampf(vn / 20.0, 1.0, 6.0))
	return vel


func drop_cruise() -> void:
	input.cruise = false
	cruise = Cruise.OFF
	cruise_charge = 0.0


# ------------------------------------------------------------------ pads
## Starts the approach; touched_down fires when it is parked. A ship that is already LANDED is placed at once.
func land_on(p: LandingPad) -> void:
	if state == State.DEAD:
		return
	_claim(p)
	freeze = true
	drop_cruise()
	boosting = false; coasting = false; stalled = false
	if state == State.LANDED:
		global_transform = p.global_transform.translated_local(Vector3.UP * rest_height())
		reset_physics_interpolation()
		_parked()
		return
	_landing = ShipLanding.new(self, p)
	state = State.LANDING


func _approach(delta: float) -> void:
	lift_strain = move_toward(lift_strain, 0.0, delta)
	var before := global_position
	var done := _landing.step(delta)
	global_transform = _landing.pose
	_vel = (global_position - before) / delta
	if done:
		_parked()


func _parked() -> void:
	_landing = null
	state = State.LANDED
	_vel = Vector3.ZERO
	lift_strain = 0.0
	_stall_k = 0.0
	input.throttle = 0.0; input.kill = false; input.level = false
	hull = stats.hull; shield = stats.shield; energy = stats.energy # pads patch you up
	_fill_racks()
	touched_down.emit(pad)


func launch() -> void:
	if state != State.LANDED:
		return
	_claim(null)
	state = State.FLYING
	freeze = false
	_launch_t = ShipFlight.LAUNCH_TIME
	_vel = Vector3.UP * ShipFlight.LAUNCH_KICK
	linear_velocity = _vel
	angular_velocity = Vector3.ZERO
	_spin = Vector3.ZERO; _tumble = Vector3.ZERO


## Pads only know who is parked on them locally, so every peer keeps its own books from the state packets.
func _claim(p: LandingPad) -> void:
	if is_instance_valid(pad) and pad != p and pad.occupied_by == entity_id:
		pad.occupied_by = 0
	pad = p
	if p:
		p.occupied_by = entity_id


func _pad_code() -> int:
	return Db.ISLANDS.keys().find(pad.island_id) * 32 + pad.index + 1 if is_instance_valid(pad) else 0


func _pad_from(code: int) -> LandingPad:
	if code <= 0 or Game.world == null:
		return null
	@warning_ignore("integer_division")
	var isl: Island = Game.world.island(Db.ISLANDS.keys()[(code - 1) / 32])
	for p in isl.pads if isl else []:
		if p.index == (code - 1) % 32:
			return p
	return null


# ------------------------------------------------------------------ taking hits
func take_damage(info: Dictionary) -> void:
	if state == State.DEAD or state == State.LANDED: # a parked ship is under the pad's protection
		return
	var type: StringName = info.get("type", &"")
	if type == &"disruptor":
		drop_cruise()
		cruise_locked_until = now() + ShipFlight.DISRUPT_TIME
	elif type == &"emp":
		drop_cruise()
		disabled_until = now() + ShipFlight.EMP_TIME
	var w: Dictionary = Db.GUNS.get(type, Db.MISSILES.get(type, {}))
	var vs_shield := float(w.get("shield_mult", 1.0))
	var amount: float = info.amount
	var absorbed := minf(shield, amount * vs_shield)
	shield -= absorbed
	hull -= (amount - absorbed / vs_shield) * float(w.get("hull_mult", 1.0))
	_hurt_at = _t
	Entities.report_damage(entity_id, amount, info.get("source", 0), info.get("pos", global_position))
	if hull <= 0.0:
		hull = 0.0
		state = State.DEAD
		Entities.report_destroyed(entity_id, info.get("source", 0))


func on_destroyed(killer_id: int) -> void:
	state = State.DEAD
	if _exploded:
		return
	_exploded = true
	_vanish()
	Sfx.play_at(&"ship_explode", global_position, 4.0)
	Combat.fx(&"explosion", global_position, float(stats.length)) # already running on every peer, so not an rpc
	died.emit(killer_id)


func _vanish() -> void:
	visible = false
	collision_layer = 0
	collision_mask = 0
	set_deferred(&"freeze", true)
	_vel = Vector3.ZERO
	_claim(null)
	fx.silence()


func on_net_event(event_name: StringName, _args: Array) -> void:
	if event_name == &"flare":
		flare_until = now() + ShipFlight.FLARE_TIME
		fx.flares()


# ------------------------------------------------------------------ replication
func net_write() -> Array:
	var bits := int(state) | int(cruise) << 2 | int(boosting) << 4 | int(coasting) << 5 | int(is_disabled()) << 6 | int(stalled) << 7
	bits |= int(clampf(input.throttle, 0.0, 1.0) * 31.0) << 8
	bits |= int(lift_strain * 63.0) << 13
	bits |= int(energy_ratio() * 63.0) << 19
	bits |= int(clampf(input.steer.x * 0.5 + 0.5, 0.0, 1.0) * 62.0) << 25
	return [global_position, global_basis.get_rotation_quaternion(), velocity(), bits, int(ceilf(hull)), int(shield), Engine.get_physics_frames(), _pad_code()]


func net_read(s: Array) -> void:
	(smoother as ShipSmoother).push_at(s[6], s[0], s[1], s[2])
	var bits: int = s[3]
	var st := (bits & 3) as State
	if st == State.DEAD and state != State.DEAD:
		_vanish() # late joiners never get the bang
	state = st
	cruise = (bits >> 2 & 3) as Cruise
	boosting = bits >> 4 & 1
	coasting = bits >> 5 & 1
	disabled_until = now() + 0.2 if bits >> 6 & 1 else 0.0
	stalled = bits >> 7 & 1
	input.boost = boosting
	input.kill = coasting
	input.throttle = (bits >> 8 & 31) / 31.0
	lift_strain = (bits >> 13 & 63) / 63.0
	energy = (bits >> 19 & 63) / 63.0 * _energy_max
	input.steer.x = (bits >> 25 & 63) / 31.0 - 1.0
	hull = s[4]; shield = s[5]
	var p := _pad_from(s[7])
	if p != pad:
		_claim(p)


func _fill_racks() -> void:
	ammo.clear()
	for m: StringName in build.get("missiles", []):
		ammo.append(int(Db.MISSILES[m].ammo) if Db.MISSILES.has(m) else 0)
