class_name SpeedCues
extends Node3D
## What makes 80 m/s feel quick and 300 m/s feel alarming: dust that streaks past the camera and scraps of
## cloud to punch through. All GPU-side; this node only tells the shaders how fast the camera is going.

const EXPOSURE := 0.030             ## s of travel smeared into each streak
var _near: ShaderMaterial
var _far: ShaderMaterial
var _wisps: ShaderMaterial
var _wisp_node: MultiMeshInstance3D
var _last := Vector3.ZERO
var _vel := Vector3.ZERO
var _had := false


func _ready() -> void:
	add_to_group(&"speed_cues")
	process_priority = 950
	_near = _motes(520, 110.0, 0.022, 11)
	_far = _motes(620, 560.0, 0.10, 12)
	_wisps = ShaderMaterial.new()
	_wisps.shader = load("res://assets/shaders/sky/wisps.gdshader")
	_wisps.render_priority = -10
	_wisps.set_shader_parameter(&"noise_tex", load(SkyMeshes.NOISE))
	var keep: Array[Vector4] = []
	for d: Dictionary in Db.ISLANDS.values():
		keep.append(Vector4(d.pos.x, d.pos.y, d.pos.z, d.radius))
	_wisps.set_shader_parameter(&"keep_out", keep)
	_wisp_node = _cloud(110, _wisps, 13)
	_wisp_node.name = "Wisps"
	_apply_quality()
	Settings.changed.connect(func(key: StringName) -> void:
		if key == &"quality": _apply_quality())


func _apply_quality() -> void:
	_wisp_node.multimesh.visible_instance_count = [36, 64, 110, 110][int(Settings.get_v(&"quality"))]


func _motes(count: int, box: float, width: float, key: int) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/sky/motes.gdshader")
	m.set_shader_parameter(&"box", box)
	m.set_shader_parameter(&"width", width)
	_cloud(count, m, key)
	return m


func _cloud(count: int, mat: Material, key: int) -> MultiMeshInstance3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = key
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = SkyMeshes.quad()
	mm.instance_count = count
	for i in count:
		mm.set_instance_transform(i, Transform3D.IDENTITY)
		mm.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf(), rng.randf()))
	var mi := SkyMeshes.everywhere(SkyMeshes.multi("Motes", mm, mat))
	add_child(mi)
	return mi


func _process(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or delta <= 0.0:
		return
	var pos := cam.get_global_transform_interpolated().origin
	var v := (pos - _last) / delta if _had else Vector3.ZERO
	_last = pos
	_had = true
	if v.length() > 900.0:
		return # cut or respawn, not motion
	_vel = _vel.lerp(v, 1.0 - exp(-10.0 * delta))
	var speed := _vel.length()
	var flying := Game.player == null or Game.player.mode != PlayerController.Mode.DRIVING
	var murk := DangerClouds.density_at(pos)
	var lift := Color(1.0, 0.72, 0.84).lerp(Color(0.75, 0.95, 1.0), smoothstep(120.0, 300.0, speed))
	_near.set_shader_parameter(&"streak", -_vel * EXPOSURE)
	_near.set_shader_parameter(&"amount", (0.30 + 0.65 * smoothstep(15.0, 160.0, speed)) * (1.0 if flying else 0.35))
	_near.set_shader_parameter(&"tint", lift)
	_far.set_shader_parameter(&"streak", -_vel * EXPOSURE * 1.7)
	_far.set_shader_parameter(&"amount", (smoothstep(70.0, 260.0, speed) * 0.9 if flying else 0.0) * (1.0 - murk))
	_far.set_shader_parameter(&"tint", lift)
	_wisps.set_shader_parameter(&"amount", (1.0 if flying else 0.0) * (1.0 - murk))
