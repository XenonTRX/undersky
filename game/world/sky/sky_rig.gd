class_name SkyRig
extends Node3D
## Sky, sun, moon, fog, glow and quality levels. Also owns "murk": what the air around the camera is like,
## which the danger clouds and the cloud sea thicken as you enter them.

const SUN_DIR := Vector3(-0.6393, 0.0660, -0.7661)  ## towards the visible sun; keep in step with dusk.gdshaderinc
const SUN_LIGHT_PITCH := 17.0                       ## the light itself comes from higher up, or streets would be all shadow
const FOG_DENSITY := 0.000105                       ## 1 km: 10 %, 6 km: 47 %, 10 km: 65 %
const FOG_COLOR := Color(0.30, 0.07, 0.24)
const SEA_SKIN := -900.0                            ## the camera starts sinking into the cloud sea here
const SEA_COLOR := Color(0.30, 0.10, 0.30)
const AMBIENT := Color(0.40, 0.30, 0.62)
const AMBIENT_ENERGY := 0.62
const SUN_ENERGY := 1.25

static var current: SkyRig

var env: Environment
var sun: DirectionalLight3D
var moon: DirectionalLight3D
var sky_mat: ShaderMaterial
var _time := 0.0
var _hidden := 0.0
var _murk := 0.0            ## 0 clear .. 1 as thick as murk_visibility allows
var _murk_color := FOG_COLOR
var _murk_visibility := 150.0
var _murk_light := 1.0
var _flash := 0.0
var _flash_color := Color.WHITE


func _enter_tree() -> void: current = self
func _exit_tree() -> void:
	if current == self:
		current = null


func _ready() -> void:
	process_priority = 1000 # after every camera has moved
	sky_mat = ShaderMaterial.new()
	sky_mat.shader = load("res://assets/shaders/sky/long_dusk.gdshader")
	sky_mat.set_shader_parameter(&"noise_tex", load("res://assets/textures/sky/sea_noise.png"))
	var sky := Sky.new()
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_256
	sky.process_mode = Sky.PROCESS_MODE_QUALITY # rendered once; the shader animates through globals, not TIME
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = AMBIENT
	env.ambient_light_energy = AMBIENT_ENERGY
	env.ambient_light_sky_contribution = 0.45
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.0
	env.tonemap_agx_contrast = 1.35
	env.tonemap_agx_white = 12.0
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.22
	env.glow_enabled = true
	env.glow_normalized = false
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.glow_intensity = 0.75
	env.glow_strength = 1.0
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 1.15
	env.glow_hdr_scale = 2.0
	env.glow_hdr_luminance_cap = 9.0
	for i in 7:
		env.set_glow_level(i, [0.0, 0.7, 0.55, 0.35, 0.22, 0.0, 0.0][i])
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_density = FOG_DENSITY
	env.fog_light_color = FOG_COLOR
	env.fog_aerial_perspective = 0.8
	env.fog_sky_affect = 0.0
	env.fog_sun_scatter = 0.12
	env.fog_height = -620.0
	env.fog_height_density = 0.0026
	env.ssao_radius = 1.6
	env.ssao_intensity = 1.8
	env.ssao_power = 1.4
	env.ssr_fade_in = 0.12
	env.ssr_fade_out = 2.0
	env.ssr_depth_tolerance = 0.6
	var we := WorldEnvironment.new()
	we.name = "Env"
	we.environment = env
	add_child(we)

	sun = DirectionalLight3D.new()
	sun.name = "Sun"
	add_child(sun)
	var flat := Vector3(SUN_DIR.x, 0, SUN_DIR.z).normalized()
	var to_sun := flat * cos(deg_to_rad(SUN_LIGHT_PITCH)) + Vector3.UP * sin(deg_to_rad(SUN_LIGHT_PITCH))
	sun.look_at_from_position(Vector3.ZERO, -to_sun)
	sun.light_color = Color(1.0, 0.56, 0.42)
	sun.light_energy = SUN_ENERGY
	sun.light_angular_distance = 0.6
	sun.shadow_enabled = true
	sun.shadow_blur = 1.4
	moon = DirectionalLight3D.new()
	moon.name = "Moon"
	add_child(moon)
	moon.look_at_from_position(Vector3.ZERO, -Vector3(0.62, 0.62, 0.48))
	moon.light_color = Color(0.50, 0.48, 1.0)
	moon.light_energy = 0.34
	moon.light_specular = 0.6
	_apply_quality()
	Settings.changed.connect(func(key: StringName) -> void:
		if key == &"quality": _apply_quality())
	RenderingServer.frame_pre_draw.connect(_push_globals)


## How the air around the camera looks right now. amount 0 is open sky; visibility is in metres at amount 1.
func set_murk(amount: float, color: Color, visibility: float, light: float) -> void:
	_murk = amount; _murk_color = color; _murk_visibility = visibility; _murk_light = light


func murk_amount() -> float: return _murk


## A lightning flash seen by everything around the camera; decays on its own.
func flash(color: Color, strength: float) -> void:
	if strength > _flash:
		_flash = strength
		_flash_color = color


func _process(delta: float) -> void:
	_time += delta
	_flash = maxf(_flash - delta * (2.0 + _flash * 5.0), 0.0)
	var cam := get_viewport().get_camera_3d()
	var y := cam.global_position.y if cam else 0.0
	var sea := smoothstep(SEA_SKIN, SEA_SKIN - 170.0, y)
	var m := _murk
	var col := _murk_color
	var vis := _murk_visibility
	var light := _murk_light
	if sea > m:
		m = sea; col = SEA_COLOR; vis = 170.0; light = lerpf(1.0, 0.35, smoothstep(-950.0, -1400.0, y))
	_hidden = 1.0 if m > 0.8 else 0.0 # deep in a cloud nobody can see the cloud sea
	# Extinction for which 95 % is gone at the visibility distance, blended in log space so it closes in evenly.
	env.fog_density = exp(lerpf(log(FOG_DENSITY), log(3.0 / vis), m))
	var lit := col * lerpf(1.0, light, m)
	env.fog_light_color = FOG_COLOR.lerp(lit, minf(m * 1.6, 1.0)) + _flash_color * _flash * 0.35 * m
	env.fog_aerial_perspective = lerpf(0.8, 0.0, minf(m * 1.8, 1.0))
	env.fog_sky_affect = smoothstep(0.0, 0.55, m)
	env.fog_sun_scatter = lerpf(0.12, 0.0, m)
	env.fog_height_density = lerpf(0.0026, 0.0, m)
	env.ambient_light_color = AMBIENT.lerp(col.lerp(AMBIENT, 0.35) * 1.5, m) + _flash_color * _flash * 0.5
	env.ambient_light_energy = AMBIENT_ENERGY * lerpf(1.0, light, m)
	sun.light_energy = SUN_ENERGY * lerpf(1.0, 0.12 * light, m)
	moon.light_energy = 0.34 * lerpf(1.0, 0.3 * light, m)


func _push_globals() -> void:
	if not is_inside_tree():
		return
	var cam := get_viewport().get_camera_3d()
	RenderingServer.global_shader_parameter_set(&"sky_time", _time)
	RenderingServer.global_shader_parameter_set(&"sky_flash", Vector4(_flash_color.r, _flash_color.g, _flash_color.b, _flash))
	RenderingServer.global_shader_parameter_set(&"sky_hidden", _hidden)
	if cam:
		RenderingServer.global_shader_parameter_set(&"sky_cam", cam.get_global_transform_interpolated().origin)


func _apply_quality() -> void:
	var q := int(Settings.get_v(&"quality"))
	sky_mat.set_shader_parameter(&"sea_steps", [16, 26, 36, 48][q])
	sky_mat.set_shader_parameter(&"rich", q >= 1)
	env.ssao_enabled = q >= 2
	env.ssr_enabled = q >= 2
	env.ssr_max_steps = [16, 24, 40, 64][q]
	RenderingServer.environment_set_ssr_half_size(q < 3)
	RenderingServer.environment_set_ssao_quality(
		RenderingServer.ENV_SSAO_QUALITY_LOW if q < 3 else RenderingServer.ENV_SSAO_QUALITY_MEDIUM, true, 0.5, 2, 60.0, 220.0)
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if q < 2 else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = [130.0, 200.0, 340.0, 520.0][q]
	sun.directional_shadow_fade_start = 0.85
	RenderingServer.directional_shadow_atlas_set_size([2048, 2048, 4096, 4096][q], true)
	RenderingServer.directional_soft_shadow_filter_set_quality([
		RenderingServer.SHADOW_QUALITY_HARD, RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW,
		RenderingServer.SHADOW_QUALITY_SOFT_LOW, RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM][q])
	env.volumetric_fog_enabled = false
