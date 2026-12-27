class_name ShowRoom
extends Control
## A 3D set behind a menu, in a world of its own so nothing leaks from the island outside: subject on a turntable, a
## camera that glides between shots, and a true mirror image for the wet floor. The set itself is built by a RoomSet.
##
## A shot is {yaw: degrees the table turns to, pitch: degrees, dist: metres, look: Vector3 on the subject, spin: bool}.

const FLOOR_LAYER := 2                   ## seen by the camera, not by the mirror
const GLIDE := 6.5                       ## 1/s, how fast the camera settles
const MAX_WIDTH := 2048

var world := World3D.new()
var view: SubViewport
var mirror: SubViewport
var cam: Camera3D
var mirror_cam: Camera3D
var table: Node3D                        ## the subject stands on this
var room: RoomSet
var anchor := Vector2(0.44, 0.10)        ## where the subject sits on screen, -1..1 from the middle, y up
var fov := 32.0
var shot := {yaw = 0.0, pitch = 8.0, dist = 7.0, look = Vector3.UP * 0.6, spin = true}
var _yaw := 0.0
var _pitch := 8.0
var _dist := 9.0
var _look := Vector3.UP
var _push := Vector2.ZERO                ## what the mouse added: yaw, pitch
var _zoom := 1.0
var _drag := false
var _idle := 0.0
var _picture: TextureRect
static var _open := 0                    ## stages on screen; the island outside is not drawn while there are any


func _init(p_room: RoomSet) -> void:
	room = p_room
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP


func _ready() -> void:
	view = _viewport()
	view.msaa_3d = Viewport.MSAA_4X if int(Settings.get_v(&"quality")) >= 2 else Viewport.MSAA_2X
	mirror = _viewport()
	mirror.use_hdr_2d = true
	mirror.msaa_3d = Viewport.MSAA_2X
	cam = Camera3D.new(); mirror_cam = Camera3D.new()
	for c: Camera3D in [cam, mirror_cam]: c.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF # moved every frame
	view.add_child(cam); mirror.add_child(mirror_cam)
	mirror_cam.cull_mask = 0xFFFFF & ~FLOOR_LAYER
	for c: Camera3D in [cam, mirror_cam]:
		c.fov = fov; c.near = 0.05; c.far = 400.0; c.current = true
	var stage := Node3D.new()
	stage.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	view.add_child(stage)
	table = Node3D.new(); table.name = "Table"
	stage.add_child(table)
	room.build(stage, self)
	var we := WorldEnvironment.new()
	we.environment = room.env
	stage.add_child(we)
	# The mirror wants plain linear light: grading happens once, on the way out.
	var flat := room.env.duplicate() as Environment
	flat.tonemap_mode = Environment.TONE_MAPPER_LINEAR; flat.tonemap_exposure = 1.0
	flat.glow_enabled = false; flat.adjustment_enabled = false; flat.ssao_enabled = false; flat.volumetric_fog_enabled = false
	mirror_cam.environment = flat
	_picture = TextureRect.new()
	_picture.texture = view.get_texture()
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_picture)
	_picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(_fit)
	_fit()
	cut_to(shot)
	_process(0.0)


func _viewport() -> SubViewport:
	var v := SubViewport.new()
	v.world_3d = world
	v.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	v.positional_shadow_atlas_size = 2048
	add_child(v)
	return v


## The world outside is hidden behind an opaque picture; do not pay for drawing it.
func _enter_tree() -> void:
	_open += 1
	get_tree().root.disable_3d = true


func _exit_tree() -> void:
	_open -= 1
	if _open == 0: get_tree().root.disable_3d = false


## Another screen on top of this one: stop drawing, keep everything.
func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and view:
		for v: SubViewport in [view, mirror]:
			v.render_target_update_mode = SubViewport.UPDATE_ALWAYS if is_visible_in_tree() else SubViewport.UPDATE_DISABLED
		set_process(is_visible_in_tree())


func _fit() -> void:
	var px := Vector2(get_tree().root.size)
	var k := minf(1.0, MAX_WIDTH / maxf(px.x, 1.0))
	view.size = Vector2i((px * k).max(Vector2(64, 64)))
	mirror.size = view.size / 2


## Glide to a new shot. The table takes the short way round.
func go(s: Dictionary) -> void:
	shot = s
	_push = Vector2.ZERO
	_zoom = 1.0
	_yaw = wrapf(_yaw - float(s.yaw), -180.0, 180.0) + float(s.yaw)
	_idle = 0.0


func cut_to(s: Dictionary) -> void:
	go(s)
	_yaw = s.yaw; _pitch = s.pitch; _dist = s.dist; _look = s.look


func still_moving() -> bool: return absf(_dist - float(shot.dist)) > 0.05 or absf(_pitch - float(shot.pitch)) > 0.5


func _process(delta: float) -> void:
	var k := 1.0 - exp(-GLIDE * delta)
	_idle += delta
	if shot.get("spin", false) and not _drag and _idle > 0.7:
		_push.x += delta * 9.0 * smoothstep(0.7, 2.2, _idle)
	_yaw = lerpf(_yaw, float(shot.yaw) + _push.x, k)
	_pitch = lerpf(_pitch, clampf(float(shot.pitch) + _push.y, 1.5, 62.0), k)
	_dist = lerpf(_dist, float(shot.dist) * _zoom, k)
	_look = _look.lerp(shot.look, k)
	table.rotation.y = deg_to_rad(_yaw)
	var target := table.basis * _look
	var p := deg_to_rad(_pitch)
	var back := Vector3(0, sin(p), cos(p))
	var t := Transform3D(Basis.looking_at(-back), target + back * _dist)
	var half := tan(deg_to_rad(fov) * 0.5) * _dist
	var aspect := size.x / maxf(size.y, 1.0)
	t.origin -= t.basis.x * anchor.x * half * aspect + t.basis.y * anchor.y * half   # shift, never turn: verticals stay put
	t.origin.y = maxf(t.origin.y, 0.18)
	cam.transform = t
	# Same camera reflected in y = 0. A reflection flips handedness, so up is negated and the shader flips the picture.
	var m := Vector3(1, -1, 1)
	mirror_cam.transform = Transform3D(Basis(t.basis.x * m, -(t.basis.y * m), t.basis.z * m), t.origin * m)
	room.tick(delta, _yaw)


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton:
		match e.button_index:
			MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT: _drag = e.pressed
			MOUSE_BUTTON_WHEEL_UP: _zoom = clampf(_zoom * 0.93, 0.6, 1.35)
			MOUSE_BUTTON_WHEEL_DOWN: _zoom = clampf(_zoom / 0.93, 0.6, 1.35)
		_idle = 0.0
		accept_event()
	elif e is InputEventMouseMotion and _drag:
		_push += Vector2(e.relative.x * 0.35, e.relative.y * 0.18)
		_push.y = clampf(_push.y, -40.0, 50.0)
		_idle = 0.0
		accept_event()
