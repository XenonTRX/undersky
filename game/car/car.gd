class_name Car
extends RigidBody3D
## A drivable car: player, traffic, police, racer. Forward is -Z, the origin sits on the ground under the
## middle of the wheelbase. Whoever has authority simulates it, everyone else interpolates.
##
## How it drives. Four ray springs carry the body, so pitch, roll and jumps are real. Steering is arcade: below the
## grip limit the nose goes where you point it. Beyond it the car is in a managed drift, where the thing being
## controlled is the slip ANGLE, not the tyre forces. That is why it holds 30-45 degrees and cannot spin itself.
##
## Drivers write `input` every tick. Directors set `lod` to LOD_SIMPLE for cars far from every player.

signal wrecked(killer_id: int)
## Any solid contact worth reacting to. impulse in N*s (a 30 m/s head-on in a Stray is about 33 000).
signal hit_something(impulse: float, other: Node)
## Banked, chained or lost drift, for anything that wants more than Events.drift_scored.
signal gadget_used(gadget: StringName)

const LOD_FULL := 0                 ## four wheels, drifting, damage detail
const LOD_SIMPLE := 1               ## one ray, no drifting. Turns itself full for a few seconds when something hits it
const WHEEL_RADIUS := 0.34

# --- identity and contract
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
var gear := 1                       ## 1..6, 0 while reversing
var drifting := false
var slip := 0.0                     ## 0..1 how sideways we are
var slip_angle := 0.0               ## radians, + when the nose points left of where we are going
var grounded := 0                   ## wheels touching
var braking := false
var gadget_ready_at := 0.0          ## all *_at and *_until times are on Car.now()
var disabled_until := 0.0           ## EMP: no engine, heavy steering
var spiked_until := 0.0             ## shredded tyres
var jammer_until := 0.0             ## radio jammer running; read by the police
var oiled_until := 0.0
var dead := false
var siren := false
var lod := LOD_FULL: set = set_lod
var smoother := NetSmoother.new()
var model: Node3D
var stunts: CarStunts               ## only on the local player's car: drift chain, near misses, airtime
var fx: CarFx

# --- read by CarFx
var wheel_offset := PackedFloat32Array([0, 0, 0, 0])   ## hub height relative to rest, metres
var hubs: PackedVector3Array = [Vector3(-0.8, 0.34, -1.35), Vector3(0.8, 0.34, -1.35), Vector3(-0.8, 0.34, 1.35), Vector3(0.8, 0.34, 1.35)] ## fl fr rl rr
var wheelspin := 0.0                ## 0..1 driven wheels breaking loose

# --- handling constants shared by every car; the per-car character comes from _tune()
const G := Tuning.CAR_GRAVITY
const RAY_UP := 0.34                ## ray starts this far above the hub, so steps up to a high kerb are felt
const BUMP := 0.15                  ## travel before the bump stops
const DOWNFORCE := 0.0022           ## extra load per (m/s)^2; about half a g at 65 m/s
const LEDGE := 1.05                 ## highest step a car can bounce up
const TURN_RADIUS := 5.6            ## tightest circle at parking speed
const REVERSE_SPEED := 15.0
const GEARS: PackedFloat32Array = [0.17, 0.31, 0.47, 0.64, 0.82, 1.0]
const NITRO_TOP := 0.20             ## extra top speed on nitrous
const HIT_MIN := 1.4                ## m/s of unexplained velocity change that counts as a collision
const RIGHTING_DELAY := 0.8

var _mine := true
var _human := false
var _top := 60.0
var _accel := 12.0
var _brake := 26.0
var _grip := 1.0
var _loose := 0.3                   ## the drift stat
var _nitro_power := 1.0
var _agility := 1.0                 ## lighter and grippier cars turn in faster
var _drift_angle := 0.6             ## slip angle at full lock, radians
var _spring := 36.0                 ## per wheel, acceleration per metre
var _damper := 2.5
var _rest := 0.13                   ## static spring compression
var _antiroll := 60.0
var _ray_len := 0.8
var _ray_from: PackedVector3Array = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
var _ray := PhysicsRayQueryParameters3D.new()
var _inertia := Vector3(1.7, 1.9, 0.75) ## per kg
var _v_set := Vector3.ZERO          ## velocity we left the last tick with; any difference is a collision
var _v_pre := Vector3.ZERO
var _stamp := -1
var _drift_dir := 1.0               ## +1 sliding round a left-hander
var _drift_t := 0.0
var _neutral := 0.0                 ## s with the wheel centred mid-drift
var _snap := 0.0                    ## s left of the grip-bites-back kick on drift exit
var _loaded_t := 0.0                ## s spent cornering hard on the throttle; lifting then swings the tail
var _power_t := 0.0
var _rattle := 0.0                  ## 0..1 knocked loose by a hit, tyres and steering come back as it fades
var _kick := 0.0                    ## s left of the first punch of nitrous
var _shift := 0.0
var _flip_t := 0.0
var _still_t := 0.0
var _hop_t := 0.0                   ## s left of climbing a ledge
var _hop_v := Vector3.ZERO          ## speed to carry over its edge
var _inside: Car = null            ## a car we were dropped on top of: we slide out of each other instead of exploding
var _nosed_t := 0.0                 ## s spent pushing against something without moving
var _air_t := 0.0
var _gadget_was := false
var _promoted := 0.0                ## s of full simulation left on a simple car that was hit
var _ground_n := Vector3.UP
var _ground_p := Vector3.ZERO
var _ground_age := 0
var _has_ground := false
var _hit_cool := 0.0
var _nudge_v := Vector3.ZERO        ## remote cars: local guess at a shove until the owner's state arrives
var _nudge_p := Vector3.ZERO


static func now() -> float: return Time.get_ticks_msec() / 1000.0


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
	if data.has("lod"): lod = int(data.lod)
	elif ai_role == &"traffic": lod = LOD_SIMPLE


func _ready() -> void:
	add_to_group(&"contacts")
	add_to_group(&"cars")
	collision_layer = Tuning.LAYER_CARS
	collision_mask = Tuning.LAYER_WORLD | Tuning.LAYER_CARS | Tuning.LAYER_PROPS
	_mine = is_multiplayer_authority()
	_human = owner_peer != 0
	_tune()
	mass = stats.mass
	inertia = _inertia * mass
	gravity_scale = 0.0             # we integrate CAR_GRAVITY ourselves so collisions stand out in the velocity
	linear_damp_mode = DAMP_MODE_REPLACE; linear_damp = 0.0
	angular_damp_mode = DAMP_MODE_REPLACE; angular_damp = 0.0
	center_of_mass_mode = CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0, 0.42, 0)
	max_contacts_reported = 4
	continuous_cd = _human
	freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	freeze = not _mine
	var pm := PhysicsMaterial.new()
	pm.friction = 0.18              # walls scrub speed, they never grab
	pm.bounce = 0.12
	physics_material_override = pm

	model = ModelLib.instance("res://assets/models/cars/%s.glb" % build.id, Vector3(1.9, 1.1, 4.3), build.get("paint", Color.WHITE))
	add_child(model)
	CarLook.apply(model, build)
	var found := ModelLib.markers(model, "wheel_")
	if found.size() == 4:
		for i in 4: hubs[i] = found[i].origin
	for i in 4:
		_ray_from[i] = hubs[i] + Vector3.UP * RAY_UP
	_ray_len = RAY_UP + hubs[0].y + _rest
	_ray.collision_mask = Tuning.LAYER_WORLD
	_ray.exclude = [get_rid()]
	var cs := CollisionShape3D.new()
	cs.shape = CarLook.hull(model, build.id)
	add_child(cs)
	_v_set = linear_velocity
	if _mine and is_local_player() and _human:
		stunts = CarStunts.new(self)
	fx = CarFx.new()
	fx.car = self
	add_child(fx)


## Turns the six Db stats into handling. Each stat drives something you can feel on its own.
func _tune() -> void:
	_top = stats.top; _accel = stats.accel; _brake = stats.brake
	_grip = stats.grip; _loose = stats.drift
	_nitro_power = stats.get("nitro_power", 1.0)
	_agility = clampf(sqrt(1250.0 / float(stats.mass)) * lerpf(0.85, 1.15, clampf((_grip - 0.9) / 0.5, 0.0, 1.0)), 0.45, 1.25)
	_drift_angle = deg_to_rad(lerpf(27.0, 46.0, _loose))
	# Grippy cars are stiff and flat, heavy ones wallow.
	var freq := lerpf(1.55, 2.3, clampf((_grip - 0.9) / 0.5, 0.0, 1.0)) * clampf(sqrt(1300.0 / float(stats.mass)), 0.8, 1.08)
	var omega := TAU * freq
	_spring = omega * omega / 4.0
	_damper = 2.0 * 0.42 * omega / 4.0
	_rest = G / (omega * omega)
	_antiroll = omega * omega * 0.35


func speed() -> float: return velocity().length()
func velocity() -> Vector3: return linear_velocity if _mine else smoother.velocity
func is_local_player() -> bool: return owner_peer == Net.my_id()
func armor_ratio() -> float: return armor / float(stats.armor)
func nitro_ratio() -> float: return nitro / maxf(float(stats.nitro), 0.01)
func spiked() -> bool: return spiked_until > now()
func disabled() -> bool: return dead or disabled_until > now()
func top_speed() -> float: return _top


func set_lod(v: int) -> void:
	lod = v
	if v == LOD_SIMPLE:
		drifting = false; slip = 0.0; slip_angle = 0.0; nitro_active = false; wheelspin = 0.0
		wheel_offset.fill(0.0)


func _physics_process(delta: float) -> void:
	if not _mine:
		_follow_remote(delta)
		return
	if freeze:
		_v_set = Vector3.ZERO
		return
	if _inside:
		_promoted = maxf(_promoted, 0.1)
		if not is_instance_valid(_inside) or not _overlaps(_inside, 0.15):
			if is_instance_valid(_inside): remove_collision_exception_with(_inside)
			_inside = null
	elif _human:
		_feel_inside()
	if _promoted > 0.0:
		_promoted -= delta
	if lod == LOD_SIMPLE and _promoted <= 0.0:
		_sim_simple(delta)
	else:
		_sim(delta)
	if input.gadget != _gadget_was:
		_gadget_was = input.gadget
		if input.gadget:
			use_gadget()
	if stunts:
		stunts.tick(delta)


# ================================================================== full simulation
func _sim(dt: float) -> void:
	var v := linear_velocity
	var w := angular_velocity
	_v_pre = _v_set; _stamp = Engine.get_physics_frames()
	var struck := v - _v_set
	if _hop_t > 0.0:
		# The face of the ledge eats our speed until the nose is above it: keep asking for it back.
		_hop_t -= dt
		var along := _hop_v.normalized()
		v += along * maxf(_hop_v.length() - v.dot(along), 0.0)
		v.y = minf(v.y, maxf(_v_set.y, 0.5))        # the edge must not kick the nose into a somersault
		w = w * exp(-9.0 * dt) + global_basis.y.cross(Vector3.UP) * 30.0 * dt
	elif struck.length_squared() > HIT_MIN * HIT_MIN:
		v = _on_struck(struck, v)
	var thr := input.throttle
	var brk := input.brake
	var still := _inside == null and thr == 0.0 and brk == 0.0 and grounded == 4 and not dead and v.length_squared() < 0.01 and w.length_squared() < 0.0025 and struck.length_squared() < 0.01
	_still_t = _still_t + dt if still else 0.0
	if _still_t > 0.6:                 # long enough that the springs have settled, not just the top of a bounce
		# Parked: hold still and let the body sleep instead of integrating noise.
		if not sleeping:
			linear_velocity = Vector3.ZERO; angular_velocity = Vector3.ZERO
			sleeping = true
		_v_set = Vector3.ZERO
		drifting = false; slip = 0.0; slip_angle = 0.0; nitro_active = false; braking = false
		rpm = move_toward(rpm, 0.12, dt)
		return
	_rattle = maxf(_rattle - dt * 1.3, 0.0)
	_hit_cool -= dt
	# Leaning on a ledge from a standstill never registers as a hit, so look for one after a moment.
	_nosed_t = _nosed_t + dt if maxf(thr, brk) > 0.3 and v.length_squared() < 1.0 and not dead else 0.0
	if _nosed_t > 0.3:
		_nosed_t = 0.0
		var push_dir := -global_basis.z if thr >= brk else global_basis.z
		v = _hop_ledge(push_dir, global_position + push_dir * 2.2, v)

	var xf := global_transform
	var bs := xf.basis
	var up := bs.y
	var com := xf * center_of_mass
	v.y -= G * dt

	# --- springs
	var push := Vector3.ZERO
	var twist := Vector3.ZERO
	var n_sum := Vector3.ZERO
	var touching := 0
	var x_left := 0.0
	var x_right := 0.0
	var space := get_world_3d().direct_space_state
	for i in 4:
		var from := xf * _ray_from[i]
		_ray.from = from
		_ray.to = from - up * _ray_len
		var hit := space.intersect_ray(_ray)
		var x := 0.0
		if not hit.is_empty():
			var n: Vector3 = hit.normal
			if n.dot(up) > 0.5:
				var p: Vector3 = hit.position
				x = _ray_len - from.distance_to(p)
				var r := p - com
				var a := _spring * x - _damper * (v + w.cross(r)).dot(n)
				if x > _rest + BUMP:
					a += _spring * 7.0 * (x - _rest - BUMP)
				a = clampf(a, 0.0, G * 2.0)
				push += n * a
				twist += r.cross(n * a)
				n_sum += n
				touching += 1
		wheel_offset[i] = x - _rest
		if i & 1: x_right += x
		else: x_left += x
	var landed := touching > 0 and grounded == 0
	grounded = touching

	if touching > 0:
		if landed:
			_hop_t = 0.0
			_on_landed(-v.dot(n_sum.normalized()))
		_air_t = 0.0
		var n := n_sum / float(touching)
		var fwd := -bs.z
		fwd = (fwd - n * fwd.dot(n)).normalized()
		var yaw := w.dot(up)
		var tyre := _tyres(dt, v, yaw, n, fwd, fwd.cross(n), thr, brk)
		push += tyre
		# Tyre forces act at the road, below the centre of mass: that is the lean and the dive.
		twist += (n * -0.62).cross(tyre)
		v += push * dt
		var spin := twist * bs         # world -> body (transposed multiply)
		spin.z -= (x_left - x_right) * _antiroll
		spin.y = 0.0
		w += bs * (spin / _inertia) * dt
		var tilt := w - up * w.dot(up)
		w = tilt * exp(-1.6 * dt) + up * _yaw_out
	else:
		_air_t += dt
		w = _fly(dt, v, w, bs)
		_coast_engine(dt, thr)
	if touching < 3 and up.y < 0.5:
		_self_right(dt, v, bs)
		if _flip_t > RIGHTING_DELAY:
			w = _righting_spin(bs)
			v = Vector3(v.x * 0.96, maxf(v.y, 1.6 if up.y < 0.2 else v.y), v.z * 0.96)
	else:
		_flip_t = 0.0

	if _inside:
		var out := _way_out(_inside)
		v += out * maxf(2.4 - v.dot(out), 0.0)
	linear_velocity = v
	angular_velocity = w
	_v_set = v


var _yaw_out := 0.0


## Everything the four contact patches do to the car, as one acceleration in the road plane. Sets _yaw_out.
func _tyres(dt: float, v: Vector3, yaw: float, n: Vector3, fwd: Vector3, right: Vector3, thr: float, brk: float) -> Vector3:
	var t_now := now()
	var steer := input.steer
	var hand := input.handbrake
	var vf := v.dot(fwd)
	var vs := v.dot(right)
	var sp := sqrt(vf * vf + vs * vs)
	var top := _top
	if t_now < disabled_until or dead:
		thr = 0.0; steer *= 0.45; hand = false
	var traction := grounded * 0.25
	var grip := (_grip * G + DOWNFORCE * vf * vf) * traction * (1.0 - 0.7 * _rattle)
	if t_now < spiked_until:
		grip *= 0.5; top *= 0.55
	var oiled := t_now < oiled_until
	if oiled:
		grip *= 0.16
	var beta := atan2(vs, maxf(absf(vf), 0.6)) if sp > 1.5 else 0.0

	# --- engine, brakes, reverse
	var ahead := 0.0
	if vf < -1.0 and thr > 0.0:
		ahead = _brake * thr * traction
		rpm = move_toward(rpm, 0.6, dt * 3.0)
	else:
		ahead = _engine(dt, vf, sp, thr, top) * traction
	braking = false
	if brk > 0.0:
		if vf > 1.0:
			ahead -= _brake * brk * traction * (0.35 if oiled else 1.0)
			braking = true
		elif thr < 0.05:
			ahead -= 9.0 * brk * clampf(1.0 + vf / REVERSE_SPEED, 0.0, 1.0)
			gear = 0
	if hand and vf > 0.5 and not drifting:
		ahead -= 9.0 * traction
		braking = true
	if thr < 0.05 and brk < 0.05:
		if sp < 0.8:
			_yaw_out = yaw * exp(-12.0 * dt)
			return -(fwd * vf + right * vs) / dt * 0.5   # static friction: park on a slope
		ahead -= signf(vf) * (1.6 + absf(vf) * 0.055)

	_snap = maxf(_snap - dt, 0.0)
	_update_drift_state(dt, steer, hand, thr, brk, sp, vf, beta, yaw, grip, oiled)
	slip_angle = beta
	slip = clampf(absf(beta) / 0.75, 0.0, 1.0) * smoothstep(2.0, 6.0, sp)

	if drifting:
		return _drift(dt, v, yaw, n, steer, hand, thr, brk, sp, beta, grip, ahead)

	# --- gripping
	var reach := minf(absf(vf) / TURN_RADIUS, grip * 0.96 / maxf(sp, 4.0))
	var want := -steer * reach * signf(vf)
	if absf(beta) > 0.07 and vf > 0.0:
		want -= (beta - signf(beta) * 0.07) * 2.6 * (0.3 if oiled else 1.0)   # the nose follows the slide back: countersteer assist
	var hands := (1.0 - _rattle * 0.92) * (0.35 if oiled else 1.0) * _agility
	var resp := lerpf(13.0, 7.5, clampf(sp / 60.0, 0.0, 1.0)) * hands
	_yaw_out = yaw + clampf((want - yaw) * minf(resp * dt, 1.0), -10.0 * hands * dt, 10.0 * hands * dt)
	var hold := grip * (1.0 - 0.22 * brk) * (1.3 if _snap > 0.0 else 1.0)
	var side := clampf(-vs / (0.05 if _snap > 0.0 else 0.085), -hold, hold)
	if _snap > 0.0:
		ahead += 6.5 * thr          # what the tyres stop wasting sideways comes back as shove
	return fwd * ahead + right * side


## Decides when a slide starts, flips over and ends. Only humans get lift-off and power slides: AI drivers
## ask for a drift explicitly with the handbrake, so they never surprise themselves.
func _update_drift_state(dt: float, steer: float, hand: bool, thr: float, brk: float, sp: float, vf: float, beta: float, yaw: float, grip: float, oiled: bool) -> void:
	if not drifting:
		if grounded < 3 or vf < 7.0 or oiled:
			_power_t = 0.0; _loaded_t = 0.0
			return
		var turning := absf(steer)
		var start := 0.0
		if hand and (turning > 0.12 or absf(beta) > 0.14):
			start = -signf(steer) if turning > 0.12 else signf(beta)
			_yaw_out = yaw
		elif _human:
			var loaded := absf(yaw) * sp > grip * 0.7 and signf(yaw) == -signf(steer)
			_loaded_t = _loaded_t + dt if loaded and thr > 0.5 else maxf(_loaded_t - dt * 1.5, 0.0) if loaded else 0.0
			# Lift-off swings the tail, but only out of a corner already taken hard on the throttle: braking for a
			# bend and turning in is what everybody does all day, and has to stay tidy.
			if turning > 0.55 and sp > 19.0 and loaded and thr < 0.2 and _loaded_t > 0.3 and (brk < 0.3 or _loose > 0.5):
				start = -signf(steer)
			if start == 0.0 and thr > 0.85 and turning > 0.9 and sp > 7.0 and sp < 26.0 and _accel * _loose > 6.5:
				_power_t += dt
				if _power_t > lerpf(0.9, 0.35, _loose):
					start = -signf(steer)        # loose, strong cars light up the rears on their own
			else:
				_power_t = 0.0
			if start == 0.0 and absf(beta) > 0.42 and thr > 0.3:
				start = signf(beta)              # already sideways from a knock: catch it as a drift
		if start != 0.0:
			drifting = true
			_drift_dir = start; _drift_t = 0.0; _power_t = 0.0
		return
	_drift_t += dt
	var into := -steer * _drift_dir
	var angle := beta * _drift_dir
	if sp < 5.5 or vf < -1.0 or grounded < 2:
		drifting = false
	elif angle < 0.26 and thr < 0.2 and not hand and _drift_t > 0.5:
		drifting = false                 # no throttle, no slide
	elif angle < 0.12 and _drift_t > 0.3:
		if into < -0.45 and thr > 0.25 and sp > 9.0 and (hand or _loose > 0.5):
			_drift_dir = -_drift_dir; _drift_t = 0.0          # flick straight into the next one
		elif into < 0.5 or thr < 0.2:
			drifting = false
	if not drifting and sp > 9.0 and grounded >= 3:
		_snap = 0.34


func _drift(dt: float, v: Vector3, yaw: float, n: Vector3, steer: float, hand: bool, thr: float, brk: float, sp: float, beta: float, grip: float, ahead: float) -> Vector3:
	var travel := v - n * v.dot(n)
	travel = travel / maxf(sp, 0.1)
	var left := n.cross(travel)
	var into := -steer * _drift_dir
	var angle := beta * _drift_dir
	# Steering picks the angle: full lock holds the car's natural angle, neutral lets it close, opposite lock snaps it shut.
	var goal := lerpf(_drift_angle * 0.34, _drift_angle, into) if into >= 0.0 else lerpf(_drift_angle * 0.34, -_drift_angle * 0.6, -into)
	_neutral = _neutral + dt if absf(into) < 0.15 else 0.0
	goal *= exp(-4.0 * maxf(_neutral - 0.12, 0.0))   # hands off: it closes by itself
	if hand and into > -0.3:
		goal += 0.26
	else:
		goal *= lerpf(0.4, 1.0, thr)
	if brk > 0.0:
		goal *= 1.0 - 0.35 * brk
	# The path bends toward the nose. Steering tightens or opens it.
	var bend := grip * lerpf(0.74, 0.92, _loose) * clampf(angle / 0.42, 0.0 if into < 0.0 else 0.4, 1.0) * (0.66 + 0.34 * into)
	# Never turn less sharply than gripping would have: starting a slide must not cost the corner.
	bend = maxf(bend, grip * 0.92 * into)
	# Street corners need a tighter arc than sweepers: slow slides bite harder, and the handbrake pivots.
	bend *= lerpf(1.5, 1.0, smoothstep(13.0, 32.0, sp)) * (1.15 if hand else 1.0)
	var hands := (1.0 - _rattle * 0.85) * _agility
	var rate := bend * _drift_dir / maxf(sp, 6.0) + (goal * _drift_dir - beta) * lerpf(4.4, 5.6, _loose) * hands
	rate = clampf(rate, -3.3, 3.3)
	var bite := (22.0 if _drift_t < 0.25 else 13.0) * hands
	_yaw_out = yaw + clampf((rate - yaw) * minf(11.0 * dt, 1.0), -bite * dt, bite * dt)
	var s := sin(beta)
	# Sideways costs speed, more the faster you go, so every car settles at a drift speed that fits a street.
	var drag := grip * lerpf(0.98, 0.62, _loose) * s * s * (0.55 + sp / 42.0)
	if hand: drag += 9.0
	var along := ahead * cos(beta) - drag
	wheelspin = 1.0 if thr > 0.3 or hand else 0.4
	return left * (bend * _drift_dir) + travel * along


## Longitudinal acceleration from the engine, plus the gearbox and nitrous that go with it.
func _engine(dt: float, vf: float, sp: float, thr: float, top: float) -> float:
	var was := nitro_active
	nitro_active = input.nitro and thr > 0.1 and nitro > (0.0 if was else 0.2) and spiked_until < now()
	if nitro_active:
		nitro = maxf(nitro - dt, 0.0)
		if not was: _kick = 0.4
	elif not _human and nitro < float(stats.nitro):
		nitro += dt * 0.12               # AI bottles refill on their own; players earn it
	_kick = maxf(_kick - dt, 0.0)
	var r := vf / top
	_gearbox(dt, r, sp, thr)
	var room := 1.0 - r * absf(r)
	var a := 0.0
	if thr > 0.0:
		a = _accel * thr * (room if room > 0.0 else room * 0.4)
		a *= (0.35 if _shift > 0.0 else 1.0 + 0.09 * sin(rpm * PI))
	if nitro_active:
		var rn := vf / (top * (1.0 + NITRO_TOP * _nitro_power))
		a += 11.5 * _nitro_power * clampf(1.0 - rn * rn * rn * rn, -0.2, 1.0) + 26.0 * _kick
	wheelspin = move_toward(wheelspin, 1.0 if thr > 0.9 and gear == 1 and vf < 7.0 and _accel > 11.0 else 0.0, dt * 6.0)
	return a


func _gearbox(dt: float, r: float, sp: float, thr: float) -> void:
	_shift = maxf(_shift - dt, 0.0)
	gear = maxi(gear, 1)
	if _shift <= 0.0:
		if gear < 6 and r > GEARS[gear - 1] * 0.985:
			gear += 1; _shift = 0.15
			if fx: fx.on_shift(true)
		elif gear > 1 and r < GEARS[gear - 2] * 0.8:
			gear -= 1; _shift = 0.08
			if fx: fx.on_shift(false)
	var want := clampf(r / GEARS[gear - 1], 0.0, 1.0)
	if sp < 3.0 and input.handbrake: want = thr
	want = maxf(want, 0.12 + 0.3 * wheelspin * thr)
	if drifting: want = clampf(want + 0.18 * thr, 0.0, 1.0)
	rpm = lerpf(rpm, want, 1.0 - exp(-(22.0 if _shift > 0.0 else 12.0) * dt))


func _coast_engine(dt: float, thr: float) -> void:
	rpm = lerpf(rpm, 0.95 if thr > 0.1 else 0.2, 1.0 - exp(-4.0 * dt))
	nitro_active = false; braking = false
	wheelspin = 0.0


## Airborne: a hint of control and a quiet hand that brings the wheels round to face the ground.
func _fly(dt: float, v: Vector3, w: Vector3, bs: Basis) -> Vector3:
	var up := bs.y
	var glide := v.normalized() if v.length_squared() > 25.0 else -bs.z
	# Follow the arc a little so the nose drops with the car.
	var level := (Vector3.UP - glide * clampf(glide.y, -0.45, 0.35) * 0.7).normalized()
	var fix := up.cross(level)
	var acc := fix * 9.0 - (w - up * w.dot(up)) * 2.6 - up * w.dot(up) * 0.7
	acc += up * (-input.steer * 1.7) + bs.x * ((input.brake - input.throttle * 0.35) * 1.5)
	if drifting: drifting = false
	slip_angle = 0.0; slip = 0.0
	return w + acc * dt


func _self_right(dt: float, v: Vector3, _bs: Basis) -> void:
	# Lying still, or sliding along on the roof: either way nobody wants to wait for it to stop.
	var lying := v.length_squared() < 90.0 or PhysicsServer3D.body_get_direct_state(get_rid()).get_contact_count() > 0
	if (lying or _flip_t > RIGHTING_DELAY) and not dead:
		_flip_t += dt
	if _flip_t > RIGHTING_DELAY + 2.5:
		_flip_t = 0.0


func _righting_spin(bs: Basis) -> Vector3:
	var axis := bs.y.cross(Vector3.UP)
	if axis.length_squared() < 0.02:
		axis = bs.z                   # flat on the roof: pick a side
	# Roll about the car's own length, that is the way that needs the least room.
	var along := bs.z * signf(bs.z.dot(axis)) if absf(bs.z.dot(axis)) > 0.05 else axis.normalized()
	return along * 4.2


func _on_landed(drop: float) -> void:
	if _air_t > 0.12 and fx:
		fx.on_land(drop)
	if stunts:
		stunts.landed(_air_t, drop)


# ================================================================== simple simulation (far traffic)
## One ray every few ticks and direct velocity control. Same stats, same input, no drama. A knock promotes the car
## to the full model for a few seconds so it still tumbles convincingly.
func _sim_simple(dt: float) -> void:
	var v := linear_velocity
	var struck := v - _v_set
	if struck.length_squared() > HIT_MIN * HIT_MIN:
		_promoted = 3.5
		_sim(dt)
		return
	var thr := input.throttle
	var brk := input.brake
	if thr == 0.0 and _has_ground and v.length_squared() < 0.02:
		if not sleeping:
			linear_velocity = Vector3.ZERO; angular_velocity = Vector3.ZERO
			sleeping = true
		_v_set = Vector3.ZERO; _v_pre = Vector3.ZERO
		return
	_v_pre = _v_set; _stamp = Engine.get_physics_frames()
	var xf := global_transform
	var pos := xf.origin
	_ground_age -= 1
	if _ground_age <= 0:
		_ground_age = 4
		_ray.from = pos + Vector3(v.x * 0.03, 1.0, v.z * 0.03)
		_ray.to = _ray.from + Vector3.DOWN * 4.0
		var hit := get_world_3d().direct_space_state.intersect_ray(_ray)
		_has_ground = not hit.is_empty()
		if _has_ground:
			_ground_n = hit.normal; _ground_p = hit.position
	if not _has_ground:
		grounded = 0
		v.y -= G * dt
		linear_velocity = v; _v_set = v
		return
	grounded = 4
	var n := _ground_n
	var bs := xf.basis
	var fwd := -bs.z
	fwd = (fwd - n * fwd.dot(n)).normalized()
	var vf := v.dot(fwd)
	var t_now := now()
	if t_now < disabled_until or dead:
		thr = 0.0
	var r := vf / _top
	var a := _accel * thr * (1.0 - r * absf(r))
	if brk > 0.0:
		if vf > 0.5: a -= _brake * brk
		elif thr < 0.05: a -= 6.0 * brk * clampf(1.0 + vf / REVERSE_SPEED, 0.0, 1.0)
	elif thr < 0.05:
		a -= clampf(vf, -1.0, 1.0) * 2.5
	braking = brk > 0.0 and vf > 0.5
	var next := vf + a * dt
	if vf > 0.0 and next < 0.0 and brk > 0.0: next = 0.0
	var grip := _grip * G * (0.16 if t_now < oiled_until else 1.0)
	var vs_vec := v - fwd * vf - n * v.dot(n)
	var vs := vs_vec.length()
	if vs > 0.001:
		vs_vec *= maxf(vs - grip * dt, 0.0) / vs
	var gap := (pos - _ground_p).dot(n)
	var lift := clampf(-gap * 9.0, -18.0, 5.0)
	v = fwd * next + vs_vec + n * lift
	var reach := minf(absf(vf) / TURN_RADIUS, grip * 0.9 / maxf(absf(vf), 4.0))
	angular_velocity = bs.y.cross(n) * 9.0 - n * (input.steer * reach * signf(vf))
	linear_velocity = v
	_v_set = v
	rpm = clampf(absf(r), 0.1, 1.0)


# ================================================================== collisions
## The solver changed our velocity by dv since the last tick: work out what we hit and what it means.
func _on_struck(dv: Vector3, v: Vector3) -> Vector3:
	var st := PhysicsServer3D.body_get_direct_state(get_rid())
	var hit := dv.length()
	var away := dv / hit
	var other: Node = null
	var point := global_position
	var best := -1.0
	for i in st.get_contact_count():
		var c := st.get_contact_collider_object(i) as Node
		var score := absf(st.get_contact_local_normal(i).dot(away)) + (1.0 if c is Car else 0.0)
		if c and score > best:
			best = score; other = c; point = st.get_contact_collider_position(i)
	if other == null:
		return v                      # somebody set or shoved our velocity on purpose
	var before := _v_pre
	if other is Car:
		return _on_car_hit(other as Car, dv, hit, away, v, before, point)
	var floor_hit := away.dot(Vector3.UP) > 0.7
	var speed_before := before.length()
	if not floor_hit and other is not RigidBody3D and maxf(input.throttle, input.brake) > 0.2:
		var over := _hop_ledge(-away, point, v)
		if over != v:
			_report_hit(mass * minf(hit, 4.0), other, point, minf(hit, 4.0))
			return over
	if not floor_hit:
		_rattle = maxf(_rattle, clampf((hit - 9.0) / 30.0, 0.0, 0.5))
		# Glancing: keep moving along the wall and let it turn the nose, so walls are rails, not glue.
		var square := clampf(-before.dot(away) / maxf(speed_before, 0.1), 0.0, 1.0)
		if square < 0.8 and other is not RigidBody3D:
			var along := before - away * before.dot(away)
			along.y = 0.0
			var dir := along.normalized()
			v += dir * hit * 0.3 * (1.0 - square)
			var turn := (-global_basis.z).cross(dir).y
			angular_velocity += Vector3.UP * clampf(turn * 5.0, -2.2, 2.2) * (1.0 - square)
			if drifting and square > 0.35: drifting = false
	var j := mass * hit
	if stunts: stunts.crashed(hit)
	_report_hit(j, other, point, hit)
	if j > 7500.0:
		var cost := (j - 7500.0) / 1000.0 * 2.0 * (0.25 if floor_hit else 1.0)
		take_damage({amount = cost, source = 0, pos = point, type = &"crash", dir = away})
	return v


## Terraces and pavements are up to a metre high here. Anything lower than the bonnet with room for a car on top is
## something to bounce up, not a wall. Returns the new velocity, or v unchanged when it really is a wall.
func _hop_ledge(dir: Vector3, at: Vector3, v: Vector3) -> Vector3:
	dir.y = 0.0
	if dir.length_squared() < 0.25 or global_basis.y.y < 0.75:
		return v
	dir = dir.normalized()
	var space := get_world_3d().direct_space_state
	var rise := 0.0
	for reach: float in [0.6, 2.2]:      # twice, so a thin barrier is not mistaken for a terrace
		var p := Vector3(at.x, global_position.y, at.z) + dir * reach
		_ray.from = p + Vector3.UP * 1.9
		_ray.to = p + Vector3.UP * 0.18
		var hit := space.intersect_ray(_ray)
		if hit.is_empty() or (hit.normal as Vector3).y < 0.8:
			return v
		var h := (hit.position as Vector3).y - global_position.y
		if h > LEDGE:
			return v
		rise = maxf(rise, h)
	_ray.from = global_position + Vector3.UP * (rise + 0.6)
	_ray.to = _ray.from + dir * 4.5
	if not space.intersect_ray(_ray).is_empty():
		return v
	var ahead := maxf(maxf(_v_pre.dot(dir), v.dot(dir)) * 0.8, 7.0)
	_hop_t = 0.5; _hop_v = dir * ahead
	return _hop_v + Vector3.UP * sqrt(2.0 * G * (rise + 0.3))


## Are the two bodies well inside each other? A crash never gets this deep unless it is a fast one.
func _overlaps(o: Car, margin: float) -> bool:
	var to := global_transform.affine_inverse() * o.global_position
	return absf(to.y) < 1.1 and absf(to.x) < 1.6 + margin * 3.0 and absf(to.z) < 3.7 + margin * 6.0


func _sits_in(o: Car, v: Vector3) -> bool:
	return (v - o._velocity_before()).length_squared() < 64.0 and _overlaps(o, 0.0)


## The solver parts buried bodies by shifting them, usually one onto the roof of the other, and never tells us through
## the velocity. So look at what we touch, and if it is a car we are inside of, ghost through it and slide out.
func _feel_inside() -> void:
	var st := PhysicsServer3D.body_get_direct_state(get_rid())
	for i in st.get_contact_count():
		var o := st.get_contact_collider_object(i) as Car
		if o and _sits_in(o, linear_velocity):
			_inside = o
			add_collision_exception_with(o)
			return


## Sideways, whichever side is nearer. Exactly on one spot the older car takes the left.
func _way_out(o: Car) -> Vector3:
	var side := global_basis.x
	var d := side.dot(global_position - o.global_position)
	if absf(d) > 0.05:
		return side * signf(d)
	var older := entity_id < o.entity_id if entity_id != o.entity_id else get_instance_id() < o.get_instance_id()
	return side * (-1.0 if older else 1.0)


func _on_car_hit(o: Car, dv: Vector3, hit: float, away: Vector3, v: Vector3, before: Vector3, point: Vector3) -> Vector3:
	if _inside == o or _sits_in(o, before):
		return before                 # we were put here; nobody drove into anybody
	if o.freeze:
		# Someone else simulates that car, so the solver saw an immovable object. Take back what its mass
		# would have absorbed, and slide our picture of it out of the way until the truth arrives.
		var share := o.mass / (mass + o.mass)
		v -= dv * (1.0 - share)
		if not o._mine: o.nudge(-dv * share * mass / o.mass)
		hit *= share
		dv *= share
	var mine := maxf(-before.dot(away), 0.0)
	var theirs := maxf(o._velocity_before().dot(away), 0.0)
	var attacker := mine > theirs
	var j := mass * hit
	var crew := Entities.same_crew(self, o)      # crewmates bump like billiard balls: no extra punt, no damage
	if crew:
		pass
	elif attacker:
		v -= dv * 0.38                # ramming is meant to be worth it: keep most of your speed
		_rattle = maxf(_rattle, clampf((hit - 12.0) / 40.0, 0.0, 0.3))
	else:
		var weight := clampf(o.mass / mass, 0.5, 2.2)
		v += dv * 0.32 * weight + Vector3.UP * minf(hit * 0.16 * weight, 3.6)
		_rattle = maxf(_rattle, clampf(hit * weight / 13.0, 0.0, 0.55 if _human else 1.0))
		if not _human:
			# Punted cars go round: which way depends on which side of the middle was hit.
			var arm := (point - global_position).cross(dv).y
			angular_velocity += Vector3.UP * clampf(arm * 0.12, -4.5, 4.5)
	if stunts: stunts.crashed(hit * 0.4)
	_report_hit(j, o, point, hit)
	if j > 4500.0 and not crew:
		var cost := (j - 4500.0) / 1000.0 * (0.8 if attacker else 3.2)
		take_damage({amount = cost, source = o.entity_id, pos = point, type = &"ram", dir = away})
	return v


func _velocity_before() -> Vector3:
	if not _mine: return smoother.velocity
	return _v_pre if _stamp == Engine.get_physics_frames() else _v_set


func _report_hit(j: float, other: Node, point: Vector3, hit: float) -> void:
	hit_something.emit(j, other)
	if hit > 3.0 and _hit_cool <= 0.0:
		_hit_cool = 0.22
		Entities.event(entity_id, &"hit", [point, hit])


## Remote cars only: a local guess at being shoved, which fades as the owner's own result arrives.
func nudge(dv: Vector3) -> void:
	_nudge_v += dv.limit_length(18.0)


## Throws the car about, from any peer. dv is a velocity change in m/s; at is where it lands, in world space.
func shove(dv: Vector3, at: Vector3 = Vector3.INF) -> void:
	Entities.event(entity_id, &"shove", [dv, at])


func _apply_shove(dv: Vector3, at: Vector3) -> void:
	if not _mine:
		nudge(dv)
		return
	if lod == LOD_SIMPLE: _promoted = 3.5
	sleeping = false
	_rattle = maxf(_rattle, clampf(dv.length() / 14.0, 0.0, 0.5 if _human else 1.0))
	linear_velocity += dv
	_v_set = linear_velocity
	if at.is_finite():
		var arm := (at - global_position).cross(dv)
		angular_velocity += Vector3(clampf(arm.x * 0.05, -2.0, 2.0), clampf(arm.y * 0.12, -4.5, 4.5), clampf(arm.z * 0.05, -2.0, 2.0))


# ================================================================== gadgets and hazards
func use_gadget() -> bool:
	var id: StringName = StringName(build.get("gadget", &"none"))
	if id == &"none" or dead or now() < gadget_ready_at or disabled_until > now():
		return false
	gadget_ready_at = now() + float(Db.GADGETS[id].cooldown)
	Entities.event(entity_id, &"gadget", CarGadgets.args(self, id))
	return true


## Spike strip or anything like it: shreds grip and cuts top speed. Call from any peer.
func spike(duration: float = 8.0) -> void:
	Entities.event(entity_id, &"spike", [duration])


func on_net_event(event_name: StringName, args: Array) -> void:
	match event_name:
		&"gadget":
			CarGadgets.fire(self, args)
			gadget_used.emit(args[0])
		&"spike":
			spiked_until = maxf(spiked_until, now() + float(args[0]))
			if fx: fx.on_spiked()
		&"shove":
			_apply_shove(args[0], args[1])
		&"hit":
			if fx: fx.on_hit(args[0], args[1])
		&"horn":
			Sfx.play_at(&"car_horn", global_position, 0.0, clampf(1250.0 / mass, 0.7, 1.15))


# ================================================================== life and death
## Puts the car upright somewhere, stationary.
func place(t: Transform3D) -> void:
	global_transform = t
	linear_velocity = Vector3.ZERO; angular_velocity = Vector3.ZERO
	_v_set = Vector3.ZERO; _v_pre = Vector3.ZERO
	drifting = false; _rattle = 0.0; _flip_t = 0.0; _snap = 0.0; _has_ground = false; _ground_age = 0
	sleeping = false
	if stunts: stunts.reset()
	if fx: fx.on_teleport()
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
	nitro_active = false; siren = false
	if _mine and not freeze:
		_promoted = 6.0
		_rattle = 1.0
		sleeping = false
		linear_velocity += Vector3.UP * 5.0
		angular_velocity += global_basis.z * 2.6 + Vector3.UP * 1.8
		_v_set = linear_velocity
	if fx: fx.on_wrecked()
	wrecked.emit(killer_id)


# ================================================================== replication
## Everything but the motion is packed in one integer: steer, rpm, slip, gear, flags, armour.
func net_write() -> Array:
	var bits := int((clampf(input.steer, -1.0, 1.0) + 1.0) * 127.0)
	bits |= int(clampf(rpm, 0.0, 1.0) * 127.0) << 8
	bits |= int((clampf(slip_angle, -1.5, 1.5) / 1.5 + 1.0) * 127.0) << 15
	bits |= clampi(gear, 0, 7) << 23
	bits |= (int(nitro_active) | int(siren) << 1 | int(drifting) << 2 | int(braking) << 3 | int(grounded > 1) << 4 | int(wheelspin > 0.5) << 5) << 26
	bits |= clampi(int(ceilf(armor)), 0, 65535) << 32
	return [global_position, global_basis.get_rotation_quaternion(), linear_velocity, bits]


func net_read(s: Array) -> void:
	smoother.push(s[0], s[1], s[2])
	var bits: int = s[3]
	input.steer = (bits & 0xff) / 127.0 - 1.0
	rpm = ((bits >> 8) & 0x7f) / 127.0
	slip_angle = (((bits >> 15) & 0xff) / 127.0 - 1.0) * 1.5
	slip = clampf(absf(slip_angle) / 0.75, 0.0, 1.0)
	gear = (bits >> 23) & 7
	var flags := (bits >> 26) & 0x3f
	nitro_active = flags & 1; siren = flags & 2; drifting = flags & 4; braking = flags & 8
	grounded = 4 if flags & 16 else 0
	wheelspin = 1.0 if flags & 32 else 0.0
	armor = (bits >> 32) & 0xffff


func _follow_remote(dt: float) -> void:
	var t := smoother.sample(global_transform)
	if _nudge_v != Vector3.ZERO:
		_nudge_p = (_nudge_p + _nudge_v * dt) * exp(-3.5 * dt)
		_nudge_v *= exp(-5.0 * dt)
		if _nudge_v.length_squared() < 0.01 and _nudge_p.length_squared() < 0.0001:
			_nudge_v = Vector3.ZERO; _nudge_p = Vector3.ZERO
		t.origin += _nudge_p
	global_transform = t
