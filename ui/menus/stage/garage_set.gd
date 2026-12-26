class_name GarageSet
extends RoomSet
## Bram's bay, after hours: leaning tubes overhead, wet floor, tools along the back wall, one door to the street.

const TUBES := 5
const PITCH := 1.9
const CEILING := 3.02
var _tube_mat: StandardMaterial3D
var _fan: Node3D


func build(root: Node3D, p_show: ShowRoom) -> void:
	show = p_show
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.006, 0.004, 0.012)
	var sky := Sky.new()
	var sm := ShaderMaterial.new(); sm.shader = preload("res://ui/menus/shaders/studio_sky.gdshader")
	sm.set_shader_parameter(&"pitch", PITCH)
	sky.sky_material = sm; sky.radiance_size = Sky.RADIANCE_SIZE_512; sky.process_mode = Sky.PROCESS_MODE_QUALITY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.30, 0.24, 0.52); env.ambient_light_energy = 0.30
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	grade(env)
	env.fog_enabled = true; env.fog_light_color = Color(0.10, 0.045, 0.16); env.fog_density = 0.016; env.fog_sky_affect = 0.0
	wet_floor(root, Vector2(34, 30))
	_shell(root)
	_tubes(root)
	_back_wall(root)
	_clutter(root)
	# key from the tubes, coloured rims from behind, a breath of front fill
	spot(root, Vector3(0.4, 4.6, 1.6), Vector3(0, 0.2, 0), Color(0.90, 0.93, 1.0), 9.0, 46.0, 9.0, true, 0.5)
	var rims: Array = [spot(root, Vector3(-5.5, 2.6, -4.2), Vector3(0, 0.6, 0), UiKit.HOT, 15.0, 38.0, 12.0, false, 2.0),
		spot(root, Vector3(5.8, 2.4, -3.6), Vector3(0, 0.6, 0), UiKit.COLD, 9.0, 38.0, 12.0, false, 2.0),
		spot(root, Vector3(1.5, 2.6, 7.5), Vector3(0, 0.5, 0), Color(0.86, 0.82, 1.0), 2.8, 40.0, 12.0, false, 0.4)]
	for l: Light3D in rims: l.light_cull_mask = 0xFFFFF & ~ShowRoom.FLOOR_LAYER   # they are for the bodywork, not the floor
	# scallops down the back wall, so the car always has something lighter behind it
	for i in 6:
		var x := -8.75 + i * 3.5
		spot(root, Vector3(x, 4.5, -6.1), Vector3(x, 0.4, -7.5), Color("7a4dff").lerp(UiKit.HOT, [0.1, 0.8, 0.9, 0.3, 0.0, 0.2][i]), 7.0, 34.0, 7.0, false, 2.2)


func _shell(root: Node3D) -> void:
	var wall := matte(Color(0.055, 0.045, 0.075), 0.7)
	var dado := matte(Color(0.028, 0.024, 0.040), 0.45)
	box(root, Vector3(0, 2.6, -7.6), Vector3(34, 5.2, 0.3), wall)
	box(root, Vector3(0, 0.55, -7.42), Vector3(34, 1.1, 0.12), dado)
	for sx: float in [-1.0, 1.0]:
		box(root, Vector3(sx * 12.0, 2.6, 0), Vector3(0.3, 5.2, 30), wall)
	box(root, Vector3(0, 5.3, 0), Vector3(34, 0.2, 30), matte(Color(0.016, 0.013, 0.024), 0.9))
	var steel := matte(Color(0.05, 0.045, 0.065), 0.5, 0.5)
	for i in 7:                                                     # pilasters, with a lean brace on each
		var x := -10.5 + i * 3.5
		box(root, Vector3(x, 2.6, -7.3), Vector3(0.34, 5.2, 0.4), steel)
	for z: float in [-5.2, -1.6, 2.0, 5.6]:                          # roof beams
		box(root, Vector3(0, 4.7, z), Vector3(24, 0.32, 0.22), steel)
	var duct := matte(Color(0.10, 0.09, 0.12), 0.35, 0.8)
	var d := tube(root, Vector3(0, 4.25, -6.2), 0.34, 24.0, duct, 16)
	d.rotation.z = PI * 0.5
	for i in 9: 
		var ring := tube(root, Vector3(-10.0 + i * 2.5, 4.25, -6.2), 0.37, 0.07, duct, 16)
		ring.rotation.z = PI * 0.5


func _tubes(root: Node3D) -> void:
	_tube_mat = lit(Color(0.90, 0.93, 1.0), 7.0)
	var holder := matte(Color(0.02, 0.02, 0.03), 0.6)
	for i in TUBES:
		var x := (i - (TUBES - 1) * 0.5) * PITCH
		var arm := Node3D.new()
		arm.position = Vector3(x, CEILING, -1.6)
		arm.rotation.y = atan(MenuKit.LEAN)
		root.add_child(arm)
		box(arm, Vector3.ZERO, Vector3(0.075, 0.05, 8.0), _tube_mat).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		box(arm, Vector3(0, 0.06, 0), Vector3(0.16, 0.06, 8.1), holder)
		for z: float in [-3.4, 0.0, 3.4]:
			tube(arm, Vector3(0, 0.62, z), 0.012, 1.1, holder, 6)


func _back_wall(root: Node3D) -> void:
	# roller door to the street, not quite shut
	var slat := matte(Color(0.085, 0.07, 0.11), 0.42, 0.45)
	for i in 15:
		box(root, Vector3(4.6, 0.42 + i * 0.235, -7.36), Vector3(4.6, 0.205, 0.10), slat)
	var frame := matte(Color(0.03, 0.026, 0.045), 0.5)
	for sx: float in [-1.0, 1.0]: box(root, Vector3(4.6 + sx * 2.42, 1.95, -7.3), Vector3(0.24, 3.9, 0.3), frame)
	box(root, Vector3(4.6, 3.98, -7.3), Vector3(5.1, 0.3, 0.34), frame)
	box(root, Vector3(4.6, 0.13, -7.5), Vector3(4.5, 0.26, 0.05), lit(Color("ff7a3d"), 5.0))
	omni(root, Vector3(4.6, 0.25, -6.6), Color("ff7a3d"), 2.2, 4.0, 1.4)
	sign_text(root, "BAY 3", Vector3(4.6, 2.35, -7.28), 0.72, matte(Color(0.55, 0.50, 0.62), 0.6))
	# the sign
	var pink := lit(UiKit.HOT, 5.5)
	sign_text(root, "ODUYA", Vector3(-0.6, 2.98, -7.2), 0.62, pink)
	sign_text(root, "TUNING & REGRETS", Vector3(-0.55, 2.56, -7.2), 0.19, lit(UiKit.COLD, 4.0))
	omni(root, Vector3(-0.6, 2.8, -6.4), UiKit.HOT, 2.6, 5.5, 2.2)
	# every rim he sells, on the wall
	for i in Db.RIM_COUNT:
		var peg := MeshInstance3D.new()
		peg.mesh = CarLook.rim_mesh(i)
		for s in peg.mesh.get_surface_count():
			var m := peg.mesh.surface_get_material(s)
			if m and m.resource_name.get_slice(".", 0) in ["Metal", "Paint"]: peg.set_surface_override_material(s, CarLook.rim_metal(Color("c9cfda")))
		peg.position = Vector3(-3.72 + i * 0.86, 1.62, -7.1)
		peg.rotation.y = -PI * 0.5
		root.add_child(peg)
	box(root, Vector3(-1.57, 2.10, -7.18), Vector3(5.4, 0.05, 0.10), lit(Color("ffd9ae"), 2.6))
	omni(root, Vector3(-1.6, 1.95, -6.6), Color("ffcf9e"), 1.6, 3.2, 0.5)


func _clutter(root: Node3D) -> void:
	var red := matte(Color(0.42, 0.03, 0.11), 0.35)
	var black := matte(Color(0.02, 0.018, 0.028), 0.5)
	var steel := matte(Color(0.34, 0.33, 0.38), 0.32, 0.85)
	# tool chests
	for c: Array in [[-6.4, 1.05, red], [-5.2, 0.86, black]]:
		var at := Vector3(c[0], c[1] * 0.5 + 0.08, -6.95)
		box(root, at, Vector3(1.08, c[1], 0.6), c[2])
		for k in 5:
			box(root, at + Vector3(0, -c[1] * 0.40 + k * c[1] * 0.2, 0.31), Vector3(0.92, 0.018, 0.03), steel)
	box(root, Vector3(-5.8, 1.20, -6.95), Vector3(2.5, 0.06, 0.72), steel)
	# bench lamp
	omni(root, Vector3(-6.1, 1.9, -6.5), Color("ffc27a"), 2.4, 3.6, 0.7)
	box(root, Vector3(-6.1, 2.02, -6.7), Vector3(0.9, 0.05, 0.12), lit(Color("ffc27a"), 4.0))
	# tyres
	for s: Array in [[Vector3(-8.0, 0, -6.4), 4], [Vector3(-8.75, 0, -5.9), 3], [Vector3(8.1, 0, -6.5), 5]]:
		for k in int(s[1]):
			var w := MeshInstance3D.new()
			w.mesh = CarLook.rim_mesh((k * 2 + int(s[1])) % Db.RIM_COUNT)
			w.position = s[0] + Vector3(sin(k * 2.1) * 0.03, 0.13 + k * 0.245, cos(k * 1.7) * 0.03)
			w.rotation = Vector3(0, k * 0.7, PI * 0.5)
			root.add_child(w)
	# two-post lift, half in frame
	for sx: float in [-1.0, 1.0]:
		var x := 9.2 + sx * 1.5
		box(root, Vector3(x, 1.7, -4.6), Vector3(0.26, 3.4, 0.34), matte(Color(0.75, 0.42, 0.04), 0.5))
		box(root, Vector3(x - sx * 0.6, 0.35, -4.6), Vector3(1.1, 0.08, 0.14), steel)
	box(root, Vector3(9.2, 3.45, -4.6), Vector3(3.3, 0.16, 0.3), matte(Color(0.75, 0.42, 0.04), 0.5))
	# slow extractor fan with a lamp behind it
	var hole := Vector3(8.6, 3.3, -7.34)
	var disc := tube(root, hole + Vector3(0, 0, -0.02), 0.72, 0.06, lit(Color("6a5cff"), 1.6), 28)
	disc.rotation.x = PI * 0.5
	_fan = Node3D.new(); _fan.position = hole + Vector3(0, 0, 0.10)
	root.add_child(_fan)
	for i in 5:
		var blade := box(_fan, Vector3.ZERO, Vector3(0.24, 0.66, 0.02), black)
		blade.transform = Transform3D(Basis(Vector3.BACK, TAU * i / 5.0), Vector3.ZERO) * Transform3D(Basis(Vector3.UP, 0.5), Vector3(0, 0.36, 0))
	omni(root, Vector3(8.6, 3.2, -6.7), Color("6a5cff"), 1.8, 4.0, 1.4)


func tick(delta: float, yaw: float) -> void:
	super.tick(delta, yaw)
	if _fan: _fan.rotation.z += delta * 1.3


func on_dark(k: float) -> void:
	_tube_mat.emission_energy_multiplier = lerpf(7.0, 0.35, k)
	env.background_energy_multiplier = lerpf(1.0, 0.16, k)
	env.ambient_light_energy = lerpf(0.30, 0.12, k)
