class_name HangarSet
extends RoomSet
## A deck with no back wall: ribs and strip lights overhead, wet plates, then the edge, the cloud sea and the sun.

const RIBS := [-20.0, -9.0, 2.0, 13.0]
const HALF := 21.0
const TOP := 12.5
const EDGE := -27.0
var radius := 9.0
var _shown_radius := 9.0
var _strips: StandardMaterial3D


func build(root: Node3D, p_show: ShowRoom) -> void:
	show = p_show
	env = Environment.new()
	var sm := ShaderMaterial.new()
	sm.shader = load("res://assets/shaders/sky/long_dusk.gdshader")
	sm.set_shader_parameter(&"noise_tex", load("res://assets/textures/sky/sea_noise.png"))
	var sky := Sky.new()
	sky.sky_material = sm; sky.radiance_size = Sky.RADIANCE_SIZE_256; sky.process_mode = Sky.PROCESS_MODE_QUALITY
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.sky_rotation = Vector3(0, deg_to_rad(-60.0), 0)          # the sun over the ship's shoulder, clear of the text
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.42, 0.30, 0.62); env.ambient_light_energy = 0.42
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	grade(env)
	env.ssao_radius = 1.6
	env.fog_enabled = true; env.fog_light_color = Color(0.34, 0.09, 0.26); env.fog_density = 0.0022; env.fog_sky_affect = 0.0
	wet_floor(root, Vector2(90, 78), Vector3(0, 0, EDGE + 39.0))
	floor_mat.set_shader_parameter(&"ring", UiKit.COLD)
	floor_mat.set_shader_parameter(&"ring_power", 2.2)
	_frame(root)
	_edge(root)
	_dock(root)
	var sun := DirectionalLight3D.new()
	root.add_child(sun)
	sun.look_at_from_position(Vector3(9, 6.5, -20), Vector3.ZERO)
	sun.light_color = Color(1.0, 0.50, 0.36); sun.light_energy = 1.5
	sun.shadow_enabled = true; sun.directional_shadow_max_distance = 90.0; sun.shadow_blur = 1.6
	spot(root, Vector3(-3, 13, 14), Vector3(0, 0.5, 0), Color(0.88, 0.90, 1.0), 26.0, 42.0, 34.0, true)
	var fill := spot(root, Vector3(-15, 5, 14), Vector3(0, 1.5, 0), UiKit.HOT, 16.0, 40.0, 38.0)
	var cool := spot(root, Vector3(17, 6, 9), Vector3(0, 1.5, 0), UiKit.COLD, 14.0, 40.0, 38.0)
	for l: Light3D in [fill, cool]: l.light_cull_mask = 0xFFFFF & ~ShowRoom.FLOOR_LAYER


func fit_to(length: float) -> void: radius = length * 0.62


func tick(delta: float, yaw: float) -> void:
	super(delta, yaw)
	_shown_radius = lerpf(_shown_radius, radius, 1.0 - exp(-6.0 * delta))
	floor_mat.set_shader_parameter(&"table", _shown_radius)


func _frame(root: Node3D) -> void:
	var steel := matte(Color(0.055, 0.045, 0.075), 0.55, 0.3)
	_strips = lit(Color(0.92, 0.93, 1.0), 6.0)
	for z: float in RIBS:
		for sx: float in [-1.0, 1.0]:
			var leg := box(root, Vector3(sx * HALF, TOP * 0.5, z), Vector3(1.1, TOP + 1.0, 1.5), steel)
			leg.rotation.z = sx * 0.20
			var strip := box(root, Vector3(sx * (HALF - 0.62), TOP * 0.5, z), Vector3(0.09, TOP * 0.72, 0.16), lit(UiKit.HOT if sx < 0 else UiKit.COLD, 4.5))
			strip.rotation.z = sx * 0.20
		box(root, Vector3(0, TOP, z), Vector3(HALF * 2.0 - 1.0, 1.1, 1.3), steel)
	for x: float in [-9.0, 0.0, 9.0]:
		var s := box(root, Vector3(x, TOP - 0.75, -3.5), Vector3(0.22, 0.12, 34.0), _strips, atan(MenuKit.LEAN))
		s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	box(root, Vector3(0, TOP + 1.2, 4.0), Vector3(60, 0.4, 52), matte(Color(0.02, 0.016, 0.03), 0.9))
	for sx: float in [-1.0, 1.0]:
		box(root, Vector3(sx * 25.5, 6.0, 8.0), Vector3(0.6, 13.0, 40), matte(Color(0.06, 0.045, 0.085), 0.8))


func _edge(root: Node3D) -> void:
	box(root, Vector3(0, -0.45, EDGE - 0.4), Vector3(90, 0.9, 0.8), matte(Color(0.05, 0.045, 0.06), 0.6))
	for i in 23:
		box(root, Vector3(-33.0 + i * 3.0, 0.10, EDGE + 0.5), Vector3(1.1, 0.16, 0.16), lit(UiKit.HOT if i % 2 else Color("ffb35c"), 4.0))
	for i in 16:                                                       # hazard dashes, leaning like everything else
		var d := box(root, Vector3(-30.0 + i * 4.0, 0.012, EDGE + 2.2), Vector3(2.2, 0.01, 0.55), matte(Color(0.75, 0.42, 0.05), 0.7))
		d.rotation.y = -0.5
	# islands far out
	for r: Array in [[Vector3(-34, 9, -330), 8.0, 0], [Vector3(-10, -14, -420), 15.0, 3], [Vector3(172, 26, -420), 13.0, 1], [Vector3(-60, -3, -260), 4.0, 1]]:
		var mi := MeshInstance3D.new()
		mi.mesh = SkyMeshes.find("islets", "rock_%d" % int(r[2]))
		mi.material_override = matte(Color(0.10, 0.06, 0.13), 0.95)
		mi.position = r[0]; mi.scale = Vector3.ONE * float(r[1])
		root.add_child(mi)


func _dock(root: Node3D) -> void:
	for c: Array in [["container", Vector3(-19.0, 0, -13.5), 0.3], ["container", Vector3(-17.5, 0, -18.5), 1.4], ["crate", Vector3(-14.5, 0, -15.0), 0.4],
			["crate", Vector3(17.0, 0, -15.0), 0.2], ["crate", Vector3(18.4, 0, -14.2), 0.9], ["crate", Vector3(17.6, 1.2, -14.8), 0.5], ["container", Vector3(20.0, 0, -20.0), 0.1], ["cone", Vector3(12.0, 0, -18.0), 0.0], ["cone", Vector3(13.5, 0, -18.4), 0.0]]:
		var path := "res://assets/models/city/%s.glb" % c[0]
		if not ResourceLoader.exists(path): continue
		var n := (load(path) as PackedScene).instantiate() as Node3D
		n.position = c[1]; n.rotation.y = c[2]
		if c[0] == "crate": n.scale = Vector3.ONE * 1.1
		root.add_child(n)
	var sign := sign_text(root, "PAD 7", Vector3(-22.2, 6.4, -6.0), 2.0, lit(UiKit.COLD, 3.0), PI * 0.5)
	sign.rotation.y = PI * 0.42
