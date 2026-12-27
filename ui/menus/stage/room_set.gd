class_name RoomSet
extends RefCounted
## What surrounds the subject in a ShowRoom: geometry, lights, environment. Plus the small building blocks sets share.

var env: Environment
var floor_mat: ShaderMaterial
var lights: Array = []                     ## [Light3D, normal energy, energy in the dark]
var dark := 0.0                            ## 0 lit .. 1 only neon
var want_dark := 0.0
var show: ShowRoom


func build(_root: Node3D, _show: ShowRoom) -> void: pass


func tick(delta: float, yaw: float) -> void:
	if floor_mat: floor_mat.set_shader_parameter(&"turn", deg_to_rad(yaw))
	if not is_equal_approx(dark, want_dark):
		dark = move_toward(dark, want_dark, delta * 3.5)
		var k := smoothstep(0.0, 1.0, dark)
		for l: Array in lights: (l[0] as Light3D).light_energy = lerpf(l[1], l[2], k)
		on_dark(k)


func on_dark(_k: float) -> void: pass


# ------------------------------------------------------------------ building blocks
func grade(e: Environment) -> void:
	e.tonemap_mode = Environment.TONE_MAPPER_AGX
	e.tonemap_agx_contrast = 1.30; e.tonemap_agx_white = 12.0
	e.adjustment_enabled = true; e.adjustment_saturation = 1.20
	e.glow_enabled = true; e.glow_normalized = false; e.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	e.glow_intensity = 0.7; e.glow_bloom = 0.0; e.glow_hdr_threshold = 1.1; e.glow_hdr_scale = 2.0; e.glow_hdr_luminance_cap = 8.0
	for i in 7: e.set_glow_level(i, [0.0, 0.6, 0.55, 0.4, 0.28, 0.0, 0.0][i])
	e.ssao_enabled = int(Settings.get_v(&"quality")) >= 1
	e.ssao_radius = 0.7; e.ssao_intensity = 2.0


func wet_floor(root: Node3D, span: Vector2, at: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	IslandKit.prepare()
	floor_mat = ShaderMaterial.new()
	floor_mat.shader = preload("res://ui/menus/shaders/wet_floor.gdshader")
	floor_mat.set_shader_parameter(&"noise_tex", IslandKit.noise)
	floor_mat.set_shader_parameter(&"mirror", show.mirror.get_texture())
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new(); pm.size = span
	mi.mesh = pm; mi.material_override = floor_mat; mi.position = at
	mi.layers = ShowRoom.FLOOR_LAYER
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	return mi


static func matte(c: Color, rough: float = 0.8, metal: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c; m.roughness = rough; m.metallic = metal
	return m


static func lit(c: Color, energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color.BLACK; m.emission_enabled = true; m.emission = c; m.emission_energy_multiplier = energy
	return m


static func box(root: Node3D, at: Vector3, size: Vector3, mat: Material, turn: float = 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new(); bm.size = size
	mi.mesh = bm; mi.material_override = mat; mi.position = at; mi.rotation.y = turn
	root.add_child(mi)
	return mi


static func tube(root: Node3D, at: Vector3, r: float, h: float, mat: Material, sides: int = 20) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new(); cm.top_radius = r; cm.bottom_radius = r; cm.height = h; cm.radial_segments = sides; cm.rings = 0
	mi.mesh = cm; mi.material_override = mat; mi.position = at
	root.add_child(mi)
	return mi


static func sign_text(root: Node3D, text: String, at: Vector3, height: float, mat: Material, turn: float = 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var tm := TextMesh.new()
	tm.text = text; tm.font = _sign_font(); tm.font_size = 64; tm.pixel_size = height / 46.0; tm.depth = 0.05
	mi.mesh = tm; mi.material_override = mat; mi.position = at; mi.rotation.y = turn
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	return mi


## The title face without its fattening, which TextMesh cannot triangulate.
static func _sign_font() -> Font:
	var f := FontVariation.new()
	f.base_font = ThemeDB.fallback_font
	f.variation_transform = Transform2D(Vector2(1.06, MenuKit.LEAN), Vector2(0.0, 1.0), Vector2.ZERO)
	f.spacing_glyph = 3
	return f


func omni(root: Node3D, at: Vector3, c: Color, energy: float, reach: float, in_dark: float = 0.0) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = at; l.light_color = c; l.light_energy = energy; l.omni_range = reach; l.omni_attenuation = 1.4
	root.add_child(l)
	lights.append([l, energy, in_dark])
	return l


func spot(root: Node3D, at: Vector3, to: Vector3, c: Color, energy: float, angle: float, reach: float, shadow: bool = false, in_dark: float = 0.0) -> SpotLight3D:
	var l := SpotLight3D.new()
	root.add_child(l)
	l.look_at_from_position(at, to, Vector3.FORWARD if absf(at.direction_to(to).y) > 0.98 else Vector3.UP)
	l.light_color = c; l.light_energy = energy; l.spot_angle = angle; l.spot_range = reach; l.spot_attenuation = 1.0; l.spot_angle_attenuation = 0.7
	l.shadow_enabled = shadow; l.light_size = 0.35 if shadow else 0.0; l.shadow_blur = 2.0
	lights.append([l, energy, in_dark])
	return l
