class_name CarCameraRig
## Close and wide, and just high enough to see the road over the roof. The camera follows where the car is GOING more
## than where it points, so a slide shows its angle; it falls back under acceleration, crowds in under braking, and never goes through a wall.
## C looks back, V cycles near / far / hood.

enum View { CHASE, FAR, HOOD }
const DIST := [5.7, 8.2, 0.0]
const ABOVE := [0.5, 1.1, 0.0]      ## over the roof, whatever the car: the road straight ahead has to stay in sight
const LOOK := [0.8, 0.8, 0.0]       ## height of the point we look at, as a share of the roof
const FOV_BASE := -15.0              ## the setting is tuned for the ship; the car sits closer and starts tighter
const FOV_SPEED := 16.0             ## degrees added at 80 m/s
const FOV_NITRO := 7.0

static var view := View.CHASE
static var _roof := 1.3
static var _yaw := 0.0
static var _pitch := 0.0
static var _y := 0.0                ## smoothed car height, so kerbs shake the car and not the horizon
static var _stretch := 0.0
static var _speed_was := 0.0
static var _fov := 75.0
static var _roll := 0.0
static var _back := false
static var _clear := 1.0            ## how much of the boom is unobstructed
static var _t := 0.0


static func snap(cam: ChaseCamera, c: Car) -> void:
	var f := -c.global_basis.z
	_yaw = atan2(-f.x, -f.z)
	_pitch = 0.0; _stretch = 0.0; _roll = 0.0; _clear = 1.0; _back = false
	_y = c.global_position.y
	_roof = CarLook.bounds(c.model).end.y
	_speed_was = c.speed()
	_fov = float(Settings.get_v(&"fov")) + FOV_BASE
	cam.global_transform = _pose(c.global_transform, _yaw)
	cam.fov = _fov


static func update(cam: ChaseCamera, c: Car, delta: float) -> void:
	_t += delta
	var look_back := false
	if _listening():
		view = int(Settings.get_v(&"car_view")) as View # bots set the view themselves
		if Input.is_action_just_pressed(&"camera"):
			Settings.set_v(&"car_view", (int(view) + 1) % 3)
			Events.notify.emit("Camera: %s" % ["near", "far", "hood"][int(Settings.get_v(&"car_view"))], &"info")
		look_back = Input.is_action_pressed(&"car_look_back")
	follow(cam, c, delta, look_back)


static func _listening() -> bool:
	return (not Dev.active or Dev.has("human")) and Game.player != null and Game.player.active()


## The rig itself, free of input so bots and replays can use it.
static func follow(cam: ChaseCamera, c: Car, delta: float, look_back: bool) -> void:
	var t := c.get_global_transform_interpolated()
	var v := c.velocity()
	var sp := v.length()
	var fast := clampf(sp / 80.0, 0.0, 1.0)
	var f := -t.basis.z
	# --- heading: between the nose and the direction of travel
	var nose := atan2(-f.x, -f.z)
	var aim := nose
	if sp > 5.0 and v.dot(f) > 0.0 and c.grounded > 0:
		aim = lerp_angle(nose, atan2(-v.x, -v.z), 0.62 * smoothstep(5.0, 14.0, sp))
	elif c.grounded == 0 and sp > 5.0:
		aim = atan2(-v.x, -v.z)
	_yaw = lerp_angle(_yaw, aim, 1.0 - exp(-lerpf(6.0, 8.5, fast) * delta))
	var slope := clampf(asin(clampf(f.y, -1.0, 1.0)), -0.45, 0.45)
	_pitch = lerpf(_pitch, slope * (0.75 if c.grounded > 1 else 0.35), 1.0 - exp(-4.5 * delta))
	_y = lerpf(_y, t.origin.y, 1.0 - exp(-(20.0 + sp * 0.4) * delta))
	_y = clampf(_y, t.origin.y - 0.55, t.origin.y + 0.55)
	# --- boom length answers the throttle
	var push := clampf((sp - _speed_was) / maxf(delta, 0.001), -45.0, 45.0)
	_speed_was = sp
	_stretch = lerpf(_stretch, clampf(push * 0.03, -0.75, 0.6) + (0.55 if c.nitro_active else 0.0), 1.0 - exp(-3.2 * delta))
	var turn := c.angular_velocity.y if c.is_multiplayer_authority() else 0.0
	_roll = lerpf(_roll, clampf(turn * sp * 0.0011, -0.055, 0.055), 1.0 - exp(-5.0 * delta))

	var base := float(Settings.get_v(&"fov")) + FOV_BASE
	var goal := base + FOV_SPEED * fast * fast * (3.0 - 2.0 * fast) + (FOV_NITRO if c.nitro_active else 0.0)
	_fov = lerpf(_fov, goal, 1.0 - exp(-(7.0 if goal > _fov else 3.0) * delta))
	cam.fov = clampf(_fov, 40.0, 118.0)

	_roof = CarLook.bounds(c.model).end.y
	var car_at := t
	car_at.origin.y = _y
	var pose: Transform3D
	if view == View.HOOD:
		var top := CarLook.bounds(c.model)
		pose = t * Transform3D(Basis(Vector3.UP, PI if look_back else 0.0), Vector3(0, top.end.y * 0.86, top.position.z * (0.42 if not look_back else -0.35)))
	else:
		pose = _pose(car_at, _yaw + (PI if look_back else 0.0))
		pose = _keep_clear(cam, c, car_at, pose, delta, look_back != _back)
	_back = look_back
	pose.basis = pose.basis * Basis(Vector3.BACK, _roll)
	cam.global_transform = _shaken(cam, pose, c, sp)


## Wider lens, closer camera: the car keeps most of its size and the world stretches past it.
static func _near_for_fov() -> float:
	return lerpf(1.0, tan(deg_to_rad(30.0)) / tan(deg_to_rad(_fov * 0.5)), 0.55)


## A tall car hides more road, so the camera rises a little more than its roof does.
static func eye_height(roof: float, i: int) -> float:
	return roof + float(ABOVE[i]) + 0.5 * maxf(roof - 1.5, 0.0)


static func _pose(at: Transform3D, yaw: float) -> Transform3D:
	var i := 0 if view == View.HOOD else int(view)
	var dir := Vector3(-sin(yaw), 0.0, -cos(yaw))
	var tilt := Basis(dir.cross(Vector3.UP).normalized(), _pitch)
	var back := tilt * (-dir * (float(DIST[i]) * _near_for_fov() + _stretch) + Vector3.UP * eye_height(_roof, i))
	var target := at.origin + Vector3.UP * _roof * float(LOOK[i]) + tilt * dir * 3.2
	var pos := at.origin + back
	return Transform3D(Basis.looking_at(target - pos), pos)


## Pulls the camera in front of anything solid between it and the car. In fast, out gently.
static func _keep_clear(cam: ChaseCamera, c: Car, at: Transform3D, pose: Transform3D, delta: float, cut: bool) -> Transform3D:
	var from := at.origin + Vector3.UP * 1.05
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _probe()
	q.transform = Transform3D(Basis.IDENTITY, from)
	q.motion = pose.origin - from
	q.collision_mask = Tuning.LAYER_WORLD
	var free := 1.0
	var space := c.get_world_3d().direct_space_state
	var hit := space.cast_motion(q)
	if hit.size() == 2: free = hit[0]
	_clear = free if free < _clear or cut else lerpf(_clear, free, 1.0 - exp(-4.0 * delta))
	pose.origin = from + (pose.origin - from) * clampf(_clear, 0.12, 1.0)
	cam.near = 0.12
	return pose


static var _ball: SphereShape3D
static func _probe() -> SphereShape3D:
	if _ball == null:
		_ball = SphereShape3D.new(); _ball.radius = 0.28
	return _ball


## Knocks (trauma) shake hard and die quickly; speed is a constant fine tremble you feel more than see.
static func _shaken(cam: ChaseCamera, pose: Transform3D, c: Car, sp: float) -> Transform3D:
	var amount := float(Settings.get_v(&"shake"))
	var hard := cam.trauma * cam.trauma
	var hum := smoothstep(38.0, 90.0, sp) * 0.16 * (1.0 if c.grounded > 0 else 0.2) + (0.16 if c.nitro_active else 0.0)
	var a := (hard + hum * 0.18) * amount
	if a < 0.0005:
		return pose
	var s := Vector3(sin(_t * 61.0) + sin(_t * 37.7), sin(_t * 53.0 + 1.3) + sin(_t * 43.1), sin(_t * 47.0 + 2.6))
	pose.origin += pose.basis * (s * a * 0.075)
	pose.basis = pose.basis * Basis.from_euler(Vector3(s.y, s.x, s.z * 1.4) * a * 0.024)
	return pose
