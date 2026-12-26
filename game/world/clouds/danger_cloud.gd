class_name DangerCloud
extends MeshInstance3D
## One danger cloud's body: the raymarched volume, its internal lightning, and what the air is like inside.

const BOUND := 1.22 ## of the radius; matches the shader
## inside = air colour, visibility in metres, light = how much of the dusk gets in.
const LOOK := {
	&"weeping_choir": {shade = Vector3(0.006, 0.004, 0.034), lit = Vector3(0.95, 0.16, 0.36), thickness = 1.0,
		inside = Color(0.085, 0.045, 0.260), visibility = 130.0, light = 0.60, flash = Color(0.72, 0.68, 1.0), flash_every = 2.6, flash_power = 1.0},
	&"rust_veil": {shade = Vector3(0.022, 0.004, 0.012), lit = Vector3(1.05, 0.185, 0.030), thickness = 0.85,
		inside = Color(0.40, 0.115, 0.035), visibility = 165.0, light = 0.95, flash = Color(1.0, 0.55, 0.25), flash_every = 11.0, flash_power = 0.5},
	&"pale_maw": {shade = Vector3(0.002, 0.010, 0.020), lit = Vector3(0.46, 0.45, 0.37), thickness = 1.0,
		inside = Color(0.018, 0.072, 0.078), visibility = 125.0, light = 0.50, flash = Color(0.62, 1.0, 0.92), flash_every = 9.0, flash_power = 0.55},
	&"blackglass": {shade = Vector3(0.0015, 0.001, 0.006), lit = Vector3(0.115, 0.012, 0.050), thickness = 1.35,
		inside = Color(0.030, 0.006, 0.024), visibility = 100.0, light = 0.40, flash = Color(1.0, 0.20, 0.42), flash_every = 4.5, flash_power = 0.8},
}

var id: StringName
var def: Dictionary
var look: Dictionary
var mat: ShaderMaterial
var _flashes: Array = [] ## [local pos in radii, strength, age, length, seed]
var _next_flash := 2.0
var _rng := RandomNumberGenerator.new()


func setup(cloud_id: StringName) -> void:
	id = cloud_id
	def = Db.CLOUDS[id]
	look = LOOK[id]
	name = String(id)
	position = def.pos
	_rng.seed = hash(id)
	var ball := SphereMesh.new()
	ball.radius = float(def.radius) * BOUND * 1.03
	ball.height = ball.radius * 2.0
	ball.radial_segments = 24; ball.rings = 12
	mesh = ball
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	var base: Shader = load("res://assets/shaders/sky/danger_cloud.gdshader")
	var sh := Shader.new()
	sh.code = base.code.replace("#define SHAPE 0", "#define SHAPE %d" % CloudShapes.INDEX[id])
	mat = ShaderMaterial.new()
	mat.shader = sh
	mat.render_priority = -20 # behind every other transparent thing, so engine glows and bolts show in front
	mat.set_shader_parameter(&"noise3", load("res://assets/textures/sky/cloud_3d.png"))
	mat.set_shader_parameter(&"heart", def.pos)
	mat.set_shader_parameter(&"radius", float(def.radius))
	mat.set_shader_parameter(&"tint", def.color)
	mat.set_shader_parameter(&"shade_col", look.shade)
	mat.set_shader_parameter(&"lit_col", look.lit)
	mat.set_shader_parameter(&"inside_col", look.inside)
	mat.set_shader_parameter(&"heart_col", relic_color(def.relic))
	mat.set_shader_parameter(&"thickness", look.thickness)
	mat.set_shader_parameter(&"flash_col", look.flash)
	material_override = mat


static func relic_color(relic: StringName) -> Color:
	return Db.MISSILES[relic].color if Db.MISSILES.has(relic) else Db.GUNS[relic].color


## Light up the cloud from inside, around a world position.
func flash_at(pos: Vector3, strength: float, length: float = 0.7) -> void:
	if _flashes.size() >= 3:
		_flashes.pop_front()
	_flashes.append([(pos - position) / float(def.radius), strength, 0.0, length, _rng.randf() * 90.0])
	var cam := get_viewport().get_camera_3d()
	if cam and SkyRig.current:
		var d := cam.global_position.distance_to(pos)
		var inside := DangerClouds.density_in(id, cam.global_position)
		SkyRig.current.flash(look.flash, strength * inside * clampf(1.5 - d / 700.0, 0.15, 1.2))


func update(delta: float, cam_pos: Vector3, quality: int) -> void:
	var dist := cam_pos.distance_to(position) / float(def.radius)
	var many: float = [18.0, 26.0, 34.0, 46.0][quality]
	var few: float = [8.0, 10.0, 12.0, 18.0][quality] # in the thick of it rays end early
	mat.set_shader_parameter(&"steps", int(lerpf(many, few, DangerClouds.density_in(id, cam_pos)) if dist < BOUND else many))
	_next_flash -= delta
	if _next_flash <= 0.0:
		_next_flash = float(look.flash_every) * _rng.randf_range(0.35, 1.7)
		var p := Vector3(_rng.randfn(), _rng.randfn(), _rng.randfn()).normalized() * _rng.randf_range(0.2, 0.6)
		flash_at(position + p * float(def.radius), float(look.flash_power) * _rng.randf_range(0.6, 1.4), _rng.randf_range(0.35, 1.1))
	var out: Array[Vector4] = [Vector4.ZERO, Vector4.ZERO, Vector4.ZERO]
	for i in range(_flashes.size() - 1, -1, -1):
		var f: Array = _flashes[i]
		f[2] += delta
		if f[2] >= f[3]:
			_flashes.remove_at(i)
			continue
		var k: float = f[2] / f[3]
		var stutter := 0.45 + 0.55 * absf(sin(f[4] + f[2] * 41.0) * sin(f[4] * 1.7 + f[2] * 23.0))
		var p: Vector3 = f[0]
		out[mini(i, 2)] = Vector4(p.x, p.y, p.z, float(f[1]) * stutter * (1.0 - k) * (1.0 - k) * minf(k * 20.0, 1.0))
	mat.set_shader_parameter(&"flash_at", out)
